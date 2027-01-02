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
import Testing

/// The small apps in which libraries stand over another library's actor whose optional place no library fills. They are
/// listed cell by cell rather than drawn by seed.
///
/// `Lists`' `List` opens `Rows`' `Row` with a token, `Row`'s label is `Social`'s `Tab`, and `Tab` holds the actor `Sheet`, which
/// has the place `badge`. `Social`'s `Page` holds the `List`, `Streets`' `Street` the `Page`, `Cities`' `City` the `Street`, and
/// `App`'s `Root` the `City`. Each library lists only the library that it imports, and Bazel's rule tells the tool of the rest,
/// so `Cities` generates code that hands the actor a level of a library it doesn't list. That level once wasn't sent to the
/// actor, and Swift refused the code of `Cities`.
///
/// The probe opens a row and reads whether the actor holds the row's token and the app's `Pin`, or nothing where the app has
/// no `Pin`.
///
/// Every type's name starts with `A<number>_`, so that the comparator compiles many cells' graphs into one batch, which
/// `GraphFuzzerTemplateOracle` judges in the Swift 6 language mode. No corpus graph changes with this draw.
///
/// Cells not listed, each with its reason:
/// - An actor whose place another library fills, or that holds more than one: `GraphFuzzerPlaceBeneathActorDraw` draws both.
/// - A `Badge` that isn't `Sendable`: Swift refuses to hand it to the actor whichever way the libraries are listed.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerLibraryOverActorDraw {
	/// How `Tab` holds the actor.
	enum Hold: String, CaseIterable, Equatable {
		case value = ""
		case builder = "Instantiator"
		case sendableBuilder = "SendableInstantiator"
		case lazy = "LazilyInstantiated"
	}

	/// The libraries that declare initializers without a place for each value the app may give.
	enum PlainInitializers: CaseIterable, Equatable {
		case none
		case ofTheActorsLibrary
		case ofTheLibrariesAbove
		case ofEveryLibrary

		func isDeclared(in module: String) -> Bool {
			switch self {
			case .none: false
			case .ofTheActorsLibrary: module == "Social"
			case .ofTheLibrariesAbove: module == "Streets" || module == "Cities"
			case .ofEveryLibrary: true
			}
		}
	}

	enum BuildTool: CaseIterable, Equatable {
		case bazel
		case tuist
		case swiftPackageManager
	}

	struct Cell: Equatable {
		let number: Int
		let hold: Hold
		let plainInitializers: PlainInitializers
		let appHasPin: Bool
		let buildTool: BuildTool

		/// Whether each type of the libraries declares its properties the other way around.
		var isReversed: Bool {
			(number / 2 + number) & 1 == 1
		}

		var typePrefix: String {
			"A\(number)_"
		}
	}

	/// Every way to hold the actor with every choice of plain initializers, with and without a `Pin`, as Bazel builds it, and
	/// each way to hold the actor once as each other tool does.
	static let cells: [Cell] = Hold.allCases.flatMap { hold in
		PlainInitializers.allCases.flatMap { plainInitializers in
			[false, true].map { (hold: hold, plainInitializers: plainInitializers, appHasPin: $0, buildTool: BuildTool.bazel) }
		} + [
			(hold: hold, plainInitializers: .none, appHasPin: false, buildTool: .tuist),
			(hold: hold, plainInitializers: .none, appHasPin: true, buildTool: .swiftPackageManager),
		]
	}
	.enumerated()
	.map { number, choices in
		Cell(number: number, hold: choices.hold, plainInitializers: choices.plainInitializers, appHasPin: choices.appHasPin, buildTool: choices.buildTool)
	}

	private typealias Property = (declaration: String, label: String, type: String)

	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, kind: String = "final class", attribute: String = "@Instantiable(generateDependencyTree: true)", conformances: String, _ declared: [Property]) -> String {
			let properties = cell.isReversed ? declared.reversed() : declared
			return """
			\(attribute)
			public \(kind) \(prefix)\(name): \(conformances) {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(properties.map { "    \($0.declaration) let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func fulfilling(_ protocolName: String) -> String {
			"@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(protocolName)).self])"
		}
		func module(_ name: String, imports: [String], dependencies: [String], _ declarations: [String]) -> ModuleFixture {
			let configuration = cell.plainInitializers.isDeclared(in: name) ? ["#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)\n"] : []
			return ModuleFixture(
				name: name,
				packageName: "\(name.lowercased())pkg",
				swiftFileContentByFilePath: ["\(name).swift": (imports + ["SafeDI"]).map { "import \($0)\n" }.joined() + "\n" + (configuration + declarations).joined(separator: "\n")],
				dependencies: dependencies,
			)
		}
		let sheet = cell.hold == .value ? "\(prefix)Sheet" : "\(cell.hold.rawValue)<\(prefix)Sheet>"
		let receivedToken: Property = ("@Received public", "token", "\(prefix)Token")
		return [
			module("Lists", imports: [], dependencies: [], [
				"public protocol \(prefix)Item: AnyObject, Sendable {}\n",
				"public final class \(prefix)Token: Sendable {\n    public init() {}\n}\n",
				type("List", conformances: "Instantiable, @unchecked Sendable", [("@Instantiated(fulfilledByType: \"\(prefix)Row\") public", "itemBuilder", "SendableErasedInstantiator<\(prefix)Token, any \(prefix)Item>")]),
			]),
			module("Rows", imports: ["Lists"], dependencies: ["Lists"], [
				"public protocol \(prefix)Label: AnyObject, Sendable {}\n",
				type(
					"Row",
					attribute: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any \(prefix)Item).self])",
					conformances: "Instantiable, \(prefix)Item, @unchecked Sendable",
					[("@Forwarded public", "token", "\(prefix)Token"), ("@Instantiated public", "label", "any \(prefix)Label")],
				),
			]),
			module("Social", imports: ["Lists", "Rows"], dependencies: ["Lists", "Rows"], [
				"public protocol \(prefix)Badge: AnyObject, Sendable {}\n",
				// The probe reads the instances of the actor without waiting for it.
				type("Sheet", kind: "actor", conformances: "Instantiable", [
					("@Received public nonisolated", "token", "\(prefix)Token"),
					("@Instantiated(onlyIfAvailable: true) public nonisolated", "badge", "(any \(prefix)Badge)?"),
				]),
				type("Tab", attribute: fulfilling("Label"), conformances: "Instantiable, \(prefix)Label, @unchecked Sendable", [receivedToken, ("@Instantiated public", "sheet", sheet)]),
				type("Page", conformances: "Instantiable, @unchecked Sendable", [("@Instantiated public", "list", "\(prefix)List")]),
			]),
			module("Streets", imports: ["Social"], dependencies: ["Social"], [
				type("Street", conformances: "Instantiable, @unchecked Sendable", [("@Instantiated public", "page", "\(prefix)Page")]),
			]),
			module("Cities", imports: ["Streets"], dependencies: ["Streets"], [
				type("City", conformances: "Instantiable, @unchecked Sendable", [("@Instantiated public", "street", "\(prefix)Street")]),
			]),
			module("App", imports: ["Cities", "Lists", "Rows", "Social", "Streets"], dependencies: ["Cities", "Lists", "Rows", "Social", "Streets"], (cell.appHasPin ? [
				type("Pin", attribute: fulfilling("Badge"), conformances: "Instantiable, \(prefix)Badge, @unchecked Sendable", []),
			] : []) + [
				type("Root", attribute: "@Instantiable(isRoot: true)", conformances: "Instantiable", [("@Instantiated public", "city", "\(prefix)City")]),
			]),
		]
	}

	/// The probe of `cell`'s graph, which opens a row and says what the actor beneath it holds.
	static func probePaths(of cell: Cell) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = cell.typePrefix
		let sheet = switch cell.hold {
		case .value: "tab.sheet"
		case .builder, .sendableBuilder: "tab.sheet.instantiate()"
		case .lazy: "tab.sheet.instance"
		}
		let statements = [
			"let token = \(prefix)Token()",
			"guard let row = \(prefix)Root().city.street.page.list.itemBuilder.instantiate(token) as? \(prefix)Row, let tab = row.label as? \(prefix)Tab else { return \"no tab\" }",
			"let sheet = \(sheet)",
			"return \"\\(sheet.token === token) \\(sheet.badge.map { String(describing: type(of: $0)) } ?? \"nothing\")\"",
		]
		return [.init(name: "sheet", expression: "{ () -> String in \(statements.joined(separator: "; ")) }()", expected: "true \(cell.appHasPin ? "\(prefix)Pin" : "nothing")")]
	}

	static func graph(of cell: Cell) -> GraphFuzzerTemplateOracle.Graph {
		let integration: MultiModuleIntegration = switch cell.buildTool {
		case .bazel, .tuist: .moduleInfo
		case .swiftPackageManager: .swiftPackagePlugin
		}
		return .init(name: "library over actor, cell \(cell.number)", modules: modules(of: cell), integration: integration, isToldOfModulesBeneath: cell.buildTool == .bazel, probePaths: probePaths(of: cell))
	}
}
