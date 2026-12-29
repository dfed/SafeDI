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

// MARK: - Cross-module matrix: listed sets

/// A set of the test matrix's whose apps are listed as their declarations, since each set comes from several kits: unlike
/// the `filled` and `fills` families, whose graphs are built from their properties, each app is a line of numbers into
/// the set's tables of declarations and properties, which release acceptance judges as the set's corpus.
///
/// An app's modules, in its order, are the last of `chainModules`, each listing what the matrix's run handed the tool for
/// it: every module before it, or only those its `// sees:` line names (`GraphFuzzerModule.listedModulesMarker`). Modules
/// the matrix put side by side over a shared one are a chain here, each importing what the matrix's imported.
enum GraphFuzzerCrossModuleListedSet: String, CaseIterable, Sendable {
	/// The matrix's `connect` set: apps whose dependency loops run through another module's seam or public mock, in one to
	/// five modules, as the matrix's kits wrote them (how the modules connect, what the app hands the other module, a label
	/// read in another form, closures handed to every kind of taker, every way a property's type is fulfilled, the app's own
	/// seam above such a loop, and the checks' random graphs).
	case connect
	/// The matrix's `above` set: the graphs of the matrix's other sets that generate their own tree, each beneath an app
	/// module that builds every type of the last such module and provides what the graph leaves open, the values it asks
	/// for from above among them, so that a value that must arrive in every round of a loop is there to be compared. The
	/// matrix's `above2` and `above3` sets are parts of it. Its apps whose builds hand the tool modules beneath as
	/// transitive (`// beneath:`), which the fuzzer's split runs don't, are left out, and so are the 102 the macros reject.
	case above
	/// The matrix's `openapp` set: an app module above a library loop whose seam leaves a value open, crossed with where the
	/// value is provided, read and carried, and in which form. The 427 apps the macros reject, whose only-if-available
	/// property is a builder, are left out.
	case openApp = "openapp"
	/// The matrix's `types` set: its loop graphs with a label of an unusual type (a closure, a closure type alias, `@Sendable`
	/// or optional, a structure or a generic class as value, lazy value or builder), and one label declared at two places of
	/// a loop in two forms, crossed with every reader (`route-*`), in the matrix kit's written order. The 9 apps 2.4.6's
	/// macros reject are left out.
	case types
	/// The matrix's `manual` set: its loop graphs each with one more way the manual allows to write something (an actor, a
	/// structure, a main-actor type, a hand-written mock, an extension's `instantiate()`, and the like), in the kit's
	/// written order. The 147 apps 2.4.6's macros reject, such as those whose only-if-available property is a builder or held
	/// lazily, are left out.
	case manual
	/// The matrix's `closures` set: graphs whose loops hand a closure type alias on in every round, from the closure fixes'
	/// reentry graphs. Three of its apps are `connect` apps already and are left out.
	case closures
	/// The matrix's `reentry` set: public mocks of dependency loops that hand a value on, whose place builders a caller
	/// supplies, from the graphs the mocks' ways back into a loop were first judged by. Its apps that `closures` or `connect`
	/// lists already are left out.
	case reentry
	/// The matrix's `recv` set: loops that close through a builder a type of the loop receives from above, crossed with what
	/// stands above, beneath and beside the loop and with what generates it: a root, a seam, a mock or a public mock.
	case received = "recv"
	/// The matrix's `formmock` set: a seam's or a mock's call of another module's public mock, crossed with the forms in which
	/// a label is handed to that module and read there.
	case formMock = "formmock"
	/// The matrix's graphs that a fix made for 2.4.7 repaired and that no other corpus lists: each was refused, didn't compile
	/// or built other values than 2.4.6 on the line before one of those fixes, in its written or its reversed property order
	/// (which the other listed sets don't run), so that a repaired fault that comes back fails here.
	case landings
	/// The apps of SafeDI's own tests that only compared the 2.4.6 generator's mocks and roots with the ones that replaced
	/// them, and that no other test of the generator reads: once the old generator is gone, comparing them with the last
	/// release is what checks them. `Scripts/write-former-tests-apps.py` wrote the list: it gives an initializer that traps an
	/// assignment for each property, leaves out apps of more than 50 types, and names each seed's tests in
	/// `Scripts/former-tests-apps.tsv`. Its probes also pass a value at each place `safeDIOverrides` offers.
	case formerTests = "former-tests"

