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

// MARK: - Cross-module matrix: connect

/// The test matrix's `connect` set: apps whose dependency loops run through another module's seam or public mock, in one
/// to five modules, as the matrix's kits wrote them (how the modules connect, what the app hands the other module, a label
/// read in another form, closures handed to every kind of taker, every way a property's type is fulfilled, the app's own
/// seam above such a loop, and the checks' random graphs). Unlike the `filled` and `fills` families, whose graphs are
/// built from their properties, each app is listed as its declarations (`GraphFuzzerCrossModuleConnectGraphs.swift`),
/// since the set comes from several kits; release acceptance judges them as the `cross-module-connect` corpus.
///
/// An app's modules, in its order, are the last of `chainModules`, each listing what the matrix's run handed the tool for
/// it: every module before it, or only those its `// sees:` line names (`GraphFuzzerModule.listedModulesMarker`). Modules
/// the matrix put side by side over a shared one are a chain here, each importing what the matrix's imported.
enum GraphFuzzerCrossModuleConnect {
	/// The modules an app of five modules is written in, in dependency order.
	static let chainModules: [GraphFuzzerModule] = [.seamDependencyLeaf, .seamDependencyBase, .seamDependency, .seamModule, .samePackageCaller]

	/// How many apps the list holds: one a seed.
	static var graphCount: Int {
		apps.count
	}

	/// How many of the first apps a pull request judges: the fewest the matrix's kits found that hold every pair of values
	/// each kit gives its apps. A release judges every app.
	static let pullRequestGraphCount = 921

	/// The apps on which this tree's generator traps, which would end a run and its report, so release acceptance does not
	/// run this tree over them and reads each as rejected (`GraphFuzzerCrossModuleMatrix.trappingRun`). Each is an open
	/// defect `listedSeedsByRelease` lists; the fix that removes the trap removes its seed here.
	static let seedsTrappingThisTree: Set<UInt64> = []

	/// The source of the app of `seed`.
	static func source(forSeed seed: UInt64) throws -> GraphFuzzerCrossModuleConnectApp {
		guard apps.indices.contains(Int(clamping: seed)), let app = GraphFuzzerCrossModuleConnectApp(line: apps[Int(clamping: seed)]) else {
			throw GraphFuzzerInfrastructureError(description: "The cross-module matrix lists no connect app \(seed) that can be read.")
		}
		return app
	}

	/// The lines of `list`, one an app.
	static let apps = list.split(separator: "\n").map(String.init)
	static let properties = propertyTable.split(separator: "\n").map(String.init)
	static let declarations = declarationTable.split(separator: "\n").map(String.init)
}

/// An app of the `connect` set: its modules, each with its declarations in the matrix's order.
struct GraphFuzzerCrossModuleConnectApp {
	/// A declaration of a module: an `@Instantiable` class the probes know the properties of, or any other text.
	enum Declaration {
		case instantiable(GraphFuzzerLoopMatrixSource.InstantiableType, conformances: String, access: String, parameterTypes: [String])
		case text(String)
	}

	struct Module {
		let module: GraphFuzzerModule
		let matrixName: String
		let imports: [String]
		let sees: [String]
		var declarations: [Declaration]
	}

	let modules: [Module]

