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

/// The draw of a value that a test sets in a mock whose types depend on each other in a loop: which rounds of the loop get it.
/// One graph is one mock.
///
/// `Porch` is the mocked type, and `Room`, `Nook` and in some graphs `Hall` make up a loop, in which each builds the next and
/// one builds the first again. `Porch` stands outside the loop and enters it at `Room`, through a property like the one that
/// closes the loop, or one of another label or another form of builder; or it is a type of the loop itself (`Entry`). In some
/// graphs it enters the loop a second time at `Nook` (`side`), and in some another type of the loop is mocked as well.
/// `Shed`, which one or more types build, instantiates `lamp: Lamp?` only if available. In most graphs a type of the loop
/// requires a `lamp` that is something else, a `Fan` or a builder (`OtherLamp`), and so takes the label for itself and every
/// type beneath it.
///
/// In others that type makes a `Lamp` of its own, which needs the property that goes on in the loop (`OtherLamp.own`).
///
/// `mock()` takes the `Lamp` as an override, a public mock as an argument (`isPublic`). What a `Shed` holds follows from the way that leads to it (`holdsValue`): it gets
/// the `Lamp` set unless a type on the way requires the other `lamp`. A property that a second type on the way declares alike,
/// with the same label and type, is built as it was the first time, so what it builds holds what it held then. A type that makes its own `Lamp` hands that
/// one to its `Shed`, and everything the loop builds from there on holds `nil`, in every round.
/// SafeDI 2.4.6 builds these values in every graph of the draw whose other `lamp` is no `Lamp`. An app provides one `lamp`
/// alone there, so only a mock can hold both. Where a type makes its own `Lamp`, an app holds these values, and 2.4.6’s mock
/// gives the later rounds the value in some graphs.
///
/// Every type’s name starts with `E<seed>_`, so that the comparator compiles many seeds’ graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges.
///
/// Cells not drawn, each with its reason:
/// - A `Sendable` builder on the loop: `GraphFuzzerSetOptionalMockValueDraw` draws a loop’s value beside a `@Sendable` function.
/// - `Shed` receiving a builder or a lazy value: whether two forms of one label are one parameter of `mock()` is not what this
///   draw reads, and the loop hands each on in the same way.
/// - `side` built by value, beside a property built by value, beside one like the property that closes the loop, on a
///   `Porch` that builds no `Shed`, or in a loop where a type other than `Nook` requires the other `lamp`: SafeDI 2.4.6 then
///   gives the later rounds the value in some graphs and not in others.
/// - `Porch` building `Room` by value under the label of a builder that closes the loop: SafeDI 2.4.6 gives the later rounds
///   the value in some of these graphs and not in others.
/// - A type that makes its own `Lamp` and goes on in the loop by value: the loop then needs the `Lamp` before the type that
///   the `Lamp` needs.
/// - The integrations apart: the graph is one module without a library type, which both write alike.
enum GraphFuzzerMockLoopEntryDraw {
	/// "LoopEntr" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6F6F70456E7472

	/// How a type builds another.
	enum Edge: String, CaseIterable, Equatable {
		case value
		case instantiator
		case lazy

		func spelling(of type: String) -> String {
			switch self {
			case .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			case .lazy:
				"LazilyInstantiated<\(type)>"
			}
		}

		/// The step a probe takes across this edge, after the property’s label.
		var step: String {
			switch self {
			case .value:
				""
			case .instantiator:
				".instantiate()"
			case .lazy:
				".instance"
			}
		}
	}

	enum TypeName: String, CaseIterable, Equatable {
		case porch = "Porch"
		case room = "Room"
		case nook = "Nook"
		case hall = "Hall"
	}

	/// How the mocked type stands to the loop.
	enum Entry: String, CaseIterable, Equatable {
		/// Outside the loop, with a property of the label and form of the one that closes the loop.
		case likeTheClosingProperty
		/// Outside the loop, with a property of another label.
		case underAnotherLabel
		/// Outside the loop, with a property of the same label and another form of builder.
		case asAnotherForm
		/// The mocked type is a type of the loop.
		case insideTheLoop
	}

	/// What a type of the loop requires as its `lamp` instead of a `Lamp`.
	enum OtherLamp: String, CaseIterable, Equatable {
		case fan
		case builder
		/// A `Lamp` that the type makes itself, after what the loop goes on with.
		case own

		func spelling(typePrefix: String) -> String {
			switch self {
			case .own:
				"\(typePrefix)Lamp"
			case .fan:
				"\(typePrefix)Fan"
			case .builder:
				"Instantiator<\(typePrefix)Lamp>"
			}
		}
	}

