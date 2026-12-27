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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of library types that build one another in a ring through their
/// windows: each `Town` holds two streets, each street leads to a `Room` whose window is a place, and the `Pane` that fills
/// it builds the next `Town` of the ring again.
///
/// Whether SafeDI can fill a window depends on what the next `Town` asks for, and that on which windows are filled, so the
/// ring's types settle together (`DependencyTreeGenerator.settleLoop`). A `House` makes the `Lamp` that its own street's
/// number names, and hides it from the calls beneath: a `Pane` may read its neighbor's, its own, or none.
///
/// Every type's name starts with `T<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// Each probe walks from `Root` to a window, the nearest first, and names the instance on its way that holds the `Lamp` its
/// `Pane` reads: the nearest one, as one module reads it (`expectations_areWhatOneModuleReads_inTheFloorsSeeds`). A window
/// only if available whose fill can't be built stays `nil`, as in SafeDI 2.4.6; the suite lists those of each seed.
///
/// The axes of the shape matrix the draw draws:
/// - How many `Town`s the ring has, one to three, and how many library types without a window stand after each.
/// - The form of a window: only if available, or a required builder, a `Sendable` one or a lazy value.
/// - Whether the library or the app declares a `Pane`, which `Lamp` it reads, and by which builder it opens the next type.
/// - Declaration order: drawn, and the draw's tests turn it round.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A builder or a lazy value only if available: the macro rejects it.
/// - A `Lamp` that nothing above the ring makes: SafeDI refuses it in one module too.
/// - A ring without a builder: the panes hold one always, as SafeDI refuses a loop without one.
/// - A mock: `mock()` takes a library type’s places as parameters, so SafeDI generates no fill for them.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerRingOfLibraryTypesDrawTests`), with its other tests in
/// about 1,100 s of processor time in a debug build.
enum GraphFuzzerRingOfLibraryTypesDraw {
	/// "RingTown" in ASCII.
	static let randomSeedMask: UInt64 = 0x52696E67546F776E

	/// How a `Room` holds its window.
	enum WindowForm: CaseIterable {
		case onlyIfAvailable
		case builder
		case sendableBuilder
		case lazy
	}

	/// Which `Lamp` a `Pane` reads.
	enum LampRead: CaseIterable {
		case ofTheNeighbor
		case ofItsOwnHouse
		case none
	}

	/// A street, and what stands at its end. Street 1 and 2 are in the first `Town`, 3 and 4 in the second.
	struct Street: Equatable {
		var windowForm = WindowForm.onlyIfAvailable
		var lampRead = LampRead.ofTheNeighbor
		let paneIsInLibrary: Bool
		let opensNextBySendableBuilder: Bool
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How many library types without a window stand between each `Town` and the next.
		let quietTypeCounts: [Int]
		let streets: [Street]
		var propertiesAreReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"T\(seed)_"
		}

		/// The number of the `Lamp` that the `Pane` of street `number` reads.
		func lampNumber(readAt number: Int) -> Int? {
			switch streets[number - 1].lampRead {
			case .ofTheNeighbor: number.isMultiple(of: 2) ? number - 1 : number + 1
			case .ofItsOwnHouse: number
			case .none: nil
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let townCount = random.element(of: [1, 1, 2, 2, 3])
		var streets = (0..<2 * townCount).map { _ in
			Street(paneIsInLibrary: random.percentChance(50), opensNextBySendableBuilder: random.percentChance(33))
		}
		if random.percentChance(30) {
			streets[random.element(of: Array(streets.indices))].windowForm = random.element(of: [.builder, .sendableBuilder, .lazy])
		}
		if random.percentChance(35) {
			streets[random.element(of: Array(streets.indices))].lampRead = random.element(of: [.ofItsOwnHouse, .ofItsOwnHouse, .none])
		}
		return Draw(
			seed: seed,
			quietTypeCounts: (0..<townCount).map { _ in random.element(of: [0, 0, 1, 2]) },
			streets: streets,
			propertiesAreReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle, or, for `inOneModule`, of the same types in one module without library
	/// types, where every window is filled.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, windowsLeftNil: Set<Int> = [], inOneModule: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "ring of library types seed \(draw.seed)\(inOneModule ? " in one module" : "")",
			modules: inOneModule ? [GraphFuzzerDrawnType.module("App", declarations(of: draw, inOneModule: true).flatMap(\.declarations))] : modules(of: draw),
			integration: draw.integration,
			probePaths: probePaths(of: draw, windowsLeftNil: windowsLeftNil),
		)
	}

	/// The modules of `draw`, each after those it depends on, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		var earlier = [String]()
		return declarations(of: draw, inOneModule: false).map { name, declarations in
			defer { earlier.append(name) }
			return GraphFuzzerDrawnType.module(name, declarations, dependencies: earlier)
		}
	}