	/// The app a line of `GraphFuzzerCrossModuleConnect.list` spells, or `nil` where a number or a declaration can't be read.
	init?(line: String) {
		var read = [(matrixName: String, imports: [String], sees: [String], declarations: [Declaration])]()
		for word in line.split(separator: " ") {
			guard let index = Int(word), GraphFuzzerCrossModuleConnect.declarations.indices.contains(index) else { return nil }
			let fields = GraphFuzzerCrossModuleConnect.declarations[index].split(separator: "~", omittingEmptySubsequences: false).map(String.init)
			switch fields.first {
			case "M":
				guard fields.count == 4 else { return nil }
				read.append((fields[1], Self.words(fields[2]), Self.words(fields[3]), []))
			case "C":
				guard fields.count == 6, !read.isEmpty else { return nil }
				var properties = [GraphFuzzerLoopMatrixSource.Property]()
				var parameterTypes = [String]()
				for number in fields[5].split(separator: ",") {
					guard let propertyIndex = Int(number), GraphFuzzerCrossModuleConnect.properties.indices.contains(propertyIndex) else { return nil }
					let parts = GraphFuzzerCrossModuleConnect.properties[propertyIndex].split(separator: "#", omittingEmptySubsequences: false).map(String.init)
					guard parts.count == 3 || parts.count == 4 else { return nil }
					properties.append(GraphFuzzerLoopMatrixSource.Property(attribute: parts[0], label: parts[1], type: parts[2]))
					parameterTypes.append(parts.count == 4 ? parts[3] : parts[2])
				}
				let conformances = fields[3].components(separatedBy: ", ")
				read[read.count - 1].declarations.append(.instantiable(GraphFuzzerLoopMatrixSource.InstantiableType(
					name: fields[2],
					module: .samePackageCaller,
					attributeArguments: fields[1].isEmpty ? [] : [fields[1]],
					protocolNames: conformances.filter { !["Instantiable", "Sendable", "@unchecked Sendable"].contains($0) },
					properties: properties,
					hasHandWrittenMock: false,
				), conformances: fields[3], access: fields[4], parameterTypes: parameterTypes))
			case "R":
				guard fields.count == 2, !read.isEmpty else { return nil }
				read[read.count - 1].declarations.append(.text(fields[1].replacingOccurrences(of: "^", with: "\n")))
			default:
				return nil
			}
		}
		guard !read.isEmpty, read.count <= GraphFuzzerCrossModuleConnect.chainModules.count else { return nil }
		let fuzzerModules = Array(GraphFuzzerCrossModuleConnect.chainModules.suffix(read.count))
		modules = zip(read, fuzzerModules).map { read, module in
			Module(module: module, matrixName: read.matrixName, imports: read.imports, sees: read.sees, declarations: read.declarations.map { declaration in
				guard case let .instantiable(type, conformances, access, parameterTypes) = declaration else { return declaration }
				return .instantiable(GraphFuzzerLoopMatrixSource.InstantiableType(
					name: type.name,
					module: module,
					attributeArguments: type.attributeArguments,
					protocolNames: type.protocolNames,
					properties: type.properties,
					hasHandWrittenMock: false,
				), conformances: conformances, access: access, parameterTypes: parameterTypes)
			})
		}
	}

	private static func words(_ text: String) -> [String] {
		text.split(separator: " ").map(String.init)
	}

	/// The fuzzer's module for the matrix's module `name`.
	private func module(named name: String) -> GraphFuzzerModule? {
		modules.first { $0.matrixName == name }?.module
	}

	private var instantiableTypes: [GraphFuzzerLoopMatrixSource.InstantiableType] {
		modules.flatMap(\.declarations).compactMap { declaration in
			guard case let .instantiable(type, _, _, _) = declaration else { return nil }
			return type
		}
	}

	private var texts: [(module: GraphFuzzerModule, text: String)] {
		modules.flatMap { module in
			module.declarations.compactMap { declaration in
				guard case let .text(text) = declaration else { return nil }
				return (module.module, text)
			}
		}
	}

	/// The protocols the app's texts declare, each with the module that declares it.
	private var protocols: [(name: String, module: GraphFuzzerModule)] {
		texts.flatMap { module, text in
			Self.names(in: text, declaredAs: "protocol").map { ($0, module) }
		}
	}

