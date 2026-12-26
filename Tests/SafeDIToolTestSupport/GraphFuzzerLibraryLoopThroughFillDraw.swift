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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library's loop with several ways round, one of them through the
/// fill of another library's place: the types beneath a place's fill build types of the loop again, and hand on the values
/// the loop declares again. Which declarations a type of the loop reads beneath the types built above it is what
/// `TypeFactsGraph.findingSeamReentrySteps` finds, and a search that ends at a fill refuses apps of this shape by mistake.
///
/// `Base`'s library `Board` leaves `row` open. `Feature` holds a ring of two or three types that build each other, one or two
/// of which hold a `Board`, and fills `row` with `Page`, which builds one or two types of the ring again. `Feature`'s library
/// `Home` enters the ring at one or two types. Some of these types declare a `title` of their own, the others receive the one
/// above. Some leave a place `mark` open, which `App` fills with `Stamp`, which receives the `title`.
/// Every type's name starts with `L<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: whether the `title` of a type or of its `Stamp` is the nearest one above it, on up to 24 ways of up
/// to five properties from `Home`.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, for each type's properties, so a type can open the loop before it declares its `title`.
/// - Two ways: drawn, the entries of `Home`, the ways round the ring, and the ways to one place `mark`.
/// - Wrappers: a loop closes behind an `Instantiator`; entries and the way to `Board` draw a value, a lazy value or a builder.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A loop that no builder closes: SafeDI refuses it as a cycle.
/// - `Sendable` wrappers: `GraphFuzzerPlaceBeneathLoopDraw` draws them on the ways through a loop.
/// - Forwarded values and a `title` received only if available: `GraphFuzzerValueHandedOnDraw` and
///   `GraphFuzzerPlaceOverSeveralWaysDraw` draw them.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLibraryLoopThroughFillDraw {
	/// "Loop" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6F6F70

	/// How a type holds another.
	enum Wrapper: CaseIterable, Equatable {
		case value
		case instantiator
		case lazy

		func spelling(of type: String) -> String {
			switch self {
			case .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			case .lazy:
				"LazilyInstantiated<\(type)>"
			}
		}

		/// The step a probe takes from the property to what it holds.
		var step: String {
			switch self {
			case .value:
				""
			case .instantiator:
				".instantiate()"
			case .lazy:
				".instance"
			}
		}
	}

	/// What a property holds.
	enum Target: Equatable {
		/// A type of the ring, by its index.
		case ring(Int)
		/// The library type whose place `Page` fills.
		case board
	}

	struct Child: Equatable {
		let label: String
		let target: Target
		let wrapper: Wrapper
	}

	/// What a type of `Feature` declares, in this order.
	enum Member: Equatable {
		case title
		case mark
		case child(Child)
	}

	struct Node: Equatable {
		/// Whether the type builds a `title`; if not, it receives the one above.
		let declaresTitle: Bool
		let members: [Member]
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let ring: [Node]
		let page: Node
		let home: Node
		/// Whether `Board` receives a `title`, which the call that opens it again then hands on to `Page`.
		let boardReceivesTitle: Bool
		/// How the tool is run on each module: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"L\(seed)_"
		}

		var nodes: [Node] {
			ring + [page, home]
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let count = random.element(of: [2, 3, 3])
		let everyType = Array(0..<count)
		func node(_ children: [Child], declaresTitle: Bool, hasMark: Bool) -> Node {
			var members: [Member] = [.title] + (hasMark ? [.mark] : []) + children.map(Member.child)
			for index in members.indices.dropLast() {
				members.swapAt(index, random.element(of: Array(index..<members.count)))
			}
			return Node(declaresTitle: declaresTitle, members: members)
		}
		let firstWithBoard = random.element(of: everyType)
		let typesWithBoard = random.percentChance(35) ? [firstWithBoard, (firstWithBoard + 1) % count] : [firstWithBoard]
		let markedAnyway = random.element(of: everyType)
		let closing = random.element(of: everyType)
		let ring = everyType.map { index in
			var children = [Child(label: "next", target: .ring((index + 1) % count), wrapper: index == closing ? .instantiator : random.element(of: [.instantiator, .lazy]))]
			children += everyType.filter { $0 != (index + 1) % count }.compactMap { other in
				random.percentChance(35) ? Child(label: "open\(other)", target: .ring(other), wrapper: .instantiator) : nil
			}
			if typesWithBoard.contains(index) {
				children.append(Child(label: "board", target: .board, wrapper: random.element(of: Wrapper.allCases)))
			}
			return node(children, declaresTitle: random.percentChance(35), hasMark: index == markedAnyway || random.percentChance(30))
		}
		let ways = (0..<random.element(of: [1, 1, 2])).map { way in
			Child(label: "back\(way)", target: .ring(random.element(of: everyType)), wrapper: .instantiator)
		}
		let page = node(ways, declaresTitle: random.percentChance(35), hasMark: random.percentChance(50))
		let firstEntry = random.element(of: everyType)
		let entries = (0..<random.element(of: [1, 1, 2])).map { offset in
			Child(label: "entry\(offset)", target: .ring((firstEntry + offset) % count), wrapper: random.element(of: Wrapper.allCases))
		}
		let home = node(entries, declaresTitle: true, hasMark: random.percentChance(30))
		// A `title` that `Page` and the types beneath it read has to come through `Board`, or SafeDI refuses the app.
		let boardReceivesTitle = !page.declaresTitle || random.percentChance(50)
		return Draw(seed: seed, ring: ring, page: page, home: home, boardReceivesTitle: boardReceivesTitle, integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "library loop through a fill seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func declaration(of type: String, macro: String = "@Instantiable", conformance: String = "", members: [(attribute: String, label: String, type: String)]) -> String {
			"""
			\(macro)
			public final class \(prefix)\(type): Instantiable\(conformance) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func members(of node: Node) -> [(attribute: String, label: String, type: String)] {
			node.members.map { member in
				switch member {
				case .title:
					(node.declaresTitle ? "@Instantiated" : "@Received", "title", "\(prefix)Title")
				case .mark:
					("@Instantiated", "mark", "any \(prefix)Mark")
				case let .child(child):
					switch child.target {
					case let .ring(index):
						("@Instantiated", child.label, child.wrapper.spelling(of: "\(prefix)Ring\(index)"))
					case .board:
						("@Instantiated", child.label, child.wrapper.spelling(of: "\(prefix)Board"))
					}
				}
			}
		}
		let base = [
			"import SafeDI\n\npublic protocol \(prefix)Row {}\n",
			declaration(of: "Title", members: []),
			declaration(of: "Board", macro: "@Instantiable(generateDependencyTree: true)", members: (draw.boardReceivesTitle ? [("@Received", "title", "\(prefix)Title")] : []) + [("@Instantiated", "row", "any \(prefix)Row")]),
		]
		let feature = [
			"import Base\nimport SafeDI\n\npublic protocol \(prefix)Mark {}\n",
		] + draw.ring.enumerated().map { index, node in
			declaration(of: "Ring\(index)", members: members(of: node))
		} + [
			declaration(of: "Page", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Row).self])", conformance: ", \(prefix)Row", members: members(of: draw.page)),
			declaration(of: "Home", macro: "@Instantiable(generateDependencyTree: true)", members: members(of: draw.home)),
		]
		let app = [
			"import Base\nimport Feature\nimport SafeDI\n",
			declaration(of: "Stamp", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Mark).self])", conformance: ", \(prefix)Mark", members: [("@Received", "title", "\(prefix)Title")]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", members: [("@Instantiated", "home", "\(prefix)Home")]),
		]
		return [
			ModuleFixture(name: "Base", packageName: "shop", swiftFileContentByFilePath: ["Base.swift": base.joined(separator: "\n")]),
			ModuleFixture(name: "Feature", packageName: "shop", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Base", "Feature"]),
		]
	}

	/// The probes of `draw`'s graph: whether each `title` and each `Stamp`'s is the nearest above, the shortest ways first.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		/// A way from `Home` to a type, as the statements that open it.
		struct Way {
			let labels: [String]
			let statements: [String]
			let node: Node
			/// The variable that holds the type, and the one that holds the nearest `title`'s owner.
			let variable: String
			let titleOwner: String
			/// Whether the way crossed a `Board`, and so went round the loop through the fill.
			let isThroughFill: Bool
		}
		let prefix = draw.typePrefix
		var probes = [(isThroughFill: Bool, path: GraphFuzzerTemplateDraw.ProbePath)]()
		var ways = [Way(labels: ["home"], statements: ["let v0 = \(prefix)Root().home"], node: draw.home, variable: "v0", titleOwner: "v0", isThroughFill: false)]
		for step in 1...6 {
			var nextWays = [Way]()
			for way in ways {
				func addProbe(_ label: String, reads read: String) {
					let statements = way.statements + ["return \(read) === \(way.titleOwner).title ? \"nearest\" : \"another\""]
					probes.append((way.isThroughFill, GraphFuzzerTemplateDraw.ProbePath(name: (way.labels + [label]).joined(separator: "."), expression: "{ () -> String in \(statements.joined(separator: "; ")) }()", expected: "nearest")))
				}
				if !way.node.declaresTitle {
					addProbe("title", reads: "\(way.variable).title")
				}
				for member in way.node.members {
					switch member {
					case .title:
						continue
					case .mark:
						addProbe("mark", reads: "(\(way.variable).mark as! \(prefix)Stamp).title")
					case let .child(child):
						guard step < 6, nextWays.count < 60 else { continue }
						let variable = "v\(step)"
						let opened = "\(way.variable).\(child.label)\(child.wrapper.step)"
						let (node, read) = switch child.target {
						case let .ring(index):
							(draw.ring[index], opened)
						case .board:
							(draw.page, "\(opened).row as! \(prefix)Page")
						}
						nextWays.append(Way(
							labels: way.labels + [child.label],
							statements: way.statements + ["let \(variable) = \(read)"],
							node: node,
							variable: variable,
							titleOwner: node.declaresTitle ? variable : way.titleOwner,
							isThroughFill: way.isThroughFill || child.target == .board,
						))
					}
				}
			}
			ways = nextWays
		}
		// Half of the probes read beneath a fill, however many shorter ways there are.
		return (probes.filter { !$0.isThroughFill }.prefix(12) + probes.filter(\.isThroughFill).prefix(12)).map(\.path)
	}
}