	/// The probes of `draw`'s graph, where the windows of the streets in `windowsLeftNil` are `nil`.
	static func probePaths(of draw: Draw, windowsLeftNil: Set<Int>) -> [GraphFuzzerTemplateDraw.ProbePath] {
		var probes = [GraphFuzzerTemplateDraw.ProbePath]()
		var walks = [Walk(statements: "let root = \(draw.typePrefix)Root(); let town0 = root.town; ", names: ["root", "town0"], town: 0, lampHolders: Dictionary(uniqueKeysWithValues: draw.streets.indices.map { ($0 + 1, "root") }))]
		var next = 0
		while next < walks.count, probes.count < probeCount {
			let walk = walks[next]
			next += 1
			for number in [2 * walk.town + 1, 2 * walk.town + 2] {
				let beneath = walk.enteringStreet(number, of: draw)
				probes.append(beneath.probe(ofWindowAt: number, draw: draw, isNil: windowsLeftNil.contains(number)))
				guard !windowsLeftNil.contains(number), walk.names.count < longestWalk else { continue }
				walks.append(beneath.enteringTown(after: number, of: draw))
			}
		}
		return probes
	}

	// MARK: Private

	/// How many windows are read of each graph, and how many instances a walk goes through before its last street.
	private static let probeCount = 14
	private static let longestWalk = 14

	/// A walk from `Root` to an instance.
	private struct Walk {
		/// The statements that take the walk, and the variables they declare.
		var statements: String
		var names: [String]
		/// The `Town` that the walk is in.
		var town: Int
		/// The variable that holds the nearest `Lamp` of each number.
		var lampHolders: [Int: String]

		func enteringStreet(_ number: Int, of draw: Draw) -> Walk {
			var walk = self
			let (last, prefix) = (names[names.count - 1], draw.typePrefix)
			walk.append("house\(number)", "\(last).street\(number).block.houseBuilder.instantiate() as! \(prefix)House\(number)")
			walk.lampHolders[number] = walk.names[walk.names.count - 1]
			walk.append("room", "\(walk.names[walk.names.count - 1]).den as! \(prefix)Room\(number)")
			return walk
		}

		/// Goes on from the room at the end of street `number` to the next `Town`.
		func enteringTown(after number: Int, of draw: Draw) -> Walk {
			var walk = self
			walk.append("pane", "\(Self.window(of: names[names.count - 1], draw.streets[number - 1].windowForm)) as! \(draw.typePrefix)Pane\(number)")
			let quietSteps = String(repeating: ".next", count: draw.quietTypeCounts[town])
			walk.append("town", "\(walk.names[walk.names.count - 1]).nextBuilder.instantiate()\(quietSteps)")
			walk.town = (town + 1) % draw.quietTypeCounts.count
			return walk
		}

		func probe(ofWindowAt number: Int, draw: Draw, isNil: Bool) -> GraphFuzzerTemplateDraw.ProbePath {
			let prefix = draw.typePrefix
			let lampNumber = draw.lampNumber(readAt: number)
			let read = lampNumber.map { lampNumber in
				let holders = ["root"] + names.filter { $0.hasPrefix("house\(lampNumber)At") }
				return "{ () -> String in " + holders.reversed().map { "if pane.lamp\(lampNumber) === \($0).lamp\(lampNumber) { return \"lamp of \($0)\" }; " }.joined() + "return \"another lamp\" }()"
			} ?? "\"a pane\""
			let expected = isNil ? "nil" : lampNumber.map { "lamp of \(lampHolders[$0, default: "nothing"])" } ?? "a pane"
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "window of " + names.dropFirst().joined(separator: " "),
				expression: "{ () -> String in \(statements)return withExtendedLifetime((\(names.joined(separator: ", ")))) { let window: (any \(prefix)Window\(number))? = \(Self.window(of: names[names.count - 1], draw.streets[number - 1].windowForm)); guard let pane = window as? \(prefix)Pane\(number) else { return \"nil\" }; return \(read) } }()",
				expected: expected,
			)
		}

		private static func window(of room: String, _ form: WindowForm) -> String {
			switch form {
			case .onlyIfAvailable: "\(room).window"
			case .builder, .sendableBuilder: "\(room).windowBuilder.instantiate()"
			case .lazy: "\(room).window.instance"
			}
		}

