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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type whose place a later round of its loop reads only
/// through another module’s library type, the shape of a fault where that place got a silent `nil`.
///
/// `Plans`’ seam `Block` builds a `House`, `Houses`’ seam, which holds a `Block` again and builds a `Den`, which `Room`
/// fulfills. A `Street` holds a `House`, a `Gate` or both, and a `Gate` holds a `Block`. `App`’s `Pane` fills the place
/// `window` of every `Room`. So the `Room` of a later `House` is built inside `Block`’s builder, and its `window` is read from
/// a level that a `House` or a `Gate` hands to its `Block`. Every type’s name starts with `S<seed>_`, so that the comparator
/// compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether the `Room` of a `House` has its window, in four rounds.
///
/// What SafeDI does with a graph (`Draw.answer`), which each seed is judged by:
/// - `Block` held in a wrapper that isn’t `Sendable`: each round has its window.
/// - `Block` held in a `Sendable` wrapper, whose function can’t capture `Street`’s level: `Street`’s code reads the window
///   through `Gate`’s level. Where that level is another module’s, only that module can make the values it takes, so SafeDI
///   reports the place if a `Street` holds nothing else. If it holds a `House` as well, or has no `Gate` of another module,
///   each round has its window. Where a `Street` holds nothing else than a `Gate` of its own module, SafeDI 2.4.6’s code
///   doesn’t compile.
///
/// The axes of the shape matrix the draw draws:
/// - How a `House` holds its `Block`: drawn (`BlockForm`), a builder or a lazy value and their `Sendable` twins.
/// - Whose module declares `Gate`: drawn (`gateIsInStreets`).
/// - What a `Street` holds: drawn (`streetHoldsHouse`, `streetHoldsGate`).
/// - Whether the member of `Gate`’s level takes a value: drawn (`gateHoldsBadge`), and by the declaration order.
/// - Whether another type stands between a `Room` and its place: drawn (`roomHoldsNook`).
/// - Declaration order: drawn, each type’s properties as listed or in reverse.
/// - Integrations: both are drawn.
/// - Two parents: always. A `Street` builds a `House` as a `Block` does, or a `Gate` builds a `Block` as a `House` does.
///
/// Cells not drawn, each with its reason:
/// - A required place: where SafeDI hands `nil` on it reports a required place, which
///   `SafeDIToolLibraryLoopBehindSendableBuilderTests` tests, and `SafeDIToolLibraryReadsLevelsOfOtherModulesTests` tests both
///   kinds of place behind another module’s level.
/// - A `Den` in a `Sendable` builder: its level is `Sendable`, so the function captures it, and each round has its window.
/// - A mock: it builds the library’s types itself and hands their places nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerPlaceBehindAnotherModuleDraw {
	/// "OtherMod" in ASCII.
	static let randomSeedMask: UInt64 = 0x4F746865724D6F64

	/// How a `House` holds its `Block`.
	enum BlockForm: String, CaseIterable, Equatable {
		case instantiator = "Instantiator"
		case sendableInstantiator = "SendableInstantiator"
		case lazy = "LazilyInstantiated"
		case sendableLazy = "SendableLazilyInstantiated"

		var isSendable: Bool {
			switch self {
			case .instantiator, .lazy: false
			case .sendableInstantiator, .sendableLazy: true
			}
		}

		/// What builds the value of a property of this form.
		var opening: String {
			switch self {
			case .instantiator, .sendableInstantiator: "instantiate()"
			case .lazy, .sendableLazy: "instance"
			}
		}
	}

	/// What SafeDI does with a graph.
	enum Answer: CaseIterable, Equatable {
		case handsEveryRoundItsWindow
		case reportsThePlace
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let blockForm: BlockForm
		let gateIsInStreets: Bool
		let streetHoldsHouse: Bool
		let streetHoldsGate: Bool
		/// Whether a `Gate` makes a `Badge`, which nothing beneath it reads.
		let gateHoldsBadge: Bool
		/// Whether a `Room` holds its `window` through a `Nook`.
		let roomHoldsNook: Bool
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether a `Street` holds nothing else than a `Gate` of its own module and a `Block`’s function can’t capture
		/// `Street`’s level: only `Gate`’s level then leads to the window of a later round.
		var readsWindowThroughGateOfOwnModule: Bool {
			blockForm.isSendable && gateIsInStreets && streetHoldsGate && !streetHoldsHouse
		}

		var answer: Answer {
			if !blockForm.isSendable || streetHoldsHouse || gateIsInStreets {
				.handsEveryRoundItsWindow
			} else {
				.reportsThePlace
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let blockForm = random.element(of: BlockForm.allCases + [.sendableInstantiator, .sendableLazy])
		let gateIsInStreets = random.percentChance(50)
		let holds = random.element(of: [(house: true, gate: true), (house: true, gate: false), (house: false, gate: true), (house: false, gate: true)])
		let gateHoldsBadge = random.percentChance(50)
		let roomHoldsNook = random.percentChance(50)
		let isReversed = random.percentChance(50)
		return Draw(
			seed: seed,
			blockForm: blockForm,
			gateIsInStreets: gateIsInStreets,
			streetHoldsHouse: holds.house,
			streetHoldsGate: holds.gate,
			gateHoldsBadge: gateHoldsBadge,
			roomHoldsNook: roomHoldsNook,
			isReversed: isReversed,
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "place behind another module seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Plans`, `Houses`, `Streets` and `App`, each above those before it, all in one package.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", members: [Member] = []) -> String {
			Self.declaration(of: prefix + type, macro: macro, conformances: conformances, members: draw.isReversed ? members.reversed() : members)
		}
		let librarySeam = "@Instantiable(generateDependencyTree: true)"
		let block = instantiated("block", "\(prefix)Block")
		let window = Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Window)?")
		let gate = declaration(of: "Gate", macro: librarySeam, members: (draw.gateHoldsBadge ? [instantiated("badge", "\(prefix)Badge")] : []) + [block])
		let plans = [
			"public protocol \(prefix)Home: Sendable {}\n",
			"public protocol \(prefix)Den: Sendable {}\n",
			"public protocol \(prefix)Window: Sendable {}\n",
			declaration(of: "Badge"),
			declaration(of: "Block", macro: librarySeam, members: [
				Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)House\")", label: "houseBuilder", type: "ErasedInstantiator<(), any \(prefix)Home>"),
			]),
		]
		let houses = [
			declaration(
				of: "House",
				macro: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any \(prefix)Home).self])",
				conformances: ", \(prefix)Home",
				members: [
					instantiated("block", "\(draw.blockForm.rawValue)<\(prefix)Block>"),
					Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Room\")", label: "denBuilder", type: "ErasedInstantiator<(), any \(prefix)Den>"),
				],
			),
		] + (draw.gateIsInStreets ? [] : [gate])
		let streets = [
			declaration(
				of: "Room",
				macro: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any \(prefix)Den).self])",
				conformances: ", \(prefix)Den",
				members: [draw.roomHoldsNook ? instantiated("nook", "\(prefix)Nook") : window],
			),
			declaration(of: "Street", macro: librarySeam, members: (draw.streetHoldsHouse ? [instantiated("house", "\(prefix)House")] : []) + (draw.streetHoldsGate ? [instantiated("gate", "\(prefix)Gate")] : [])),
		] + (draw.roomHoldsNook ? [declaration(of: "Nook", members: [window])] : []) + (draw.gateIsInStreets ? [gate] : [])
		let app = [
			declaration(of: "Pane", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Window).self])", conformances: ", \(prefix)Window"),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", members: [instantiated("street", "\(prefix)Street")]),
		]
		let names = ["Plans", "Houses", "Streets", "App"]
		return zip(names, [plans, houses, streets, app]).enumerated().map { index, module in
			let dependencies = Array(names.prefix(index))
			return ModuleFixture(
				name: module.0,
				packageName: "town",
				swiftFileContentByFilePath: ["\(module.0).swift": ((dependencies + ["SafeDI"]).map { "import \($0)\n" } + [""] + module.1).joined(separator: "\n")],
				dependencies: dependencies,
			)
		}
	}

	/// The probes of `draw`’s graph: whether the `Room` of each of the first four `House`s has its window.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let firstHouse = draw.streetHoldsHouse ? "root.street.house" : "root.street.gate.block.houseBuilder.instantiate() as! \(prefix)House"
		return ["first", "second", "third", "fourth"].enumerated().map { roundsBefore, round in
			GraphFuzzerTemplateDraw.ProbePath(
				name: "\(round) house’s window",
				expression: "{ (root: \(prefix)Root) -> String in var house = \(firstHouse); for _ in 0..<\(roundsBefore) { house = house.block.\(draw.blockForm.opening).houseBuilder.instantiate() as! \(prefix)House }; let room = house.denBuilder.instantiate() as! \(prefix)Room; return room.\(draw.roomHoldsNook ? "nook." : "")window == nil ? \"no window\" : \"a window\" }(\(prefix)Root())",
				expected: "a window",
			)
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, conformances: String, members: [Member]) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable\(conformances), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
