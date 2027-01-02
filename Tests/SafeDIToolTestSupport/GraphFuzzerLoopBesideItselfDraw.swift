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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library whose loop through another library’s place also leads
/// back to its first type without that place, so that one place of the app’s is reached beneath the fill and beside it.
/// SafeDI once walked the types that a loop closes on only the first time it met them, though the types above decide which
/// loops close, and refused such an app in one order of its properties (`Shape.nested`), or in both where a `Sendable` way back leads to a level
/// that takes the title where it is made. It also handed on the level that was
/// in hand where the way back needs one of its own, and refused the app for the level’s value (`Shape.besideItself`). Where a
/// thread-safe function makes a level anew, a type’s own received value was left out of it, and the place beneath got `nil` or
/// the app was refused (`Shape.madeAnew`).
///
/// `Kit`’s seam `Board` has the place `row`, which `Feature`’s `Page` fills. `Passage` makes a `title` of its own each time it
/// is built, or receives the one that `House` or `Closet` makes (`Shape.madeAnew`). The place `mark` is `App`’s to fill with
/// `Pane`, a reader of `title`. The seam `House` builds the first types. Every type’s name starts with `S<seed>_`, so that the
/// comparator compiles many seeds’ graphs into one batch.
/// - `Shape.nested`: `Passage` builds a `Closet`, whose `Shelf` has the place and opens a `Passage` again, and a `Board`, whose
///   `Page` opens a `Passage` again.
/// - `Shape.besideItself`: `Passage` has the place and builds a `Board`, whose `Page` opens a `Yard`, which holds a `Passage`
///   again. `Attic` holds a `Yard`, and a `Page` beside it.
/// - `Shape.madeAnew`: `Passage` has the place and holds a `Yard`, which holds a `Closet`. `Closet` holds a `Passage` again, and a
///   `Board`, whose `Page` opens a `Yard` again. `House` holds its `Passage` under another label than `Closet` does.
///
/// What each probe reads: whether the `Pane` of each of three rounds holds the `title` of that round’s `Passage`.
///
/// The axes of the shape matrix the draw draws:
/// - The shape, and how each type holds what it leads to: drawn (`Holding`).
/// - The order of every type’s properties: drawn.
/// - Whether `Pane` receives `title` only if available: drawn.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A `Shelf` that opens its `Passage` through a `Sendable` builder, where no other way back is one: SafeDI refuses these apps in
///   both orders, since `Closet`’s types are then built by plain and by `@Sendable` code (`Draw.isSupported`).
/// - A `Page` and a `Shelf` that declare the same property for their `Passage`, beneath a `Closet` that a `Sendable` builder
///   opens: SafeDI 2.4.6 and later refuse the app in both orders, so `Page` names it `back`.
/// - A `Page` that opens its `Yard` through no `Sendable` builder beneath a `Board` that one opens, in `Shape.madeAnew`: SafeDI
///   refuses these apps in one order, as 2.4.6 does, and the error asks for a type that fulfills `Mark` in `Feature`.
/// - A `Passage` of `Shape.madeAnew` that `Sendable` builders open: SafeDI refuses the app in both orders, as 2.4.6 does, and
///   the error names the title.
/// - A `Passage` of `Shape.madeAnew` that doesn’t receive `title` itself: SafeDI refuses the app in one order for the later round’s
///   `title`.
/// - A `Shelf` that doesn’t receive `title` itself: SafeDI 2.4.6 and later refuse the app, and the error names the receive.
/// - A `Board` held lazily or a `Page` that holds what it leads to by value, both at once: the types would build each other without
///   end.
/// - A mock: `mock()` takes a library type’s places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLoopBesideItselfDraw {
	/// "BesideIt" in ASCII.
	static let randomSeedMask: UInt64 = 0x4265736964654974

	enum Shape: CaseIterable, Equatable {
		case nested
		case besideItself
		case madeAnew
	}

	/// How a type holds another.
	enum Holding: CaseIterable, Equatable {
		case value
		case lazy
		case builder
		case sendableBuilder

		func type(of type: String) -> String {
			switch self {
			case .value: type
			case .lazy: "LazilyInstantiated<\(type)>"
			case .builder: "Instantiator<\(type)>"
			case .sendableBuilder: "SendableInstantiator<\(type)>"
			}
		}

		/// What reads the held object from the property.
		var read: String {
			switch self {
			case .value: ""
			case .lazy: ".instance"
			case .builder, .sendableBuilder: ".instantiate()"
			}
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let shape: Shape
		/// How `Passage` holds its `Closet`, or `Attic` its `Page`, or `Passage` its `Yard` and `House` and `Closet` their `Passage`.
		let beside: Holding
		/// How `Shelf`, or `Yard`, holds its `Passage`, or `Yard` its `Closet`.
		let inner: Holding
		/// How `Passage`, or `Closet`, holds its `Board`.
		let board: Holding
		/// How `Page` holds what it leads back to.
		let back: Holding
		let declaresPropertiesInReverse: Bool
		let titleIsOnlyIfAvailable: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// Whether the types can be built, and SafeDI builds them in both orders of the properties.
		var isSupported: Bool {
			switch shape {
			case .nested:
				inner != .value && inner != .lazy
					&& board != .value
					&& !(board == .lazy && back == .value)
					&& back != .lazy
					&& (inner == .builder || beside == .sendableBuilder || board == .sendableBuilder || back == .sendableBuilder)
			case .besideItself:
				beside != .sendableBuilder
					&& inner != .sendableBuilder
					&& board != .value
					&& [inner, board, back].contains(.builder)
			case .madeAnew:
				beside != .value
					&& beside != .sendableBuilder
					&& (inner == .builder || inner == .sendableBuilder)
					&& board != .value
					&& back != .value
					&& (board != .sendableBuilder || back == .sendableBuilder)
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		while true {
			let draw = Draw(
				seed: seed,
				shape: random.element(of: Shape.allCases),
				beside: random.element(of: Holding.allCases),
				inner: random.element(of: Holding.allCases),
				board: random.element(of: Holding.allCases),
				back: random.element(of: Holding.allCases),
				declaresPropertiesInReverse: random.percentChance(50),
				titleIsOnlyIfAvailable: random.percentChance(50),
				integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			)
			guard !draw.isSupported else { return draw }
		}
	}

	/// The graph of `draw` for the template's oracle.
	/// - Parameter isOneModule: Whether one module declares all of the types, none of them a library’s.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isOneModule: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "loop beside itself seed \(draw.seed)\(isOneModule ? " in one module" : "")",
			modules: modules(of: draw, isOneModule: isOneModule),
			integration: draw.integration,
			probePaths: probePaths(of: draw, isOneModule: isOneModule),
		)
	}

	/// The modules of `draw`: `Kit`, `Feature` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw, isOneModule: Bool = false) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		let library = isOneModule ? "@Instantiable" : "@Instantiable(generateDependencyTree: true)"
		func declaration(of type: String, macro: String = "@Instantiable", fulfilling place: String? = nil, _ members: [Member] = []) -> String {
			let macro = place.map { "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\($0)).self])" } ?? macro
			let members = draw.declaresPropertiesInReverse ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(type): Instantiable\(place.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func instantiated(_ label: String, _ type: String, _ holding: Holding = .value) -> Member {
			Member(attribute: "@Instantiated", label: label, type: holding.type(of: "\(prefix)\(type)"))
		}
		func place(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: "any \(prefix)\(type)")
		}
		let title = instantiated("title", "Title")
		let receivedTitle = Member(attribute: "@Received", label: "title", type: "\(prefix)Title")
		let board = instantiated("board", "Board", draw.board)
		let kit = [
			"public protocol \(prefix)Row: Sendable {}\n",
			declaration(of: "Board", macro: library, [place("row", "Row")]),
		]
		let feature = [
			"public protocol \(prefix)Mark: Sendable {}\n",
			declaration(of: "Title"),
		] + { () -> [String] in
			switch draw.shape {
			case .nested:
				[
					declaration(of: "Shelf", [place("mark", "Mark"), receivedTitle, instantiated("passage", "Passage", draw.inner)]),
					declaration(of: "Closet", [instantiated("shelf", "Shelf")]),
					declaration(of: "Passage", [title, instantiated("closet", "Closet", draw.beside), board]),
					declaration(of: "Page", fulfilling: "Row", [instantiated("back", "Passage", draw.back)]),
					declaration(of: "House", macro: library, [instantiated("passage", "Passage")]),
				]
			case .besideItself:
				[
					declaration(of: "Passage", [title, place("mark", "Mark"), board]),
					declaration(of: "Yard", [instantiated("passage", "Passage", draw.inner)]),
					declaration(of: "Page", fulfilling: "Row", [instantiated("yard", "Yard", draw.back)]),
					declaration(of: "Attic", [instantiated("yard", "Yard"), instantiated("page", "Page", draw.beside)]),
					declaration(of: "House", macro: library, [instantiated("attic", "Attic")]),
				]
			case .madeAnew:
				[
					declaration(of: "Passage", [place("mark", "Mark"), receivedTitle, instantiated("yard", "Yard", draw.beside)]),
					declaration(of: "Yard", [receivedTitle, instantiated("closet", "Closet", draw.inner)]),
					declaration(of: "Closet", [title, instantiated("next", "Passage", draw.beside), board]),
					declaration(of: "Page", fulfilling: "Row", [receivedTitle, instantiated("yard", "Yard", draw.back)]),
					declaration(of: "House", macro: library, [instantiated("passage", "Passage", draw.beside), title]),
				]
			}
		}()
		let app = [
			declaration(of: "Pane", fulfilling: "Mark", [
				draw.titleIsOnlyIfAvailable
					? Member(attribute: "@Received(onlyIfAvailable: true)", label: "title", type: "\(prefix)Title?")
					: Member(attribute: "@Received", label: "title", type: "\(prefix)Title"),
			]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [instantiated("house", "House")]),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return isOneModule
			? [module("App", kit + feature + app, dependencies: [])]
			: [
				module("Kit", kit, dependencies: []),
				module("Feature", feature, dependencies: ["Kit"]),
				module("App", app, dependencies: ["Feature", "Kit"]),
			]
	}

	/// The probes of `draw`'s graph: one whose rounds go on through each way back, or one from each of the first types.
	static func probePaths(of draw: Draw, isOneModule: Bool = false) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		let page = "(passage.board\(draw.board.read).row as! \(prefix)Page)"
		let mark: String
		let ways: [(name: String, first: String, next: String)]
		switch draw.shape {
		case .nested:
			mark = "passage.closet\(draw.beside.read).shelf.mark"
			ways = [
				(name: "through the shelves", first: "root.house.passage", next: "passage.closet\(draw.beside.read).shelf.passage\(draw.inner.read)"),
				(name: "through the boards", first: "root.house.passage", next: "\(page).back\(draw.back.read)"),
			]
		case .besideItself:
			mark = "passage.mark"
			let next = "\(page).yard\(draw.back.read).passage\(draw.inner.read)"
			ways = [
				(name: "from the attic’s yard", first: "root.house.attic.yard.passage\(draw.inner.read)", next: next),
				(name: "from the attic’s page", first: "root.house.attic.page\(draw.beside.read).yard\(draw.back.read).passage\(draw.inner.read)", next: next),
			]
		case .madeAnew:
			mark = "passage.mark"
			let first = "root.house.passage\(draw.beside.read)"
			let closet = "passage.yard\(draw.beside.read).closet\(draw.inner.read)"
			ways = [
				(name: "through the yards", first: first, next: "\(closet).next\(draw.beside.read)"),
				(name: "through the boards", first: first, next: "(\(closet).board\(draw.board.read).row as! \(prefix)Page).yard\(draw.back.read).closet\(draw.inner.read).next\(draw.beside.read)"),
			]
		}
		return ways.map { way in
			let statements = [
				"var titles = [\(prefix)Title]()",
				"var passage = \(way.first)",
				"for _ in 0..<3 { if let title = (\(mark) as? \(prefix)Pane)?.title, title === passage.title, !titles.contains(where: { $0 === title }) { titles.append(title) }; passage = \(way.next) }",
				"return \"\\(titles.count) of 3\"",
			]
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "titles of three rounds \(way.name)",
				expression: "{ (root: \(prefix)Root) -> String in \(statements.joined(separator: "; ")) }(\(prefix)Root())",
				expected: "3 of 3",
			)
		}
	}

	/// What starts the name of each of the graph's types.
	private static func typePrefix(of draw: Draw, isOneModule: Bool) -> String {
		"\(isOneModule ? "M" : "S")\(draw.seed)_"
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
