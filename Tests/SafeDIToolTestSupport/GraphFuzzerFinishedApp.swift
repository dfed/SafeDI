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
import SwiftParser
import SwiftSyntax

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
		/// The type without a wrapper that makes the value lazily.
		let typeName: String
		/// Whether a type of the library holds the value in a wrapper that makes it lazily. Read from the wrapper, such a
		/// value isn’t made while the type that it belongs to is.
		let isLazy: Bool
	}

	/// Which values the root makes beside those that the library can’t do without.
	enum OtherValues {
		case none
		/// Each that a type of the library would like.
		case optional
		/// Each that a type of the library receives, also where the library makes it itself.
		case received
	}

	/// A value that a type of the library receives from the app.
	struct RequiredValue: Hashable {
		let label: String
		let type: String

		init(label: String, type: String) {
			self.label = label
			self.type = type
		}

		/// The value that no type of an app makes, as `diagnostics`, the refusal of that app, name it, or `nil` where they refuse
		/// it for something else.
		init?(missingIn diagnostics: String) {
			guard let output = diagnostics.firstMatch(of: #/@Received property `(\w+): ([^`]+)` is not @Instantiated or @Forwarded in chain/#)?.output else { return nil }
			self.init(label: String(output.1), type: String(output.2))
		}
	}

	/// A probe of a mock whose samples are plain objects, and the library whose types are `@Instantiable` where they stand for
	/// one, so that the app around the mock’s type makes them itself.
	struct MockOfBuiltValues {
		/// `nil` where `probe` hands the mock anything but objects of classes that take nothing.
		init?(of probe: String, in library: GraphFuzzerFixture) {
			expression = probe.replacing(#/differentialValueSample\((\w+\(\)), named: "\w+"\)/#) { $0.output.1 }
			guard !expression.contains("differentialValueSample"), !expression.contains("func ") else { return nil }
			// What a type of the library makes itself, SafeDI makes there once it can build it. The app’s root makes the rest.
			values = probe.matches(of: #/differentialValueSample\((\w+)\(\), named: "(\w+)"\)/#)
				.map { RequiredValue(label: String($0.output.2), type: String($0.output.1)) }
				.filter { value in
					let declarations = library.swiftFileContent.flatMap { $0.split(separator: "\n") }.filter { $0.contains(" let \(value.label): ") }
					return declarations.contains { $0.contains("@Received") } && !declarations.contains { $0.contains("@Instantiated") }
				}
			expressionWithHeldValues = probe.replacing(#/differentialValueSample\((\w+\(\)), named: "(\w+)"\)/#) { [values] match in
				guard let index = values.firstIndex(where: { $0.label == match.output.2 }) else { return String(match.output.1) }
				return "value\(index)"
			}
			var contents = library.swiftFileContent
			for typeName in Set(probe.matches(of: #/differentialValueSample\((\w+)\(\)/#).map { String($0.output.1) }).sorted() {
				guard !contents.contains(where: { $0.contains("public final class \(typeName): Instantiable") }) else { continue }
				guard let declaration = try? Regex("public final class \(typeName)(?:: ([^{]*))? \\{((?s).*?)\n\\}", as: (Substring, Substring?, Substring).self),
				      let index = contents.firstIndex(where: { $0.contains(declaration) })
				else { return nil }
				contents[index] = contents[index].replacing(declaration) { match in
					let (_, conformances, members) = match.output
					return "@Instantiable\npublic final class \(typeName): Instantiable\(conformances.map { ", \($0)" } ?? "") {\(members.contains("init(") ? "" : "\n\tpublic init() {}\n")\(members)\n}"
				}
			}
			self.library = GraphFuzzerFixture(seed: library.seed, swiftFileContent: contents)
		}

		let expression: String
		/// What the probe hands the mock that its type receives from above, each under its label.
		let values: [RequiredValue]
		private let expressionWithHeldValues: String

		/// The mock beside each of `values`, which the caller makes once, as the app’s root does, and holds on to. So each place that
		/// holds the caller’s value is told from one that holds another of its type.
		var expressionBesideValues: String {
			let declarations = values.enumerated().map { "let value\($0.offset) = \($0.element.type)()" }
			let elements = values.indices.map { ", value\($0): value\($0)" }
			return "{ \(declarations.joined(separator: "; ")); return (entry: \(expressionWithHeldValues)\(elements.joined())) }()"
		}

		/// The type that the app whose root is `root` makes, beside each of `values`, which the root makes.
		func expressionBesideValues(ofAppWithRoot root: String) -> String {
			let elements = values.enumerated().map { ", value\($0.offset): app.\($0.element.label)" }
			return "{ let app = \(root)(); return (entry: app.finishedEntry\(elements.joined())) }()"
		}

		let library: GraphFuzzerFixture
	}

	/// Which value that a caller sets stands at each place that a mock builds, read from the notes that the set values leave in
	/// its description. A place is a property of a type, in every round of a loop alike.
	struct SetValuesByPlace {
		/// - Parameters:
		///   - probe: The probe of the mock in `text`, the lines of a description.
		///   - labelsLeftOut: The names of the set values that are read as none.
		init(ofProbe probe: String, in text: String, labelsLeftOut: Set<String>) {
			var placeByWrapper = [String: String]()
			var setValueByObject = [String: String]()
			/// What the places beneath each line begin with.
			var prefixes = [String]()
			var isInProbe = false
			for line in text.split(separator: "\n") {
				guard !line.hasPrefix("probe ") else {
					isInProbe = line == "probe \(probe)"
					prefixes = []
					continue
				}
				guard isInProbe else { continue }
				let indentation = line.utf8.prefix { $0 == UInt8(ascii: " ") }.count / 2
				let content = line.dropFirst(indentation * 2)
				prefixes = Array(prefixes.prefix(indentation))
				let label: String
				let value: Substring
				if let match = content.wholeMatch(of: #/<(\d+)>\.instance: (.*)/#) {
					label = placeByWrapper[String(match.output.1)].map { "\($0).instance" } ?? "instance"
					value = match.output.2
				} else if indentation > 0, let separator = content.range(of: ": ") {
					label = (prefixes.last ?? "") + "." + content[..<separator.lowerBound]
					value = content[separator.upperBound...]
				} else {
					label = prefixes.last ?? ""
					value = content
				}
				guard let match = value.prefixMatch(of: #/<(\d+)> ([^(]*)/#) else {
					prefixes.append(label)
					continue
				}
				let (object, typeName) = (String(match.output.1), match.output.2.trimmingCharacters(in: .whitespaces))
				if typeName.contains("Instantiator<") || typeName.contains("LazilyInstantiated<") {
					placeByWrapper[object] = placeByWrapper[object] ?? label
					prefixes.append(label)
				} else {
					if let setValue = value.firstMatch(of: #/\(sample (\w+)\)/#).map({ String($0.output.1) }), !labelsLeftOut.contains(setValue) {
						setValueByObject[object] = setValue
					}
					valuesByPlace[label, default: []].insert(setValueByObject[object] ?? Self.noSetValue)
					prefixes.append(typeName)
				}
			}
		}

		/// The first place at which this mock holds a set value, or none, where `other` holds another, or doesn’t always hold the same, or
		/// which `other` doesn’t build. Then nothing says which value the caller set for it.
		func firstPlace(unlike other: Self) -> String? {
			let hasSetValues = [self, other].contains { $0.valuesByPlace.values.contains { $0 != [Self.noSetValue] } }
			guard hasSetValues else { return nil }
			return valuesByPlace.keys.sorted().first { place in
				let values = valuesByPlace[place]
				return values?.count != 1 || values != other.valuesByPlace[place]
			}
		}

		private static let noSetValue = ""
		/// The names of the set values that stand at each place.
		private var valuesByPlace = [String: Set<String>]()
	}

	/// The labels of what `expression`, a call of a generated mock, hands it, with those of its `safeDIOverrides`.
	static func labelsHandedToMock(in expression: String) -> Set<String> {
		let finder = MockCallFinder(viewMode: .sourceAccurate)
		finder.walk(Parser.parse(source: expression))
		return finder.labels
	}

	private final class MockCallFinder: SyntaxVisitor {
		private(set) var labels = Set<String>()

		override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
			guard node.calledExpression.trimmedDescription.hasSuffix(".mock") else { return .visitChildren }
			for argument in node.arguments {
				let label = argument.label?.text ?? ""
				if label == "safeDIOverrides", let overrides = argument.expression.as(FunctionCallExprSyntax.self) {
					labels.formUnion(overrides.arguments.map { "\(label).\($0.label?.text ?? "")" })
				} else {
					labels.insert(label)
				}
			}
			return .skipChildren
		}
	}

	/// The app around `typeName`, or `nil` where no module is left above the library’s, or where nothing in the library says which type
	/// builds a value that the root makes.
	/// - Parameters:
	///   - wantedValues: What each type in an open place would like.
	///   - requiredValues: What the root makes beside the values that the type itself receives.
	///   - otherValues: Which values the root makes that the library doesn’t need from the app.
	///   - labelsLeftOut: The labels under which it makes none of those.
	///   - generatesMock: Whether the root and the types in the open places generate mocks.
	init?(around typeName: String, of library: GraphFuzzerFixture, wantedValues: [WantedValue], requiredValues: [RequiredValue], otherValues: OtherValues, labelsLeftOut: Set<String> = [], generatesMock: Bool) {
		let appModule: GraphFuzzerModule?
		switch library.modules?.max() {
		case .seamDependencyLeaf:
			appModule = .seamDependencyBase
		case .seamDependencyBase:
			appModule = .seamDependency
		case .seamDependency:
			appModule = .seamModule
		case .seamModule:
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
		var valuesTheRootMakes = [RequiredValue]()
		for property in entry where property.attribute == "@Received" {
			valuesTheRootMakes.append(RequiredValue(label: property.label, type: property.type))
		}
		for value in requiredValues where !valuesTheRootMakes.contains(where: { $0.label == value.label }) {
			valuesTheRootMakes.append(value)
		}
		for property in declarations.properties where property.attribute.hasPrefix("@Received") {
			let isMade = switch otherValues {
			case .none: false
			case .optional: property.isOnlyIfAvailable
			case .received: true
			}
			let (label, type) = property.received
			guard isMade, !labelsLeftOut.contains(label), !valuesTheRootMakes.contains(where: { $0.label == label }), declarations.propertiesByTypeName[type] != nil, type != typeName else { continue }
			valuesTheRootMakes.append(RequiredValue(label: label, type: type))
		}
		let stamp = library.swiftFileContent.contains { $0.contains("\(prefix)CreationCounter.next()") }
			? "    let differentialValueCreationStamp = \(prefix)CreationCounter.next()\n\n"
			: ""
		// A public mock evaluates a default value each time it builds the type, as the app does, and an internal one once a call.
		let mockArgument = generatesMock ? "generateMock: \(declarations.mockAccessByTypeName[typeName] ?? "true")" : nil
		let isForwarded = entry.contains { $0.attribute == "@Forwarded" }
		var rootProperties = [(attribute: "@Instantiated", label: "finishedEntry", typeName: isForwarded ? "Instantiator<\(typeName)>" : typeName)]
		for value in valuesTheRootMakes {
			guard let attribute = declarations.attributeMaking(value.type) else { return nil }
			rootProperties.append((attribute, value.label, value.type))
		}
		let rootName = prefix + "ZFinishedApp"
		rootTypeName = rootName
		let header = appModule.map { "// module: \($0.name)\(GraphFuzzerModule.listedModulesMarker)\(modules.map(\.name).joined(separator: " "))\n" } ?? ""
		let imports = modules.map { "import \($0.name)\n" }.joined()
		func file(_ name: String, _ text: String) -> String {
			header + "\(GraphFuzzerFixture.fileNameMarker)\(name).swift\n" + imports + "\n" + text + "\n"
		}
		func root(isBuilt: Bool) -> String {
			file(rootName, """
			@Instantiable(\([isBuilt ? "isRoot: true" : nil, mockArgument].compactMap(\.self).joined(separator: ", ")))
			public final class \(rootName): Instantiable {
			\(stamp)    public init(\(rootProperties.map { "\($0.label): \($0.typeName)" }.joined(separator: ", "))) {
			\(rootProperties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(rootProperties.map { "    \($0.attribute) public let \($0.label): \($0.typeName)" }.joined(separator: "\n"))
			}
			""")
		}
		var fillFiles = [String]()
		for openType in declarations.openTypes {
			let placeTypeName = openType.name
			let fillName = openType.fillName ?? prefix + "ZFinished" + placeTypeName.dropFirst(prefix.count)
			let attributeArguments = [
				openType.fillName == nil ? "fulfillingAdditionalTypes: [\(placeTypeName).self]" : nil,
				openType.isInstantiable ? "conformsElsewhere: true" : nil,
				mockArgument,
			].compactMap(\.self)
			let properties = Dictionary(grouping: wantedValues, by: \.label).sorted { $0.key < $1.key }.flatMap { label, values in
				values.sorted { ($0.typeName, $0.isLazy ? 0 : 1) < ($1.typeName, $1.isLazy ? 0 : 1) }.enumerated().map { index, value in
					let type = value.isLazy ? "LazilyInstantiated<\(value.typeName)>" : value.typeName
					return index == 0
						? (attribute: "@Received(onlyIfAvailable: true)", label: label, type: type)
						: (attribute: "@Received(fulfilledByDependencyNamed: \"\(label)\", ofType: \(type).self, onlyIfAvailable: true)", label: "\(label)AsOtherType\(index)", type: type)
				}
			}
			fillFiles.append(file(fillName, """
			@Instantiable\(attributeArguments.isEmpty ? "" : "(\(attributeArguments.joined(separator: ", ")))")
			public final class \(fillName): \(placeTypeName), \(openType.isInstantiable ? "" : "Instantiable, ")@unchecked Sendable {
			\(openType.storesCreationStamp ? "" : stamp)    public \(properties.isEmpty && openType.superclassInitialization == "super.init()" ? "override " : "")init(\(properties.map { "\($0.label): \($0.type)?" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())\(openType.superclassInitialization.map { "        \($0)\n" } ?? "")    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)?" }.joined(separator: "\n"))
			}
			"""))
		}
		// An app in another module can’t call an internal initializer. Its mock calls the library’s public mock instead.
		let libraryHasInternalInitializer = !modules.isEmpty && library.swiftFileContent.contains { $0.contains(#/(?m)^\s+init\(/#) }
		let libraryContent = declarations.openingClasses(in: library.swiftFileContent)
		fixture = GraphFuzzerFixture(seed: library.seed, swiftFileContent: libraryContent + [root(isBuilt: !(generatesMock && libraryHasInternalInitializer))] + fillFiles)
		inOneModule = GraphFuzzerFixture(seed: library.seed, swiftFileContent: libraryContent + [root(isBuilt: true)] + fillFiles).inOneModule
		inOneModuleWithUnstampedRoot = GraphFuzzerFixture(seed: library.seed, swiftFileContent: libraryContent + [stamp.isEmpty ? root(isBuilt: true) : root(isBuilt: true).replacing(stamp, with: "")] + fillFiles).inOneModule
	}

	/// The app in the library’s modules and one above them.
	let fixture: GraphFuzzerFixture
	/// The app in one module.
	let inOneModule: GraphFuzzerFixture
	/// The same where the root is no object that a probe counts: one of `finishedEntry` alone never meets it.
	let inOneModuleWithUnstampedRoot: GraphFuzzerFixture
	let rootTypeName: String

	/// The part of `graph` that `typeName` can see: the files of its module and of the modules beneath it. What a module above
	/// fills is open there, as it is for every other app.
	static func library(holding typeName: String, of graph: GraphFuzzerFixture) -> GraphFuzzerFixture {
		guard let modules = graph.modules, let module = zip(modules, graph.swiftFileContent).first(where: { Declarations(of: GraphFuzzerFixture(seed: graph.seed, swiftFileContent: [$0.1])).propertiesByTypeName[typeName] != nil })?.0 else { return graph }
		return GraphFuzzerFixture(seed: graph.seed, swiftFileContent: zip(modules, graph.swiftFileContent).filter { $0.0 <= module }.map(\.1))
	}

	/// Every value that a type of `library` declares or takes, each once, in the order of their labels. A builder is none, nor
	/// is a value of a type that fills an open place.
	///
	/// With `includesBuilders`, each builder is one too.
	static func wantedValues(of library: GraphFuzzerFixture, includesBuilders: Bool = false) -> [WantedValue] {
		let declarations = Declarations(of: library)
		var valuesAreLazy = [WantedValue: Bool]()
		for property in declarations.properties {
			var type = property.type.hasSuffix("?") ? String(property.type.dropLast()) : property.type
			var isLazy = false
			for wrapper in ["LazilyInstantiated<", "SendableLazilyInstantiated<"] where type.hasPrefix(wrapper) && type.hasSuffix(">") {
				type = String(type.dropFirst(wrapper.count).dropLast())
				isLazy = true
			}
			guard !includesBuilders || type.firstMatch(of: #/^(Sendable)?(Erased)?Instantiator</#) == nil else {
				valuesAreLazy[WantedValue(label: property.label, typeName: type, isLazy: false)] = false
				continue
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

			/// The label and the type, no optional one, of the value that a type receives this property from.
			var received: (label: String, type: String) {
				let name = attribute.firstMatch(of: #/fulfilledByDependencyNamed: "(\w+)"/#).map { String($0.output.1) }
				let otherType = attribute.firstMatch(of: #/ofType: \(*(\w+)\??\)*\.self/#).map { String($0.output.1) }
				return (name ?? label, otherType ?? (type.hasSuffix("?") ? String(type.dropLast()) : type))
			}

			var isOnlyIfAvailable: Bool {
				attribute.contains("onlyIfAvailable: true")
			}
		}

		init(of library: GraphFuzzerFixture) {
			var propertiesByTypeName = [String: [Property]]()
			var properties = [Property]()
			var mockAccessByTypeName = [String: String]()
			var typeName = ""
			var arguments = ""
			for line in library.swiftFileContent.flatMap(GraphFuzzerSourceLine.lines(of:)) {
				switch line {
				case let .typeDeclaration(name):
					typeName = name
					// No app builds a type with a declaration that is only for mocks.
					guard !arguments.contains("mockOnly: true") else { continue }
					propertiesByTypeName[name] = propertiesByTypeName[name] ?? []
					if let access = arguments.firstMatch(of: #/generateMock: ([\w.]+)/#)?.output.1 {
						mockAccessByTypeName[name] = String(access)
					}
				case let .property(attribute, label, type):
					// The parsed attribute holds the access modifier that follows it.
					let modifier = [" public", " package", " internal"].first { attribute.hasSuffix($0) } ?? ""
					let property = Property(attribute: String(attribute.dropLast(modifier.count)), label: label, type: type)
					propertiesByTypeName[typeName, default: []].append(property)
					properties.append(property)
				case let .instantiableAttribute(attributeArguments):
					arguments = attributeArguments
				case .instantiateMethod, .other:
					break
				}
			}
			self.propertiesByTypeName = propertiesByTypeName
			self.properties = properties
			self.mockAccessByTypeName = mockAccessByTypeName
			let fulfilledTypeNames = Set(library.swiftFileContent.flatMap { content in
				content.matches(of: #/fulfillingAdditionalTypes: \[([^\]]*)\]/#).flatMap { $0.output.1.matches(of: #/(\w+)\)?\.self/#).map { String($0.output.1) } }
			})
			let typeNamesOfPlaces = Set(properties
				.filter { $0.attribute != "@Forwarded" && !$0.attribute.contains("fulfilledByType:") }
				.flatMap { $0.type.matches(of: #/\w+/#).map { String($0.output) } })
			let typesAnAppCanSupply = library.swiftFileContent.flatMap(Self.openTypes).filter { propertiesByTypeName[$0.name] == nil }
			// A place can name the type that fills it, which a module above declares.
			var namedFills = [String: String]()
			for property in properties {
				guard let fillName = property.attribute.firstMatch(of: #/fulfilledByType: "(\w+)"/#)?.output.1,
				      let typeName = property.type.firstMatch(of: #/^(?:\w*Instantiated<|\w*ErasedInstantiator<\(\), |\()?any (\w+)[>)]?\??$/#)?.output.1,
				      propertiesByTypeName[String(fillName)] == nil
				else { continue }
				namedFills[String(fillName)] = String(typeName)
			}
			openTypes = typesAnAppCanSupply.filter { !fulfilledTypeNames.contains($0.name) && typeNamesOfPlaces.contains($0.name) }
				+ namedFills.sorted { $0.key < $1.key }.compactMap { fillName, typeName in
					typesAnAppCanSupply.first { $0.name == typeName }?.filled(byTypeNamed: fillName)
				}
		}

		/// The attribute of a property that makes a value of `type`, or `nil` where nothing says which type its builder builds.
		func attributeMaking(_ type: String) -> String? {
			guard type.contains("ErasedInstantiator<") || type.contains("any ") else { return "@Instantiated" }
			guard let attribute = properties.first(where: { $0.type == type && $0.attribute.hasPrefix("@Instantiated") && !$0.isOnlyIfAvailable })?.attribute else {
				return type.contains("ErasedInstantiator<") ? nil : "@Instantiated"
			}
			return attribute
		}

		/// The properties of each `@Instantiable` type, by its name.
		let propertiesByTypeName: [String: [Property]]
		/// What `generateMock` says of each type that spells it.
		let mockAccessByTypeName: [String: String]
		/// All of them, in the order they are declared.
		let properties: [Property]
		/// The classes and protocols that a property asks for and nothing in the library is `@Instantiable` for, in the order they
		/// are declared.
		let openTypes: [OpenType]

		var openTypeNames: [String] {
			openTypes.map(\.name)
		}

		/// `contents` with each class of `openTypes` open to a subclass in another module, which calls its initializer.
		func openingClasses(in contents: [String]) -> [String] {
			contents.map { content in
				openTypes.reduce(content) { content, type in
					let initializer = type.hasInitializer ? "" : "\n\tpublic init() {}\n"
					return content
						.replacingOccurrences(of: "public final class \(type.name): Sendable {", with: "open class \(type.name): @unchecked Sendable {" + initializer)
						.replacingOccurrences(of: "public final class \(type.name) {", with: "open class \(type.name): @unchecked Sendable {" + initializer)
						.replacingOccurrences(of: "public final class \(type.name): Instantiable, Sendable {", with: "open class \(type.name): Instantiable, @unchecked Sendable {" + initializer)
						.replacingOccurrences(of: "public final class \(type.name): ", with: "open class \(type.name): ")
				}
			}
		}

		/// The classes of `content` that no attribute decorates and whose arguments an app can write, and the protocols that
		/// require nothing.
		private static func openTypes(in content: String) -> [OpenType] {
			let lines = content.components(separatedBy: "\n")
			return lines.indices.compactMap { index in
				if let name = lines[index].wholeMatch(of: #/public protocol (\w+)(?:: [^{]+)? \{ ?\}/#)?.output.1 {
					return OpenType(name: String(name), fillName: nil, superclassInitialization: nil, hasInitializer: true, storesCreationStamp: false, isInstantiable: false)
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
				let isInstantiable = lines[index].contains(#/: (?:[^{]+, )?Instantiable\b/#)
				let storesCreationStamp = body.contains { $0.contains("let differentialValueCreationStamp") }
				guard let parameters = body.lazy.compactMap({ $0.firstMatch(of: #/public init\(([^)]*)\) \{/#)?.output.1 }).first else {
					return body.contains { $0.contains("init(") }
						? nil
						: OpenType(name: String(name), fillName: nil, superclassInitialization: "super.init()", hasInitializer: false, storesCreationStamp: storesCreationStamp, isInstantiable: isInstantiable)
				}
				var arguments = [String]()
				for parameter in parameters.components(separatedBy: ", ") where !parameter.isEmpty && !parameter.contains(" = ") {
					guard let label = parameter.wholeMatch(of: #/(\w+)(?: \w+)?: String/#)?.output.1 else { return nil }
					arguments.append(label == "_" ? "\"finished\"" : "\(label): \"finished\"")
				}
				return OpenType(name: String(name), fillName: nil, superclassInitialization: "super.init(\(arguments.joined(separator: ", ")))", hasInitializer: true, storesCreationStamp: storesCreationStamp, isInstantiable: isInstantiable)
			}
		}
	}

	/// A type that an app has to supply, because nothing in the library is `@Instantiable` for it.
	private struct OpenType {
		let name: String
		/// The name that a place of the library gives to the type that fills it, or `nil` where any type can.
		let fillName: String?
		/// The call of the class’s initializer, or `nil` for a protocol.
		let superclassInitialization: String?
		/// Whether the library writes the class’s initializer out. Only the class’s own module can call one that isn’t.
		let hasInitializer: Bool
		/// Whether the class counts its instances itself, so that a subclass can’t declare the count again.
		let storesCreationStamp: Bool
		/// Whether the class conforms to `Instantiable` itself, though no attribute decorates it. A subclass can’t conform again.
		let isInstantiable: Bool

		func filled(byTypeNamed fillName: String) -> OpenType {
			OpenType(name: name, fillName: fillName, superclassInitialization: superclassInitialization, hasInitializer: hasInitializer, storesCreationStamp: storesCreationStamp, isInstantiable: isInstantiable)
		}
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
			// A module that reads its `#if DEBUG` as its build does still does as a part of the one module.
			index == 0 ? ((GraphFuzzerModule.activeCompilationConditions(declaredIn: swiftFileContent).isEmpty ? [] : [GraphFuzzerModule.reportsDebugMarker]) + [content] + unnamed).joined(separator: "\n\n") : content
		})
	}
}
