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

/// The draw of an optional value that nothing builds, which a test sets in `mock()`: which of the types that instantiate it
/// only if available get the value that was set. One graph holds two mocks of `App`, which share no type.
///
/// `Yard` builds `Garage` in a `SendableInstantiator` and once more outside a `@Sendable` function, and `Garage` instantiates
/// `radio: Radio?` only if available. The value set reaches both, unless a type beneath `Yard` evaluates a value each time its
/// function runs (`Evaluation.isInAFunctionBeneathTheMock`): then the `Sendable` builder’s `Garage` holds `nil`, and the mock
/// compiles with a `Radio` that isn’t `Sendable` (`radioIsSendable`).
///
/// `Screen` opens `Door`, which opens `Hall`, whose `Shelf` opens `Hall` again under the same label: a loop that is entered
/// through one form of builder (`Loop.entry`) and goes on through another (`Loop.again`), erased to one of two protocols in some.
/// `Hall` instantiates `lamp: Lamp?` only if available. The value set reaches every round of a loop without a `@Sendable`
/// function, and the first round alone where one follows the entry, as long as `Shelf` opens `Hall` through another form than
/// `Door` does. Otherwise it reaches no type, and `mock()` has no parameter for it.
///
/// SafeDI 2.4.6 builds the same values in every cell of both mocks.
///
/// Every type’s name starts with `O<seed>_`, so that the comparator compiles many seeds’ graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own for each mock, so no corpus graph changes
/// with it.
///
/// Cells not drawn, each with its reason:
/// - A `Radio` that isn’t `Sendable` where the `@Sendable` function takes the value: Swift 6 refuses the capture, as with
///   2.4.6.
/// - A value received only if available: `SafeDIToolMockLoopUnprovidedReleasedValueTests` holds it.
/// - Two labels for `Hall`: `GraphFuzzerTwoLabelsOfOneTypeDraw` draws a loop’s type under two labels.
/// - A public mock: it takes a builder of such a value, which `SafeDIToolPublicMockReleasedValueTests` holds.
/// - Declaration order: each type’s order is drawn as written or reversed, not every permutation, since no type here has more
///   than three properties and what a type gets follows from the forms of its builders.
/// - The integrations apart: the graph is one module without a library type, which both write alike.
enum GraphFuzzerSetOptionalMockValueDraw {
	/// How a type builds another without a `@Sendable` function.
	enum PlainEdge: String, CaseIterable, Equatable {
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

	/// The value beside `radio` that a type of the mocked `Yard` evaluates, or doesn’t.
	enum Evaluation: String, CaseIterable, Equatable {
		case none
		/// `Shed`, built by value, instantiates `motor: Motor`, which nothing builds: `mock()` takes it plainly.
		case unbuiltValueOutsideSendableFunction
		/// `Shed`, built in a `SendableInstantiator`, instantiates `motor`: `mock()` takes it as a `@Sendable` autoclosure.
		case unbuiltValueInSendableFunction
		/// `Garage` instantiates `motor` itself.
		case unbuiltValueOfGarage
		/// `Garage`’s initializer has a parameter whose default is a `@Sendable` autoclosure.
		case defaultOfGarage
		/// `Shed`’s initializer has one, and `Shed` is built by value.
		case defaultOfShed
		/// The initializer of `Yard`, the mocked type, has one.
		case defaultOfMockedType

		/// Whether a type beneath the mocked one evaluates the value in the function that builds it.
		var isInAFunctionBeneathTheMock: Bool {
			switch self {
			case .none, .unbuiltValueOutsideSendableFunction, .defaultOfMockedType:
				false
			case .unbuiltValueInSendableFunction, .unbuiltValueOfGarage, .defaultOfGarage, .defaultOfShed:
				true
			}
		}

		/// Whether `mock()` takes `motor`.
		var takesMotor: Bool {
			switch self {
			case .none, .defaultOfGarage, .defaultOfShed, .defaultOfMockedType:
				false
			case .unbuiltValueOutsideSendableFunction, .unbuiltValueInSendableFunction, .unbuiltValueOfGarage:
				true
			}
		}
	}

	/// The first mock’s types: `Yard`, `Garage` and `Shed`.
	struct Yard: Equatable {
		/// "SetOptYd" in ASCII.
		static let randomSeedMask: UInt64 = 0x5365744F70745964

		let evaluation: Evaluation
		/// How `Yard` builds `Garage` beside its `SendableInstantiator`.
		let spareEdge: PlainEdge
		let radioIsSendable: Bool
		/// Whether `Annex`, a second mocked type, builds `Garage` too, beside a type that evaluates `motor` in a `@Sendable`
		/// function: what one mock hands on doesn’t follow from another’s types.
		let hasAnnex: Bool
		let isReversed: Bool
	}

	/// The form in which a type opens `Hall`.
	enum HallBuilder: String, CaseIterable, Equatable {
		case instantiator
		case sendableInstantiator
		case erasedToOpening
		case sendableErasedToOpening
		case erasedToClosing
		case sendableErasedToClosing

