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

/// The small apps in which a type reads a plain lazy value and a `SendableInstantiator` in a loop opens it again. They are
/// listed cell by cell rather than drawn by seed.
///
/// `Home` holds a `Lamp` in a `LazilyInstantiated` and builds a `Room`, whose `Hall` opens `Room` again, itself or through a
/// `Passage`. The function of the `SendableInstantiator` can't capture the wrapper: it takes the instance, which the type
/// that opens it has read already. `Room` also opens a `Porch`, which makes a `Lamp` of its own for the rooms beneath it.
/// The code once captured the wrapper, which Swift 6 refuses.
///
/// The probe walks three rooms deep and reads that every reader gets the nearest `Lamp`, and how many exist before the first
/// room is opened: a repair that hands the instance on may make none earlier. SafeDI 2.4.6 reads the same in every cell.
///
/// Every type’s name starts with `K<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// Cells not listed, each with its reason:
/// - No type around the `SendableInstantiator` reads the value: the capture is the app’s own, which the compiler reports.
/// - A type beneath the `SendableInstantiator` receives the wrapper itself: SafeDI reports it.
/// - No `Porch`: SafeDI 2.4.6 reports the capture.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerLazyValueReadBesideSendableLoopDraw {
	struct Cell: Equatable {
		let number: Int
		/// Whether `Home` is mocked, and otherwise an app’s root.
		let isMock: Bool
		/// Whether `Room` reads the value, and otherwise `Hall`, which `Room` then holds.
		let roomReads: Bool
		/// Whether `Hall` opens a `Passage` that builds the next `Room`.
		let opensPassage: Bool
		/// Whether every type declares its properties in the opposite order.
		let isReversed: Bool
		/// Whether `Passage` reads the value too, and `Room` only if it’s available: the functions then take it twice.
		let passageReads: Bool
		/// Whether each type that reads the value receives it under another name, which its function binds first.
		let isRenamed: Bool

		var typePrefix: String {
			"K\(number)_"
		}

		/// The name the types that read the value receive it under.
		var readerLabel: String {
			isRenamed ? "currentLamp" : "lamp"
		}
	}

	static let cells: [Cell] = (0..<20).map { cell(numbered: $0, isRenamed: false) } + (20..<40).map { cell(numbered: $0, isRenamed: true) }

	/// The cell numbered `number`: the last four of each twenty are the ones in which `Passage` reads the value too.
	private static func cell(numbered number: Int, isRenamed: Bool) -> Cell {
		let form = number % 20
		return if form < 16 {
			Cell(number: number, isMock: form & 1 == 0, roomReads: form & 2 == 0, opensPassage: form & 4 == 0, isReversed: form & 8 == 0, passageReads: false, isRenamed: isRenamed)
		} else {
			Cell(number: number, isMock: form & 1 == 0, roomReads: true, opensPassage: true, isReversed: form & 2 == 0, passageReads: true, isRenamed: isRenamed)
		}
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
		func reader(onlyIfAvailable: Bool) -> (declaration: String, label: String, type: String) {
			let arguments = (cell.isRenamed ? ["fulfilledByDependencyNamed: \"lamp\"", "ofType: \(prefix)Lamp.self"] : []) + (onlyIfAvailable ? ["onlyIfAvailable: true"] : [])
			return (arguments.isEmpty ? "@Received" : "@Received(\(arguments.joined(separator: ", ")))", cell.readerLabel, "\(prefix)Lamp\(onlyIfAvailable ? "?" : "")")
		}
		let roomBuilder = (declaration: "@Instantiated", label: "roomBuilder", type: "SendableInstantiator<\(prefix)Room>")
		let types = [
			"""
			@Instantiable
			public final class \(prefix)Lamp: Instantiable, Sendable {
			    public init() { \(prefix)lampCount += 1 }
			}
			nonisolated(unsafe) var \(prefix)lampCount = 0

			""",
			type("Room", (cell.roomReads ? [reader(onlyIfAvailable: cell.passageReads)] : []) + [
				("@Instantiated", "hall", "\(prefix)Hall"),
				("@Instantiated", "porchBuilder", "Instantiator<\(prefix)Porch>"),
			]),
			type("Hall", (cell.roomReads ? [] : [reader(onlyIfAvailable: false)]) + [
				cell.opensPassage ? ("@Instantiated", "passageBuilder", "SendableInstantiator<\(prefix)Passage>") : roomBuilder,
			]),
			type("Porch", [("@Instantiated", "lamp", "SendableLazilyInstantiated<\(prefix)Lamp>"), roomBuilder]),
			type("Home", attribute: cell.isMock ? "@Instantiable(generateMock: true)" : "@Instantiable(isRoot: true)", [
				("@Instantiated", "lamp", "LazilyInstantiated<\(prefix)Lamp>"),
				("@Instantiated", "room", "\(prefix)Room"),
			]),
		] + (cell.opensPassage ? [type("Passage", (cell.passageReads ? [reader(onlyIfAvailable: false)] : []) + [("@Instantiated", "roomBuilder", "Instantiator<\(prefix)Room>")])] : [])
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + types.joined(separator: "\n")])]
	}

	/// The probe of `cell`’s graph.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		let lamp = cell.roomReads ? cell.readerLabel : "hall.\(cell.readerLabel)"
		let opensNext = cell.opensPassage ? "passageBuilder.instantiate().roomBuilder.instantiate()" : "roomBuilder.instantiate()"
		let statements = [
			"let home = \(prefix)Home\(cell.isMock ? ".mock" : "")()",
			"let made = \(prefix)lampCount",
			"let lamp = home.lamp.instance",
			"let second = home.room.hall.\(opensNext)",
			"let third = second.hall.\(opensNext)",
			"let porch = second.porchBuilder.instantiate()",
			"let beneath = porch.roomBuilder.instantiate()",
			"return \"\\(made) \\(home.room.\(lamp) === lamp) \\(second.\(lamp) === lamp) \\(third.\(lamp) === lamp) \\(porch.lamp.instance !== lamp) \\(beneath.\(lamp) === porch.lamp.instance) \\(beneath.hall.\(opensNext).\(lamp) === porch.lamp.instance)\"",
		]
		return [
			.init(
				name: "lamps",
				expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
				expected: "1 true true true true true true",
			),
		]
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "lazy value read beside a Sendable loop, cell \(cell.number)", modules: modules(of: cell), probePaths: probePaths(of: cell))
	}
}
