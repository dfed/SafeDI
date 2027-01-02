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
import Testing

/// The small finished apps around a label that a public mock's type receives only if available, in another form than a type
/// beneath it requires. They are listed cell by cell rather than drawn by seed.
///
/// `Kit`'s `Porch` has a public mock. It receives `lamp` only if available in `ownForm`, and builds a `Room` that requires
/// `lamp` in `roomForm`, where the value may be missing. A `Motor` that nothing in `Kit` provides stands in `Porch` or, beside
/// it, in a `Shed`. `App`'s `House`, whose mock a test calls, builds a `Porch`, and its `Fan` fills `Motor` and requires the
/// lamp too, by value.
///
/// The values the probes expect are those of SafeDI 2.4.6, in every cell. `Room` always gets a lamp, the test's where an
/// override sets one, and so does the `Fan` that fills the place. In `Porch`'s own mock the lamp's other readers, `Porch` and
/// `Nook`, get one only where `Room` takes it by value: a builder or a lazy value for `Room` isn't opened for them. In the mock
/// of `House`, `Fan` takes the lamp by value, so `Nook` gets it too, and so does `Porch` where it takes a value or a lazy one.
///
/// Every type's name starts with `B<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// Two parents: always. `Room` and `Fan` read the lamp.
///
/// Cells not listed, each with its reason:
/// - `Porch` and `Room` in one form: there is no second form.
/// - A `Nook`, or a `Porch`, that reads the lamp by value only if available beside a `Room` with a lazy one: SafeDI refuses
///   the mock. `mock_throwsError_whenTypeReadsInstanceOfLazyValueThatMayBeMissingBesidePlace` pins the errors.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerPlaceBesideLabelInTwoFormsDraw {
	/// The form in which a type receives the lamp.
	enum Form: CaseIterable, Equatable {
		case value
		case builder
		case sendableBuilder
		case lazy
		case sendableLazy
		/// Another type under the lamp's label.
		case candle

		func type(prefix: String) -> String {
			switch self {
			case .value: "\(prefix)Lamp?"
			case .builder: "Instantiator<\(prefix)Lamp>?"
			case .sendableBuilder: "SendableInstantiator<\(prefix)Lamp>?"
			case .lazy: "LazilyInstantiated<\(prefix)Lamp>?"
			case .sendableLazy: "SendableLazilyInstantiated<\(prefix)Lamp>?"
			case .candle: "\(prefix)Candle?"
			}
		}

		/// What the name of an override of the lamp adds to the label where two forms of it stand apart.
		func entrySuffix(prefix: String) -> String {
			switch self {
			case .value: "\(prefix)Lamp_Optional"
			case .builder: "Instantiator__\(prefix)Lamp_Optional"
			case .sendableBuilder: "SendableInstantiator__\(prefix)Lamp_Optional"
			case .lazy: "LazilyInstantiated__\(prefix)Lamp"
			case .sendableLazy: "SendableLazilyInstantiated__\(prefix)Lamp"
			case .candle: "\(prefix)Candle_Optional"
			}
		}

		/// How the lamp's number is read from `lamp`, or `nil` where the label holds no lamp.
		var numberOfLamp: String? {
			switch self {
			case .value: "lamp?.number"
			case .builder, .sendableBuilder: "lamp?.instantiate().number"
			case .lazy, .sendableLazy: "lamp?.instance.number"
			case .candle: nil
			}
		}

		/// Whether the form may hold a lamp whose making is put off.
		var isLazy: Bool {
			switch self {
			case .lazy, .sendableLazy: true
			case .value, .builder, .sendableBuilder, .candle: false
			}
		}
	}

	struct Cell: Equatable {
		let number: Int
		let ownForm: Form
		let roomForm: Form
		/// Whether a `Shed` that `Porch` builds holds the place, and not `Porch` itself.
		let placeIsInShed: Bool
		/// Whether `Porch` also builds a `Nook`, which receives the lamp by value only if available.
		let hasNook: Bool
		/// Whether `Porch` and `Room` also receive a second label, `wick`, each in a form of its own.
		let hasWick: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"B\(number)_"
		}

		/// Whether the mock of `House` hands `Fan` the instance of `Room`'s lazy lamp: of two lazy ones it opens the one that isn't
		/// `Sendable`.
		var fanOpensLampOfRoom: Bool {
			ownForm == .sendableLazy && roomForm == .lazy
		}

		/// Whether `Room` is the first of `House`'s types that takes a lamp from the mock, so that its override stands first.
		var readsLampFirstInRoom: Bool {
			isReversed && !hasNook && !ownForm.isLazy && ownForm != .value
		}
	}

	static let cells: [Cell] = Form.allCases.flatMap { ownForm in
		Form.allCases.filter { $0 != ownForm && $0.numberOfLamp != nil && !(ownForm == .value && $0.isLazy) }.flatMap { roomForm in
			[false, true].flatMap { placeIsInShed in
				(roomForm.isLazy ? [false] : [false, true]).flatMap { hasNook in
					[false, true].flatMap { hasWick in
						[false, true].map { isReversed in
							(ownForm: ownForm, roomForm: roomForm, placeIsInShed: placeIsInShed, hasNook: hasNook, hasWick: hasWick, isReversed: isReversed)
						}
					}
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(number: number, ownForm: choices.ownForm, roomForm: choices.roomForm, placeIsInShed: choices.placeIsInShed, hasNook: choices.hasNook, hasWick: choices.hasWick, isReversed: choices.isReversed)
	}

	/// The modules of `cell`: `Kit`, and `App`, which depends on it, each in a package of its own.
	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", conformance: String = "", receiving received: [(label: String, type: String)] = [], onlyIfAvailable: Bool = false, instantiating instantiated: [(label: String, type: String)] = [], body: String = "") -> String {
			let received = received.map { (label: $0.label, type: $0.type, attribute: onlyIfAvailable ? "@Received(onlyIfAvailable: true)" : "@Received") }
			let instantiated = instantiated.map { (label: $0.label, type: $0.type, attribute: "@Instantiated") }
			let properties = cell.isReversed ? (received + instantiated).reversed() : received + instantiated
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable\(conformance) {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			\(body)
			}

			"""
		}
		func made(_ name: String, number: Int) -> String {
			"""
			@Instantiable
			public final class \(prefix)\(name): Instantiable, Sendable {
			    public init() { number = \(number) }
			    public init(number: Int) { self.number = number }
			    public let number: Int
			}

			"""
		}
		func numbers(lamp: String?) -> String {
			"    public var numbers: [Int?] { [\(([lamp, cell.hasWick ? "wick?.number" : nil].compactMap(\.self)).joined(separator: ", "))] }"
		}
		let motor = (label: "motor", type: "any \(prefix)Motor")
		let wick = cell.hasWick ? [(label: "wick", type: "\(prefix)Wick?")] : []
		let kit = [
			"""
			public protocol \(prefix)Motor { var numbers: [Int?] { get } }

			""",
			made("Lamp", number: 1),
			made("Wick", number: 2),
			made("Candle", number: 3),
			type(
				"Porch",
				attribute: "@Instantiable(generateMock: .public)",
				receiving: [(label: "lamp", type: cell.ownForm.type(prefix: prefix))] + (cell.hasWick ? [(label: "wick", type: "Instantiator<\(prefix)Wick>?")] : []),
				onlyIfAvailable: true,
				instantiating: [
					cell.placeIsInShed ? (label: "shed", type: "\(prefix)Shed") : motor,
					(label: "room", type: "\(prefix)Room"),
				] + (cell.hasNook ? [(label: "nook", type: "\(prefix)Nook")] : []),
			),
			type("Room", receiving: [(label: "lamp", type: cell.roomForm.type(prefix: prefix))] + wick, body: numbers(lamp: cell.roomForm.numberOfLamp)),
		] + (cell.placeIsInShed ? [type("Shed", instantiating: [motor])] : [])
			+ (cell.hasNook ? [type("Nook", receiving: [(label: "lamp", type: Form.value.type(prefix: prefix))], onlyIfAvailable: true)] : [])
		let app = [
			type("House", attribute: "@Instantiable(generateMock: true)", instantiating: [(label: "porch", type: "\(prefix)Porch")]),
			type("Fan", attribute: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Motor.self])", conformance: ", \(prefix)Motor", receiving: [(label: "lamp", type: Form.value.type(prefix: prefix))] + wick, body: numbers(lamp: Form.value.numberOfLamp)),
		]
		return [
			ModuleFixture(name: "Kit", packageName: "kitpkg", swiftFileContentByFilePath: ["Kit.swift": "import SafeDI\n\n" + kit.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import Kit\nimport SafeDI\n\n" + app.joined(separator: "\n")], dependencies: ["Kit"]),
		]
	}

	/// Reads the numbers of what every reader of `lamp` and `wick` got: without an override, and with each one alone.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		let readPorch = """
		func read(_ porch: \(prefix)Porch) -> String { \
		"own \\(porch.lamp == nil ? "nil" : "set") room \\(porch.room.numbers.map { $0 ?? 0 }) motor \\(porch.\(cell.placeIsInShed ? "shed." : "")motor.numbers.map { $0 ?? 0 })\
		\(cell.hasNook ? " nook \\(porch.nook.lamp?.number ?? 0)" : "")" }
		"""
		let lampOverride = "{ \(prefix)Lamp(number: 5) }"
		let entries = lampEntriesOfHouse(of: cell)
		let wickOverride = (name: "wick", entries: [(label: "wick", value: "{ \(prefix)Wick(number: 6) }")], room: 1, others: 1, wick: 6)
		func probe(ofMock mock: String, override: (name: String, entries: [(label: String, value: String)], room: Int, others: Int, wick: Int), motor: String?, ownIsSet: Bool, nookHasLamp: Bool) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			let overrides = override.entries.isEmpty ? "" : "safeDIOverrides: .init(\(override.entries.map { "\($0.label): \($0.value)" }.joined(separator: ", ")))"
			let wick = cell.hasWick ? [override.wick] : []
			let toy = motor.map { "struct Toy: \(prefix)Motor { let numbers: [Int?] = \($0) }; " } ?? ""
			let arguments = [motor.map { _ in "b\(cell.number)_MotorBuilder: { Toy() }" }, overrides.isEmpty ? nil : overrides].compactMap(\.self).joined(separator: ", ")
			return .init(
				name: "\(mock).mock, override \(override.name)",
				expression: "{ () -> String in \(toy)\(readPorch); return read(\(prefix)\(mock).mock(\(arguments))\(motor == nil ? ".porch" : "")) }()",
				expected: "own \(ownIsSet ? "set" : "nil") room \([override.room] + wick) motor \(motor ?? "\([override.others] + wick)")\(cell.hasNook ? " nook \(nookHasLamp ? override.others : 0)" : "")",
			)
		}
		let unset = (name: "none", entries: [(label: String, value: String)](), room: 1, others: 1, wick: 2)
		let overridesOfPorch = [unset, (name: "lamp", entries: [(label: "lamp", value: lampOverride)], room: 5, others: 5, wick: 2)] + (cell.hasWick ? [wickOverride] : [])
		let overridesOfHouse = [unset, (name: "lamp", entries: (cell.readsLampFirstInRoom ? entries.reversed() : entries).map { (label: $0, value: lampOverride) }, room: 5, others: 5, wick: 2)]
			+ (entries.count == 2 ? [
				(name: "\(entries[0]) alone", entries: [(label: entries[0], value: lampOverride)], room: 1, others: cell.fanOpensLampOfRoom ? 1 : 5, wick: 2),
				(name: "\(entries[1]) alone", entries: [(label: entries[1], value: lampOverride)], room: 5, others: cell.fanOpensLampOfRoom ? 5 : 1, wick: 2),
			] : [])
			+ (cell.hasWick ? [wickOverride] : [])
		return overridesOfPorch.map { probe(ofMock: "Porch", override: $0, motor: "[9]", ownIsSet: cell.ownForm.isLazy && cell.roomForm == .value, nookHasLamp: cell.roomForm == .value) }
			+ overridesOfHouse.map { probe(ofMock: "House", override: $0, motor: nil, ownIsSet: cell.ownForm.isLazy || cell.ownForm == .value, nookHasLamp: true) }
	}

	/// The entries of the overrides of `House`'s mock that hold the lamp: `lamp` where every reader can take one, and else one
	/// for what `Room` receives after one for every other reader.
	private static func lampEntriesOfHouse(of cell: Cell) -> [String] {
		guard cell.roomForm != .value, !cell.roomForm.isLazy || cell.ownForm.isLazy else { return ["lamp"] }
		return [cell.ownForm.isLazy ? cell.ownForm : .value, cell.roomForm].map { "lamp_\($0.entrySuffix(prefix: cell.typePrefix))" }
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "place beside a label in two forms, cell \(cell.number)", modules: modules(of: cell), probePaths: probePaths(of: cell))
	}
}