		private mutating func append(_ kind: String, _ expression: String) {
			let name = "\(kind)At\(names.count)"
			names.append(name)
			statements += "let \(name) = \(expression); "
		}
	}

	/// The modules of `draw` with their declarations, or, for `inOneModule`, the same without library types.
	private static func declarations(of draw: Draw, inOneModule: Bool) -> [(name: String, declarations: [String])] {
		let prefix = draw.typePrefix
		let library = inOneModule ? GraphFuzzerDrawnType.Role.plain : .library
		let numbers = Array(1...draw.streets.count)
		let townCount = draw.quietTypeCounts.count
		func type(_ name: String, _ role: GraphFuzzerDrawnType.Role = .plain, fulfilling fulfilled: String? = nil, _ properties: [GraphFuzzerDrawnType.Property] = []) -> String {
			GraphFuzzerDrawnType(name: "\(prefix)\(name)", role: role, fulfilled: fulfilled.map { "\(prefix)\($0)" }, properties: draw.propertiesAreReversed ? properties.reversed() : properties).source
		}
		func afterTown(_ town: Int) -> String {
			draw.quietTypeCounts[town] == 0 ? "Town\((town + 1) % townCount)" : "Quiet\(town)Number0"
		}
		func window(_ number: Int) -> GraphFuzzerDrawnType.Property {
			let window = "\(prefix)Window\(number)"
			let fulfilledByType = "@Instantiated(fulfilledByType: \"\(window)\")"
			return switch draw.streets[number - 1].windowForm {
			case .onlyIfAvailable: .instantiatedOnlyIfAvailable("window", "(any \(window))?")
			case .builder: GraphFuzzerDrawnType.Property(attribute: fulfilledByType, label: "windowBuilder", type: "ErasedInstantiator<(), any \(window)>")
			case .sendableBuilder: GraphFuzzerDrawnType.Property(attribute: fulfilledByType, label: "windowBuilder", type: "SendableErasedInstantiator<(), any \(window)>")
			case .lazy: .instantiated("window", "LazilyInstantiated<any \(window)>")
			}
		}
		func panes(inLibrary: Bool) -> [String] {
			numbers.filter { draw.streets[$0 - 1].paneIsInLibrary == inLibrary }.map { number in
				let builder = draw.streets[number - 1].opensNextBySendableBuilder ? "SendableInstantiator" : "Instantiator"
				let lamp = draw.lampNumber(readAt: number).map { [GraphFuzzerDrawnType.Property.received("lamp\($0)", "\(prefix)Lamp\($0)")] } ?? []
				return type("Pane\(number)", fulfilling: "Window\(number)", lamp + [.instantiated("nextBuilder", "\(builder)<\(prefix)\(afterTown((number - 1) / 2))>")])
			}
		}
		let plans = numbers.flatMap { number in
			["Window", "Home", "Den"].map { "public protocol \(prefix)\($0)\(number): Sendable {}" } + [
				type("Lamp\(number)"),
				type("Block\(number)", library, [GraphFuzzerDrawnType.Property(attribute: "@Instantiated(fulfilledByType: \"\(prefix)House\(number)\")", label: "houseBuilder", type: "ErasedInstantiator<(), any \(prefix)Home\(number)>")]),
			]
		}
		let houses = numbers.map { type("House\($0)", library, fulfilling: "Home\($0)", [.instantiated("lamp\($0)", "\(prefix)Lamp\($0)"), .instantiated("den", "any \(prefix)Den\($0)")]) }
		let rooms = numbers.map { type("Room\($0)", library, fulfilling: "Den\($0)", [window($0)]) }
		let streets = numbers.map { type("Street\($0)", library, [.instantiated("block", "\(prefix)Block\($0)")]) }
		let towns = (0..<townCount).flatMap { town in
			let quietTypeCount = draw.quietTypeCounts[town]
			return [type("Town\(town)", library, [2 * town + 1, 2 * town + 2].map { .instantiated("street\($0)", "\(prefix)Street\($0)") })]
				+ (0..<quietTypeCount).map { index in
					type("Quiet\(town)Number\(index)", library, [.instantiated("next", "\(prefix)\(index + 1 < quietTypeCount ? "Quiet\(town)Number\(index + 1)" : "Town\((town + 1) % townCount)")")])
				}
		}
		let root = type("Root", .root, numbers.map { .instantiated("lamp\($0)", "\(prefix)Lamp\($0)") } + [.instantiated("town", "\(prefix)Town0")])
		return [("Plans", plans), ("Houses", houses), ("Rooms", rooms), ("Streets", streets), ("Towns", panes(inLibrary: true) + towns), ("App", panes(inLibrary: false) + [root])]
	}
}