	/// The modules an app of up to five modules is written in, in dependency order. An app of six modules also has
	/// `GraphFuzzerModule.topCaller` above them.
	static let chainModules: [GraphFuzzerModule] = [.seamDependencyLeaf, .seamDependencyBase, .seamDependency, .seamModule, .samePackageCaller]

	/// The most modules an app can have.
	static let maximumModuleCount = chainModules.count + 1

	/// The fuzzer's modules of an app of `count` modules, in dependency order, or `nil` for more than `maximumModuleCount`.
	static func modules(ofAppWithModuleCount count: Int) -> [GraphFuzzerModule]? {
		switch count {
		case 1...chainModules.count:
			Array(chainModules.suffix(count))
		case maximumModuleCount:
			chainModules + [.topCaller]
		default:
			nil
		}
	}

	var tables: GraphFuzzerCrossModuleListedTables {
		switch self {
		case .connect:
			GraphFuzzerCrossModuleConnect.tables
		case .above:
			GraphFuzzerCrossModuleAbove.tables
		case .openApp:
			GraphFuzzerCrossModuleOpenApp.tables
		case .types:
			GraphFuzzerCrossModuleTypes.tables
		case .manual:
			GraphFuzzerCrossModuleManual.tables
		case .closures:
			GraphFuzzerCrossModuleClosures.tables
		case .reentry:
			GraphFuzzerCrossModuleReentry.tables
		case .received:
			GraphFuzzerCrossModuleReceived.tables
		case .formMock:
			GraphFuzzerCrossModuleFormMock.tables
		case .landings:
			GraphFuzzerCrossModuleLandings.tables
		case .formerTests:
			GraphFuzzerCrossModuleFormerTests.tables
		}
	}

	/// How many apps the list holds: one a seed.
	var graphCount: Int {
		tables.apps.count
	}

	/// How many of the first apps a pull request judges: the fewest the set's script found that hold every pair of values
	/// each kit gives its apps, or, for `above`, whose apps were drawn from graphs of about twenty axes each, every value,
	/// both from apps 2.4.6 accepts wherever such an app holds the value or the pair;
	/// for `types` and `manual`, every value and then the apps that hold the most pairs of values not yet held, 250
	/// and 300 of them, which hold about 90% of their pairs; for `reentry`, `recv` and `formmock`, every pair and then the
	/// apps that hold the most triples; for `landings`, every value, the fix and the fault it repaired among them, and then
	/// the most pairs. A release judges every app, and so does a pull request for `formerTests`, since no other test holds those apps.
	var pullRequestGraphCount: Int {
		switch self {
		case .connect:
			921
		case .above:
			370
		case .openApp:
			115
		case .types:
			250
		case .manual:
			300
		case .closures:
			97
		case .reentry:
			115
		case .received:
			250
		case .formMock:
			120
		case .landings:
			240
		case .formerTests:
			graphCount
		}
	}

	/// The apps on which this tree's generator traps, judged as `GraphFuzzerCrossModuleMatrix.seedsTrappingThisTree(of:)`
	/// says.
	var seedsTrappingThisTree: Set<UInt64> {
		switch self {
		case .connect, .above, .openApp, .types, .manual, .closures, .reentry, .received, .formMock, .landings, .formerTests:
			[]
		}
	}

	/// The seeds of the apps whose loops stand one behind another, so that generated code reads one override in each loop
	/// behind the place. Seeds 376 and 377 are larger copies of 375, which take ten minutes and 3 GB each when compared so.
	private static let seedsOfLoopsOneBehindAnother: Set<UInt64> = [374, 375]

	/// The source of the app of `seed`.
	func source(forSeed seed: UInt64) throws -> GraphFuzzerCrossModuleListedApp {
		let tables = tables
		guard tables.apps.indices.contains(Int(clamping: seed)), var app = GraphFuzzerCrossModuleListedApp(line: tables.apps[Int(clamping: seed)], tables: tables) else {
			throw GraphFuzzerInfrastructureError(description: "The cross-module matrix lists no \(rawValue) app \(seed) that can be read.")
		}
		app.passesOverrides = self == .formerTests
		app.followsWaysToOverriddenPlaces = self == .formerTests && Self.seedsOfLoopsOneBehindAnother.contains(seed)
		return app
	}
}

/// A listed set's tables, split into lines: the properties, the declarations and the apps.
struct GraphFuzzerCrossModuleListedTables: Sendable {
	init(propertyTable: String, declarationTable: String, list: String) {
		properties = propertyTable.split(separator: "\n").map(String.init)
		declarations = declarationTable.split(separator: "\n").map(String.init)
		apps = list.split(separator: "\n").map(String.init)
	}

