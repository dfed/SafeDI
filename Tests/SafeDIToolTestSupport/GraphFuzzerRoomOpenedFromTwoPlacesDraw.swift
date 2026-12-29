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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library whose screen is opened from two places, once by a type
/// that makes a value for it and once by one that doesn't, the shape of a fault where the app's type at the screen's place
/// silently got no value in later rounds.
///
/// `Houses`' `House` opens a `Room` and holds a `Pole`, and `Pole` makes a `cup` and opens a `Room` too. The place `window`
/// stands on `Room`. `Room` leads through zero to two gates of `Porches` (`gates`) to a `Shed`, whose place `Pole` fills, so
/// that a `Room` holds another `Pole` with a `cup` and a `Room` of its own. `App`'s `Pane` fills the window and receives the
/// `cup`, a `note` that `House` makes, or both (`Reader`). Every type's name starts with `C<seed>_`, so that the comparator
/// compiles many seeds' graphs into one batch.
///
/// SafeDI may refuse a graph whose level can't hold a value, but never build one that reads another value or none. What each
/// probe reads: whether the `Pane` of `House`'s own `Room` has no `cup`, whether each `Pane` beneath a `Pole` holds the `cup` of
/// the nearest one, and whether every `Pane` holds `House`'s `note`.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, of `House`'s room, pole and note, of `Pole`'s cup and room, and of `Room`'s place and gates.
/// - How `House` and `Pole` each hold their room: drawn, plain builder, `Sendable` builder or lazy value.
/// - How `House` holds `Pole`: drawn, the same three or by value.
/// - Which gates open their `Shed` by a `Sendable` builder: drawn for each, beside plain ones.
/// - What the app's type reads, and whether it reads the cup under a label of its own: drawn.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A required `cup`: `House`'s own `Room` has none above it, so SafeDI rightly refuses each such graph.
/// - A `cup` in a builder or a lazy value: the probes compare objects, and `GraphFuzzerLoopValueMadeLateDraw` draws lazy ones.
/// - A type between `House` and its `Room`: `GraphFuzzerLoopValueMadeLateDraw` enters a loop at each of its types.
/// - A mock: `mock()` takes a library type's places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerRoomOpenedFromTwoPlacesDraw {
	/// "TwoRooms" in ASCII.
	static let randomSeedMask: UInt64 = 0x54776F526F6F6D73

	/// How a type holds another one.
	enum Holding: CaseIterable {
		case value
		case builder
		case sendableBuilder
		case lazyValue

		/// The ways that end a loop, since the type held isn't built with its holder.
		static let deferred: [Holding] = [.builder, .sendableBuilder, .lazyValue]

		func type(of name: String) -> String {
			switch self {
			case .value: name
			case .builder: "Instantiator<\(name)>"
			case .sendableBuilder: "SendableInstantiator<\(name)>"
			case .lazyValue: "LazilyInstantiated<\(name)>"
			}
		}

		/// What a probe writes after the property to reach the object.
		var access: String {
			switch self {
			case .value: ""
			case .builder, .sendableBuilder: ".instantiate()"
			case .lazyValue: ".instance"
			}
		}
	}

	/// What the app's type at the room's place receives.
	enum Reader: CaseIterable {
		case cup
		case cupUnderAnotherLabel
		case note
		case cupAndNote

		var cupLabel: String? {
			switch self {
			case .cup, .cupAndNote: "cup"
			case .cupUnderAnotherLabel: "mug"
			case .note: nil
			}
		}

		var readsNote: Bool {
			switch self {
			case .cup, .cupUnderAnotherLabel: false
			case .note, .cupAndNote: true
			}
		}
	}

	/// What `House` declares.
	enum HouseMember: CaseIterable {
		case room
		case pole
		case note
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// `House`'s members in its declaration order. `note` is one of them only where `House` makes it.
		let houseMembers: [HouseMember]
		let roomOfHouse: Holding
		let poleOfHouse: Holding
		let roomOfPole: Holding
		let cupComesFirst: Bool
		let windowComesFirst: Bool
		/// Whether each gate that `Room` holds opens its `Shed` by a `Sendable` builder.
		let gateIsSendable: [Bool]
		let reader: Reader
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"C\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let reader = random.element(of: Reader.allCases)
		let makesNoteForNobody = random.percentChance(30)
		var houseMembers = [HouseMember]()
		for member in HouseMember.allCases where member != .note || reader.readsNote || makesNoteForNobody {
			houseMembers.insert(member, at: random.integer(in: 0...houseMembers.count))
		}
		// SafeDI refuses most graphs in which a `Sendable` builder opens the room, so they are the fewest.
		let holdingsOfRoom = [Holding.builder, .builder, .lazyValue, .lazyValue, .sendableBuilder]
		let roomOfHouse = random.element(of: holdingsOfRoom)
		// The fault needs both rooms in one form, so more than half of the draws hold them alike.
		let holdsRoomsAlike = random.percentChance(50)
		let otherRoom = random.element(of: holdingsOfRoom)
		let gateCount = random.element(of: [0, 1, 1, 2])
		return Draw(
			seed: seed,
			houseMembers: houseMembers,
			roomOfHouse: roomOfHouse,
			poleOfHouse: random.element(of: Holding.allCases),
			roomOfPole: holdsRoomsAlike ? roomOfHouse : otherRoom,
			cupComesFirst: random.percentChance(50),
			windowComesFirst: random.percentChance(50),
			gateIsSendable: (0..<gateCount).map { _ in random.percentChance(40) },
			reader: reader,
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "room opened from two places seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Porches`, `Houses` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let seam = "@Instantiable(generateDependencyTree: true)"
		func instantiated(_ label: String, _ holding: Holding, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: holding.type(of: "\(prefix)\(type)"))
		}
		let window = Member(attribute: "@Instantiated", label: "window", type: "any \(prefix)Window")
		let gates = draw.gateIsSendable.indices.map { instantiated("gate\($0)", .builder, "Gate\($0)") }
		let cup = instantiated("cup", .value, "Cup")
		let roomOfPole = instantiated("room", draw.roomOfPole, "Room")
		let porches = [
			"import SafeDI\n",
			"public protocol \(prefix)Post: Sendable {}\n",
			declaration(of: "\(prefix)Shed", macro: seam, members: [Member(attribute: "@Instantiated", label: "post", type: "any \(prefix)Post")]),
		] + draw.gateIsSendable.enumerated().map { index, isSendable in
			declaration(of: "\(prefix)Gate\(index)", macro: seam, members: [instantiated("shed", isSendable ? .sendableBuilder : .builder, "Shed")])
		}
		let houses = [
			"import Porches\nimport SafeDI\n",
			"public protocol \(prefix)Window: Sendable {}\n",
			declaration(of: "\(prefix)Cup"),
			declaration(of: "\(prefix)Note"),
			declaration(of: "\(prefix)Room", members: draw.windowComesFirst ? [window] + gates : gates + [window]),
			declaration(of: "\(prefix)Pole", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Post).self])", conformances: ", \(prefix)Post", members: draw.cupComesFirst ? [cup, roomOfPole] : [roomOfPole, cup]),
			declaration(of: "\(prefix)House", macro: seam, members: draw.houseMembers.map { member in
				switch member {
				case .room: instantiated("room", draw.roomOfHouse, "Room")
				case .pole: instantiated("pole", draw.poleOfHouse, "Pole")
				case .note: instantiated("note", .value, "Note")
				}
			}),
		]
		let readOfCup: [Member] = switch draw.reader {
		case .cup, .cupAndNote: [Member(attribute: "@Received(onlyIfAvailable: true)", label: "cup", type: "\(prefix)Cup?")]
		case .cupUnderAnotherLabel: [Member(attribute: "@Received(fulfilledByDependencyNamed: \"cup\", ofType: \(prefix)Cup.self, onlyIfAvailable: true)", label: "mug", type: "\(prefix)Cup?")]
		case .note: []
		}
		let readOfNote = draw.reader.readsNote ? [Member(attribute: "@Received", label: "note", type: "\(prefix)Note")] : []
		let app = [
			"import Houses\nimport SafeDI\n",
			declaration(of: "\(prefix)Pane", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Window).self])", conformances: ", \(prefix)Window", members: readOfCup + readOfNote),
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: [instantiated("house", .value, "House")]),
		]
		return [
			ModuleFixture(name: "Porches", packageName: "porchespackage", swiftFileContentByFilePath: ["Porches.swift": porches.joined(separator: "\n")]),
			ModuleFixture(name: "Houses", packageName: "housespackage", swiftFileContentByFilePath: ["Houses.swift": houses.joined(separator: "\n")], dependencies: ["Porches"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Porches", "Houses"]),
		]
	}

	/// The probes of `draw`'s graph: the `Pane` of `House`'s own `Room`, the one of its `Pole`'s `Room`, and those of the `Room`s
	/// that the gates of either lead to, three gates deep.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let roomOfHouse = ProbeWalk(name: "House's room", statements: "let room0 = root.house.room\(draw.roomOfHouse.access); ", step: 0, isBeneathPole: false)
		let roomOfPole = ProbeWalk(name: "House's pole's room", statements: "let pole0 = root.house.pole\(draw.poleOfHouse.access); let room0 = pole0.room\(draw.roomOfPole.access); ", step: 0, isBeneathPole: true)
		var walks = [roomOfHouse, roomOfPole]
		var lastWalks = walks
		for _ in 0..<3 {
			lastWalks = lastWalks.flatMap { walk in
				draw.gateIsSendable.indices.map { gate in
					let step = walk.step + 1
					return ProbeWalk(
						name: "\(walk.name), gate \(gate)",
						statements: "\(walk.statements)let pole\(step) = room\(walk.step).gate\(gate).instantiate().shed.instantiate().post as! \(prefix)Pole; let room\(step) = pole\(step).room\(draw.roomOfPole.access); ",
						step: step,
						isBeneathPole: true,
					)
				}
			}
			walks += lastWalks
		}
		return walks.map { walk in
			var answers = [String]()
			var expected = [String]()
			if let label = draw.reader.cupLabel {
				let nearest = walk.isBeneathPole ? "pane.\(label) === pole\(walk.step).cup ? \"the nearest cup\" : " : ""
				answers.append("(\(nearest)pane.\(label) == nil ? \"no cup\" : \"another cup\")")
				expected.append(walk.isBeneathPole ? "the nearest cup" : "no cup")
			}
			if draw.reader.readsNote {
				answers.append("(pane.note === root.house.note ? \"House's note\" : \"another note\")")
				expected.append("House's note")
			}
			return GraphFuzzerTemplateDraw.ProbePath(
				name: walk.name,
				expression: "{ (root: \(prefix)Root) -> String in \(walk.statements)guard let pane = room\(walk.step).window as? \(prefix)Pane else { return \"no pane\" }; return [\(answers.joined(separator: ", "))].joined(separator: \", \") }(\(prefix)Root())",
				expected: expected.joined(separator: ", "),
			)
		}
	}

	/// One way down a graph to a `Room`, as the statements of a probe.
	private struct ProbeWalk {
		let name: String
		let statements: String
		/// The number of the last `room` (and `pole`) that `statements` names.
		let step: Int
		let isBeneathPole: Bool
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", members: [Member] = []) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable, @unchecked Sendable\(conformances) {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
