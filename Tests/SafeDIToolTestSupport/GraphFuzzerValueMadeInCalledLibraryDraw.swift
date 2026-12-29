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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type’s loop through another library that makes the value
/// itself, the shape of a fault where SafeDI refused an app that the release before it built.
///
/// `Houses`’ library type `House` opens a `Yard`, which makes a lamp and holds `Doors`’ library type `Door`. `Door` opens a `Porch`
/// through a `SendableInstantiator`, whose function can’t take `Yard`’s lamp, and the `Porch` leads to a place for a `Hall`, by way of
/// a `Step`, and of `Gates`’ library type `Keep`, where the graph has them. One of these types makes a nearer lamp. `Passage`
/// fills the place, builds a `Yard` again, and holds a window that the app’s `Pane` fills. Every type’s name starts with `S<seed>_`,
/// so that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether the passage and the pane of each of three rounds hold the lamp made nearest above them.
///
/// The axes of the shape matrix the draw draws:
/// - What makes the nearer lamp: drawn (`maker`), a type of `Doors` or one of `Gates`, a library that `Doors` calls.
/// - How the lamp is made: drawn (`lampIsLazy`), a value or a `LazilyInstantiated`.
/// - Whether the lamp is declared before or after what leads to the place: drawn (`isReversed`), with every type’s properties.
/// - Whether another way leads to the place: drawn (`hasGate`), by a `Gate` that makes a lamp of its own.
/// - How the way round holds its `Yard`: drawn (`YardForm`).
/// - Whether `House` makes a lamp too: drawn (`houseMakesLamp`).
/// - Whether the window is built only if available: drawn (`windowIsOnlyIfAvailable`).
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A way to the place on which nothing makes a nearer lamp: SafeDI refuses it, which `SafeDIToolLibraryPlaceOnSeveralWaysTests`
///   tests.
/// - A `Keep` that doesn’t receive the lamp made above it: `Door` can’t hand that lamp to the place of a library it calls, so SafeDI
///   refuses it and asks for the receive. SafeDI 2.4.6 refuses it too.
/// - A nearer declaration of the label with another type: SafeDI refuses it too, since it hides the lamp. The same tests have it.
/// - A mock: it builds the library’s types itself and hands their places nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerValueMadeInCalledLibraryDraw {
	/// "MadeInLi" in ASCII.
	static let randomSeedMask: UInt64 = 0x4D616465496E4C69

	/// The type that makes the lamp nearest above the place.
	enum Maker: CaseIterable, Equatable {
		case porch
		case step
		case keep

		var name: String {
			switch self {
			case .porch: "Porch"
			case .step: "Step"
			case .keep: "Keep"
			}
		}
	}

	/// How a `Passage` holds the `Yard` of the next round.
	enum YardForm: CaseIterable, Equatable {
		case lazy
		case instantiator
		case sendableInstantiator
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let maker: Maker
		let hasStep: Bool
		let hasKeep: Bool
		let hasGate: Bool
		let lampIsLazy: Bool
		let yardForm: YardForm
		let houseMakesLamp: Bool
		let windowIsOnlyIfAvailable: Bool
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// The types that lead from `Door` to the place, in order.
		fileprivate var typesOnTheWay: [Maker] {
			[.porch] + (hasStep ? [.step] : []) + (hasKeep ? [.keep] : [])
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let maker = random.element(of: Maker.allCases)
		return Draw(
			seed: seed,
			maker: maker,
			hasStep: maker == .step || random.percentChance(40),
			hasKeep: maker == .keep || random.percentChance(40),
			hasGate: random.percentChance(30),
			lampIsLazy: random.percentChance(30),
			yardForm: random.element(of: YardForm.allCases),
			houseMakesLamp: random.percentChance(70),
			windowIsOnlyIfAvailable: random.percentChance(50),
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "value made in called library seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`, each above those before it and in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func declaration(of type: String, macro: String = "@Instantiable", conformance: String? = nil, members: [Member] = []) -> String {
			Self.declaration(of: prefix + type, macro: macro, conformance: conformance.map { prefix + $0 }, members: draw.isReversed ? members.reversed() : members)
		}
		let library = "@Instantiable(generateDependencyTree: true)"
		let lamp = instantiated("lamp", "\(prefix)Lamp")
		let nearerLamp = draw.lampIsLazy ? instantiated("lamp", "LazilyInstantiated<\(prefix)Lamp>") : lamp
		let receivedLamp = Member(attribute: "@Received", label: "lamp", type: nearerLamp.type)
		let hall = instantiated("hall", "any \(prefix)Hall")
		let ways = Array(zip(draw.typesOnTheWay, Array(draw.typesOnTheWay.dropFirst()).map(Optional.some) + [nil]))
		func declarations(where isOfModule: (Maker) -> Bool) -> [String] {
			ways.filter { isOfModule($0.0) }.map { type, next in
				declaration(
					of: type.name,
					macro: type == .keep ? library : "@Instantiable",
					members: (type == draw.maker ? [nearerLamp] : type == .keep ? [receivedLamp] : []) + [next.map { instantiated($0.name.lowercased(), prefix + $0.name) } ?? hall],
				)
			}
		}
		let gate = instantiated("gate", "SendableInstantiator<\(prefix)Gate>")
		let yard = switch draw.yardForm {
		case .lazy: "LazilyInstantiated<\(prefix)Yard>"
		case .instantiator: "Instantiator<\(prefix)Yard>"
		case .sendableInstantiator: "SendableInstantiator<\(prefix)Yard>"
		}
		let window = draw.windowIsOnlyIfAvailable
			? Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Window)?")
			: instantiated("window", "any \(prefix)Window")
		let modules: [(name: String, sources: [String])] = [
			("Gates", ["public protocol \(prefix)Hall: Sendable {}\n", declaration(of: "Lamp")] + declarations { $0 == .keep }),
			("Doors", declarations { $0 != .keep }
				+ (draw.hasGate ? [declaration(of: "Gate", members: [nearerLamp, hall])] : [])
				+ [declaration(of: "Door", macro: library, members: [instantiated("porch", "SendableInstantiator<\(prefix)Porch>")] + (draw.hasGate ? [gate] : []))]),
			("Houses", [
				"public protocol \(prefix)Window: Sendable {}\n",
				declaration(of: "Yard", members: [lamp, instantiated("door", "\(prefix)Door")]),
				declaration(of: "Passage", conformance: "Hall", members: draw.lampIsLazy ? [instantiated("yard", yard), window] : [receivedLamp, instantiated("yard", yard), window]),
				declaration(of: "House", macro: library, members: (draw.houseMakesLamp ? [lamp] : []) + [instantiated("yard", "Instantiator<\(prefix)Yard>")]),
			]),
			("App", [
				declaration(of: "Pane", conformance: "Window", members: [receivedLamp]),
				declaration(of: "Root", macro: "@Instantiable(isRoot: true)", members: [instantiated("house", "\(prefix)House")]),
			]),
		]
		return modules.enumerated().map { index, module in
			let dependencies = modules.prefix(index).map(\.name)
			return ModuleFixture(
				name: module.name,
				packageName: "\(module.name.lowercased())package",
				swiftFileContentByFilePath: ["\(module.name).swift": ([(dependencies + ["SafeDI"]).map { "import \($0)\n" }.joined()] + module.sources).joined(separator: "\n")],
				dependencies: dependencies,
			)
		}
	}

	/// The probes of `draw`’s graph: whether the pane of each of the first three rounds holds the lamp made nearest above it.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let wayFromPorch = draw.typesOnTheWay.dropFirst().map { ".\($0.name.lowercased())" }
		let wayToMaker = wayFromPorch.prefix(draw.typesOnTheWay.firstIndex(of: draw.maker) ?? 0).joined()
		let instance = draw.lampIsLazy ? ".instance" : ""
		let nextYard = "yard = passage.yard\(draw.yardForm == .lazy ? ".instance" : ".instantiate()")"
		let ways = [(name: "porch", hall: "porch\(wayFromPorch.joined())", lamp: "porch\(wayToMaker).lamp\(instance)", openedType: "porch")]
			+ (draw.hasGate ? [(name: "gate", hall: "porch", lamp: "porch.lamp\(instance)", openedType: "gate")] : [])
		return ways.flatMap { way in
			["first", "second", "third"].enumerated().map { roundsBefore, round in
				let open = "let porch = yard.door.\(way.openedType).instantiate(); let passage = \(way.hall).hall as! \(prefix)Passage"
				return GraphFuzzerTemplateDraw.ProbePath(
					name: "\(round) passage’s window by way of the \(way.name)",
					expression: "{ (house: \(prefix)House) -> String in var yard = house.yard.instantiate(); for _ in 0..<\(roundsBefore) { \(open); \(nextYard) }; \(open); guard let pane = Optional(passage.window) as? \(prefix)Pane else { return \"no window\" }; return pane.lamp\(instance) === \(way.lamp) ? \"the nearest lamp\" : \"another lamp\" }(\(prefix)Root().house)",
					expected: "the nearest lamp",
				)
			}
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, conformance: String?, members: [Member]) -> String {
		"""
		\(macro)\(conformance.map { "(fulfillingAdditionalTypes: [(any \($0)).self])" } ?? "")
		public final class \(type): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
