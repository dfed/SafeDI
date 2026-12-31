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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of two library types that open each other through the places that a feature
/// fills, where a value is made on some ways round and a `Sendable` builder stands on one of them: the shape of an error that stopped
/// apps in which every round has the value at hand.
///
/// `Music`'s library type `MusicScreen` holds the tabs `SongsTab` and `PartyTab`, and `Radio`'s library type `RadioScreen` holds
/// `StationsTab` and `LiveTab`. Each tab holds a place: `PlayActions` fills those of the music and opens the `PlayerScreen`, which holds
/// the `RadioScreen`, and `TuneActions` fills those of the radio and opens the `MusicScreen` again. One of the two actions holds a place
/// of its own, `upNext`, which `App`'s `QueueLine` fills. `QueueLine` receives the `Queue`, which any of the tabs, the `PlayerScreen` and
/// the `Root` may make. Every type's name starts with `W<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// SafeDI may refuse a graph in which some round loses the nearest `Queue`, but never build one that reads another `Queue` or none.
/// What the probe reads: whether each `QueueLine` holds the nearest `Queue` on every way through `stepsOfProbe` screens.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, of each tab's `Queue` and place, of the `PlayerScreen`'s `Queue` and `RadioScreen`, and of the tabs.
/// - Who makes a `Queue`: each of the six makers is drawn by itself.
/// - How a screen holds each tab, and the `PlayerScreen` the `RadioScreen`: by value, plain builder or `Sendable` builder.
/// - Which action holds the place that reads the `Queue`: both are drawn, as a value or behind a builder.
/// - Whether the `Queue` is received only if available: drawn. A required one needs the `Root` to make one, or every way to.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - `PlayActions` holds the `PlayerScreen` only behind a builder: held as a value the loop would never end.
/// - A lazy value: the wrapper that isn't `Sendable` is refused inside a `@Sendable` function with an error of its own.
/// - A mock: `mock()` takes a library type's places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerQueueOfEveryRoundDraw {
	/// "Queues" in ASCII.
	static let randomSeedMask: UInt64 = 0x517565756573

	/// How a type holds another one.
	enum Holding: CaseIterable {
		case value
		case builder
		case sendableBuilder

		func type(of name: String) -> String {
			switch self {
			case .value: name
			case .builder: "Instantiator<\(name)>"
			case .sendableBuilder: "SendableInstantiator<\(name)>"
			}
		}

		/// What a probe writes after the property to reach the object.
		var access: String {
			switch self {
			case .value: ""
			case .builder, .sendableBuilder: ".instantiate()"
			}
		}
	}

	/// The types that may make a `Queue`.
	enum Maker: String, CaseIterable {
		case songsTab
		case partyTab
		case stationsTab
		case liveTab
		case playerScreen
		case root
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let makers: Set<Maker>
		/// How each tab is held by its screen.
		let tabs: [Maker: Holding]
		let radioScreenOfPlayerScreen: Holding
		let musicScreenOfTuneActions: Holding
		let playActionsHoldUpNext: Bool
		let holdsUpNextInBuilder: Bool
		let receivesOnlyIfAvailable: Bool
		let makersDeclareQueueFirst: Bool
		let screensDeclareQuietTabFirst: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"W\(seed)_"
		}
	}

	/// How many screens a probe opens one inside the other: two whole rounds and the start of a third.
	static let stepsOfProbe = 5

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let receivesOnlyIfAvailable = random.percentChance(50)
		var makers = Set<Maker>()
		for maker in Maker.allCases where random.percentChance(maker == .playerScreen || maker == .liveTab ? 80 : 50) {
			makers.insert(maker)
		}
		if !receivesOnlyIfAvailable {
			makers.insert(.root)
		}
		var tabs = [Maker: Holding]()
		for tab in [Maker.songsTab, .partyTab, .stationsTab] {
			tabs[tab] = random.element(of: [.value, .builder])
		}
		// The error needs a `Sendable` builder on one way.
		tabs[.liveTab] = random.element(of: Holding.allCases + [.sendableBuilder, .sendableBuilder])
		return Draw(
			seed: seed,
			makers: makers,
			tabs: tabs,
			radioScreenOfPlayerScreen: random.element(of: [.value, .builder]),
			musicScreenOfTuneActions: random.element(of: Holding.allCases),
			playActionsHoldUpNext: random.percentChance(50),
			holdsUpNextInBuilder: random.percentChance(30),
			receivesOnlyIfAvailable: receivesOnlyIfAvailable,
			makersDeclareQueueFirst: random.percentChance(50),
			screensDeclareQuietTabFirst: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "queue of every round seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: [probePath(of: draw)])
	}

	/// The modules of `draw`: `Music`, `Radio`, `Listening` above both and `App` above all, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let seam = "@Instantiable(generateDependencyTree: true)"
		func instantiated(_ label: String, _ holding: Holding, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: holding.type(of: "\(prefix)\(type)"))
		}
		func place(_ label: String, _ protocolName: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: "any \(prefix)\(protocolName)")
		}
		func filling(_ protocolName: String) -> String {
			"@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(protocolName)).self])"
		}
		/// `member` with a `Queue` beside it, if `maker` makes one.
		func members(of maker: Maker, holding member: Member) -> [Member] {
			let queue = instantiated("queue", .value, "Queue")
			return draw.makers.contains(maker) ? (draw.makersDeclareQueueFirst ? [queue, member] : [member, queue]) : [member]
		}
		func screen(_ name: String, tabs: [(Maker, String)]) -> String {
			let members = tabs.map { instantiated($0.rawValue, draw.tabs[$0] ?? .value, $1) }
			return declaration(of: "\(prefix)\(name)", macro: seam, members: draw.screensDeclareQuietTabFirst ? members : members.reversed())
		}
		let upNext = Member(
			attribute: draw.holdsUpNextInBuilder ? "@Instantiated(fulfilledByType: \"\(prefix)QueueLine\")" : "@Instantiated",
			label: "upNext",
			type: draw.holdsUpNextInBuilder ? "ErasedInstantiator<(), any \(prefix)UpNext>" : "any \(prefix)UpNext",
		)
		let music = [
			"import SafeDI\n",
			"public protocol \(prefix)SongActions: Sendable {}\n",
			declaration(of: "\(prefix)Queue"),
			declaration(of: "\(prefix)SongsTab", members: members(of: .songsTab, holding: place("actions", "SongActions"))),
			declaration(of: "\(prefix)PartyTab", members: members(of: .partyTab, holding: place("actions", "SongActions"))),
			screen("MusicScreen", tabs: [(.songsTab, "SongsTab"), (.partyTab, "PartyTab")]),
		]
		let radio = [
			"import Music\nimport SafeDI\n",
			"public protocol \(prefix)StationActions: Sendable {}\n",
			declaration(of: "\(prefix)StationsTab", members: members(of: .stationsTab, holding: place("actions", "StationActions"))),
			declaration(of: "\(prefix)LiveTab", members: members(of: .liveTab, holding: place("actions", "StationActions"))),
			screen("RadioScreen", tabs: [(.stationsTab, "StationsTab"), (.liveTab, "LiveTab")]),
		]
		let listening = [
			"import Music\nimport Radio\nimport SafeDI\n",
			"public protocol \(prefix)UpNext: Sendable {}\n",
			declaration(of: "\(prefix)PlayActions", macro: filling("SongActions"), conformances: ", \(prefix)SongActions", members: [instantiated("playerScreen", .builder, "PlayerScreen")] + (draw.playActionsHoldUpNext ? [upNext] : [])),
			declaration(of: "\(prefix)PlayerScreen", members: members(of: .playerScreen, holding: instantiated("radioScreen", draw.radioScreenOfPlayerScreen, "RadioScreen"))),
			declaration(of: "\(prefix)TuneActions", macro: filling("StationActions"), conformances: ", \(prefix)StationActions", members: [instantiated("musicScreen", draw.musicScreenOfTuneActions, "MusicScreen")] + (draw.playActionsHoldUpNext ? [] : [upNext])),
			declaration(of: "\(prefix)MusicFeature", macro: seam, members: [instantiated("musicScreen", .value, "MusicScreen")]),
		]
		let app = [
			"import Listening\nimport Music\nimport Radio\nimport SafeDI\n",
			declaration(of: "\(prefix)QueueLine", macro: filling("UpNext"), conformances: ", \(prefix)UpNext", members: [
				Member(attribute: draw.receivesOnlyIfAvailable ? "@Received(onlyIfAvailable: true)" : "@Received", label: "queue", type: "\(prefix)Queue\(draw.receivesOnlyIfAvailable ? "?" : "")"),
			]),
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: members(of: .root, holding: instantiated("feature", .value, "MusicFeature"))),
		]
		return [
			ModuleFixture(name: "Music", packageName: "musicpackage", swiftFileContentByFilePath: ["Music.swift": music.joined(separator: "\n")]),
			ModuleFixture(name: "Radio", packageName: "radiopackage", swiftFileContentByFilePath: ["Radio.swift": radio.joined(separator: "\n")], dependencies: ["Music"]),
			ModuleFixture(name: "Listening", packageName: "listeningpackage", swiftFileContentByFilePath: ["Listening.swift": listening.joined(separator: "\n")], dependencies: ["Music", "Radio"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Music", "Radio", "Listening"]),
		]
	}

	/// The probe of `draw`'s graph: the way to the first `QueueLine` that holds another `Queue` than the nearest one, if there is one.
	static func probePath(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
		let prefix = draw.typePrefix
		func queue(of maker: Maker, _ name: String) -> String {
			draw.makers.contains(maker) ? "\(name).queue" : "queue"
		}
		func tab(_ maker: Maker, holding actions: String) -> String {
			"{ let tab = screen.\(maker.rawValue)\((draw.tabs[maker] ?? .value).access); return \(actions)(tab.actions, \(queue(of: maker, "tab")), way + \".\(maker.rawValue)\", steps) }()"
		}
		let line = "line(actions.upNext\(draw.holdsUpNextInBuilder ? ".instantiate()" : ""), queue, way)"
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "queues",
			expression: """
			{ (root: \(prefix)Root) -> String in \
			func line(_ upNext: any \(prefix)UpNext, _ queue: \(prefix)Queue?, _ way: String) -> String? { guard let line = upNext as? \(prefix)QueueLine else { return way + " holds no line" }; let held: \(prefix)Queue? = line.queue; return held === queue ? nil : way + (held == nil ? " holds none" : " holds another") }; \
			func music(_ screen: \(prefix)MusicScreen, _ queue: \(prefix)Queue?, _ way: String, _ steps: Int) -> String? { \(tab(.songsTab, holding: "play")) ?? \(tab(.partyTab, holding: "play")) }; \
			func radio(_ screen: \(prefix)RadioScreen, _ queue: \(prefix)Queue?, _ way: String, _ steps: Int) -> String? { \(tab(.stationsTab, holding: "tune")) ?? \(tab(.liveTab, holding: "tune")) }; \
			func play(_ filled: any \(prefix)SongActions, _ queue: \(prefix)Queue?, _ way: String, _ steps: Int) -> String? { let actions = filled as! \(prefix)PlayActions; if let wrong = \(draw.playActionsHoldUpNext ? line : "nil as String?") { return wrong }; guard steps > 0 else { return nil }; let player = actions.playerScreen.instantiate(); return radio(player.radioScreen\(draw.radioScreenOfPlayerScreen.access), \(queue(of: .playerScreen, "player")), way + ".player", steps - 1) }; \
			func tune(_ filled: any \(prefix)StationActions, _ queue: \(prefix)Queue?, _ way: String, _ steps: Int) -> String? { let actions = filled as! \(prefix)TuneActions; if let wrong = \(draw.playActionsHoldUpNext ? "nil as String?" : line) { return wrong }; guard steps > 0 else { return nil }; return music(actions.musicScreen\(draw.musicScreenOfTuneActions.access), queue, way + ".music", steps - 1) }; \
			return music(root.feature.musicScreen, \(draw.makers.contains(.root) ? "root.queue" : "nil"), "music", \(stepsOfProbe)) ?? "the nearest everywhere" }(\(prefix)Root())
			""",
			expected: "the nearest everywhere",
		)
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