	let properties: [String]
	let declarations: [String]
	let apps: [String]
}

/// The tables of the `types` set (`GraphFuzzerCrossModuleTypesGraphs.swift`).
enum GraphFuzzerCrossModuleTypes {
	static let tables = GraphFuzzerCrossModuleListedTables(propertyTable: propertyTable, declarationTable: declarationTable, list: list)
}

/// The tables of the `manual` set (`GraphFuzzerCrossModuleManualGraphs.swift`).
enum GraphFuzzerCrossModuleManual {
	static let tables = GraphFuzzerCrossModuleListedTables(propertyTable: propertyTable, declarationTable: declarationTable, list: list)
}

/// The tables of the `closures` set (`GraphFuzzerCrossModuleClosuresGraphs.swift`).
enum GraphFuzzerCrossModuleClosures {
	static let tables = GraphFuzzerCrossModuleListedTables(propertyTable: propertyTable, declarationTable: declarationTable, list: list)
}

/// The tables of the `reentry` set (`GraphFuzzerCrossModuleReentryGraphs.swift`).
enum GraphFuzzerCrossModuleReentry {
	static let tables = GraphFuzzerCrossModuleListedTables(propertyTable: propertyTable, declarationTable: declarationTable, list: list)
}

/// The tables of the `recv` set (`GraphFuzzerCrossModuleReceivedGraphs.swift`).
enum GraphFuzzerCrossModuleReceived {
	static let tables = GraphFuzzerCrossModuleListedTables(propertyTable: propertyTable, declarationTable: declarationTable, list: list)
}

/// The tables of the `formmock` set (`GraphFuzzerCrossModuleFormMockGraphs.swift`).
enum GraphFuzzerCrossModuleFormMock {
	static let tables = GraphFuzzerCrossModuleListedTables(propertyTable: propertyTable, declarationTable: declarationTable, list: list)
}

/// The tables of the `landings` set (`GraphFuzzerCrossModuleLandingsGraphs.swift`).
enum GraphFuzzerCrossModuleLandings {
	static let tables = GraphFuzzerCrossModuleListedTables(propertyTable: propertyTable, declarationTable: declarationTable, list: list)
}

/// The tables of the `former-tests` set (`GraphFuzzerCrossModuleFormerTestsGraphs.swift`).
enum GraphFuzzerCrossModuleFormerTests {
	static let tables = GraphFuzzerCrossModuleListedTables(propertyTable: propertyTable, declarationTable: declarationTable, list: list)
}

/// The tables of the `connect` set (`GraphFuzzerCrossModuleConnectGraphs.swift`).
enum GraphFuzzerCrossModuleConnect {
	static let tables = GraphFuzzerCrossModuleListedTables(propertyTable: propertyTable, declarationTable: declarationTable, list: list)
}

/// The tables of the `above` set (`GraphFuzzerCrossModuleAboveGraphs.swift`).
enum GraphFuzzerCrossModuleAbove {
	static let tables = GraphFuzzerCrossModuleListedTables(propertyTable: propertyTable, declarationTable: declarationTable, list: list)
}

/// The tables of the `openapp` set (`GraphFuzzerCrossModuleOpenAppGraphs.swift`).
enum GraphFuzzerCrossModuleOpenApp {
	static let tables = GraphFuzzerCrossModuleListedTables(propertyTable: propertyTable, declarationTable: declarationTable, list: list)
}

/// An app of a listed set: its modules, each with its declarations in the matrix's order.
struct GraphFuzzerCrossModuleListedApp {
	/// A declaration of a module: an `@Instantiable` class the probes know the properties of, or any other text.
	enum Declaration {
		case instantiable(GraphFuzzerLoopMatrixSource.InstantiableType, conformances: String, access: String, parameterTypes: [String])
		/// An `@Instantiable` class in the matrix kit's own form, as the matrix wrote it: a stored `stamp` its initializer
		/// takes with a default, and a call of each closure it holds. The probes know its properties, read from the text.
		case instantiableText(GraphFuzzerLoopMatrixSource.InstantiableType, text: String)
		case text(String)

		/// Whether the declaration is written as text that holds an `#if DEBUG` clause.
		var readsDebugCondition: Bool {
			switch self {
			case .instantiable:
				false
			case let .instantiableText(_, text), let .text(text):
				text.contains("#if DEBUG")
			}
		}
	}

