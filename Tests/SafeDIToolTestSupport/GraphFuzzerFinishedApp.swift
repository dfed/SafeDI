// Distributed under the MIT License
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

import Foundation

/// An app around one type of a library, which says what the library’s generated code is worth to the person who writes an
/// app: a root that holds the type, and for each place the library leaves open a type that would like every value the
/// library’s types declare. A difference between two builders of a place, or between two values that a place’s builder is
/// handed, shows in what such a type holds, or no app can see it.
///
/// The same app in one module, where nothing is handed across a module’s boundary, says which value each of them should hold.
struct GraphFuzzerFinishedApp {
	/// A value of the library that the types in the open places would like.
	struct WantedValue: Hashable {
		let label: String
		/// The type without a wrapper.
		let typeName: String
		/// Whether a type of the library holds the value in a wrapper that makes it lazily. Read from the wrapper, such a
		/// value isn’t made while the type that it belongs to is.
		let isLazy: Bool
	}

	/// The app around `typeName`, or `nil` where no module is left above the library’s, or where the type needs a value that
	/// no declaration of the library makes.
	/// - Parameters:
	///   - wantedValues: What each type in an open place would like.
	///   - makesOptionalValues: Whether the root makes each value that the library would only like too.
	///   - generatesMock: Whether the root and the types in the open places generate mocks.
	init?(around typeName: String, of library: GraphFuzzerFixture, wantedValues: [WantedValue], makesOptionalValues: Bool, generatesMock: Bool) {
		let appModule: GraphFuzzerModule?
		switch library.modules?.max() {
		case .seamDependencyLeaf, .seamDependencyBase, .seamDependency, .seamModule:
			appModule = .samePackageCaller
		case .samePackageCaller:
			appModule = .topCaller
		case .topCaller, .otherPackageCaller:
			return nil
		case nil:
			// The library and the app share a module, where the library's types with trees of their own are called all the same.
			appModule = nil
		}
		let modules = Set(library.modules ?? []).sorted()
		let declarations = Declarations(of: library)
		guard let entry = declarations.propertiesByTypeName[typeName] else { return nil }
		let prefix = library.typeNamePrefix
		var valuesTheRootMakes = [(label: String, typeName: String)]()
		for property in entry where property.attribute.hasPrefix("@Received") && !property.isOnlyIfAvailable {
			guard property.attribute == "@Received", declarations.propertiesByTypeName[property.type] != nil || declarations.openTypeNames.contains(property.type) else { return nil }
			valuesTheRootMakes.append((property.label, property.type))
		}
		if makesOptionalValues {
			for property in declarations.properties where property.attribute == "@Received(onlyIfAvailable: true)" {
				let wantedType = property.type.hasSuffix("?") ? String(property.type.dropLast()) : property.type
				guard !valuesTheRootMakes.contains(where: { $0.label == property.label }), declarations.propertiesByTypeName[wantedType] != nil, wantedType != typeName else { continue }
				valuesTheRootMakes.append((property.label, wantedType))
			}
		}
		let stamp = library.swiftFileContent.contains { $0.contains("\(prefix)CreationCounter.next()") }
			? "    let differentialValueCreationStamp = \(prefix)CreationCounter.next()\n\n"
			: ""
		let mockArgument = generatesMock ? ", generateMock: true" : ""
		let isForwarded = entry.contains { $0.attribute == "@Forwarded" }
		let rootProperties = [(label: "finishedEntry", typeName: isForwarded ? "Instantiator<\(typeName)>" : typeName)] + valuesTheRootMakes
		rootTypeName = prefix + "ZFinishedApp"
		let header = appModule.map { "// module: \($0.name)\(GraphFuzzerModule.listedModulesMarker)\(modules.map(\.name).joined(separator: " "))\n" } ?? ""
		let imports = modules.map { "import \($0.name)\n" }.joined()
		func file(_ name: String, _ text: String) -> String {
			header + "\(GraphFuzzerFixture.fileNameMarker)\(name).swift\n" + imports + "\n" + text + "\n"
		}
		var appFiles = [file(rootTypeName, """
		@Instantiable(isRoot: true\(mockArgument))
		public final class \(rootTypeName): Instantiable {
		\(stamp)    public init(\(rootProperties.map { "\($0.label): \($0.typeName)" }.joined(separator: ", "))) {
		\(rootProperties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(rootProperties.map { "    @Instantiated public let \($0.label): \($0.typeName)" }.joined(separator: "\n"))
		}
		""")]
		for openType in declarations.openTypes {
			let placeTypeName = openType.name
			let fillName = prefix + "ZFinished" + placeTypeName.dropFirst(prefix.count)
			let properties = Dictionary(grouping: wantedValues, by: \.label).sorted { $0.key < $1.key }.flatMap { label, values in
				values.sorted { ($0.typeName, $0.isLazy ? 0 : 1) < ($1.typeName, $1.isLazy ? 0 : 1) }.enumerated().map { index, value in
					let type = value.isLazy ? "LazilyInstantiated<\(value.typeName)>" : value.typeName
					return index == 0
						? (attribute: "@Received(onlyIfAvailable: true)", label: label, type: type)
						: (attribute: "@Received(fulfilledByDependencyNamed: \"\(label)\", ofType: \(type).self, onlyIfAvailable: true)", label: "\(label)AsOtherType\(index)", type: type)
				}
			}
			appFiles.append(file(fillName, """
			@Instantiable(fulfillingAdditionalTypes: [\(placeTypeName).self]\(mockArgument))
			public final class \(fillName): \(placeTypeName), Instantiable, @unchecked Sendable {
			\(openType.storesCreationStamp ? "" : stamp)    public init(\(properties.map { "\($0.label): \($0.type)?" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())\(openType.superclassInitialization.map { "        \($0)\n" } ?? "")    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)?" }.joined(separator: "\n"))
			}
			"""))
		}
		fixture = GraphFuzzerFixture(seed: library.seed, swiftFileContent: declarations.openingClasses(in: library.swiftFileContent) + appFiles)
	}

