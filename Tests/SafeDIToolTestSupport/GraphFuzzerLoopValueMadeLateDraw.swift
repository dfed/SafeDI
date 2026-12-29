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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library's loop whose types make a value before or after what leads
/// round, with an app's type that reads it in every round, the shape of a fault where a later round's reader silently got the
/// value of an earlier round, since the level that a type handed on was made before its own value.
///
/// `Houses`' `House` enters the loop of `Hall`, `Passage` and `Room` at one or two of them (`entrances`). `Hall` and `Room` may each
/// make a `lamp` (`Maker`), and `House` always makes one. The place `window` stands on `Passage`, on `Nook` beneath it or on
/// `Pole`, which fills a place of `Porches`' `Porch` beneath it (`PlaceOwner`). `Room` leads round to `Hall` itself or through
/// `Porches`' `Stair`, whose place `Hall` fills (`roomLeadsOnThroughStair`): there the level that holds the round's `window`
/// passes a type of another library, and a later `Pane` once silently got an earlier round's `lamp` (seeds 51 and 60). A `Corridor`,
/// which makes nothing, may stand between `Room` and what leads round (`roomLeadsOnThroughCorridor`), so that the type built again
/// isn't the one beneath the maker of the value. `Pole` may
/// lead back to `Hall` (`fillLeadsBack`). `App`'s `Pane` fills the place and receives `lamp`. Every type's name starts with
/// `V<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// SafeDI may refuse a graph whose level can't hold the value of its round, but never build one that reads another round's. What
/// each probe reads: whether the `Pane` of each round holds the `lamp` nearest above it.
///
/// The axes of the shape matrix the draw draws:
/// - The types at which `House` enters the loop, and how it holds them: drawn, by value and in builders.
/// - Declaration order: drawn, of what each type makes and what it leads to, and of all that `House` declares.
/// - Two parents: drawn, `Lamp` made by `House` and `Room` (seeds 0, 3 and 4), and `Hall` held by both (seeds 1, 2 and 5).
/// - Which steps of the loop are builders: drawn, one at least; all of them plain or all `Sendable`.
/// - Whether a type that makes nothing stands between the maker of the value and what leads round: drawn.
/// - Whether the type at another library type's place leads back into the loop: drawn, for a type that hangs beside the loop
///   and for a type of the loop itself.
/// - What makes the value on the loop, and where the place stands: drawn.
/// - How the value is made: drawn, at once or lazily. How it is read: drawn, required or only if available.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - An app's type that reads a builder of the loop instead of a value: `SafeDIToolLibraryBuilderBeneathCalledLibraryTests`.
/// - One label that the loop's types make in two forms: `SafeDIToolSeamLoopLabelInOneFormTests` holds the form a loop takes.
/// - `Pole` leads back to `Passage` or `Room`, or holds the next type by value: `House` enters the loop at each of its types, so
///   a way back to each is drawn there, and `SafeDIToolLibraryValueOfEachRoundTests` holds fills that open other types.
/// - `Pole`'s builder of the other kind than the loop's: `GraphFuzzerPlaceInFillReadsLoopBuilderDraw` mixes the kinds.
/// - `Porch` before what `Hall` makes and leads to: a fill receives the value of its own round wherever its place is declared.
/// - A mock: `mock()` takes a library type's places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLoopValueMadeLateDraw {
	/// "LateLamp" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6174654C616D70

	/// The types of the loop, each of which leads to the next, and the last to the first.
	enum LoopType: String, CaseIterable {
		case hall = "Hall"
		case passage = "Passage"
		case room = "Room"

		var next: LoopType {
			switch self {
			case .hall: .passage
			case .passage: .room
			case .room: .hall
			}
		}

		var label: String {
			rawValue.lowercased()
		}
	}

	/// Whether a type of the loop makes a `lamp`, and where it declares it.
	enum Maker: CaseIterable {
		case no
		case beforeTheNextType
		case afterTheNextType
	}

	/// What holds the place `window`.
	enum PlaceOwner: CaseIterable {
		case passage
		case nook
		case fillOfAnotherLibrary
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The types at which `House` enters the loop, in its declaration order.
		let entrances: [LoopType]
		/// Whether `House` holds each entrance in a builder.
		let entranceIsBuilder: [Bool]
		/// Where `House` declares its own `lamp` among its entrances.
		let positionOfHousesLamp: Int
		let hall: Maker
		let room: Maker
		/// The types of the loop that hold the next one in a builder.
		let builderSteps: Set<LoopType>
		let isSendable: Bool
		let owner: PlaceOwner
		let ownerComesFirst: Bool
		let readIsOnlyIfAvailable: Bool
		/// Whether each type that makes a `lamp` makes it lazily, where the app's type receives the plain value.
		let lampIsLazy: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// Whether `Pole`, at the place of a `Porch` that the loop holds, holds a builder of `Hall`.
		let fillLeadsBack: Bool
		/// Whether `Room` leads round through `Porches`' `Stair`, whose place `Hall` itself fills, instead of holding `Hall`.
		let roomLeadsOnThroughStair: Bool
		/// Whether a `Corridor`, which makes nothing, stands between `Room` and what leads round.
		let roomLeadsOnThroughCorridor: Bool

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"V\(seed)_"
		}

		/// The type of the loop that holds the `Porch` whose place `Pole` fills, where the graph has a `Pole`.
		var holderOfPole: LoopType {
			switch owner {
			case .passage, .nook: .hall
			case .fillOfAnotherLibrary: .passage
			}
		}

		func makes(_ type: LoopType) -> Maker {
			switch type {
			case .hall: hall
			case .passage: .no
			case .room: room
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let first = random.element(of: LoopType.allCases)
		let second = random.element(of: LoopType.allCases)
		// Every third pair of draws would otherwise name one type twice, and two ways in show most faults.
		let entersAtNextType = random.percentChance(60)
		let entrances = first != second ? [first, second] : entersAtNextType ? [first, first.next] : [first]
		// Of the makers, a type that makes nothing beside one that makes its value late shows most faults.
		let hall = random.percentChance(50) ? .no : random.element(of: Maker.allCases)
		let room = random.percentChance(50) ? .afterTheNextType : random.element(of: Maker.allCases)
		let certainBuilder = random.element(of: LoopType.allCases)
		var builderSteps: Set<LoopType> = [certainBuilder]
		for type in LoopType.allCases where random.percentChance(10) {
			builderSteps.insert(type)
		}
		return Draw(
			seed: seed,
			entrances: entrances,
			entranceIsBuilder: entrances.map { _ in random.percentChance(40) },
			positionOfHousesLamp: random.percentChance(50) ? 0 : entrances.count,
			hall: hall,
			room: room,
			builderSteps: builderSteps,
			isSendable: random.percentChance(25),
			owner: random.element(of: PlaceOwner.allCases),
			ownerComesFirst: random.percentChance(50),
			readIsOnlyIfAvailable: random.percentChance(50),
			lampIsLazy: random.percentChance(20),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			fillLeadsBack: random.percentChance(30),
			roomLeadsOnThroughStair: random.percentChance(40),
			roomLeadsOnThroughCorridor: random.percentChance(40),
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "loop value made late seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Porches`, `Houses` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let seam = "@Instantiable(generateDependencyTree: true)"
		func instantiated(_ label: String, _ type: String, inBuilder: Bool = false) -> Member {
			Member(attribute: "@Instantiated", label: label, type: inBuilder ? "\(draw.isSendable ? "Sendable" : "")Instantiator<\(prefix)\(type)>" : "\(prefix)\(type)")
		}
		let lamp = Member(attribute: "@Instantiated", label: "lamp", type: draw.lampIsLazy ? "LazilyInstantiated<\(prefix)Lamp>" : "\(prefix)Lamp")
		let window = Member(attribute: "@Instantiated", label: "window", type: "any \(prefix)Window")
		var house = zip(draw.entrances, draw.entranceIsBuilder).map { instantiated($0.label, $0.rawValue, inBuilder: $1) }
		house.insert(lamp, at: draw.positionOfHousesLamp)
		func memberLeadingOn(from type: LoopType) -> Member {
			let leadsOnThroughStair = type == .room && draw.roomLeadsOnThroughStair
			return instantiated(
				leadsOnThroughStair ? "stair" : type.next.label,
				leadsOnThroughStair ? "Stair" : type.next.rawValue,
				inBuilder: draw.builderSteps.contains(type),
			)
		}
		func members(of type: LoopType) -> [Member] {
			let next = type == .room && draw.roomLeadsOnThroughCorridor ? instantiated("corridor", "Corridor") : memberLeadingOn(from: type)
			let porch = type == .hall && draw.fillLeadsBack && draw.owner != .fillOfAnotherLibrary ? [instantiated("porch", "Porch")] : []
			return switch draw.makes(type) {
			case .no: [next] + porch
			case .beforeTheNextType: [lamp, next] + porch
			case .afterTheNextType: [next, lamp] + porch
			}
		}
		let owner = switch draw.owner {
		case .passage: window
		case .nook: instantiated("nook", "Nook")
		case .fillOfAnotherLibrary: instantiated("porch", "Porch")
		}
		let porches = [
			"import SafeDI\n",
			"public protocol \(prefix)Post: Sendable {}\n",
			declaration(of: "\(prefix)Porch", macro: seam, members: [Member(attribute: "@Instantiated", label: "post", type: "any \(prefix)Post")]),
		] + (!draw.roomLeadsOnThroughStair ? [] : [
			"public protocol \(prefix)Landing: Sendable {}\n",
			declaration(of: "\(prefix)Stair", macro: seam, members: [Member(attribute: "@Instantiated", label: "landing", type: "any \(prefix)Landing")]),
		])
		let nook = draw.owner == .nook ? [declaration(of: "\(prefix)Nook", members: [window])] : []
		let corridor = draw.roomLeadsOnThroughCorridor ? [declaration(of: "\(prefix)Corridor", members: [memberLeadingOn(from: .room)])] : []
		var membersOfPole = [Member]()
		if draw.owner == .fillOfAnotherLibrary {
			membersOfPole.append(window)
		}
		if draw.fillLeadsBack {
			membersOfPole.append(instantiated("hallBuilder", "Hall", inBuilder: true))
		}
		let pole = membersOfPole.isEmpty ? [] : [
			declaration(of: "\(prefix)Pole", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Post).self])", conformances: ", \(prefix)Post", members: membersOfPole),
		]
		let houses = [
			"import Porches\nimport SafeDI\n",
			"public protocol \(prefix)Window: Sendable {}\n",
			declaration(of: "\(prefix)Lamp"),
			declaration(of: "\(prefix)House", macro: seam, members: house),
			draw.roomLeadsOnThroughStair
				? declaration(
					of: "\(prefix)Hall",
					macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Landing).self])",
					conformances: ", \(prefix)Landing",
					members: members(of: .hall),
				)
				: declaration(of: "\(prefix)Hall", members: members(of: .hall)),
			declaration(of: "\(prefix)Passage", members: draw.ownerComesFirst ? [owner] + members(of: .passage) : members(of: .passage) + [owner]),
			declaration(of: "\(prefix)Room", members: members(of: .room)),
		] + corridor + nook + pole
		let app = [
			"import Houses\nimport SafeDI\n",
			declaration(
				of: "\(prefix)Pane",
				macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Window).self])",
				conformances: ", \(prefix)Window",
				members: [
					draw.readIsOnlyIfAvailable
						? Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?")
						: Member(attribute: "@Received", label: "lamp", type: "\(prefix)Lamp"),
				],
			),
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: [instantiated("house", "House")]),
		]
		return [
			ModuleFixture(name: "Porches", packageName: "porchespackage", swiftFileContentByFilePath: ["Porches.swift": porches.joined(separator: "\n")]),
			ModuleFixture(name: "Houses", packageName: "housespackage", swiftFileContentByFilePath: ["Houses.swift": houses.joined(separator: "\n")], dependencies: ["Porches"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Porches", "Houses"]),
		]
	}

	/// The probes of `draw`'s graph: whether the `Pane` of the first three `Passage`s beneath each entrance holds the `lamp`
	/// nearest above it, and, where `Pole` leads back, the `Pane` of the `Passage` beneath each `Hall` that the first two
	/// `Pole`s on that way open, and beneath the one that a `Pole` beneath that `Hall` opens in turn.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		var probes = [GraphFuzzerTemplateDraw.ProbePath]()
		for (entrance, isBuilder) in zip(draw.entrances, draw.entranceIsBuilder) {
			var walk = ProbeWalk(draw: draw, entrance: entrance, isBuilder: isBuilder)
			var waysThroughPole = 0
			for _ in 0..<9 {
				if walk.type == .passage {
					probes.append(walk.probe)
				}
				if walk.type == draw.holderOfPole, draw.fillLeadsBack, waysThroughPole < 2 {
					waysThroughPole += 1
					var walkThroughPole = walk
					for _ in 0..<2 {
						walkThroughPole.goOn(to: draw.holderOfPole)
						walkThroughPole.openHallOfPole()
						var walkToPane = walkThroughPole
						walkToPane.goOn(to: .passage)
						probes.append(walkToPane.probe)
					}
				}
				walk.goOn()
			}
		}
		return probes
	}

	/// One way down a graph, from `House` on, as the statements of a probe.
	private struct ProbeWalk {
		init(draw: Draw, entrance: LoopType, isBuilder: Bool) {
			self.draw = draw
			type = entrance
			name = entrance.label
			statements = "let step0 = root.house.\(entrance.label)\(isBuilder ? ".instantiate()" : ""); "
			nearestLamp = "root.house.lamp"
			meetLamp()
		}

		private(set) var type: LoopType

		/// Whether the `Pane` of the `Passage` that this way has reached holds the `lamp` nearest above it.
		var probe: GraphFuzzerTemplateDraw.ProbePath {
			let prefix = draw.typePrefix
			let window = switch draw.owner {
			case .passage: "step\(step).window"
			case .nook: "step\(step).nook.window"
			case .fillOfAnotherLibrary: "(step\(step).porch.post as? \(prefix)Pole)?.window"
			}
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "\(name), step \(step)",
				expression: "{ (root: \(prefix)Root) -> String in \(statements)guard let pane = \(window) as? \(prefix)Pane else { return \"no pane\" }; return pane.lamp === \(nearestLamp)\(draw.lampIsLazy ? ".instance" : "") ? \"the nearest lamp\" : \"another lamp\" }(\(prefix)Root())",
				expected: "the nearest lamp",
			)
		}

		/// Goes on to the next type of the loop.
		mutating func goOn() {
			let opening = draw.builderSteps.contains(type) ? ".instantiate()" : ""
			let corridor = type == .room && draw.roomLeadsOnThroughCorridor ? ".corridor" : ""
			if type == .room, draw.roomLeadsOnThroughStair {
				take("\(corridor).stair\(opening).landing as! \(draw.typePrefix)Hall", to: .hall)
			} else {
				take("\(corridor).\(type.next.label)\(opening)", to: type.next)
			}
		}

		/// Goes on round the loop until it stands at `target`.
		mutating func goOn(to target: LoopType) {
			while type != target {
				goOn()
			}
		}

		/// Opens the `Hall` that `Pole` leads back to, from the type that holds `Pole`'s `Porch`.
		mutating func openHallOfPole() {
			name += ", through Pole at step \(step)"
			take(".porch.post as! \(draw.typePrefix)Pole).hallBuilder.instantiate()", to: .hall, opening: "(")
		}

		private let draw: Draw
		private var name: String
		private var statements: String
		private var step = 0
		private var nearestLamp: String

		private mutating func take(_ way: String, to next: LoopType, opening: String = "") {
			statements += "let step\(step + 1) = \(opening)step\(step)\(way); "
			step += 1
			type = next
			meetLamp()
		}

		private mutating func meetLamp() {
			if draw.makes(type) != .no {
				nearestLamp = "step\(step).lamp"
			}
		}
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
