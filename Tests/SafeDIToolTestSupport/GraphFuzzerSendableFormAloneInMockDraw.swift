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

/// The small finished apps in which a test passes the `Sendable` builder alone of a place that a fill's call of a public mock
/// holds. They are listed cell by cell rather than drawn by seed.
///
/// `Kit`'s `Lamp` has a public mock and holds a `Shading`. Its `Wall`, which has one too, builds a `Frame` and a `Globe`, and
/// each of the two holds a `Paint`: two places of one label and type. `App`'s `Coat` fills `Paint` and calls `Lamp`'s mock, and
/// its `Shade` fills `Shading`. `House`, whose mock a test calls, builds a `Wall`, or a `Room` that builds one and leads back to
/// itself through a `Hall`.
///
/// The rule the probes follow is what SafeDI 2.4.6 does. The passed builder makes a coat's shade in every later round of a
/// loop with a `Sendable` way around, and otherwise where `Wall`'s mock builds the coat's place in a `@Sendable` function on
/// one of the ways to it. Every other coat's shade is `App`'s own, also where the other type's place, which has the same label
/// and type, is built in such a function.
///
/// Every type's name starts with `A<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// Two parents: always. `Frame` and `Globe` build `Coat`.
///
/// Cells not listed, each with its reason:
/// - No `Sendable` way anywhere: the mock takes no `Sendable` builder.
/// - Not judged yet: the first `Room` of a loop with a `Sendable` way, and a `Wall` that opens a `Frame` in both ways beside a
///   `Globe` it builds by value, which isn't listed. Whether the `Sendable` builder may also make what only plain code builds
///   there is undecided, and the manual leaves it open. One function builds the shade for both coats of such a `Wall`, so both
///   get the passed one, where 2.4.6 leaves the globe's to `App`.
/// - A test that passes the plain builder too: `GraphFuzzerPublicMockPlaceOnBothWaysDraw` lists it.
/// - A loop that closes through a fill: `GraphFuzzerPublicMockBuildersInLoopDraw` draws it.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerSendableFormAloneInMockDraw {
	/// What stands above the `Wall`.
	enum Above: CaseIterable, Equatable {
		case house
		case plainLoop
		case loopWithSendableWay
	}

	struct Cell: Equatable {
		let number: Int
		let above: Above
		/// Whether `Wall` builds its `Frame` through an `Instantiator`, and not as a value.
		let opensFrame: Bool
		/// Whether `Wall` builds its `Globe` through a `SendableInstantiator`, and not as a value.
		let opensGlobeSendably: Bool
		/// Whether `Wall` also builds a `Frame` through a `SendableInstantiator`.
		let opensSpareFrame: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"A\(number)_"
		}
	}

	static let cells: [Cell] = Above.allCases.flatMap { above in
		[false, true].flatMap { opensFrame in
			[false, true].flatMap { opensGlobeSendably in
				(opensGlobeSendably ? [false, true] : above == .loopWithSendableWay ? [false] : []).flatMap { opensSpareFrame in
					[false, true].map { isReversed in
						(above: above, opensFrame: opensFrame, opensGlobeSendably: opensGlobeSendably, opensSpareFrame: opensSpareFrame, isReversed: isReversed)
					}
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(number: number, above: choices.above, opensFrame: choices.opensFrame, opensGlobeSendably: choices.opensGlobeSendably, opensSpareFrame: choices.opensSpareFrame, isReversed: choices.isReversed)
	}

	/// The modules of `cell`: `Kit`, and `App`, which depends on it, each in a package of its own.
	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", conformance: String = "", initializer: String = "public init", _ properties: [(label: String, type: String)]) -> String {
			let properties = cell.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable\(conformance), @unchecked Sendable {
			    \(initializer)(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    @Instantiated public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		let paint = (label: "paint", type: "any \(prefix)Paint")
		let publicMock = "@Instantiable(generateMock: .public)"
		let kit = [
			"""
			public protocol \(prefix)Paint: Sendable {}

			public protocol \(prefix)Shading: Sendable {}

			public final class \(prefix)Note: \(prefix)Shading {
			    public init() {}
			}

			""",
			type("Lamp", attribute: publicMock, initializer: "init", [(label: "shade", type: "any \(prefix)Shading")]),
			type("Frame", initializer: "init", [paint]),
			type("Globe", initializer: "init", [paint]),
			type("Wall", attribute: publicMock, initializer: "init", [
				(label: "frame", type: cell.opensFrame ? "Instantiator<\(prefix)Frame>" : "\(prefix)Frame"),
				(label: "globe", type: cell.opensGlobeSendably ? "SendableInstantiator<\(prefix)Globe>" : "\(prefix)Globe"),
			] + (cell.opensSpareFrame ? [(label: "spareFrame", type: "SendableInstantiator<\(prefix)Frame>")] : [])),
		]
		let loop = [
			type("Room", [(label: "wall", type: "\(prefix)Wall"), (label: "hall", type: "Instantiator<\(prefix)Hall>")]),
			type("Hall", [(label: "room", type: "\(cell.above == .loopWithSendableWay ? "Sendable" : "")Instantiator<\(prefix)Room>")]),
		]
		let app = [
			type("Shade", attribute: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Shading.self])", conformance: ", \(prefix)Shading", []),
			type("Coat", attribute: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Paint.self])", conformance: ", \(prefix)Paint", [(label: "lamp", type: "\(prefix)Lamp")]),
			type("House", attribute: "@Instantiable(generateMock: true)", [cell.above == .house ? (label: "wall", type: "\(prefix)Wall") : (label: "room", type: "\(prefix)Room")]),
		] + (cell.above == .house ? [] : loop)
		return [
			ModuleFixture(name: "Kit", packageName: "kitpkg", swiftFileContentByFilePath: ["Kit.swift": "import SafeDI\n\n" + kit.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import Kit\nimport SafeDI\n\n" + app.joined(separator: "\n")], dependencies: ["Kit"]),
		]
	}

	/// How many rooms the probe opens after `House`'s own.
	private static let depth = 2

	/// Reads what makes the shade of each coat of every `Wall` the rule judges: the passed builder or `App`'s
	/// own type.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		let coats = [
			(name: "frame", place: "frame\(cell.opensFrame ? ".instantiate()" : "")", isPassed: cell.opensSpareFrame),
			(name: "globe", place: "globe\(cell.opensGlobeSendably ? ".instantiate()" : "")", isPassed: cell.opensGlobeSendably),
		] + (cell.opensSpareFrame ? [(name: "spare frame", place: "spareFrame.instantiate()", isPassed: true)] : [])
		let readWall = """
		func read(_ wall: \(prefix)Wall) -> String { \
		[\(coats.map { "(\"\($0.name)\", wall.\($0.place).paint)" }.joined(separator: ", "))].map { name, paint in \
		name + ": " + (((paint as? \(prefix)Coat)?.lamp.shade is \(prefix)Note) ? "passed" : "own") }.joined(separator: ", ") }
		"""
		let walls = cell.above == .house
			? ["let walls = [house.wall]"]
			: [
				"var room = house.room",
				"var walls: [\(prefix)Wall] = [\(cell.above == .plainLoop ? "room.wall" : "")]",
				"for _ in 0..<\(depth) { room = room.hall.instantiate().room.instantiate(); walls.append(room.wall) }",
			]
		let statements = [readWall, "let house = \(prefix)House.mock(a\(cell.number)_ShadingSendableBuilder: { \(prefix)Note() })"] + walls + ["return walls.map(read).joined(separator: \" / \")"]
		let readWallCount = switch cell.above {
		case .house: 1
		case .plainLoop: 1 + depth
		case .loopWithSendableWay: depth
		}
		let expected = coats.map { "\($0.name): \(cell.above == .loopWithSendableWay || $0.isPassed ? "passed" : "own")" }.joined(separator: ", ")
		return [.init(
			name: "sendable builder alone",
			expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
			expected: [String](repeating: expected, count: readWallCount).joined(separator: " / "),
		)]
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "`Sendable` builder alone in a mock, cell \(cell.number)", modules: modules(of: cell), probePaths: probePaths(of: cell))
	}
}
