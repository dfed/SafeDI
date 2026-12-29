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

/// The small apps whose mock takes two values of one label for types of a loop, short or long, and generated with fewer ways
/// to follow than the loop has. They are listed cell by cell rather than drawn by seed.
///
/// `Step0` (`generateMock: true`) leads through a ladder of steps, each to the next two, to `Near` and `Far`. A `ShadeHolder` beneath
/// both reads `lamp` as a `Shade`, and a `LampHolder` beneath `Far` as a `Lamp`; no type builds either, so the mock takes them. One
/// keeps the plain label and the other is named with its type. Which one takes a search of the loop’s ways, and SafeDI 2.4.6
/// needed twice as long for each step of the ladder. SafeDI now follows one way of those that go on alike, and at most a fixed
/// number of them, and past it says so by the names. Few apps have a loop past that number, so the judge binds a lower one for
/// those cells (`mostWays`).
///
/// The probe hands both values over under the names that the cell expects, so another name doesn’t compile, and reads both, near
/// and far, on two rounds of the loop.
///
/// In the cells from 12 on, a `Lantern` beside the `LampHolder` makes a `Lamp` too, the mock is a public one, or both.
///
/// Every type’s name starts with `L<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// Cells not listed, each with its reason:
/// - A loop with as many ways as SafeDI follows, or one more: `SafeDIToolMockParameterHidingTests` holds the exact limit.
/// - More than one mock that enters the loop: the same suite counts that its ways are searched once.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerLoopPastWayLimitDraw {
	struct Cell: Equatable {
		let number: Int
		let size: Size
		let buildersAreSendable: Bool
		/// Whether two types make a `Lamp`, so the mock hands one value to both or, in `Sendable` functions, each its own.
		let severalTypesMakeLamp: Bool
		let mockIsPublic: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"L\(number)_"
		}

		/// How many steps the ladder has.
		var stepCount: Int {
			switch size {
			case .short: 6
			case .long, .longPastLimit: 14
			}
		}
	}

	/// How the loop’s ways compare with what SafeDI follows.
	enum Size: CaseIterable {
		/// Few ways, however they are counted.
		case short
		/// Tens of thousands of ways, most of which go on alike.
		case long
		/// The same loop, of whose ways SafeDI may follow only `mostWays`.
		case longPastLimit
	}

	/// The ways that SafeDI may follow where it generates a cell of `Size.longPastLimit`.
	static let mostWays = 1 << 10

	static let cells: [Cell] = [(false, false), (true, false), (false, true), (true, true)].flatMap { severalTypesMakeLamp, mockIsPublic in
		Size.allCases.flatMap { size in
			[false, true].flatMap { buildersAreSendable in
				[false, true].map { isReversed in
					(size: size, buildersAreSendable: buildersAreSendable, severalTypesMakeLamp: severalTypesMakeLamp, mockIsPublic: mockIsPublic, isReversed: isReversed)
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(
			number: number,
			size: choices.size,
			buildersAreSendable: choices.buildersAreSendable,
			severalTypesMakeLamp: choices.severalTypesMakeLamp,
			mockIsPublic: choices.mockIsPublic,
			isReversed: choices.isReversed,
		)
	}

	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", _ properties: [(declaration: String, label: String, type: String)]) -> String {
			let properties = cell.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable, @unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(properties.map { "    \($0.declaration) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func value(_ label: String, _ name: String) -> (declaration: String, label: String, type: String) {
			("@Instantiated", label, prefix + name)
		}
		func builder(_ label: String, of name: String) -> (declaration: String, label: String, type: String) {
			("@Instantiated", label, "\(cell.buildersAreSendable ? "Sendable" : "")Instantiator<\(prefix)\(name)>")
		}
		let values = ["Shade", "Lamp"].map { name in
			"""
			public final class \(prefix)\(name): Sendable {
			    public init() {}
			}

			"""
		}
		let steps = (0..<cell.stepCount).map { index in
			type(
				"Step\(index)",
				attribute: index == 0 ? "@Instantiable(generateMock: \(cell.mockIsPublic ? ".public" : "true"))" : "@Instantiable",
				[index + 1 < cell.stepCount ? value("next", "Step\(index + 1)") : builder("nearBuilder", of: "Near")]
					+ [index + 2 < cell.stepCount ? builder("shortcutBuilder", of: "Step\(index + 2)") : value("far", "Far")],
			)
		}
		let types = values + steps + [
			type("Near", [value("far", "Far"), value("shade", "ShadeHolder")]),
			type("Far", [value("shade", "ShadeHolder"), value("last", "Last")]),
			type("ShadeHolder", [("@Received", "lamp", "\(prefix)Shade"), builder("nearBuilder", of: "Near")]),
			type("Last", [value("lampHolder", "LampHolder")] + (cell.severalTypesMakeLamp ? [value("lantern", "Lantern")] : []) + [builder("againBuilder", of: "Step0")]),
			type("LampHolder", [value("lamp", "Lamp")]),
		] + (cell.severalTypesMakeLamp ? [type("Lantern", [value("lamp", "Lamp")])] : [])
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + types.joined(separator: "\n")])]
	}

	/// The probe of `cell`’s graph: whether each holder on each of two rounds has the value that the test hands over for it.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		let toLastStep = String(repeating: ".next", count: cell.stepCount - 1)
		// A public mock takes a builder of the value that a type of its tree instantiates, whose name the limit doesn’t change.
		let valuesHandedOver = if cell.mockIsPublic {
			"lamp: shade, \(prefix.lowercased())LampBuilder: { lamp }" + (cell.buildersAreSendable ? ", \(prefix.lowercased())LampSendableBuilder: { lamp }" : "")
		} else if cell.size == .longPastLimit {
			"lamp: shade, lamp_\(prefix)Lamp: lamp"
		} else {
			"lamp_\(prefix)Shade: shade, lamp: lamp"
		}
		let statements = [
			"let shade = \(prefix)Shade()",
			"let lamp = \(prefix)Lamp()",
			"func isRight(_ far: \(prefix)Far) -> Bool { far.shade.lamp === shade && far.last.lampHolder.lamp === lamp\(cell.severalTypesMakeLamp ? " && far.last.lantern.lamp === lamp" : "") }",
			"func read(_ step: \(prefix)Step\(cell.stepCount - 1)) -> String { let near = step.nearBuilder.instantiate(); return \"\\(isRight(step.far)) \\(isRight(near.far)) \\(near.shade.lamp === shade)\" }",
			"let first = \(prefix)Step0.mock(\(valuesHandedOver))\(toLastStep)",
			"let second = first.far.last.againBuilder.instantiate()\(toLastStep)",
			"return read(first) + \" \" + read(second)",
		]
		return [
			.init(
				name: "lamps",
				expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
				expected: Array(repeating: "true", count: 6).joined(separator: " "),
			),
		]
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "loop past the limit of ways, cell \(cell.number)", modules: modules(of: cell), probePaths: probePaths(of: cell))
	}
}