		var isSendable: Bool {
			switch self {
			case .instantiator, .erasedToOpening, .erasedToClosing:
				false
			case .sendableInstantiator, .sendableErasedToOpening, .sendableErasedToClosing:
				true
			}
		}

		func property(typePrefix: String) -> Property {
			let erased = "@Instantiated(fulfilledByType: \"\(typePrefix)Hall\")"
			let (attribute, type) = switch self {
			case .instantiator:
				("@Instantiated", "Instantiator<\(typePrefix)Hall>")
			case .sendableInstantiator:
				("@Instantiated", "SendableInstantiator<\(typePrefix)Hall>")
			case .erasedToOpening:
				(erased, "ErasedInstantiator<(), any \(typePrefix)Opening>")
			case .sendableErasedToOpening:
				(erased, "SendableErasedInstantiator<(), any \(typePrefix)Opening>")
			case .erasedToClosing:
				(erased, "ErasedInstantiator<(), any \(typePrefix)Closing>")
			case .sendableErasedToClosing:
				(erased, "SendableErasedInstantiator<(), any \(typePrefix)Closing>")
			}
			return Property(attribute: attribute, label: "hall", type: type)
		}
	}

	/// The second mock’s types: `Screen`, `Door`, `Hall` and `Shelf`.
	struct Loop: Equatable {
		/// "SetOptLp" in ASCII.
		static let randomSeedMask: UInt64 = 0x5365744F70744C70

		/// How `Door` opens `Hall`.
		let entry: HallBuilder
		/// How `Shelf` opens `Hall` again.
		let again: HallBuilder
		/// Whether `Hall` opens `Shelf` with a `SendableInstantiator`.
		let shelfIsSendable: Bool
		let isReversed: Bool

		/// The rounds of the loop that hold the value set.
		enum RoundsWithValue: String, CaseIterable, Equatable {
			case all
			case first
			case none
		}

		/// Whether both types open `Hall` through a plain erased builder, one of each protocol.
		var opensThroughTwoProtocols: Bool {
			!entry.isSendable && !again.isSendable && entry != again && entry != .instantiator && again != .instantiator
		}

		var roundsWithValue: RoundsWithValue {
			if entry.isSendable {
				.none
			} else if !shelfIsSendable, !again.isSendable {
				.all
			} else if entry == again {
				.none
			} else {
				.first
			}
		}
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let yard: Yard
		let loop: Loop

		var typePrefix: String {
			"O\(seed)_"
		}
	}

	struct Property {
		let attribute: String
		let label: String
		let type: String
	}

	static func draw(seed: UInt64) -> Draw {
		var yardRandom = GraphFuzzerRandomNumberGenerator(seed: seed ^ Yard.randomSeedMask)
		var loopRandom = GraphFuzzerRandomNumberGenerator(seed: seed ^ Loop.randomSeedMask)
		let evaluation = yardRandom.element(of: Evaluation.allCases)
		return Draw(
			seed: seed,
			yard: Yard(
				evaluation: evaluation,
				spareEdge: yardRandom.element(of: PlainEdge.allCases),
				radioIsSendable: yardRandom.percentChance(50) || !evaluation.isInAFunctionBeneathTheMock,
				hasAnnex: yardRandom.percentChance(50),
				isReversed: yardRandom.percentChance(50),
			),
			loop: Loop(
				// The value reaches no type of a loop entered through a `Sendable` builder, so most loops are entered plainly.
				entry: loopRandom.percentChance(80) ? loopRandom.element(of: HallBuilder.allCases.filter { !$0.isSendable }) : loopRandom.element(of: HallBuilder.allCases.filter(\.isSendable)),
				again: loopRandom.element(of: HallBuilder.allCases),
				shelfIsSendable: loopRandom.percentChance(50),
				isReversed: loopRandom.percentChance(50),
			),
		)
	}

	/// `App`, the one module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let content = "import SafeDI\n\n" + (yardDeclarations(of: draw) + loopDeclarations(of: draw)).joined(separator: "\n")
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": content])]
	}

	/// The probes of `draw`’s graph, each reading which types hold the value set.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		let motor = draw.yard.evaluation.takesMotor ? "motor: \(prefix)Motor(), " : ""
		let read = { (labels: String) in "return [\(labels)].map { $0 == nil ? \"nil\" : $0 === set ? \"set\" : \"another\" }.joined(separator: \" \")" }
		let lamp = draw.loop.roundsWithValue == .none ? "" : "safeDIOverrides: .init(lamp: set)"
		let expectedRounds = switch draw.loop.roundsWithValue {
		case .all:
			"set set set set"
		case .first:
			"set nil nil nil"
		case .none:
			"nil nil nil nil"
		}
		return [
			.init(
				name: "yard",
				expression: "{ () -> String in let set = \(prefix)Radio(); let yard = \(prefix)Yard.mock(\(motor)safeDIOverrides: .init(radio: set)); \(read("yard.spare\(draw.yard.spareEdge.step).radio, yard.garageBuilder.instantiate().radio")) }()",
				expected: draw.yard.evaluation.isInAFunctionBeneathTheMock ? "set nil" : "set set",
			),
			.init(
				name: "loop",
				expression: "{ () -> String in let set = \(prefix)Lamp(); var hall = \(prefix)Screen.mock(\(lamp)).doorBuilder.instantiate().hall.instantiate() as Any as! \(prefix)Hall; var lamps = [hall.lamp]; for _ in 1...3 { hall = hall.shelfBuilder.instantiate().hall.instantiate() as Any as! \(prefix)Hall; lamps.append(hall.lamp) }; return lamps.map { $0 == nil ? \"nil\" : $0 === set ? \"set\" : \"another\" }.joined(separator: \" \") }()",
				expected: expectedRounds,
			),
		]
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "set optional mock value seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}