	/// The app in the library’s modules and one above them.
	let fixture: GraphFuzzerFixture
	let rootTypeName: String

	/// The part of `graph` that `typeName` can see: the files of its module and of the modules beneath it. What a module above
	/// fills is open there, as it is for every other app.
	static func library(holding typeName: String, of graph: GraphFuzzerFixture) -> GraphFuzzerFixture {
		guard let modules = graph.modules, let module = zip(modules, graph.swiftFileContent).first(where: { Declarations(of: GraphFuzzerFixture(seed: graph.seed, swiftFileContent: [$0.1])).propertiesByTypeName[typeName] != nil })?.0 else { return graph }
		return GraphFuzzerFixture(seed: graph.seed, swiftFileContent: zip(modules, graph.swiftFileContent).filter { $0.0 <= module }.map(\.1))
	}

	/// Every value that a type of `library` declares or takes, each once, in the order of their labels. A builder is none, nor
	/// is a value of a type that fills an open place.
	static func wantedValues(of library: GraphFuzzerFixture) -> [WantedValue] {
		let declarations = Declarations(of: library)
		var valuesAreLazy = [WantedValue: Bool]()
		for property in declarations.properties {
			var type = property.type.hasSuffix("?") ? String(property.type.dropLast()) : property.type
			var isLazy = false
			for wrapper in ["LazilyInstantiated<", "SendableLazilyInstantiated<"] where type.hasPrefix(wrapper) && type.hasSuffix(">") {
				type = String(type.dropFirst(wrapper.count).dropLast())
				isLazy = true
			}
			guard type.hasPrefix(library.typeNamePrefix), type.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" }), !declarations.openTypeNames.contains(type) else { continue }
			valuesAreLazy[WantedValue(label: property.label, typeName: type, isLazy: false), default: false] = valuesAreLazy[WantedValue(label: property.label, typeName: type, isLazy: false), default: false] || isLazy
		}
		return valuesAreLazy
			.map { WantedValue(label: $0.key.label, typeName: $0.key.typeName, isLazy: $0.value) }
			.sorted { ($0.label, $0.typeName) < ($1.label, $1.typeName) }
	}

	/// What `library` declares, read from its text.
	private struct Declarations {
		struct Property {
			let attribute: String
			let label: String
			let type: String

			var isOnlyIfAvailable: Bool {
				attribute.contains("onlyIfAvailable: true")
			}
		}

