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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library’s loop that leads round to a place again and can’t hand it
/// the value that an app’s type reads there. SafeDI once built such an app with `nil` in place of the value, or of what stands
/// at the place, where it has to stop it.
///
/// The draw has three shapes (`Shape`), each on a loop through library types of `Porches`, whose places `Houses` fills:
/// - `builderReadByWhatItBuilds`: `Room` builds `Gate`s, `Gate` holds a `Shed`, and `Pole` at the `Shed`’s place builds `Room`s
///   again. `Pole` has the place `window`, whose `Pane` reads the very builder that led there.
/// - `levelNoRoundOpened`: `Yard` builds `Hatch`es, and `Loft` at the `Hatch`’s place builds `Door`s, at whose place `Passage`
///   makes a `lamp` and holds a `Yard` again. `Loft` has the place `window`, whose `Pane` reads the `lamp`.
/// - `valueMadeOnOneWay`: `Yard` builds `Chat`s, which make a `lamp`, and `News`, which don’t, and each builds a `Row`. `Pole` at the
///   `Row`’s place builds `Yard`s again and has the place `window`, whose `Pane` reads the `lamp`. The seeds from
///   `firstSeedOfOneWay` draw it, so that those before keep their graphs.
///
/// Every type’s name starts with `N<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// SafeDI may refuse a graph whose loop can’t hand the value on, but never build one that reads another or none. What each probe
/// reads: whether the `Pane` of a round holds the value nearest above it, or none where nothing above makes one.
///
/// The axes of the shape matrix the draw draws:
/// - What `House` opens the loop at: drawn, one type or two, and whether it makes the value too.
/// - How each type holds the next: drawn, by value and in plain and `Sendable` builders.
/// - Whether `Room` holds a `Shed` beside its `Gate`s, and `Loft` a `Hatch` beside its `Door`s: drawn.
/// - Whether plain or `Sendable` builders open and close the loop of `valueMadeOnOneWay`: drawn. Only plain ones alone hand the
///   `lamp` on.
/// - Declaration order: drawn, of every type that holds two or more.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A required read, or a required place: the generated code then lacks a value that Swift asks for, so no such app is silent.
/// - A `lamp` of `House` in `valueMadeOnOneWay` where `Yard` holds `Sendable` builders. SafeDI loses that `lamp` on the way that makes
///   none, as it does without a loop.
/// - A lazy step: it holds what it builds as a plain builder does, and opens no level of its own.
/// - A mock: `mock()` takes a library type’s places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLoopValueNotHandedDraw {
	/// "NoRound_" in ASCII.
	static let randomSeedMask: UInt64 = 0x4E6F526F756E645F

	enum Shape: CaseIterable, Equatable {
		case builderReadByWhatItBuilds
		case levelNoRoundOpened
		case valueMadeOnOneWay
	}

	/// The first seed whose graph has the shape `valueMadeOnOneWay`, as all after it have.
	static let firstSeedOfOneWay: UInt64 = 80

	/// How a type holds another.
	enum Holder: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
	}

	/// One property of the graph that builds a type.
	struct Step: Equatable {
		let type: String
		let holder: Holder

		var label: String {
			holder == .value ? type.lowercased() : "\(type.lowercased())Builder"
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let shape: Shape
		/// By each type of the graph, what it holds, in its declaration order.
		let stepsByType: [String: [Step]]
		/// Where each type that makes the value of `lamp`, or has the place `window`, declares it among its steps.
		let positionByType: [String: Int]
		let houseMakesLamp: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"N\(seed)_"
		}

		/// The type with the place `window`.
		var placeOwner: String {
			switch shape {
			case .builderReadByWhatItBuilds, .valueMadeOnOneWay: "Pole"
			case .levelNoRoundOpened: "Loft"
			}
		}

		/// The property that a `Pane` reads.
		var valueRead: (label: String, type: String) {
			switch shape {
			case .builderReadByWhatItBuilds:
				("gateBuilder", "\(stepsByType["Room", default: []].contains { $0.type == "Gate" && $0.holder == .sendableInstantiator } ? "Sendable" : "")Instantiator<\(typePrefix)Gate>")
			case .levelNoRoundOpened, .valueMadeOnOneWay:
				("lamp", "\(typePrefix)Lamp")
			}
		}

		/// Whether `type` makes what a `Pane` reads.
		func makesValueRead(_ type: String) -> Bool {
			switch shape {
			case .builderReadByWhatItBuilds: stepsByType[type, default: []].contains { $0.type == "Gate" }
			case .levelNoRoundOpened: type == "Passage" || type == "House" && houseMakesLamp
			case .valueMadeOnOneWay: type == "Chat" || type == "House" && houseMakesLamp
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let shape = seed < firstSeedOfOneWay ? random.element(of: [Shape.builderReadByWhatItBuilds, .levelNoRoundOpened]) : .valueMadeOnOneWay
		let isSendable = random.percentChance(15)
		let builder: Holder = isSendable ? .sendableInstantiator : .instantiator
		// Most of the lost values showed where `House` opens the loop short of what makes the value.
		let entersAtBoth = random.percentChance(shape == .levelNoRoundOpened ? 60 : 20)
		let entersAtFirst = random.percentChance(40)
		var stepsByType = [String: [Step]]()
		switch shape {
		case .builderReadByWhatItBuilds:
			let poleHoldsRoom = random.percentChance(30)
			let roomHoldsShed = random.percentChance(40)
			// By value both ways round, `Room` would be built inside itself.
			let shedInRoom: Holder = poleHoldsRoom || random.percentChance(30) ? .instantiator : .value
			stepsByType["Shed"] = []
			stepsByType["Gate"] = [Step(type: "Shed", holder: random.percentChance(70) ? .value : .instantiator)]
			stepsByType["Room"] = [Step(type: "Gate", holder: builder)] + (roomHoldsShed ? [Step(type: "Shed", holder: shedInRoom)] : [])
			stepsByType["Pole"] = [Step(type: "Room", holder: poleHoldsRoom ? .value : .instantiator)]
			stepsByType["House"] = (entersAtBoth || entersAtFirst ? [Step(type: "Shed", holder: .value)] : [])
				+ (entersAtBoth || !entersAtFirst ? [Step(type: "Room", holder: .value)] : [])
				+ (random.percentChance(15) ? [Step(type: "Gate", holder: builder)] : [])
		case .levelNoRoundOpened:
			let loftHoldsHatch = random.percentChance(50)
			stepsByType["Door"] = []
			stepsByType["Hatch"] = []
			stepsByType["Passage"] = [Step(type: "Yard", holder: random.percentChance(85) ? .value : .instantiator)]
			stepsByType["Yard"] = [Step(type: "Hatch", holder: builder)]
			stepsByType["Loft"] = [Step(type: "Door", holder: random.percentChance(70) ? .instantiator : .value)] + (loftHoldsHatch ? [Step(type: "Hatch", holder: .instantiator)] : [])
			stepsByType["House"] = (entersAtBoth || entersAtFirst ? [Step(type: "Yard", holder: .value)] : [])
				+ (entersAtBoth || !entersAtFirst ? [Step(type: "Passage", holder: .value)] : [])
		case .valueMadeOnOneWay:
			let ofYard: Holder = random.percentChance(40) ? .sendableInstantiator : .instantiator
			stepsByType["Row"] = []
			stepsByType["Chat"] = [Step(type: "Row", holder: random.percentChance(70) ? .value : .instantiator)]
			stepsByType["News"] = [Step(type: "Row", holder: random.percentChance(50) ? .value : .instantiator)]
			stepsByType["Yard"] = [Step(type: "Chat", holder: ofYard), Step(type: "News", holder: ofYard)]
			stepsByType["Pole"] = [Step(type: "Yard", holder: random.percentChance(60) ? .sendableInstantiator : .instantiator)]
			stepsByType["House"] = [Step(type: "Yard", holder: .value)]
		}
		var positionByType = [String: Int]()
		for type in stepsByType.keys.sorted() {
			let steps = stepsByType[type, default: []]
			if random.percentChance(50) {
				stepsByType[type] = steps.reversed()
			}
			positionByType[type] = random.element(of: Array(0...steps.count))
		}
		let houseMakesLamp = random.percentChance(60)
		return Draw(
			seed: seed,
			shape: shape,
			stepsByType: stepsByType,
			positionByType: positionByType,
			houseMakesLamp: houseMakesLamp && !(shape == .valueMadeOnOneWay && stepsByType["Yard", default: []].contains { $0.holder == .sendableInstantiator }),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "loop value not handed seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Porches`, `Houses` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let library = "@Instantiable(generateDependencyTree: true)"
		func place(_ type: String) -> Member? {
			switch type {
			case "Shed", "Row": Member(attribute: "@Instantiated", label: "post", type: "any \(prefix)Post")
			case "Door": Member(attribute: "@Instantiated", label: "hall", type: "any \(prefix)Hall")
			case "Hatch": Member(attribute: "@Instantiated", label: "attic", type: "any \(prefix)Attic")
			case draw.placeOwner: Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Window)?")
			default: nil
			}
		}
		func declaration(of type: String, macro: String = "@Instantiable", fulfilling protocolName: String? = nil) -> String {
			var members = draw.stepsByType[type, default: []].map { step in
				let wrapper = switch step.holder {
				case .value: "\(prefix)\(step.type)"
				case .instantiator: "Instantiator<\(prefix)\(step.type)>"
				case .sendableInstantiator: "SendableInstantiator<\(prefix)\(step.type)>"
				}
				return Member(attribute: "@Instantiated", label: step.label, type: wrapper)
			}
			let lamp = draw.shape != .builderReadByWhatItBuilds && draw.makesValueRead(type) ? Member(attribute: "@Instantiated", label: "lamp", type: "\(prefix)Lamp") : nil
			members.insert(contentsOf: [place(type), lamp].compactMap(\.self), at: draw.positionByType[type, default: 0])
			return Self.declaration(
				of: "\(prefix)\(type)",
				macro: protocolName.map { "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\($0)).self])" } ?? macro,
				conformances: protocolName.map { ", \(prefix)\($0)" } ?? "",
				members: members,
			)
		}
		let porches: [String]
		let fillsAndTypes: [String]
		switch draw.shape {
		case .builderReadByWhatItBuilds:
			porches = ["public protocol \(prefix)Post: Sendable {}\n", declaration(of: "Shed", macro: library), declaration(of: "Gate", macro: library)]
			fillsAndTypes = [declaration(of: "Room"), declaration(of: "Pole", fulfilling: "Post")]
		case .levelNoRoundOpened:
			porches = [
				"public protocol \(prefix)Hall: Sendable {}\n",
				"public protocol \(prefix)Attic: Sendable {}\n",
				declaration(of: "Door", macro: library),
				declaration(of: "Hatch", macro: library),
			]
			fillsAndTypes = [declaration(of: "Lamp"), declaration(of: "Passage", fulfilling: "Hall"), declaration(of: "Yard"), declaration(of: "Loft", fulfilling: "Attic")]
		case .valueMadeOnOneWay:
			porches = ["public protocol \(prefix)Post: Sendable {}\n", declaration(of: "Lamp"), declaration(of: "Row"), declaration(of: "Chat"), declaration(of: "News"), declaration(of: "Yard", macro: library)]
			fillsAndTypes = [declaration(of: "Pole", fulfilling: "Post")]
		}
		let app = [
			Self.declaration(
				of: "\(prefix)Pane",
				macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Window).self])",
				conformances: ", \(prefix)Window",
				members: [Member(attribute: "@Received(onlyIfAvailable: true)", label: draw.valueRead.label, type: "\(draw.valueRead.type)?")],
			),
			Self.declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: [Member(attribute: "@Instantiated", label: "house", type: "\(prefix)House")]),
		]
		return [
			ModuleFixture(name: "Porches", packageName: "porchespackage", swiftFileContentByFilePath: ["Porches.swift": (["import SafeDI\n"] + porches).joined(separator: "\n")]),
			ModuleFixture(name: "Houses", packageName: "housespackage", swiftFileContentByFilePath: ["Houses.swift": (["import Porches\nimport SafeDI\n", "public protocol \(prefix)Window: Sendable {}\n"] + fillsAndTypes + [declaration(of: "House", macro: library)]).joined(separator: "\n")], dependencies: ["Porches"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": (["import Houses\nimport Porches\nimport SafeDI\n"] + app).joined(separator: "\n")], dependencies: ["Porches", "Houses"]),
		]
	}

	/// The probes of `draw`'s graph: whether each `Pane` that a way of at most twelve steps from `House` leads to, the first
	/// sixteen in the order of their distance, holds the value nearest above it.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		var probes = [GraphFuzzerTemplateDraw.ProbePath]()
		var ways = [Way(type: "House", labels: [], statements: "let step0 = root.house; ", nearestValue: draw.makesValueRead("House") ? "step0.\(draw.valueRead.label)" : nil)]
		for distance in 1...12 {
			var longerWays = [Way]()
			for way in ways {
				for step in draw.stepsByType[way.type, default: []] {
					let opened = "step\(distance - 1).\(step.label)\(step.holder == .value ? "" : ".instantiate()")"
					let (type, statement) = switch step.type {
					case "Shed", "Row": ("Pole", "let step\(distance) = \(opened).post as! \(prefix)Pole; ")
					case "Door": ("Passage", "let step\(distance) = \(opened).hall as! \(prefix)Passage; ")
					case "Hatch": ("Loft", "let step\(distance) = \(opened).attic as! \(prefix)Loft; ")
					case let type: (type, "let step\(distance) = \(opened); ")
					}
					longerWays.append(Way(
						type: type,
						labels: way.labels + [step.label],
						statements: way.statements + statement,
						nearestValue: draw.makesValueRead(type) ? "step\(distance).\(draw.valueRead.label)" : way.nearestValue,
					))
				}
			}
			for way in longerWays where way.type == draw.placeOwner && probes.count < 16 {
				let comparison = way.nearestValue.map { "pane.\(draw.valueRead.label) === \($0)" } ?? "pane.\(draw.valueRead.label) == nil"
				probes.append(GraphFuzzerTemplateDraw.ProbePath(
					name: way.labels.joined(separator: "."),
					expression: "{ (root: \(prefix)Root) -> String in \(way.statements)guard let pane = step\(distance).window as? \(prefix)Pane else { return \"no pane\" }; return \(comparison) ? \"the nearest value\" : \"another value\" }(\(prefix)Root())",
					expected: "the nearest value",
				))
			}
			// Two steps at most lead on from a type, and the ways past the first few read what those did a round before.
			ways = Array(longerWays.prefix(24))
		}
		return probes
	}

	/// A way from `House` down the graph.
	private struct Way {
		let type: String
		let labels: [String]
		/// What binds each object on the way.
		let statements: String
		/// The value that a `Pane` at the way's end reads, or `nil` where nothing on the way makes one.
		let nearestValue: String?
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