	/// A property that builds a type of the graph.
	struct Step: Equatable {
		let label: String
		let edge: Edge
		let type: TypeName
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let entry: Entry
		/// The properties of each type that build another, in the order of `TypeName`’s cases.
		let steps: [TypeName: [Step]]
		/// The types that build a `Shed`.
		let sheds: Set<TypeName>
		let otherLamp: OtherLamp?
		/// The type that requires `otherLamp`.
		let otherLampOwner: TypeName
		/// The type of the loop that is mocked beside `Porch`.
		let secondMock: TypeName?
		/// Whether `Porch`’s mock is public.
		let isPublic: Bool
		let shedIsFirst: Bool
		let isReversed: Bool

		var typePrefix: String {
			"E\(seed)_"
		}

		/// Whether `Porch` opens a second type of the loop.
		var hasSide: Bool {
			steps[.porch]?.contains { $0.label == "side" } == true
		}

		/// Whether every loop has an `Instantiator`, without which SafeDI refuses it.
		var opensEveryLoop: Bool {
			TypeName.allCases.allSatisfy { start in
				var reached = [TypeName]()
				var open = [start]
				while let type = open.popLast() {
					for step in steps[type] ?? [] where step.edge != .instantiator && !reached.contains(step.type) {
						reached.append(step.type)
						open.append(step.type)
					}
				}
				return !reached.contains(start)
			}
		}

		/// The ways of up to five steps from `Porch` to a type that builds a `Shed`.
		var ways: [[Step]] {
			var ways = [[Step]]()
			var open: [[Step]] = [[]]
			while !open.isEmpty {
				var next = [[Step]]()
				for way in open {
					let type = way.last?.type ?? .porch
					if sheds.contains(type) {
						ways.append(way)
					}
					if way.count < 5 {
						next += (steps[type] ?? []).map { way + [$0] }
					}
				}
				open = next
			}
			return ways
		}

		/// What the `Shed` at the end of a way holds.
		enum Held: String {
			/// The `Lamp` that a test sets.
			case set
			/// The `Lamp` that a type makes itself.
			case another
			case none = "nil"
		}

		/// What the `Shed` at the end of `way` holds.
		func held(at way: [Step]) -> Held {
			let owner = otherLamp == nil ? nil : otherLampOwner
			if otherLamp == .own {
				return if (way.last?.type ?? .porch) == owner {
					.another
				} else {
					way.contains { $0.type == owner } ? .none : .set
				}
			}
			var isTaken = false
			var isTakenByStep = [String: Bool]()
			var type = TypeName.porch
			for step in way {
				isTaken = isTaken || type == owner
				// The label and form name the property: opened again, it is built as it was the first time.
				let name = "\(step.label): \(step.edge.spelling(of: step.type.rawValue))"
				isTaken = isTakenByStep[name] ?? isTaken
				isTakenByStep[name] = isTaken
				type = step.type
			}
			return isTaken || type == owner ? .none : .set
		}

		/// The property that `Lamp` needs, where a type makes its own.
		var stepLampNeeds: Step? {
			otherLamp == .own ? steps[otherLampOwner]?.first : nil
		}
	}

