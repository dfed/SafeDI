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
/// A draw from the template (`GraphFuzzerTemplateDraw`) of features that open each other in a ring with shortcuts, each in a module
/// that sees none of the others, where one feature has a place that the app fills. The module that joins the features is the first
/// that sees a loop, and there SafeDI 2.4.6 refused most of these graphs.
///
/// `Base` declares a protocol per feature, `Window`, `Lamp` and the seam `Lodge`, which opens the features that the ring is entered
/// at. Each `Feature<n>` is a seam of a module of its own and opens the next one through an erased instantiator, the last opens the
/// first, and drawn shortcuts open further ones, the feature itself included. One feature has the optional place `window`. `Joined`,
/// which sees every feature’s module, declares the seam `Upper`, which holds the lodge. `App` declares `Pane`, which fills the window
/// and reads `lamp` if it’s available, and `Root`, which makes a `Lamp`. Every type’s name starts with `M<seed>_`, so that the
/// comparator compiles many seeds’ graphs into one batch.
///
/// What the probe reads: walked from each entrance for three rounds of the ring, taking the ways out of a feature by turns, whether
/// the `window` is filled each time, and whether its `Pane` holds the `Lamp` that the nearest feature above made, itself included,
/// or `Root`’s where none did.
///
/// The axes of the shape matrix the draw draws:
/// - How many features the ring has: three to ten. SafeDI once judged only loops of up to eight types.
/// - How many shortcuts there are: none to three, each from any feature to any.
/// - Which features the ring is entered at: one to all of them. SafeDI once judged only loops entered at up to four types.
/// - What each feature does with `lamp`: nothing, receives it if it’s available, or makes one.
/// - Which feature has the window: drawn.
/// - Which steps lead through a `Sendable` builder: drawn, one in eight.
/// - Declaration order and integration: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A required window: SafeDI names it wherever a round can’t fill it, so it can’t be missing without a word.
/// - Features that see each other or share a module, and values that features are forwarded: `GraphFuzzerScreensInRingOfModulesDraw`
///   draws them.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerRingWithShortcutsDraw {
	/// "Shortcut" in ASCII.
	static let randomSeedMask: UInt64 = 0x53686F7274637574

	/// What a feature does with `lamp`.
	enum Lamp: CaseIterable {
		case unread
		case receivedIfAvailable
		case made
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The features that each feature opens, sorted.
		let featuresOpened: [[Int]]
		let entrances: [Int]
		let lamps: [Lamp]
		let featureWithWindow: Int
		/// The steps that lead through a `Sendable` builder, each as the opening feature and the opened one.
		let sendableSteps: Set<[Int]>
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let features = Array(0..<random.element(of: Array(3...10)))
		var featuresOpened = features.map { Set([($0 + 1) % features.count]) }
		for _ in 0..<random.element(of: [0, 1, 1, 2, 3]) {
			let opening = random.element(of: features)
			featuresOpened[opening].insert(random.element(of: features))
		}
		let entranceCount = random.element(of: Array(1...features.count))
		var entrances = Set<Int>()
		while entrances.count < entranceCount {
			entrances.insert(random.element(of: features))
		}
		let featureWithWindow = random.element(of: features)
		let lamps = features.map { feature in
			feature == featureWithWindow
				? random.element(of: [Lamp.receivedIfAvailable, .receivedIfAvailable, .unread])
				: random.element(of: [Lamp.unread, .unread, .unread, .receivedIfAvailable, .made])
		}
		var sendableSteps = Set<[Int]>()
		for feature in features {
			for opened in featuresOpened[feature].sorted() where random.percentChance(12) {
				sendableSteps.insert([feature, opened])
			}
		}
		return Draw(
			seed: seed,
			featuresOpened: featuresOpened.map { $0.sorted() },
			entrances: entrances.sorted(),
			lamps: lamps,
			featureWithWindow: featureWithWindow,
			sendableSteps: sendableSteps,
			isReversed: random.percentChance(50),
			integration: random.percentChance(60) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "ring with shortcuts seed \(draw.seed)",
			modules: modules(of: draw),
			integration: draw.integration,
			probePaths: probePaths(of: draw),
		)
	}

	/// The modules of `draw`, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = "M\(draw.seed)_"
		func declaration(of type: String, arguments: [String] = [], conformance: String? = nil, _ members: [Member] = []) -> String {
			let ordered = draw.isReversed ? members.reversed() : members
			return """
			@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
			public final class \(prefix)\(type): Instantiable\(conformance.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
			    public init(\(ordered.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(ordered.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(ordered.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func opening(_ feature: Int, isSendable: Bool) -> Member {
			Member(
				attribute: "@Instantiated(fulfilledByType: \"\(prefix)Feature\(feature)\")",
				label: "door\(feature)",
				type: "\(isSendable ? "SendableErasedInstantiator" : "ErasedInstantiator")<(), any \(prefix)Screen\(feature)>",
			)
		}
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		let lampIfAvailable = Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?")
		let lamp = Member(attribute: "@Instantiated", label: "lamp", type: "\(prefix)Lamp")
		let features = Array(draw.featuresOpened.indices)
		let featureModules = features.map { "Module\($0)" }
		return [
			module("Base", (features.map { "Screen\($0)" } + ["Window"]).map { "public protocol \(prefix)\($0): AnyObject, Sendable {}\n" } + [
				declaration(of: "Lamp"),
				declaration(of: "Lodge", arguments: ["generateDependencyTree: true"], draw.entrances.map { opening($0, isSendable: false) }),
			], dependencies: []),
		] + features.map { feature in
			let lampMembers: [Member] = switch draw.lamps[feature] {
			case .unread: []
			case .receivedIfAvailable: [lampIfAvailable]
			case .made: [lamp]
			}
			let window = Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Window)?")
			return module(featureModules[feature], [
				declaration(
					of: "Feature\(feature)",
					arguments: ["generateDependencyTree: true", "fulfillingAdditionalTypes: [(any \(prefix)Screen\(feature)).self]"],
					conformance: "Screen\(feature)",
					lampMembers + (feature == draw.featureWithWindow ? [window] : []) + draw.featuresOpened[feature].map { opening($0, isSendable: draw.sendableSteps.contains([feature, $0])) },
				),
			], dependencies: ["Base"])
		} + [
			module("Joined", [
				declaration(of: "Upper", arguments: ["generateDependencyTree: true"], [Member(attribute: "@Instantiated", label: "lodge", type: "\(prefix)Lodge")]),
			], dependencies: ["Base"] + featureModules),
			module("App", [
				declaration(of: "Pane", arguments: ["fulfillingAdditionalTypes: [(any \(prefix)Window).self]"], conformance: "Window", [lampIfAvailable]),
				declaration(of: "Root", arguments: ["isRoot: true"], [lamp, Member(attribute: "@Instantiated", label: "upper", type: "\(prefix)Upper")]),
			], dependencies: ["Base"] + featureModules + ["Joined"]),
		]
	}

	/// The probe of `draw`’s graph. It names the first step of a walk whose window is missing or holds another lamp.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = "M\(draw.seed)_"
		return draw.entrances.map { entrance in
			var opener = "root.upper.lodge"
			var feature = entrance
			var nearestLamp = "root.lamp"
			var visitCounts = [Int](repeating: 0, count: draw.featuresOpened.count)
			var statements = [String]()
			for step in 0..<(draw.featuresOpened.count * 3) {
				statements.append("let screen\(step) = \(opener).door\(feature).instantiate() as! \(prefix)Feature\(feature)")
				opener = "screen\(step)"
				if draw.lamps[feature] == .made {
					nearestLamp = "screen\(step).lamp"
				}
				if feature == draw.featureWithWindow {
					statements.append("read(\"\(step)\", screen\(step).window, \(nearestLamp))")
				}
				let ways = draw.featuresOpened[feature]
				let way = ways[visitCounts[feature] % ways.count]
				visitCounts[feature] += 1
				feature = way
			}
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "the windows from entrance \(entrance)",
				expression: "{ (root: \(prefix)Root) -> String in "
					+ "var wrong = [String](); "
					+ "func read(_ step: String, _ window: (any \(prefix)Window)?, _ lamp: \(prefix)Lamp?) { guard let pane = window as? \(prefix)Pane else { wrong.append(\"no window at \\(step)\"); return }; if pane.lamp !== lamp { wrong.append(\"another lamp at \\(step)\") } }; "
					+ statements.joined(separator: "; ")
					+ "; return wrong.first ?? \"every window\" }(\(prefix)Root())",
				expected: "every window",
			)
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