		init(of library: GraphFuzzerFixture) {
			var propertiesByTypeName = [String: [Property]]()
			var properties = [Property]()
			var typeName = ""
			for line in library.swiftFileContent.flatMap(GraphFuzzerSourceLine.lines(of:)) {
				switch line {
				case let .typeDeclaration(name):
					typeName = name
					propertiesByTypeName[name] = propertiesByTypeName[name] ?? []
				case let .property(attribute, label, type):
					// The parsed attribute holds the access modifier that follows it.
					let modifier = [" public", " package", " internal"].first { attribute.hasSuffix($0) } ?? ""
					let property = Property(attribute: String(attribute.dropLast(modifier.count)), label: label, type: type)
					propertiesByTypeName[typeName, default: []].append(property)
					properties.append(property)
				case .instantiableAttribute, .instantiateMethod, .other:
					break
				}
			}
			self.propertiesByTypeName = propertiesByTypeName
			self.properties = properties
			let fulfilledTypeNames = Set(library.swiftFileContent.flatMap { content in
				content.matches(of: #/fulfillingAdditionalTypes: \[([^\]]*)\]/#).flatMap { $0.output.1.matches(of: #/(\w+)\)?\.self/#).map { String($0.output.1) } }
			})
			let typeNamesOfPlaces = Set(properties
				.filter { $0.attribute != "@Forwarded" && !$0.attribute.contains("fulfilledByType:") }
				.flatMap { $0.type.matches(of: #/\w+/#).map { String($0.output) } })
			openTypes = library.swiftFileContent.flatMap { Self.openTypes(in: $0, isInOneModule: library.modules == nil) }.filter { type in
				propertiesByTypeName[type.name] == nil && !fulfilledTypeNames.contains(type.name) && typeNamesOfPlaces.contains(type.name)
			}
		}

		/// The properties of each `@Instantiable` type, by its name.
		let propertiesByTypeName: [String: [Property]]
		/// All of them, in the order they are declared.
		let properties: [Property]
		/// The classes and protocols that a property asks for and nothing in the library is `@Instantiable` for, in the order they
		/// are declared.
		let openTypes: [OpenType]

		var openTypeNames: [String] {
			openTypes.map(\.name)
		}

		/// `contents` with each class of `openTypes` open to a subclass in another module.
		func openingClasses(in contents: [String]) -> [String] {
			contents.map { content in
				openTypes.reduce(content) { content, type in
					content
						.replacingOccurrences(of: "public final class \(type.name): Sendable {", with: "open class \(type.name): @unchecked Sendable {")
						.replacingOccurrences(of: "public final class \(type.name) {", with: "open class \(type.name): @unchecked Sendable {")
						.replacingOccurrences(of: "public final class \(type.name): ", with: "open class \(type.name): ")
				}
			}
		}

		/// The classes of `content` that no attribute decorates and whose arguments an app can write, and the protocols that
		/// require nothing.
		private static func openTypes(in content: String, isInOneModule: Bool) -> [OpenType] {
			let lines = content.components(separatedBy: "\n")
			return lines.indices.compactMap { index in
				if let name = lines[index].wholeMatch(of: #/public protocol (\w+)(?:: [^{]+)? \{ ?\}/#)?.output.1 {
					return OpenType(name: String(name), superclassInitialization: nil, storesCreationStamp: false)
				}
				guard let name = lines[index].firstMatch(of: #/^public final class (\w+)(?:: [^{]+)? \{/#)?.output.1,
				      index == 0 || !lines[index - 1].hasPrefix("@Instantiable")
				else { return nil }
				var openBraces = 0
				var body = [String]()
				for line in lines[index...] {
					body.append(line)
					openBraces += line.count { $0 == "{" } - line.count { $0 == "}" }
					guard openBraces > 0 else { break }
				}
				let storesCreationStamp = body.contains { $0.contains("let differentialValueCreationStamp") }
				guard let parameters = body.lazy.compactMap({ $0.firstMatch(of: #/public init\(([^)]*)\) \{/#)?.output.1 }).first else {
					// Only the class’s own module can call an initializer that isn’t written out.
					return isInOneModule && !body.contains { $0.contains("init(") }
						? OpenType(name: String(name), superclassInitialization: "super.init()", storesCreationStamp: storesCreationStamp)
						: nil
				}
				var arguments = [String]()
				for parameter in parameters.components(separatedBy: ", ") where !parameter.isEmpty && !parameter.contains(" = ") {
					guard let label = parameter.wholeMatch(of: #/(\w+): String/#)?.output.1, label != "_" else { return nil }
					arguments.append("\(label): \"finished\"")
				}
				return OpenType(name: String(name), superclassInitialization: "super.init(\(arguments.joined(separator: ", ")))", storesCreationStamp: storesCreationStamp)
			}
		}
	}

	/// A type that an app has to supply, because nothing in the library is `@Instantiable` for it.
	private struct OpenType {
		let name: String
		/// The call of the class’s initializer, or `nil` for a protocol.
		let superclassInitialization: String?
		/// Whether the class counts its instances itself, so that a subclass can’t declare the count again.
		let storesCreationStamp: Bool
	}
}

extension GraphFuzzerFixture {
	/// The same graph in one module, in which no type has a tree of its own, so that SafeDI hands nothing from one module’s
	/// generated code to another’s. Each file is named after the first type SafeDI builds in it, and what a file without one
	/// declares stands in the first of the others.
	var inOneModule: GraphFuzzerFixture {
		let moduleNames = Set(GraphFuzzerModule.allCases.map(\.name))
		let contents = withoutSeams.swiftFileContent.map { content in
			content.components(separatedBy: "\n").filter { line in
				!line.hasPrefix(GraphFuzzerModule.marker)
					&& !line.hasPrefix(Self.fileNameMarker)
					&& line != GraphFuzzerModule.reportsDebugMarker
					&& line != "#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)"
					&& !(line.hasPrefix("import ") && moduleNames.contains(String(line.dropFirst("import ".count))))
			}.joined(separator: "\n")
		}
		func declaresType(_ content: String) -> Bool {
			GraphFuzzerSourceLine.lines(of: content).contains { $0.declaredTypeName != nil }
		}
		let (named, unnamed) = (contents.filter(declaresType), contents.filter { !declaresType($0) })
		return GraphFuzzerFixture(seed: seed, swiftFileContent: named.enumerated().map { index, content in
			index == 0 ? ([content] + unnamed).joined(separator: "\n\n") : content
		})
	}
}
