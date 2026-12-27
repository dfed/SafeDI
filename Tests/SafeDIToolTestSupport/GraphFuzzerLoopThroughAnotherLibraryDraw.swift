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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type’s loop that comes back through another module’s
/// library type, the shape of a fault where SafeDI refused an app that the release before it built, and of one where it handed
/// the first round’s level on and gave later rounds the first round’s value.
///
/// `Middle`’s seam `House` builds a `Room` or a `Passage`. A `Room` holds `Feature`’s seam `Door`, whose place `hall` a
/// `Passage` fills, and a `Passage` builds a `Room` again, through up to two `Cellar`s. `App`’s `Pane` fills the place `window`
/// of every `Room`, and of every `Passage` where it has one, and may receive `lamp`, which `House` or the app’s root makes above
/// the loop. Every type’s name starts with `S<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether the pane of a room or a passage holds the lamp that this one stands beneath, or, where it
/// receives none, whether there is a window, in four rounds. Where the `Room` holds the door in a `Sendable` wrapper, the app has
/// no type for the window, which is `nil` in every round.
///
/// The axes of the shape matrix the draw draws:
/// - Where the loop begins: drawn (`beginsAtPassage`).
/// - What makes a lamp beside `House`: drawn (`MakerOfLamp`), nothing, a type of the loop or what `Door` forwards.
/// - What makes the lamp above the loop: drawn (`rootMakesLamp`), `House`, whose level then holds it, or the app’s root.
/// - Whether the pane reads the lamp: drawn (`paneReadsLamp`) where each round can be handed its lamp.
/// - What holds a window: a `Room` one or two (`roomHoldsSkylight`), and a `Passage` one or none (`passageHoldsWindow`).
/// - How a `Room` holds the door: drawn (`doorIsSendable`), an `Instantiator` or its `Sendable` twin, since SafeDI refuses a
///   loop without a builder.
/// - How the place is held: drawn (`WindowForm`).
/// - Whether the place is built only if available: drawn (`windowIsOnlyIfAvailable`).
/// - Declaration order: drawn, each type’s properties as listed or in reverse.
/// - Integrations: both are drawn.
/// - A type under two parents, only one of which provides the label: a `Room`, or a `Passage` where the loop begins there,
///   which `House` builds and the way round builds again, with a lamp made on that way or without one.
///
/// Cells not drawn, each with its reason:
/// - A pane that reads a lamp which a later round of its window would be handed from the round before: SafeDI refuses it, which
///   `SafeDIToolLibraryLoopThroughAnotherLibraryTests` tests.
/// - A window that a `Sendable` door leads to and the app fills: `SafeDIToolGraphFuzzerLoopThroughAnotherLibraryDrawTests` tests
///   it on each such seed (`fillingWindowBehindSendableDoor`), refused or with every window (`losesLampBehindSendableDoor`).
/// - A loop that `House` opens directly and through another type: the same tests judge it on each seed that can hold it
///   (`openingLoopOnTwoWays`), as its later rounds stand behind two doors.
/// - A required window that a `Sendable` door leads to, or one in a `Passage` there: SafeDI refuses it, which
///   `SafeDIToolLibraryLoopBehindSendableBuilderTests` tests.
/// - Spellings of the value’s type: the libraries hand it on under the label and the type that they declare themselves.
/// - A mock: it builds the library’s types itself and hands their places nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLoopThroughAnotherLibraryDraw {
	/// "LoopLibr" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6F6F704C696272

	/// The type besides `House` or the root that makes a `Lamp`.
	enum MakerOfLamp: CaseIterable, Equatable {
		case nobody
		case room
		case passage
		case cellar
		/// `Door` forwards one.
		case door
	}

	/// How a `Room` holds its `Window`.
	enum WindowForm: CaseIterable, Equatable {
		case value
		case lazy
		case instantiator
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let beginsAtPassage: Bool
		let makerOfLamp: MakerOfLamp
		let windowForm: WindowForm
		let windowIsOnlyIfAvailable: Bool
		/// How many types stand between a `Passage` and its `Room`.
		let cellars: Int
		/// Whether a `Room` holds the door in a `SendableInstantiator`, whose function can’t capture the level of the window.
		let doorIsSendable: Bool
		/// Whether the app’s `Pane` fulfills `Window`.
		fileprivate(set) var paneFillsWindow: Bool
		/// Whether the root makes the lamp above the loop, not `House`: the level that `House` is handed holds none then.
		let rootMakesLamp: Bool
		fileprivate(set) var paneReadsLamp: Bool
		/// Whether a `Passage` holds a window too.
		fileprivate(set) var passageHoldsWindow: Bool
		/// Whether `House` opens the loop at a `Room` both directly and through a `Hatch`, and the way round builds a `Room` through
		/// an `Instantiator`, with a `Sendable` door in each `Passage` beside it.
		fileprivate(set) var opensOnTwoWays = false
		/// Whether a `Room` holds a second window.
		let roomHoldsSkylight: Bool
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// The draw with a pane that reads the lamp, where each later round’s window would be handed the one from above the
		/// loop, not the one that the way round makes anew: SafeDI has to refuse it. `nil` where no round’s window would be handed an earlier lamp, as
		/// where the loop begins at a `Passage` with a window: `Door`’s place then leads to a level of its own in each round.
		var readingEarlierLamp: Draw? {
			guard !doorIsSendable, !(beginsAtPassage && passageHoldsWindow), !GraphFuzzerLoopThroughAnotherLibraryDraw.handsEveryRoundItsLamp(makerOfLamp, beginsAtPassage: beginsAtPassage) else { return nil }
			var draw = self
			draw.paneReadsLamp = true
			return draw
		}

		/// The draw with a pane that fills the window behind a `Sendable` door, whose function can’t capture the level that leads
		/// to the next round’s window and makes it anew. `nil` where the door isn’t `Sendable`.
		var fillingWindowBehindSendableDoor: Draw? {
			guard doorIsSendable else { return nil }
			var draw = self
			draw.paneFillsWindow = true
			return draw
		}

		/// The draw with a `House` that opens the loop on two ways, and with a window in each `Passage` that is built only if
		/// available. Each way needs a level that isn’t `Sendable`; without one the window of its first round is `nil`. The pane
		/// reads no lamp. `nil` where the drawn door is `Sendable` or the loop begins at a `Passage`.
		var openingLoopOnTwoWays: Draw? {
			guard !doorIsSendable, !beginsAtPassage else { return nil }
			var draw = self
			draw.opensOnTwoWays = true
			draw.passageHoldsWindow = true
			draw.paneReadsLamp = false
			return draw
		}

		/// Whether SafeDI has to refuse `fillingWindowBehindSendableDoor`: its pane reads a lamp, and the level made anew for a
		/// later round holds none, as `House` makes it outside the door’s function or the way round makes it after the level.
		var losesLampBehindSendableDoor: Bool {
			doorIsSendable && paneReadsLamp && (makerOfLamp == .nobody && !rootMakesLamp || !GraphFuzzerLoopThroughAnotherLibraryDraw.handsEveryRoundItsLamp(makerOfLamp, beginsAtPassage: beginsAtPassage))
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let beginsAtPassage = random.percentChance(50)
		let makerOfLamp = random.element(of: MakerOfLamp.allCases)
		let handsEveryRoundItsLamp = Self.handsEveryRoundItsLamp(makerOfLamp, beginsAtPassage: beginsAtPassage)
		// Only a value is instantiated only if available, so half the windows are values.
		let drawnWindowForm = random.percentChance(50) ? .value : random.element(of: WindowForm.allCases)
		let windowIsOnlyIfAvailable = random.percentChance(60)
		let cellars = random.element(of: [0, 1, 2])
		let isReversed = random.percentChance(50)
		let integration: MultiModuleIntegration = random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin
		let doorIsSendable = random.percentChance(20)
		let rootMakesLamp = random.percentChance(50)
		// A `Sendable` door leaves the later rounds no window that could be handed an earlier lamp.
		let paneReadsLamp = random.percentChance(70) && (handsEveryRoundItsLamp || doorIsSendable)
		let passageHoldsWindow = random.percentChance(40) && !doorIsSendable && (!paneReadsLamp || makerOfLamp == .nobody || makerOfLamp == .passage)
		let roomHoldsSkylight = random.percentChance(30)
		let windowForm = doorIsSendable ? .value : drawnWindowForm
		return Draw(
			seed: seed,
			beginsAtPassage: beginsAtPassage,
			makerOfLamp: makerOfLamp,
			windowForm: windowForm,
			windowIsOnlyIfAvailable: (windowIsOnlyIfAvailable && windowForm == .value) || doorIsSendable,
			cellars: makerOfLamp == .cellar ? max(1, cellars) : cellars,
			doorIsSendable: doorIsSendable,
			paneFillsWindow: !doorIsSendable,
			rootMakesLamp: rootMakesLamp,
			paneReadsLamp: paneReadsLamp,
			passageHoldsWindow: passageHoldsWindow,
			roomHoldsSkylight: roomHoldsSkylight,
			isReversed: isReversed,
			integration: integration,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "loop through another library seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Feature`, `Middle` and `App`, each above those before it and in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		let lamp = instantiated("lamp", "\(prefix)Lamp")
		func lamps(madeBy maker: MakerOfLamp) -> [Member] {
			draw.makerOfLamp == maker ? [lamp] : []
		}
		let anyWindow = "any \(prefix)Window"
		func window(_ label: String) -> Member {
			switch draw.windowForm {
			case .value:
				draw.windowIsOnlyIfAvailable
					? Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: label, type: "(\(anyWindow))?")
					: instantiated(label, anyWindow)
			case .lazy:
				instantiated(label, "LazilyInstantiated<\(anyWindow)>")
			case .instantiator:
				Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Pane\")", label: label, type: "ErasedInstantiator<(), \(anyWindow)>")
			}
		}
		let door = instantiated("door", "\(draw.doorIsSendable ? "Sendable" : "")Instantiator<\(prefix)Door>")
		let room = instantiated("room", "\(prefix)Room")
		let roomOfRound = draw.opensOnTwoWays ? instantiated("room", "Instantiator<\(prefix)Room>") : room
		func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", members: [Member] = []) -> String {
			Self.declaration(of: prefix + type, macro: macro, conformances: conformances, members: draw.isReversed ? members.reversed() : members)
		}
		func nextCellar(after index: Int) -> Member {
			index == draw.cellars ? roomOfRound : instantiated("cellar\(index)", "\(prefix)Cellar\(index)")
		}
		// The `Sendable` door leads to no required window (`SafeDIToolLibraryLoopBehindSendableBuilderTests`).
		let windowsOfPassage = if draw.opensOnTwoWays {
			[Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(\(anyWindow))?")]
		} else {
			draw.passageHoldsWindow ? [window("window")] : []
		}
		let feature = [
			"import SafeDI\n",
			"public protocol \(prefix)Hall: Sendable {}\n",
			declaration(of: "Lamp"),
			declaration(
				of: "Door",
				macro: "@Instantiable(generateDependencyTree: true)",
				members: (draw.makerOfLamp == .door ? [Member(attribute: "@Forwarded", label: "lamp", type: "\(prefix)Lamp")] : []) + [instantiated("hall", "any \(prefix)Hall")],
			),
		]
		let middle = [
			"import Feature\nimport SafeDI\n",
			"public protocol \(prefix)Window: Sendable {}\n",
			declaration(of: "Passage", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Hall).self])", conformances: ", \(prefix)Hall", members: lamps(madeBy: .passage) + windowsOfPassage + [nextCellar(after: 0)] + (draw.opensOnTwoWays ? [instantiated("sendableDoor", "SendableInstantiator<\(prefix)Door>")] : [])),
			declaration(of: "Room", members: lamps(madeBy: .room) + [door, window("window")] + (draw.roomHoldsSkylight ? [window("skylight")] : [])),
			declaration(of: "House", macro: "@Instantiable(generateDependencyTree: true)", members: (draw.rootMakesLamp ? [] : [lamp]) + [draw.beginsAtPassage ? instantiated("passage", "\(prefix)Passage") : room] + (draw.opensOnTwoWays ? [instantiated("hatch", "\(prefix)Hatch")] : [])),
		] + (draw.opensOnTwoWays ? [declaration(of: "Hatch", members: [room])] : []) + (0..<draw.cellars).map { index in
			declaration(of: "Cellar\(index)", members: (index == 0 ? lamps(madeBy: .cellar) : []) + [nextCellar(after: index + 1)])
		}
		let app = [
			"import Feature\nimport Middle\nimport SafeDI\n",
			declaration(
				of: "Pane",
				macro: draw.paneFillsWindow ? "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Window).self])" : "@Instantiable",
				conformances: ", \(prefix)Window",
				members: draw.paneReadsLamp ? [Member(attribute: "@Received", label: "lamp", type: "\(prefix)Lamp")] : [],
			),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", members: (draw.rootMakesLamp ? [lamp] : []) + [instantiated("house", "\(prefix)House")]),
		]
		return [("Feature", feature), ("Middle", middle), ("App", app)].enumerated().map { index, module in
			ModuleFixture(
				name: module.0,
				packageName: "\(module.0.lowercased())package",
				swiftFileContentByFilePath: ["\(module.0).swift": module.1.joined(separator: "\n")],
				dependencies: Array(["Feature", "Middle"].prefix(index)),
			)
		}
	}

	/// The probes of `draw`’s graph: whether the pane of each window of the first four rounds holds the lamp that its holder
	/// stands beneath, or, where it receives none, whether the window is there.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let roomOfPassage = "passage!" + (0..<draw.cellars).map { ".cellar\($0)" }.joined() + (draw.opensOnTwoWays ? ".room.instantiate()" : ".room")
		let lampAboveLoop = draw.rootMakesLamp ? "root.lamp" : "root.house.lamp"
		let lampOfRound = switch draw.makerOfLamp {
		case .nobody: lampAboveLoop
		case .room: "room.lamp"
		case .passage: "passage!.lamp"
		case .cellar: "passage!.cellar0.lamp"
		case .door: "forwarded"
		}
		let lampOfFirstRound = switch draw.makerOfLamp {
		case .nobody, .door: lampAboveLoop
		case .room: "room.lamp"
		case .passage, .cellar: draw.beginsAtPassage ? lampOfRound : lampAboveLoop
		}
		let openedDoor = draw.makerOfLamp == .door ? "room.door.instantiate(forwarded)" : "room.door.instantiate()"
		let openedWindow = switch draw.windowForm {
		case .value: ""
		case .lazy: ".instance"
		case .instantiator: ".instantiate()"
		}
		let waysIn = [(name: "", passage: draw.beginsAtPassage ? "root.house.passage" : "nil", room: draw.beginsAtPassage ? roomOfPassage : "root.house.room")]
			+ (draw.opensOnTwoWays ? [(name: " through the hatch", passage: "nil", room: "root.house.hatch.room")] : [])
		let nextRoom = "\(draw.makerOfLamp == .door ? "let forwarded = \(prefix)Lamp(); " : "")passage = (\(openedDoor).hall as! \(prefix)Passage); room = \(roomOfPassage); lamp = \(lampOfRound)"
		let readLamp = draw.paneReadsLamp ? "window.lamp === lamp ? \"its own lamp\" : \"another lamp\"" : "[window].isEmpty || lamp !== lamp ? \"no window\" : \"a window\""
		let windows = [("room", "window")] + (draw.roomHoldsSkylight ? [("room", "skylight")] : []) + (draw.passageHoldsWindow ? [("passage", "window")] : [])
		return waysIn.flatMap { wayIn in
			["first", "second", "third", "fourth"].enumerated().flatMap { roundsBefore, round in
				windows
					.filter { holder, _ in holder == "room" || draw.beginsAtPassage || roundsBefore > 0 }
					.map { holder, label in
						// The window of a `Passage` is a value where the loop is opened on two ways.
						let window = holder == "passage" ? "passage!.\(label)\(draw.opensOnTwoWays ? "" : openedWindow)" : "room.\(label)\(openedWindow)"
						return GraphFuzzerTemplateDraw.ProbePath(
							name: "\(round) \(holder)’s \(label)\(wayIn.name)",
							expression: "{ (root: \(prefix)Root) -> String in var passage: \(prefix)Passage? = \(wayIn.passage); var room = \(wayIn.room); var lamp = \(lampOfFirstRound); for _ in 0..<\(roundsBefore) { \(nextRoom) }; _ = passage; guard let window = Optional(\(window)) as? \(prefix)Pane else { return \"no window\" }; return \(readLamp) }(\(prefix)Root())",
							expected: draw.paneFillsWindow ? (draw.paneReadsLamp ? "its own lamp" : "a window") : "no window",
						)
					}
			}
		}
	}

	/// Whether a pane that reads the lamp is handed the one of its own round.
	private static func handsEveryRoundItsLamp(_ maker: MakerOfLamp, beginsAtPassage: Bool) -> Bool {
		switch maker {
		// The first `Room` stands beneath these lamps too, so the level that it takes asks for one, and each round gives its own.
		case .nobody, .room: true
		case .passage, .cellar: beginsAtPassage
		case .door: false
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
		public final class \(type): Instantiable\(conformances), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