	/// The draw of `seed`: the first of its stream that SafeDI accepts and whose test value reaches a `Shed`, since `mock()` has
	/// no parameter for it otherwise.
	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		while true {
			let draw = candidate(seed: seed, random: &random)
			if draw.opensEveryLoop, draw.stepLampNeeds?.edge != .value, draw.ways.contains(where: { draw.held(at: $0) == .set }) {
				return draw
			}
		}
	}

	/// `App`, the one module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		[ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + declarations(of: draw).joined(separator: "\n")])]
	}

	/// The probe of `draw`’s graph, which sets the `Lamp` and reads the `Shed` at the end of every way.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		let label = switch draw.otherLamp {
		case .fan, .builder:
			"lamp_\(prefix)Lamp"
		case .own, nil:
			"lamp"
		}
		let lamp = draw.stepLampNeeds.map { "\(prefix)Lamp(\($0.label): .init { fatalError() })" } ?? "\(prefix)Lamp()"
		let arguments = draw.isPublic ? "\(label): set" : "safeDIOverrides: .init(\(label): set)"
		let lamps = draw.ways.map { way in
			"porch" + way.map { ".\($0.label)\($0.edge.step)" }.joined() + ".shed.lamp"
		}
		return [
			.init(
				name: "lamp",
				expression: "{ () -> String in let set = \(lamp); let porch = \(prefix)Porch.mock(\(arguments)); let lamps: [\(prefix)Lamp?] = [\(lamps.joined(separator: ", "))]; return lamps.map { $0 == nil ? \"nil\" : $0 === set ? \"set\" : \"another\" }.joined(separator: \" \") }()",
				expected: draw.ways.map { draw.held(at: $0).rawValue }.joined(separator: " "),
			),
		]
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "mock loop entry seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}

	// MARK: Private

	private static func candidate(seed: UInt64, random: inout GraphFuzzerRandomNumberGenerator) -> Draw {
		let entry = random.element(of: Entry.allCases)
		let loop: [TypeName] = (entry == .insideTheLoop ? [.porch] : []) + [.room, .nook] + (random.percentChance(35) ? [.hall] : [])
		var steps = [TypeName: [Step]]()
		for (index, type) in loop.enumerated() {
			let next = loop[(index + 1) % loop.count]
			// One edge at least is not by value, or the loop’s types would hold themselves.
			let edge = index == loop.count - 1 ? random.element(of: [Edge.instantiator, .instantiator, .lazy]) : random.element(of: [Edge.value, .instantiator, .instantiator, .lazy])
			steps[type] = [Step(label: "\(next.rawValue.lowercased())\(random.percentChance(50) ? "Builder" : "")", edge: edge, type: next)]
		}
		if entry != .insideTheLoop, let closing = steps[loop[loop.count - 1]]?.first {
			let edge = switch entry {
			case .likeTheClosingProperty, .insideTheLoop:
				closing.edge
			case .underAnotherLabel:
				random.element(of: Edge.allCases)
			case .asAnotherForm:
				closing.edge == .lazy ? Edge.instantiator : .lazy
			}
			steps[.porch] = [Step(label: entry == .underAnotherLabel ? "entry" : closing.label, edge: edge, type: .room)]
		}
		if entry != .likeTheClosingProperty, steps[.porch]?.first?.edge != .value, random.percentChance(40) {
			let side = Step(label: "side", edge: random.element(of: [.instantiator, .lazy]), type: .nook)
			steps[.porch] = random.percentChance(50) ? (steps[.porch] ?? []) + [side] : [side] + (steps[.porch] ?? [])
		}
		let types = TypeName.allCases.filter { steps[$0] != nil }
		let loopTypes = types.filter { $0 != .porch }
		var sheds = Set(types.filter { _ in random.percentChance(45) })
		sheds.insert(random.element(of: types))
		let hasSide = steps[.porch]?.contains { $0.label == "side" } == true
		if hasSide {
			sheds.insert(.porch)
		}
		return Draw(
			seed: seed,
			entry: entry,
			steps: steps,
			sheds: sheds,
			otherLamp: random.percentChance(85) ? random.element(of: OtherLamp.allCases) : nil,
			otherLampOwner: hasSide ? .nook : random.element(of: loopTypes),
			secondMock: random.percentChance(50) ? random.element(of: loopTypes) : nil,
			isPublic: random.percentChance(35),
			shedIsFirst: random.percentChance(50),
			isReversed: random.percentChance(50),
		)
	}

	private static func declarations(of draw: Draw) -> [String] {
		let prefix = draw.typePrefix
		return [
			declaration(of: "\(prefix)Lamp", mock: nil, draw.stepLampNeeds.map { [("@Received", $0.label, $0.edge.spelling(of: prefix + $0.type.rawValue))] } ?? []),
			declaration(of: "\(prefix)Fan", mock: nil, []),
			declaration(of: "\(prefix)Shed", mock: nil, [("@Received(onlyIfAvailable: true)", "lamp", "\(prefix)Lamp?")]),
		] + TypeName.allCases.compactMap { type in
			draw.steps[type].map { steps in
				var properties = steps.map { ("@Instantiated", $0.label, $0.edge.spelling(of: prefix + $0.type.rawValue)) }
				if draw.sheds.contains(type) {
					properties.insert(("@Instantiated", "shed", "\(prefix)Shed"), at: draw.shedIsFirst ? 0 : properties.count)
				}
				if let otherLamp = draw.otherLamp, type == draw.otherLampOwner {
					properties.append((otherLamp == .own ? "@Instantiated" : "@Received", "lamp", otherLamp.spelling(typePrefix: prefix)))
				}
				let mock: String? = if type == .porch {
					draw.isPublic ? ".public" : "true"
				} else {
					type == draw.secondMock ? "true" : nil
				}
				return declaration(of: prefix + type.rawValue, mock: mock, draw.isReversed ? properties.reversed() : properties)
			}
		}
	}

	private static func declaration(of name: String, mock: String?, _ properties: [(attribute: String, label: String, type: String)]) -> String {
		"""
		@Instantiable\(mock.map { "(generateMock: \($0))" } ?? "")
		public final class \(name): Instantiable, @unchecked Sendable {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}

		"""
	}
}