	/// The classes and structures the app's texts declare that a probe builds with `Name()`.
	private var plainTypeNames: [String] {
		texts.flatMap { _, text in
			Self.matches(of: #"(?:final class|struct) (\w+)[^{\n]*\{\n\s*public init\(\) \{\s*\}"#, in: text)
		}
	}

	/// The class that fulfills each protocol a probe passes a value of: an `@Instantiable` class that conforms to it, or a
	/// stand-in class SafeDI doesn't read, declared beside the protocol.
	private var fulfillingTypeNames: [String: String] {
		var fulfilling = [String: String]()
		for declared in protocols {
			fulfilling[declared.name] = instantiableTypes.first { $0.protocolNames.contains(declared.name) }?.name ?? standInName(of: declared.name)
		}
		return fulfilling
	}

	private func standInName(of protocolName: String) -> String {
		"\(protocolName)StandIn"
	}

	private var standInNames: [String] {
		protocols.map(\.name).filter { name in !instantiableTypes.contains { $0.protocolNames.contains(name) } }.map(standInName(of:))
	}

	/// What the probes read: the app's `@Instantiable` classes, the plain types they can build and the stand-ins.
	var source: GraphFuzzerLoopMatrixSource {
		GraphFuzzerLoopMatrixSource(
			namesModules: true,
			isSendable: true,
			takesDefaultedParameter: false,
			types: instantiableTypes,
			supportingDeclarations: (plainTypeNames + standInNames).map { GraphFuzzerLoopMatrixSource.SupportingDeclaration(name: $0, module: .samePackageCaller, text: "") },
			fulfillingTypeNames: fulfillingTypeNames,
		)
	}

	/// Every type name the app declares, the stand-ins' included, which the seed's prefix goes before.
	private var declaredNames: [String] {
		var names = [GraphFuzzerLoopMatrixSource.creationCounterName] + instantiableTypes.map(\.name) + standInNames
		for (_, text) in texts {
			names += Self.matches(of: #"(?m)^(?:public |open )?(?:final )?(?:protocol|typealias|class|struct|enum|actor) (\w+)"#, in: text)
		}
		var seen = Set<String>()
		return names.filter { seen.insert($0).inserted }
	}

	/// The fixture of the app, its type names prefixed as `seed`'s are: one file a module, which declares the module's
	/// declarations in the matrix's order, each `@Instantiable` class with the creation stamp the comparator reads, and a
	/// stand-in after each protocol nothing the graph builds conforms to. The first module declares the stamps' counter.
	func fixture(seed: UInt64) -> GraphFuzzerFixture {
		let names = declaredNames.sorted { $0.count > $1.count }
		let standIns = Set(standInNames)
		var contents = [String]()
		for (index, module) in modules.enumerated() {
			let listed = module.sees.isEmpty ? modules.prefix(index).map(\.module) : module.sees.compactMap(self.module(named:))
			var header = GraphFuzzerModule.marker + module.module.name
			if index > 0 {
				header += GraphFuzzerModule.listedModulesMarker + listed.map(\.name).joined(separator: " ")
			}
			var lines = [header, GraphFuzzerFixture.fileNameMarker + "\(module.matrixName).swift"]
			lines += module.imports.compactMap(self.module(named:)).map { "import \($0.name)" }
			var parts = [lines.joined(separator: "\n")]
			if index == 0 {
				parts.append(DifferentialValueCreationStamp.counterDeclaration(named: GraphFuzzerLoopMatrixSource.creationCounterName))
			}
			for declaration in module.declarations {
				switch declaration {
				case let .instantiable(type, conformances, access, parameterTypes):
					parts.append(Self.text(of: type, conformances: conformances, access: access, parameterTypes: parameterTypes))
				case let .text(text):
					parts.append(text)
					for protocolName in Self.names(in: text, declaredAs: "protocol") where standIns.contains(standInName(of: protocolName)) {
						parts.append("""
						public final class \(standInName(of: protocolName)): \(protocolName) {
						    public init() {}

						    \(GraphFuzzerLoopMatrixSource.creationStamp)
						}
						""")
					}
				}
			}
			let text = parts.joined(separator: "\n\n") + "\n"
			contents.append(names.isEmpty ? text : text.replacingOccurrences(of: #"(?<![.\w])(\#(names.joined(separator: "|")))(?!\w)"#, with: "\(GraphFuzzerFixture.typeNamePrefix(forSeed: seed))$1", options: .regularExpression))
		}
		return .seamCorpusFixture(seed: seed, swiftFileContent: contents)
	}

	/// The app's text as the matrix wrote it, without the stamps, stand-ins, prefixes and the fuzzer's module names: what
	/// the list must spell, which a check of a rewritten list compares with the matrix's own set, up to white space.
	var matrixText: String {
		modules.map { module in
			var text = "// module: \(module.matrixName) package: shop\n"
			text += module.sees.map { "// sees: \($0)\n" }.joined()
			text += module.imports.map { "import \($0)\n" }.joined()
			return text + "\n" + module.declarations.map { declaration in
				switch declaration {
				case let .instantiable(type, conformances, access, parameterTypes):
					Self.text(of: type, conformances: conformances, access: access, parameterTypes: parameterTypes, stamped: false)
				case let .text(text):
					text
				}
			}.joined(separator: "\n\n") + "\n\n"
		}.joined()
	}

	private static func text(of type: GraphFuzzerLoopMatrixSource.InstantiableType, conformances: String, access: String, parameterTypes: [String], stamped: Bool = true) -> String {
		let attribute = type.attributeArguments.isEmpty ? "@Instantiable" : "@Instantiable(\(type.attributeArguments.joined(separator: ", ")))"
		var lines = [attribute, "public final class \(type.name): \(conformances) {"]
		let parameters = zip(type.properties, parameterTypes).map { "\($0.label): \($1)" }
		lines.append("    \(access.isEmpty ? "" : access + " ")init(\(parameters.joined(separator: ", "))) {")
		lines += type.properties.map { "        self.\($0.label) = \($0.label)" }
		lines.append("    }")
		if !type.properties.isEmpty {
			lines.append("")
			lines += type.properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }
		}
		if stamped {
			lines += ["", "    \(GraphFuzzerLoopMatrixSource.creationStamp)"]
		}
		lines.append("}")
		return lines.joined(separator: "\n")
	}

	private static func names(in text: String, declaredAs keyword: String) -> [String] {
		matches(of: #"(?m)^(?:public )?\#(keyword) (\w+)"#, in: text)
	}

	private static func matches(of pattern: String, in text: String) -> [String] {
		guard let expression = try? NSRegularExpression(pattern: pattern) else { return [] }
		return expression.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
			Range(match.range(at: 1), in: text).map { String(text[$0]) }
		}
	}
}