	// MARK: Private

	private static func yardDeclarations(of draw: Draw) -> [String] {
		let prefix = draw.typePrefix
		let yard = draw.yard
		func type(_ name: String, attribute: String = "@Instantiable", hasEvaluatedDefault: Bool = false, _ properties: [Property]) -> String {
			declaration(of: prefix + name, attribute: attribute, hasEvaluatedDefault: hasEvaluatedDefault, yard.isReversed ? properties.reversed() : properties)
		}
		let motor = Property(attribute: "@Instantiated", label: "motor", type: "\(prefix)Motor")
		let garageBuilder = Property(attribute: "@Instantiated", label: "garageBuilder", type: "SendableInstantiator<\(prefix)Garage>")
		let shed: (property: Property, declaration: String)? = switch yard.evaluation {
		case .none, .unbuiltValueOfGarage, .defaultOfGarage, .defaultOfMockedType:
			nil
		case .unbuiltValueOutsideSendableFunction:
			(Property(attribute: "@Instantiated", label: "shed", type: "\(prefix)Shed"), type("Shed", [motor]))
		case .unbuiltValueInSendableFunction:
			(Property(attribute: "@Instantiated", label: "shed", type: "SendableInstantiator<\(prefix)Shed>"), type("Shed", [motor]))
		case .defaultOfShed:
			(Property(attribute: "@Instantiated", label: "shed", type: "\(prefix)Shed"), type("Shed", hasEvaluatedDefault: true, []))
		}
		let radio = Property(attribute: "@Instantiated(onlyIfAvailable: true)", label: "radio", type: "\(prefix)Radio?")
		return [
			"public final class \(prefix)Radio\(yard.radioIsSendable ? ": Sendable" : "") { public init() {} }\n",
			"public final class \(prefix)Motor: Sendable { public init() {} }\n",
			type("Garage", hasEvaluatedDefault: yard.evaluation == .defaultOfGarage, [radio] + (yard.evaluation == .unbuiltValueOfGarage ? [motor] : [])),
			type("Yard", attribute: "@Instantiable(generateMock: true)", hasEvaluatedDefault: yard.evaluation == .defaultOfMockedType, [
				garageBuilder,
				Property(attribute: "@Instantiated", label: "spare", type: yard.spareEdge.spelling(of: "\(prefix)Garage")),
			] + (shed.map { [$0.property] } ?? [])),
		] + (shed.map { [$0.declaration] } ?? []) + (yard.hasAnnex ? [
			type("Annex", attribute: "@Instantiable(generateMock: true)", [garageBuilder, Property(attribute: "@Instantiated", label: "porchBuilder", type: "SendableInstantiator<\(prefix)Porch>")]),
			type("Porch", [motor]),
		] : [])
	}

	private static func loopDeclarations(of draw: Draw) -> [String] {
		let prefix = draw.typePrefix
		let loop = draw.loop
		func type(_ name: String, attribute: String = "@Instantiable", conformances: String = "", _ properties: [Property]) -> String {
			declaration(of: prefix + name, attribute: attribute, conformances: conformances, loop.isReversed ? properties.reversed() : properties)
		}
		return [
			"public protocol \(prefix)Opening: Sendable {}\n",
			"public protocol \(prefix)Closing: Sendable {}\n",
			"public final class \(prefix)Lamp: Sendable { public init() {} }\n",
			type("Screen", attribute: "@Instantiable(generateMock: true)", [Property(attribute: "@Instantiated", label: "doorBuilder", type: "Instantiator<\(prefix)Door>")]),
			type("Door", [loop.entry.property(typePrefix: prefix)]),
			type("Hall", conformances: ", \(prefix)Opening, \(prefix)Closing", [
				Property(attribute: "@Instantiated", label: "shelfBuilder", type: "\(loop.shelfIsSendable ? "SendableInstantiator" : "Instantiator")<\(prefix)Shelf>"),
				Property(attribute: "@Instantiated(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?"),
			]),
			type("Shelf", [loop.again.property(typePrefix: prefix)]),
		]
	}

	private static func declaration(of name: String, attribute: String, conformances: String = "", hasEvaluatedDefault: Bool = false, _ properties: [Property]) -> String {
		let parameters = (hasEvaluatedDefault ? ["hint: @autoclosure @escaping @Sendable () -> String = String()"] : []) + properties.map { "\($0.label): \($0.type)" }
		return """
		\(attribute)
		public final class \(name): Instantiable\(conformances), @unchecked Sendable {
		    public init(\(parameters.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}

		"""
	}
}
