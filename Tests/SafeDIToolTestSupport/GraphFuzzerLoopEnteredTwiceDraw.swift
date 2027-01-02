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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library whose own tree enters a loop of its types on two ways, where a
/// value is there on some of them only. A type of the loop holds a library type of another module whose place the app fills. SafeDI
/// once stopped the library, in case what fills the place receives that value, though the library’s signature refuses such an app.
///
/// `Rooms`’s library type `Room` has the place `window`. `Houses`’s types `East`, `Lane` and `West` open one another in a loop, and the
/// `Lane` holds a `Room` and receives a `Yard` only if it’s available. `House`, the library type above them, opens the `East`, the
/// `West` or both. `App` fills the `window`. Every type’s name starts with `D<seed>_`, so that the comparator compiles many seeds’
/// graphs into one batch.
///
/// SafeDI may refuse a graph, but never build one that hands a type another `Yard` than in one module.
/// What the probe reads: which `Yard` each of the first three lanes on each way into the loop holds, and which one what fills its
/// room’s window holds, where that receives one.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, for the properties of each type.
/// - Wrappers: drawn for each step of the loop and each way into it.
/// - Who makes the `Yard`: `West`, `East`, `House`, or `West` and `House`.
/// - Who holds a `Room`: `Lane`, and `East` and `West` as well.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A lane that requires the `Yard`: without one on every way the graph is rightly refused, and with one nothing differs between
///   the ways.
/// - A place built only if available: `SafeDIToolLibraryLoopEnteredTwiceTests` holds one.
/// - A mock: `mock()` takes a library type’s places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLoopEnteredTwiceDraw {
	/// "TwoWays" in ASCII.
	static let randomSeedMask: UInt64 = 0x54776F57617973

	enum Property: Equatable {
		case yard
		case receivedYard
		case room
		case next(type: String, isSendable: Bool)
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The properties of each type in its declaration order, by the type's name without its prefix.
		let propertiesByType: [String: [Property]]
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"D\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		var propertiesByType = [String: [Property]]()
		/// The type's properties in a drawn order.
		func declare(_ type: String, _ properties: [Property]) {
			var ordered = [Property]()
			for property in properties {
				ordered.insert(property, at: random.integer(in: 0...ordered.count))
			}
			propertiesByType[type] = ordered
		}
		let makersOfYard = random.element(of: [["West"], ["West"], ["East"], ["House"], ["West", "House"]])
		func yard(of type: String) -> [Property] {
			makersOfYard.contains(type) ? [.yard] : []
		}
		let entered = random.percentChance(80) ? ["East", "West"] : [random.element(of: ["East", "West"])]
		declare("House", yard(of: "House") + entered.map { .next(type: $0, isSendable: random.percentChance(30)) })
		declare("East", yard(of: "East") + [.next(type: "Lane", isSendable: random.percentChance(30))] + (random.percentChance(40) ? [.room] : []))
		declare("Lane", [.room, .receivedYard, .next(type: "West", isSendable: random.percentChance(30))])
		declare("West", yard(of: "West") + [.next(type: "East", isSendable: random.percentChance(80))] + (random.percentChance(40) ? [.room] : []))
		declare("Pane", random.percentChance(20) ? [.receivedYard] : [])
		return Draw(seed: seed, propertiesByType: propertiesByType, integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "loop entered twice seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: [probePath(of: draw)])
	}

	/// The modules of `draw`, each above those before it and in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let contents: [(name: String, declarations: [String])] = [
			("Rooms", [
				"public protocol \(prefix)Window: Sendable {}\n",
				declaration(of: "Yard", members: [], draw: draw),
				declaration(of: "Room", macro: "@Instantiable(generateDependencyTree: true)", members: [("@Instantiated", "window", "any \(prefix)Window")], draw: draw),
			]),
			("Houses", ["East", "Lane", "West"].map { declaration(of: $0, draw: draw) } + [declaration(of: "House", macro: "@Instantiable(generateDependencyTree: true)", draw: draw)]),
			("App", [
				declaration(of: "Pane", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Window).self])", conformance: ", \(prefix)Window", draw: draw),
				declaration(of: "Root", macro: "@Instantiable(isRoot: true)", members: [("@Instantiated", "house", "\(prefix)House")], draw: draw),
			]),
		]
		return contents.enumerated().map { index, module in
			let dependencies = contents.prefix(index).map(\.name)
			return ModuleFixture(
				name: module.name,
				packageName: "\(module.name.lowercased())package",
				swiftFileContentByFilePath: ["\(module.name).swift": ((dependencies + ["SafeDI"]).map { "import \($0)\n" }.joined() + "\n") + module.declarations.joined(separator: "\n")],
				dependencies: dependencies,
			)
		}
	}

	/// The probe of `draw`'s graph: whether each lane, and what fills its room’s window, holds the yard that it holds in one module.
	static func probePath(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
		let prefix = draw.typePrefix
		var answers = [String]()
		var expected = [String]()
		/// - Parameters:
		///   - steps: What the way opened so far, one constant for each object.
		///   - nearestYard: What holds the nearest `Yard` on the way.
		func walk(_ type: String, _ steps: [String], _ nearestYard: String?, lanesLeft: Int) {
			let object = "o\(steps.count - 1)"
			let properties = draw.propertiesByType[type] ?? []
			let nearestYard = properties.contains(.yard) ? "\(object).yard" : nearestYard
			for property in properties {
				switch property {
				case .yard:
					continue
				case .receivedYard:
					answers.append("{ \(steps.joined(separator: "; ")); return answer(\(object).yard, \(nearestYard ?? "nil")) }()")
					expected.append(nearestYard == nil ? "none" : "nearest")
				case .room:
					walk("Pane", steps + ["let o\(steps.count) = \(object).room.window as! \(prefix)Pane"], nearestYard, lanesLeft: lanesLeft)
				case let .next(next, _):
					let lanesLeft = next == "Lane" ? lanesLeft - 1 : lanesLeft
					guard lanesLeft >= 0 else { continue }
					walk(next, steps + ["let o\(steps.count) = \(object).\(next.lowercased()).instantiate()"], nearestYard, lanesLeft: lanesLeft)
				}
			}
		}
		walk("House", ["let o0 = root.house"], nil, lanesLeft: 3)
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "yards",
			expression: """
			{ (root: \(prefix)Root) -> String in func answer(_ yard: \(prefix)Yard?, _ nearest: \(prefix)Yard?) -> String { guard let yard else { return "none" }; return yard === nearest ? "nearest" : "another" }; var answers = [String](); \(answers.map { "answers.append(\($0))" }.joined(separator: "; ")); return answers.joined(separator: ", ") }(\(prefix)Root())
			""",
			expected: expected.joined(separator: ", "),
		)
	}

	private static func declaration(of name: String, macro: String = "@Instantiable", conformance: String = "", draw: Draw) -> String {
		let prefix = draw.typePrefix
		let members = (draw.propertiesByType[name] ?? []).map { property -> (attribute: String, label: String, type: String) in
			switch property {
			case .yard: ("@Instantiated", "yard", "\(prefix)Yard")
			case .receivedYard: ("@Received(onlyIfAvailable: true)", "yard", "\(prefix)Yard?")
			case .room: ("@Instantiated", "room", "\(prefix)Room")
			case let .next(type, isSendable): ("@Instantiated", type.lowercased(), "\(isSendable ? "SendableInstantiator" : "Instantiator")<\(prefix)\(type)>")
			}
		}
		return declaration(of: name, macro: macro, conformance: conformance, members: members, draw: draw)
	}

	private static func declaration(of name: String, macro: String = "@Instantiable", conformance: String = "", members: [(attribute: String, label: String, type: String)], draw: Draw) -> String {
		"""
		\(macro)
		public final class \(draw.typePrefix)\(name): Instantiable, @unchecked Sendable\(conformance) {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
