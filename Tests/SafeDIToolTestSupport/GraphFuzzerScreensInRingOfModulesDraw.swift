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
/// A draw from the template (`GraphFuzzerTemplateDraw`) of screens that open each other in a ring, where the module of a screen
/// isn’t told of the ones that lead the ring back to it. A place that such a screen leaves to the app is filled in every round,
/// by a type that reads a value a screen of the ring makes.
///
/// `Rooms` declares a protocol per screen, `Window` and `Lamp`. Each screen is a seam of a module that sees `Rooms`: the first
/// (`Foyer`) opens the second (`Landing`) through an erased instantiator, and so on, until the last opens the first again. Drawn,
/// two screens stand in one module, so that the ring comes back to that module at another of its types. Drawn screens have a
/// place `window`, and one makes a `Lamp`. `House`, a seam of `Rooms` or of `Tower`, opens `Foyer`, and `Tower`, which sees every
/// screen’s module, declares the seam `Street`, which holds the house. `App` declares `Pane`, which fills the windows, and `Root`.
/// Every type’s name starts with `M<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What the probe reads: whether each `window` of three rounds of the ring is filled, and whether its `Pane` holds the `Lamp`
/// that the nearest screen above made, itself included, or none where none did. Drawn, `Pane` also reads the value that one
/// screen is forwarded, which has to be that of the nearest such screen above.
///
/// The axes of the shape matrix the draw draws:
/// - How many screens the ring has: two to four.
/// - Which screens share a module: drawn, none or `Foyer` and one other.
/// - Whether a screen’s module sees the module of the screen that it opens and those that one sees, where that one is declared
///   before it: drawn.
/// - Whether `House` stands in the module beneath the ring or in the one above it: drawn.
/// - Which screens have a `window`, and whether it is optional: drawn, at least one.
/// - Which screen makes the `Lamp`: drawn, or none.
/// - Which screens are forwarded a value, and which one’s `Pane` reads, if any: both are drawn.
/// - The builders of the ring, all plain or all `Sendable`: drawn.
/// - Declaration order and integration: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - Plain and `Sendable` builders in one ring: SafeDI leaves some windows of such a ring out, as release 2.4.6 does.
/// - A `Lamp` that `Pane` requires: SafeDI refuses it in the first round of most rings, which has none.
/// - A lazy step: the module that declares it would have to see the type that it opens.
/// - One module: it is told of the whole ring.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerScreensInRingOfModulesDraw {
	/// "ModuRing" in ASCII.
	static let randomSeedMask: UInt64 = 0x4D6F647552696E67

	static let screenNames = ["Foyer", "Landing", "Parlor", "Study"]

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let screenCount: Int
		/// The screen that stands in `Foyer`’s module.
		let screenBesideFoyer: Int?
		let isNextModuleSeen: Bool
		/// Whether `House` stands in `Rooms`, which sees no screen.
		let isHouseBeneathRing: Bool
		let screensWithWindow: Set<Int>
		let isWindowOptional: Bool
		let screenWithLamp: Int?
		let screensWithForwardedValue: Set<Int>
		let areBuildersSendable: Bool
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// The screen whose forwarded value `Pane` receives if it’s available.
		let screenWithNumberRead: Int?

		/// The module of the screen at `index`, by the first screen it declares.
		func module(ofScreen index: Int) -> Int {
			index == screenBesideFoyer ? 0 : index
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let screenCount = random.element(of: [2, 3, 4])
		let screens = Array(0..<screenCount)
		let windows = screens.filter { _ in random.percentChance(30) }
		// Two screens in one module are no ring of modules.
		let screenBesideFoyer: Int? = screenCount > 2 && random.percentChance(50) ? random.element(of: Array(1..<screenCount)) : nil
		let isNextModuleSeen = random.percentChance(50)
		let isHouseBeneathRing = random.percentChance(50)
		let screensWithWindow = Set(windows.isEmpty ? [random.element(of: screens)] : windows)
		let isWindowOptional = random.percentChance(60)
		let screenWithLamp = random.percentChance(50) ? random.element(of: screens) : nil
		let screensWithForwardedValue = screens.filter { _ in random.percentChance(20) }
		return Draw(
			seed: seed,
			screenCount: screenCount,
			screenBesideFoyer: screenBesideFoyer,
			isNextModuleSeen: isNextModuleSeen,
			isHouseBeneathRing: isHouseBeneathRing,
			screensWithWindow: screensWithWindow,
			isWindowOptional: isWindowOptional,
			screenWithLamp: screenWithLamp,
			screensWithForwardedValue: Set(screensWithForwardedValue),
			areBuildersSendable: random.percentChance(30),
			isReversed: random.percentChance(50),
			integration: random.percentChance(60) ? .moduleInfo : .swiftPackagePlugin,
			screenWithNumberRead: !screensWithForwardedValue.isEmpty && random.percentChance(50) ? random.element(of: screensWithForwardedValue) : nil,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "screens in ring of modules seed \(draw.seed)",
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
		func opening(_ screen: Int) -> Member {
			let forwarded = draw.screensWithForwardedValue.contains(screen) ? "Int" : "()"
			return Member(
				attribute: "@Instantiated(fulfilledByType: \"\(prefix)\(screenNames[screen])\")",
				label: "next",
				type: "\(draw.areBuildersSendable ? "SendableErasedInstantiator" : "ErasedInstantiator")<\(forwarded), any \(prefix)\(screenNames[screen])Screen>",
			)
		}
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		let screens = Array(0..<draw.screenCount)
		let window = draw.isWindowOptional
			? Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Window)?")
			: Member(attribute: "@Instantiated", label: "window", type: "any \(prefix)Window")
		let wings = screens.filter { draw.module(ofScreen: $0) == $0 }
		// A module sees only ones that come before it here, and the last screen’s module leads the ring back to the first one’s.
		var wingsSeenByWing = [Int: Set<Int>]()
		let screenModules = wings.reversed().map { wing in
			let ownScreens = screens.filter { draw.module(ofScreen: $0) == wing }
			let wingsOpened = Set(ownScreens.map { draw.module(ofScreen: ($0 + 1) % draw.screenCount) }).filter { $0 > wing }
			// Swift needs every module that a module it imports sees.
			let wingsSeen = draw.isNextModuleSeen ? wingsOpened.reduce(into: wingsOpened) { $0.formUnion(wingsSeenByWing[$1, default: []]) } : []
			wingsSeenByWing[wing] = wingsSeen
			return module(
				"\(screenNames[wing])Wing",
				ownScreens.map { screen in
					var members = [opening((screen + 1) % draw.screenCount)]
					if draw.screensWithWindow.contains(screen) {
						members.append(window)
					}
					if draw.screenWithLamp == screen {
						members.append(Member(attribute: "@Instantiated", label: "lamp", type: "\(prefix)Lamp"))
					}
					if draw.screensWithForwardedValue.contains(screen) {
						members.append(Member(attribute: "@Forwarded", label: "number\(screen)", type: "Int"))
					}
					let existential = "\(screenNames[screen])Screen"
					return declaration(of: screenNames[screen], arguments: ["generateDependencyTree: true", "fulfillingAdditionalTypes: [(any \(prefix)\(existential)).self]"], conformance: existential, members)
				},
				dependencies: ["Rooms"] + wingsSeen.sorted().map { "\(screenNames[$0])Wing" },
			)
		}
		let house = [declaration(of: "House", arguments: ["generateDependencyTree: true"], [opening(0)])]
		return [
			module("Rooms", (screens.map { "\(screenNames[$0])Screen" } + ["Window"]).map { "public protocol \(prefix)\($0): AnyObject, Sendable {}\n" } + [declaration(of: "Lamp")] + (draw.isHouseBeneathRing ? house : []), dependencies: []),
		] + screenModules + [
			module("Tower", (draw.isHouseBeneathRing ? [] : house) + [declaration(of: "Street", arguments: ["generateDependencyTree: true"], [Member(attribute: "@Instantiated", label: "house", type: "\(prefix)House")])], dependencies: ["Rooms"] + wings.map { "\(screenNames[$0])Wing" }),
			module("App", [
				declaration(of: "Pane", arguments: ["fulfillingAdditionalTypes: [(any \(prefix)Window).self]"], conformance: "Window", [Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?")] + (draw.screenWithNumberRead.map { [Member(attribute: "@Received(onlyIfAvailable: true)", label: "number\($0)", type: "Int?")] } ?? [])),
				declaration(of: "Root", arguments: ["isRoot: true"], [Member(attribute: "@Instantiated", label: "street", type: "\(prefix)Street")]),
			], dependencies: ["Rooms"] + wings.map { "\(screenNames[$0])Wing" } + ["Tower"]),
		]
	}

	/// The probe of `draw`’s graph. It names the first screen of the walk whose window is missing or holds another lamp.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = "M\(draw.seed)_"
		var opener = "root.street.house"
		var nearestLamp = "nil"
		var nearestNumber = "nil"
		var statements = [String]()
		for step in 0..<(draw.screenCount * 3) {
			let screen = step % draw.screenCount
			statements.append("let screen\(step) = \(opener).next.instantiate(\(draw.screensWithForwardedValue.contains(screen) ? "\(step)" : "")) as! \(prefix)\(screenNames[screen])")
			opener = "screen\(step)"
			if draw.screenWithLamp == screen {
				nearestLamp = "screen\(step).lamp"
			}
			if draw.screenWithNumberRead == screen {
				nearestNumber = "\(step)"
			}
			if draw.screensWithWindow.contains(screen) {
				statements.append("read(\"\(step)\", screen\(step).window, \(nearestLamp), \(nearestNumber))")
			}
		}
		return [GraphFuzzerTemplateDraw.ProbePath(
			name: "the windows of every round",
			expression: "{ (root: \(prefix)Root) -> String in "
				+ "var wrong = [String](); "
				+ "func read(_ step: String, _ window: (any \(prefix)Window)?, _ lamp: \(prefix)Lamp?, _ number: Int?) { guard let pane = window as? \(prefix)Pane else { wrong.append(\"no window at \\(step)\"); return }; if pane.lamp !== lamp { wrong.append(\"another lamp at \\(step)\") }; if \(draw.screenWithNumberRead.map { "pane.number\($0)" } ?? "nil") != number { wrong.append(\"another number at \\(step)\") } }; "
				+ statements.joined(separator: "; ")
				+ "; return wrong.first ?? \"every window\" }(\(prefix)Root())",
			expected: "every window",
		)]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