	struct Module {
		let module: GraphFuzzerModule
		let matrixName: String
		/// The matrix's package of the module. The fuzzer's module has a package of its own (`GraphFuzzerModule.packageName`).
		let matrixPackageName: String
		let imports: [String]
		let sees: [String]
		var declarations: [Declaration]
	}

	let modules: [Module]
	/// Whether the probes also call each mock once for each place its `safeDIOverrides` offers.
	var passesOverrides = false
	/// Whether a probe that overrides a place tells apart where a path leaves the way to it.
	var followsWaysToOverriddenPlaces = false

	/// The names of the classes and actors the app declares.
	private let classNames: Set<String>
	/// Those of `classNames` the app declares `@Instantiable`.
	private let instantiableClassNames: Set<String>

	/// The app a line of a listed set's `list` spells, or `nil` where a number or a declaration can't be read. A module's
	/// line `M~module~imports~sees` may end in `~package`, its package where that isn't `shop`.
	init?(line: String, tables: GraphFuzzerCrossModuleListedTables) {
		var read = [(matrixName: String, packageName: String, imports: [String], sees: [String], declarations: [Declaration])]()
		for word in line.split(separator: " ") {
			guard let index = Int(word), tables.declarations.indices.contains(index) else { return nil }
			let fields = tables.declarations[index].split(separator: "~", omittingEmptySubsequences: false).map(String.init)
			switch fields.first {
			case "M":
				guard fields.count == 4 || fields.count == 5 else { return nil }
				read.append((fields[1], fields.count == 5 ? fields[4] : "shop", Self.words(fields[2]), Self.words(fields[3]), []))
			case "C":
				guard fields.count == 6, !read.isEmpty else { return nil }
				var properties = [GraphFuzzerLoopMatrixSource.Property]()
				var parameterTypes = [String]()
				for number in fields[5].split(separator: ",") {
					guard let propertyIndex = Int(number), tables.properties.indices.contains(propertyIndex) else { return nil }
					let parts = tables.properties[propertyIndex].split(separator: "#", omittingEmptySubsequences: false).map(String.init)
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
			case "S":
				guard fields.count == 2, !read.isEmpty else { return nil }
				let text = fields[1].replacingOccurrences(of: "^", with: "\n")
				guard let type = Self.instantiableType(in: text) else { return nil }
				read[read.count - 1].declarations.append(.instantiableText(type, text: text))
			default:
				return nil
			}
		}
		guard !read.isEmpty, let fuzzerModules = GraphFuzzerCrossModuleListedSet.modules(ofAppWithModuleCount: read.count) else { return nil }
		modules = zip(read, fuzzerModules).map { read, module in
			Module(module: module, matrixName: read.matrixName, matrixPackageName: read.packageName, imports: read.imports, sees: read.sees, declarations: read.declarations.map { declaration in
				func moved(_ type: GraphFuzzerLoopMatrixSource.InstantiableType) -> GraphFuzzerLoopMatrixSource.InstantiableType {
					GraphFuzzerLoopMatrixSource.InstantiableType(
						name: type.name,
						module: module,
						attributeArguments: type.attributeArguments,
						protocolNames: type.protocolNames,
						properties: type.properties,
						hasHandWrittenMock: false,
					)
				}
				switch declaration {
				case let .instantiable(type, conformances, access, parameterTypes):
					return .instantiable(moved(type), conformances: conformances, access: access, parameterTypes: parameterTypes)
				case let .instantiableText(type, text):
					return .instantiableText(moved(type), text: text)
				case .text:
					return declaration
				}
			})
		}
		let texts = modules.flatMap(\.declarations).map(Self.text(of:))
		classNames = Set(texts.flatMap(Self.typeHeaders(in:)).filter { !$0.isStructure }.map(\.name))
		instantiableClassNames = Set(texts.flatMap(Self.instantiableClassHeaders(in:)).map(\.name))
	}

	/// The type an `@Instantiable` class's or structure's text declares, its properties those of its lines that begin with a
	/// SafeDI attribute, or `nil` where the text is not such a type.
	private static func instantiableType(in text: String) -> GraphFuzzerLoopMatrixSource.InstantiableType? {
		let lines = text.split(separator: "\n", omittingEmptySubsequences: false).drop { $0 == "@MainActor" }.map(String.init)
		guard lines.count >= 3, lines[0].hasPrefix("@Instantiable"), lines[1].hasSuffix(" {"),
		      let classPrefix = ["public final class ", "public class ", "open class ", "public struct "].first(where: lines[1].hasPrefix),
		      let colon = lines[1].range(of: ": ")
		else { return nil }
		let attributeArguments = lines[0] == "@Instantiable" ? [] : [String(lines[0].dropFirst("@Instantiable(".count).dropLast())]
		let name = String(lines[1][lines[1].index(lines[1].startIndex, offsetBy: classPrefix.count)..<colon.lowerBound])
		let conformances = lines[1][colon.upperBound...].dropLast(" {".count).components(separatedBy: ", ")
		// A type the class nests hides one of its name outside it, so the probes read a structure's name after the class's,
		// and a type alias as the type it names.
		let nestedNames = nestedStructureNames(in: text)
		var nestedAliases = [String: String]()
		for line in lines.dropFirst(2) {
			let words = line.trimmingCharacters(in: .whitespaces).components(separatedBy: " = ")
			guard words.count == 2, words[0].hasPrefix("public typealias ") else { continue }
			nestedAliases[String(words[0].dropFirst("public typealias ".count))] = words[1]
		}
		var properties = [GraphFuzzerLoopMatrixSource.Property]()
		for line in lines.dropFirst(2) {
			// A property wrapper of the app's own says nothing of the property's value.
			let trimmed = line.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "@Boxed ", with: "")
			guard ["@Instantiated", "@Received", "@Forwarded"].contains(where: { trimmed.hasPrefix($0) }) else { continue }
			guard let declaration = trimmed.range(of: " public let ") ?? trimmed.range(of: " public var "), let typeSeparator = trimmed[declaration.upperBound...].range(of: ": ") else { return nil }
			let label = String(trimmed[declaration.upperBound..<typeSeparator.lowerBound])
			// Each branch of an `#if` may declare the property, of which a build compiles one.
			guard !properties.contains(where: { $0.label == label }) else { continue }
			let type = String(trimmed[typeSeparator.upperBound...])
			properties.append(GraphFuzzerLoopMatrixSource.Property(
				attribute: String(trimmed[..<declaration.lowerBound]),
				label: label,
				type: nestedNames.contains(type) ? "\(name).\(type)" : nestedAliases[type] ?? type,
			))
		}
		return GraphFuzzerLoopMatrixSource.InstantiableType(
			name: name,
			module: .samePackageCaller,
			attributeArguments: attributeArguments,
			protocolNames: conformances.filter { !["Instantiable", "Sendable", "@unchecked Sendable"].contains($0) },
			properties: properties,
			hasHandWrittenMock: false,
		)
	}

