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

/// The small finished apps that call the public mock of another module, listed cell by cell rather than drawn by seed.
/// The module `Kit` holds the mocked type and the types that build it beside another value; `App` holds only `Screen`, whose
/// mock a test calls, and what fills `Kit`'s protocols. Each probe calls `Screen.mock(…)` with every label that SafeDI 2.4.6
/// offers there, in 2.4.6's order: a lost, renamed or moved label doesn't compile, and a label that no longer reaches its
/// reader gives another name.
///
/// Every type's name starts with `C<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: every type's properties as written, and in reverse (`isReversed`).
/// - Two parents: `Engine` beneath `Box` and `Player` (cells 0, 1 and 2), `Menu` beneath `Home` and `Screen` (cells 16, 17 and
///   18), and `Link` beneath `Screen` and `Sheet` (cells 28, 29 and 30).
/// - Integrations: the module-info one in cell 0, the SwiftPM plugin's in cell 1, and so on by the bits of the number.
///
/// Cells not drawn, each with its reason:
/// - The value beside the call read as a lazy wrapper: `Kit` declares it by value, so the tool refuses the read.
/// - The alias, or the value nothing reads, in a loop entered by value or through a lazy wrapper: the tool refuses the loop.
/// - The alias's value, or the `leaf` received beside a place, as a plain lazy wrapper beneath a `@Sendable` builder: the
///   tool refuses to capture it.
/// - A call inside a loop of `App`'s own: `GraphFuzzerPublicMockCallInLoopDraw` draws it.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerPublicMockCallFromAppDraw {
	/// How a type builds another.
	typealias Edge = GraphFuzzerUnprovidedMockValueDraw.Edge

	/// What stands beside the call of the public mock.
	enum Shape: String, CaseIterable, Equatable {
		/// `Box` builds an `Engine` beside the `Player` whose public mock takes a builder of one. `App`'s `Motor` is the
		/// `Engine`, and itself reads one only if available, so the call's fill reads the label of its own place.
		case fillReadsItsPlacesLabel
		/// `Menu` reads `page` under another name as `(any Page)?`, and `Link`, which builds the public mock of `Home`, reads
		/// `page` as `Home?`.
		case aliasReadsTheCallsLabel
		/// `Link` receives a builder of `Sheet`, which builds the next `Link` and reads the label of its own builder as a title,
		/// which nothing builds. The mock offers the title only because it also calls a public mock that takes a builder.
		case loopReadsWhatNothingBuilds
		/// `Panel`, which `Player`'s public mock builds, leaves its `need` open, and `Header`, which `Panel` builds beside it,
		/// receives a `leaf` that nothing builds. `App`'s `Provider`, which fills the place, reads the label as a `Badge`. No
		/// type builds a nearer value, so the badge a test sets reaches it.
		case siblingOfPlaceReceivesItsFillsLabel
		/// The same, with `Panel` itself as the type that receives the `leaf`.
		case typeOfPlaceReceivesItsFillsLabel
	}

	struct Cell: Equatable {
		let number: Int
		let shape: Shape
		let screenMockIsPublic: Bool
		/// How the public mock's type is built, or in `loopReadsWhatNothingBuilds` the loop's own type.
		let edge: Edge
		/// Whether the value read only if available, or the `leaf` received beside a place, is a `LazilyInstantiated`.
		let readsLazily: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"C\(number)_"
		}
	}

	static let cells: [Cell] = {
		let forms: [(shape: Shape, edge: Edge, readsLazily: Bool)] = Shape.allCases.flatMap { shape -> [(shape: Shape, edge: Edge, readsLazily: Bool)] in
			switch shape {
			case .fillReadsItsPlacesLabel:
				Edge.allCases.map { (shape, $0, false) }
			case .aliasReadsTheCallsLabel:
				[(shape, .instantiator, false), (shape, .instantiator, true), (shape, .sendableInstantiator, false)]
			case .loopReadsWhatNothingBuilds:
				[(shape, .instantiator, false), (shape, .instantiator, true), (shape, .sendableInstantiator, false), (shape, .sendableInstantiator, true)]
			case .siblingOfPlaceReceivesItsFillsLabel, .typeOfPlaceReceivesItsFillsLabel:
				[(shape, .value, false)] + Edge.allCases.map { (shape, $0, $0 != .sendableInstantiator) }
			}
		}
		return forms.enumerated().flatMap { index, form in
			[(false, false), (false, true), (true, false), (true, true)].enumerated().map { offset, choices in
				Cell(number: index * 4 + offset, shape: form.shape, screenMockIsPublic: choices.0, edge: form.edge, readsLazily: form.readsLazily, isReversed: choices.1)
			}
		}
	}()

	/// The modules of `cell`: `Kit`, and `App`, which depends on it, each in a package of its own.
	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", conformance: String? = nil, initializer: String = "public init", members: String = "", _ properties: [(attribute: String, label: String, type: String)]) -> String {
			let properties = cell.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable, \(conformance.map { "\(prefix)\($0), " } ?? "")@unchecked Sendable {
			    \(initializer)(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			\(members)}

			"""
		}
		func readOnlyIfAvailable(_ type: String, _ optionalOfAny: String) -> String {
			cell.readsLazily ? "LazilyInstantiated<\(type)>?" : optionalOfAny
		}
		let engine = "any \(prefix)Engine"
		// `Player`'s and `Home`'s initializers aren't public, so `App` calls their public mocks.
		let player = type("Player", attribute: "@Instantiable(generateMock: .public)", initializer: "init", members: """

		    public static func holding(_ name: String) -> \(prefix)Player { \(prefix)Player(engine: \(prefix)NamedEngine(name)) }

		""", [("@Instantiated", "engine", engine)])
		let kit: [String]
		let app: [String]
		let screen: [(attribute: String, label: String, type: String)]
		switch cell.shape {
		case .fillReadsItsPlacesLabel:
			kit = [player, type("Box", [
				("@Instantiated", "player", cell.edge.spelling(of: "\(prefix)Player")),
				("@Instantiated", "engine", engine),
			])]
			app = [type("Motor", attribute: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Engine.self])", conformance: "Engine", members: """

			    public let name = "motor"

			""", [("@Received(onlyIfAvailable: true)", "engine", "(\(engine))?")])]
			screen = [("@Instantiated", "box", "\(prefix)Box")]
		case .aliasReadsTheCallsLabel:
			let home = "\(prefix)Home"
			kit = [
				type("Home", attribute: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Page.self], generateMock: .public)", conformance: "Page", initializer: "init", members: """

				    public private(set) var name = "home"

				    public static func holding(_ name: String) -> \(home) {
				        let home = \(home)(menu: \(prefix)Menu(\((cell.isReversed ? ["front: nil", "link: .empty()"] : ["link: .empty()", "front: nil"]).joined(separator: ", "))))
				        home.name = name
				        return home
				    }

				""", [("@Instantiated", "menu", "\(prefix)Menu")]),
				type("Menu", [
					("@Instantiated", "link", "\(prefix)Link"),
					("@Received(fulfilledByDependencyNamed: \"page\", ofType: (any \(prefix)Page).self, onlyIfAvailable: true)", "front", "(any \(prefix)Page)?"),
				]),
				type("Link", members: """

				    static func empty() -> \(prefix)Link { \(prefix)Link(\((cell.isReversed ? ["page: nil", "home: .init { .holding(\"empty\") }"] : ["home: .init { .holding(\"empty\") }", "page: nil"]).joined(separator: ", "))) }

				""", [
					("@Instantiated", "home", cell.edge.spelling(of: home)),
					("@Received(onlyIfAvailable: true)", "page", readOnlyIfAvailable(home, "\(home)?")),
				]),
			]
			app = []
			screen = [("@Instantiated", "menu", "\(prefix)Menu")]
		case .loopReadsWhatNothingBuilds:
			let sheet = cell.edge.spelling(of: "\(prefix)Sheet")
			let title = "any \(prefix)Title"
			kit = [
				player,
				type("Sheet", [
					("@Instantiated", "link", "\(prefix)Link"),
					("@Received(onlyIfAvailable: true)", "sheet", readOnlyIfAvailable(title, "(\(title))?")),
				]),
				type("Link", [("@Received", "sheet", sheet)]),
			]
			app = []
			screen = [("@Instantiated", "player", "\(prefix)Player"), ("@Instantiated", "link", "\(prefix)Link")]
		case .siblingOfPlaceReceivesItsFillsLabel, .typeOfPlaceReceivesItsFillsLabel:
			let leaf = [(attribute: "@Received", label: "leaf", type: cell.readsLazily ? "LazilyInstantiated<\(prefix)Leaf>" : "\(prefix)Leaf")]
			let isReceivedBySibling = cell.shape == .siblingOfPlaceReceivesItsFillsLabel
			kit = [
				"public protocol \(prefix)Need: AnyObject, Sendable {}\n",
				type("Leaf", []),
				type("Header", isReceivedBySibling ? leaf : []),
				type("Panel", [
					("@Instantiated(onlyIfAvailable: true)", "need", "(any \(prefix)Need)?"),
					("@Instantiated", "header", "\(prefix)Header"),
				] + (isReceivedBySibling ? [] : leaf)),
				type("Player", attribute: "@Instantiable(generateMock: .public)", initializer: "init", [("@Instantiated", "panel", "\(prefix)Panel")]),
			]
			app = [type("Provider", attribute: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Need.self])", conformance: "Need", [
				("@Received(onlyIfAvailable: true)", "leaf", "(any \(prefix)Badge)?"),
			])]
			screen = [("@Instantiated", "player", cell.edge.spelling(of: "\(prefix)Player"))]
		}
		let values = ["Engine", "Page", "Title", "Badge"].map { name in
			"""
			public protocol \(prefix)\(name): AnyObject, Sendable {
			    var name: String { get }
			}

			public final class \(prefix)Named\(name): \(prefix)\(name) {
			    public init(_ name: String) { self.name = name }
			    public let name: String
			}

			"""
		}
		let mocked = type("Screen", attribute: "@Instantiable(generateMock: \(cell.screenMockIsPublic ? ".public" : "true"))", screen)
		return [
			ModuleFixture(name: "Kit", packageName: "kitpkg", swiftFileContentByFilePath: ["Kit.swift": "import SafeDI\n\n" + (values + kit).joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import Kit\nimport SafeDI\n\n" + (app + [mocked]).joined(separator: "\n")], dependencies: ["Kit"]),
		]
	}

	/// The probes of `cell`'s graph: `unset`, which passes only what `mock()` requires, and `set`, which passes every label.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		func probe(_ name: String, arguments: [String], reading reads: [String], expected: String) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			// Each name is a typed constant of its own: three `??` in one array literal take the compiler seconds to check.
			let statements = ["let screen = \(prefix)Screen.mock(\(arguments.joined(separator: ", ")))"]
				+ reads.enumerated().map { "let name\($0.offset): String = \($0.element)" }
				+ ["return [\(reads.indices.map { "name\($0)" }.joined(separator: ", "))].joined(separator: \" \")"]
			return .init(name: name, expression: "{ () -> String in \(statements.joined(separator: "; ")) }()", expected: expected)
		}
		func inDeclarationOrder(_ arguments: [String]) -> [String] {
			cell.isReversed ? arguments.reversed() : arguments
		}
		func overrides(_ arguments: [String]) -> String {
			"safeDIOverrides: .init(\(arguments.joined(separator: ", ")))"
		}
		func offered(_ values: [String], beside overriding: [String]) -> [String] {
			// A public mock takes the values themselves, another mock takes them among its overrides.
			if cell.screenMockIsPublic {
				values + (overriding.isEmpty ? [] : [overrides(overriding)])
			} else {
				[overrides(overriding + values)]
			}
		}
		func onlyIfAvailable(_ value: String) -> String {
			// A public mock takes the value as its reader spells it, another mock takes the value itself.
			cell.readsLazily && cell.screenMockIsPublic ? "LazilyInstantiated { \(value) }" : value
		}
		switch cell.shape {
		case .fillReadsItsPlacesLabel:
			let reads = ["screen.box.player\(cell.edge.step).engine.name", "screen.box.engine.name"]
			let box = inDeclarationOrder(["player: { _ in .holding(\"player\") }", "engine: { _ in \(prefix)NamedEngine(\"engine\") }"])
			return [
				probe("unset", arguments: [], reading: reads, expected: "motor motor"),
				probe("set", arguments: [overrides(["box: .init(\(box.joined(separator: ", ")))"])], reading: reads, expected: "player engine"),
			]
		case .aliasReadsTheCallsLabel:
			let menus = ["screen.menu", "screen.menu.link.home.instantiate().menu"]
			let reads = menus.flatMap { ["\($0).link.page?\(cell.readsLazily ? ".instance" : "").name ?? \"nil\"", "\($0).front?.name ?? \"nil\""] }
			// `Link` hands the call the page it reads itself, so the next round's `Menu` finds none under the other name.
			return [
				probe("unset", arguments: [], reading: reads, expected: "nil nil nil nil"),
				probe("set", arguments: offered([
					"page_\(prefix)Home: \(onlyIfAvailable("\(prefix)Home.holding(\"page\")"))",
					"page_\(prefix)Page: \(prefix)NamedPage(\"front\")",
				], beside: []), reading: reads, expected: "page front page nil"),
			]
		case .loopReadsWhatNothingBuilds:
			let reads = ["screen.player.engine.name", "screen.link.sheet.instantiate().sheet?\(cell.readsLazily ? ".instance" : "").name ?? \"nil\""]
			let engine = "c\(cell.number)_EngineBuilder: { \(prefix)NamedEngine(\"passed\") }"
			return [
				probe("unset", arguments: [engine], reading: reads, expected: "passed nil"),
				// Nothing reads the title: the label holds the builder of a sheet wherever a sheet is built. A public mock offers
				// no override of the player that another module's public mock builds.
				probe("set", arguments: [engine] + offered(["sheet_\(prefix)Title: \(onlyIfAvailable("\(prefix)NamedTitle(\"title\")"))"], beside: cell.screenMockIsPublic ? [] : ["player: { _ in .holding(\"set\") }"]), reading: reads, expected: cell.screenMockIsPublic ? "passed nil" : "set nil"),
			]
		case .siblingOfPlaceReceivesItsFillsLabel, .typeOfPlaceReceivesItsFillsLabel:
			let reads = ["(screen.player\(cell.edge.step).panel.need as? \(prefix)Provider)?.leaf?.name ?? \"nil\""]
			return [
				probe("unset", arguments: [], reading: reads, expected: "nil"),
				probe("set", arguments: offered(["leaf_\(prefix)Badge: \(prefix)NamedBadge(\"badge\")"], beside: []), reading: reads, expected: "badge"),
			]
		}
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "public mock called from an app, cell \(cell.number)", modules: modules(of: cell), integration: cell.number.nonzeroBitCount.isMultiple(of: 2) ? .moduleInfo : .swiftPackagePlugin, probePaths: probePaths(of: cell))
	}
}