	/// The structures the class `text` declares nests that a probe builds with `Class.Name()`.
	private static func nestedStructureNames(in text: String) -> [String] {
		matches(of: #"\n    public struct (\w+)[^{\n]*\{\n\s*public init\(\) \{\s*\}"#, in: text)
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
			switch declaration {
			case let .instantiable(type, _, _, _), let .instantiableText(type, _):
				type
			case .text:
				nil
			}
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

	/// The `@Instantiable` classes and structures the app's texts declare in no listed form.
	private var textInstantiableTypes: [GraphFuzzerLoopMatrixSource.InstantiableType] {
		texts.compactMap { _, text in Self.instantiableType(in: text) }
	}

	/// The classes the app's texts declare whose initializer takes only the route they are made on.
	private var routeTypeNames: [String] {
		texts.flatMap { _, text in
			Self.matches(of: #"final class (\w+)[^{\n]*\{\s*public init\(route: String\) \{"#, in: text)
		}
	}

	/// The classes and structures the app's texts declare whose first member is an initializer that takes nothing, which a
	/// probe builds with `Name()`: a type on one line, and the superclass of a leaf.
	private var emptyInitializerTypeNames: [String] {
		texts.flatMap { _, text in
			Self.matches(of: #"(?m)^public (?:final class|class|struct) (\w+)[^{\n]*\{\s*public init\(\) \{\}"#, in: text)
		}
	}

	/// The classes and structures the app's texts declare that a probe builds with `Name()`.
	private var plainTypeNames: [String] {
		texts.flatMap { _, text in
			Self.matches(of: #"(?:final class|struct) (\w+)[^{\n]*\{\n\s*public init\(\) \{\s*\}"#, in: text)
		}
	}

	/// The classes the app's texts declare that erase the type their name ends in, `AnyA(_: A)`, which a probe builds of a
	/// sample of that type.
	private var erasingTypeNames: [String] {
		texts.flatMap { _, text in
			Self.matches(of: #"(?m)^public final class (Any(\w+))[^{\n]*\{\n\s*public init\(_ value: \2\) \{"#, in: text)
		}
	}

	/// The structures the app's `@Instantiable` classes nest that a probe builds, each with its class.
	private var nestedStructures: [(outerName: String, name: String)] {
		modules.flatMap(\.declarations).flatMap { declaration -> [(outerName: String, name: String)] in
			switch declaration {
			case let .instantiableText(type, text):
				Self.nestedStructureNames(in: text).map { (type.name, $0) }
			case .instantiable, .text:
				[]
			}
		}
	}

	/// The class that fulfills each protocol a probe passes a value of: an `@Instantiable` class that conforms to it, or a
	/// stand-in class SafeDI doesn't read, declared beside a protocol without requirements.
	private var fulfillingTypeNames: [String: String] {
		var fulfilling = [String: String]()
		for declared in protocols {
			if let conformingType = instantiableTypes.first(where: { $0.protocolNames.contains(declared.name) }) {
				fulfilling[declared.name] = conformingType.name
			} else if !namesOfProtocolsWithRequirements.contains(declared.name) {
				fulfilling[declared.name] = standInName(of: declared.name)
			}
		}
		return fulfilling
	}

	/// The protocols the app's texts declare with a body of more than `{}`, which a stand-in class doesn't meet.
	private var namesOfProtocolsWithRequirements: Set<String> {
		Set(texts.flatMap { _, text in Self.matches(of: #"(?m)^(?:public )?protocol (\w+)[^{\n]*\{$"#, in: text) })
	}

	private func standInName(of protocolName: String) -> String {
		"\(protocolName)StandIn"
	}

	private var standInNames: [String] {
		let namesOfProtocolsWithRequirements = namesOfProtocolsWithRequirements
		return protocols.map(\.name).filter { name in
			!namesOfProtocolsWithRequirements.contains(name) && !instantiableTypes.contains { $0.protocolNames.contains(name) }
		}.map(standInName(of:))
	}

	/// The type aliases the app's texts declare, each with the type it names.
	private var typeAliases: [String: String] {
		var aliases = [String: String]()
		for (_, text) in texts {
			for line in text.split(separator: "\n") {
				// An alias an enumeration nests on one line, `public enum Types { public typealias Handler = () -> Void }`, is read
				// by its own name, as the probes read a nested type's.
				let isNested = line.hasPrefix("public enum ") && line.hasSuffix(" }")
				guard isNested || line.hasPrefix("public typealias "),
				      let start = line.range(of: "public typealias "),
				      let equals = line[start.upperBound...].range(of: " = ")
				else { continue }
				aliases[String(line[start.upperBound..<equals.lowerBound])] = String(line[equals.upperBound...].dropLast(isNested ? " }".count : 0))
			}
		}
		return aliases
	}

	/// The parameters of the first initializer of each class, structure and actor the app declares outside another. One
	/// that spells no initializer has the one Swift gives it, which the probes can call.
	var initializerParameters: [String: [GraphFuzzerLoopMatrixSource.InitializerParameter]] {
		var initializerParameters = [String: [GraphFuzzerLoopMatrixSource.InitializerParameter]]()
		for statement in Parser.parse(source: matrixText).statements {
			guard case let .decl(declaration) = statement.item,
			      let group = declaration.asProtocol((any DeclGroupSyntax).self),
			      let name = declaration.asProtocol((any NamedDeclSyntax).self)?.name.text,
			      declaration.is(ClassDeclSyntax.self) || declaration.is(StructDeclSyntax.self) || declaration.is(ActorDeclSyntax.self)
			else { continue }
			let members = group.memberBlock.members
			if let initializer = members.lazy.compactMap({ $0.decl.as(InitializerDeclSyntax.self) }).first {
				initializerParameters[name] = initializer.signature.parameterClause.parameters.map { parameter in
					GraphFuzzerLoopMatrixSource.InitializerParameter(label: parameter.firstName.text, type: parameter.type.trimmedDescription)
				}
			} else {
				initializerParameters[name] = members.compactMap { $0.decl.as(VariableDeclSyntax.self) }.filter { variable in
					!variable.modifiers.contains { ["static", "class"].contains($0.name.text) }
				}.flatMap(\.bindings).compactMap { binding in
					guard binding.initializer == nil, binding.accessorBlock == nil, let type = binding.typeAnnotation?.type else { return nil }
					return GraphFuzzerLoopMatrixSource.InitializerParameter(label: binding.pattern.trimmedDescription, type: type.trimmedDescription)
				}
			}
		}
		return initializerParameters
	}

	/// What the probes read: the app's `@Instantiable` classes, the plain types they can build and the stand-ins.
	var source: GraphFuzzerLoopMatrixSource {
		var source = GraphFuzzerLoopMatrixSource(
			namesModules: true,
			isSendable: true,
			takesDefaultedParameter: false,
			types: instantiableTypes,
			supportingDeclarations: (plainTypeNames + nestedStructures.map { "\($0.outerName).\($0.name)" } + standInNames).map { GraphFuzzerLoopMatrixSource.SupportingDeclaration(name: $0, module: .samePackageCaller, text: "") },
			fulfillingTypeNames: fulfillingTypeNames,
		)
		source.typeAliases = typeAliases
		source.types += textInstantiableTypes
		source.supportingDeclarations += (emptyInitializerTypeNames + routeTypeNames).map { GraphFuzzerLoopMatrixSource.SupportingDeclaration(name: $0, module: .samePackageCaller, text: "") }
		source.routeTypeNames = Set(routeTypeNames)
		source.callsBuildersOfSeveralForwardedProperties = true
		source.passesNilWhereAnOptionalHasNoSample = true
		if passesOverrides {
			source.passesOverrides = true
			source.followsWaysToOverriddenPlaces = followsWaysToOverriddenPlaces
			source.initializerParameters = initializerParameters
			source.actorNames = Set(texts.flatMap { _, text in Self.matches(of: #"(?m)^(?:public |package )?actor (\w+)"#, in: text) })
		} else {
			// A generic type such as `Box<Int>` that takes nothing: by its bare name no plain type of the app.
			let genericTypeNames = Set(texts.flatMap { _, text in Self.matches(of: #"(?m)^(?:public |package )?(?:final class|struct) (\w+)<"#, in: text) })
			source.initializerParameters = initializerParameters.filter { $0.value.isEmpty && genericTypeNames.contains($0.key) }
		}
		source.genericTypeAliases = typeAliases.filter { $0.key.hasSuffix(">") }
		source.structureNames = Set(texts.flatMap { _, text in Self.matches(of: #"(?m)^public struct (\w+)"#, in: text) })
		source.supportingDeclarations += erasingTypeNames.map { GraphFuzzerLoopMatrixSource.SupportingDeclaration(name: $0, module: .samePackageCaller, text: "") }
		return source
	}

	/// Every type name the app declares, the stand-ins' included, which the seed's prefix goes before.
	var declaredNames: [String] {
		var names = [GraphFuzzerLoopMatrixSource.creationCounterName, GraphFuzzerLoopMatrixSource.structureIdentityName] + instantiableTypes.map(\.name) + standInNames + nestedStructures.map(\.name)
		for (_, text) in texts {
			names += Self.matches(of: #"(?m)^(?:public |package |open )?(?:final )?(?:protocol|typealias|class|struct|enum|actor) (\w+)"#, in: text)
		}
		var seen = Set<String>()
		return names.filter { seen.insert($0).inserted }
	}

	/// The fixture of the app, its type names prefixed as `seed`'s are: one file a module, which declares the module's
	/// declarations in the matrix's order, each `@Instantiable` class or actor with the creation stamp the comparator reads, and a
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
			if module.declarations.contains(where: \.readsDebugCondition) {
				lines.insert(GraphFuzzerModule.reportsDebugMarker, at: 2)
			}
			var parts = [lines.joined(separator: "\n")]
			if index == 0 {
				parts.append(DifferentialValueCreationStamp.counterDeclaration(named: GraphFuzzerLoopMatrixSource.creationCounterName))
				if passesOverrides {
					parts.append(DifferentialValueCreationStamp.identityDeclaration(ofTypeNamed: GraphFuzzerLoopMatrixSource.structureIdentityName, counterNamed: GraphFuzzerLoopMatrixSource.creationCounterName))
				}
			}
			for declaration in module.declarations {
				parts.append(fixtureText(of: declaration))
				switch declaration {
				case .instantiable, .instantiableText:
					break
				case let .text(text):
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
			// A name after a type's is a nested type's, whose declaration is prefixed as every declaration of the name is; one
			// after a value's is a member's, which keeps its spelling.
			let prefix = GraphFuzzerFixture.typeNamePrefix(forSeed: seed)
			contents.append(names.isEmpty ? text : text
				.replacingOccurrences(of: #"(?<![.\w])(\#(names.joined(separator: "|")))(?!\w)"#, with: "\(prefix)$1", options: .regularExpression)
				.replacingOccurrences(of: #"(?<![.\w])(\#(prefix)\w+\.)(\#(names.joined(separator: "|")))(?!\w)"#, with: "$1\(prefix)$2", options: .regularExpression))
		}
		return .seamCorpusFixture(seed: seed, swiftFileContent: contents)
	}

	/// `declaration` as the fixture spells it before the seed's prefix: with a creation stamp as the first member of each class
	/// and actor it declares `@Instantiable`, a nested one and each clause's of an `#if` among them. A class that inherits
	/// from an `@Instantiable` class of the app inherits its stamp, and an extension's type and a class without the
	/// attribute get none. In an app with `passesOverrides` each class and actor gets a stamp, `@Instantiable` or not, and each
	/// structure an identity, since a value handed on, one built anew and one swapped for it read alike otherwise.
	func fixtureText(of declaration: Declaration) -> String {
		var text = Self.text(of: declaration)
		let stampedClassNames = passesOverrides ? classNames : instantiableClassNames
		let headers = passesOverrides ? Self.typeHeaders(in: text) : Self.instantiableClassHeaders(in: text)
		for header in headers.reversed() where header.isStructure || stampedClassNames.isDisjoint(with: header.inheritedNames) {
			let property = header.isStructure ? GraphFuzzerLoopMatrixSource.structureIdentity : GraphFuzzerLoopMatrixSource.creationStamp
			text.insert(contentsOf: "\n\(header.indentation)    \(property)\n", at: header.end)
		}
		return text
	}

	/// Where a text opens a type it declares.
	private struct TypeHeader {
		let isStructure: Bool
		let name: String
		/// The names after the type's colon.
		let inheritedNames: [String]
		let indentation: String
		let end: String.Index
	}

	/// Each class and actor `text` declares `@Instantiable`.
	private static func instantiableClassHeaders(in text: String) -> [TypeHeader] {
		headers(in: text, matching: #"(?m)^([ \t]*)@Instantiable\b.*\n(?:[ \t]*@.*\n)*[ \t]*(?:\w+ )*(class|actor) (\w+)([^{\n]*)\{$"#)
	}

	/// Each class, actor and structure `text` declares, one without members, `struct Mark {}`, among them.
	private static func typeHeaders(in text: String) -> [TypeHeader] {
		headers(in: text, matching: #"(?m)^([ \t]*)(?:\w+ )*(class|actor|struct) (\w+)([^{\n]*)\{(?=\}?$)"#)
	}

	private static func headers(in text: String, matching pattern: String) -> [TypeHeader] {
		guard let expression = try? NSRegularExpression(pattern: pattern) else { return [] }
		return expression.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
			guard let indentation = Range(match.range(at: 1), in: text),
			      let keyword = Range(match.range(at: 2), in: text),
			      let name = Range(match.range(at: 3), in: text),
			      let inheritance = Range(match.range(at: 4), in: text),
			      let header = Range(match.range, in: text)
			else { return nil }
			return TypeHeader(
				isStructure: text[keyword] == "struct",
				name: String(text[name]),
				inheritedNames: text[inheritance].split(whereSeparator: { ":, ".contains($0) }).map(String.init),
				indentation: String(text[indentation]),
				end: header.upperBound,
			)
		}
	}

	private static func text(of declaration: Declaration) -> String {
		switch declaration {
		case let .instantiable(type, conformances, access, parameterTypes):
			text(of: type, conformances: conformances, access: access, parameterTypes: parameterTypes)
		case let .instantiableText(_, text), let .text(text):
			text
		}
	}

	/// The app's text as the matrix wrote it, without the stamps, stand-ins, prefixes and the fuzzer's module names: what
	/// the list must spell, which a check of a rewritten list compares with the matrix's own set, up to white space.
	var matrixText: String {
		modules.map { module in
			var text = "// module: \(module.matrixName) package: \(module.matrixPackageName)\n"
			text += module.sees.map { "// sees: \($0)\n" }.joined()
			text += module.imports.map { "import \($0)\n" }.joined()
			return text + "\n" + module.declarations.map(Self.text(of:)).joined(separator: "\n\n") + "\n\n"
		}.joined()
	}

	private static func text(of type: GraphFuzzerLoopMatrixSource.InstantiableType, conformances: String, access: String, parameterTypes: [String]) -> String {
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
