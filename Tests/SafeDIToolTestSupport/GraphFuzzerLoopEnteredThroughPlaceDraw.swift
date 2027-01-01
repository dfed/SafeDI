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

/// The small apps in which a library enters its own loop twice: once by itself and once through another library's place. They
/// are listed cell by cell rather than drawn by seed.
///
/// `Houses`' `House` makes a lamp, holds a `Hall` and opens `Doors`' `Porch`, whose place `post` `Houses`' `Pole` fills. Each
/// `Hall` makes a lamp of its own and holds a `Passage`, and so does each `Pole`, which only receives a lamp. A `Passage` opens the next
/// `Porch` and the next `Hall`, and has the place `window`, which `App`'s `Pane` fills. So the way through the porch leads to a
/// `Passage` beneath `House`'s lamp first and beneath a `Hall`'s in the next round. The order in which `House` and `Passage`
/// declare what they hold once decided whether the window of a later round was silently `nil`, so the cells vary both.
///
/// The probe walks four passages deep through every porch and hall, and reads whether each window is there and each window's
/// `Pane` and each `Pole` hold the lamp nearest above them. SafeDI 2.4.6 builds no cell right: it refuses those whose `Pane`
/// receives the lamp, and in the others hands later poles the lamp of a round before.
///
/// Every type's name starts with `E<number>_`, so that the comparator compiles many cells' graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// Cells not listed, each with its reason:
/// - Builders that are `Sendable`: `GraphFuzzerLoopThroughAnotherLibraryDraw` draws loops through another library with them.
/// - A lamp made late or lazily: `GraphFuzzerLoopValueMadeLateDraw` draws both.
/// - `Hall` and `Pole` with their properties in another order: the lamp comes before what reads it either way.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerLoopEnteredThroughPlaceDraw {
	/// What `Pane` does with the lamp.
	enum Receipt: CaseIterable, Equatable {
		case none
		case required
		case onlyIfAvailable
	}

	struct Cell: Equatable {
		let number: Int
		let receipt: Receipt
		let windowIsOnlyIfAvailable: Bool
		/// The order in which `House` declares its porch, its hall and its lamp.
		let orderOfHouse: [Int]
		/// The order in which `Passage` declares its porch, its hall and its window.
		let orderOfPassage: [Int]
		let integration: MultiModuleIntegration

		var typePrefix: String {
			"E\(number)_"
		}
	}

	/// Every pair of orders with a `Pane` that requires the lamp and a window only if available, and each order of either type
	/// once with each other pair of those two.
	static let cells: [Cell] = Receipt.allCases.flatMap { receipt in
		[true, false].flatMap { windowIsOnlyIfAvailable in
			orders.enumerated().flatMap { number, orderOfHouse in
				(receipt == .required && windowIsOnlyIfAvailable ? orders : [orders[(number * 5 + 1) % orders.count]]).map { orderOfPassage in
					(receipt: receipt, windowIsOnlyIfAvailable: windowIsOnlyIfAvailable, orderOfHouse: orderOfHouse, orderOfPassage: orderOfPassage)
				}
			}
		}
	}
	.enumerated()
	.map { number, choices in
		Cell(
			number: number,
			receipt: choices.receipt,
			windowIsOnlyIfAvailable: choices.windowIsOnlyIfAvailable,
			orderOfHouse: choices.orderOfHouse,
			orderOfPassage: choices.orderOfPassage,
			integration: (number + number / 6) & 1 == 1 ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	private static let orders = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]

	private typealias Property = (declaration: String, label: String, type: String)

	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", conformance: String = "", _ properties: [Property]) -> String {
			"""
			\(attribute)
			public final class \(prefix)\(name): Instantiable, \(conformance)@unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(properties.map { "    \($0.declaration) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let porch: Property = ("@Instantiated", "porchBuilder", "Instantiator<\(prefix)Porch>")
		let lamp: Property = ("@Instantiated", "lamp", "\(prefix)Lamp")
		let passage: Property = ("@Instantiated", "passage", "\(prefix)Passage")
		let house: [Property] = [porch, ("@Instantiated", "hall", "\(prefix)Hall"), lamp]
		let window: Property = cell.windowIsOnlyIfAvailable ? ("@Instantiated(onlyIfAvailable: true)", "window", "(any \(prefix)Window)?") : ("@Instantiated", "window", "any \(prefix)Window")
		let heldByPassage: [Property] = [porch, ("@Instantiated", "hallBuilder", "Instantiator<\(prefix)Hall>"), window]
		let heldByPane: [Property] = switch cell.receipt {
		case .none: []
		case .required: [("@Received", "lamp", "\(prefix)Lamp")]
		case .onlyIfAvailable: [("@Received(onlyIfAvailable: true)", "lamp", "\(prefix)Lamp?")]
		}
		func module(_ name: String, _ declarations: [String], dependencies: [String] = []) -> ModuleFixture {
			ModuleFixture(name: name, packageName: "\(name.lowercased())pkg", swiftFileContentByFilePath: ["\(name).swift": (dependencies + ["SafeDI"]).map { "import \($0)\n" }.joined() + "\n" + declarations.joined(separator: "\n")], dependencies: dependencies)
		}
		return [
			module("Doors", [
				"public protocol \(prefix)Post: AnyObject, Sendable {}\n",
				type("Porch", attribute: "@Instantiable(generateDependencyTree: true)", [("@Instantiated", "post", "any \(prefix)Post")]),
			]),
			module("Houses", [
				"public protocol \(prefix)Window: AnyObject, Sendable {}\n",
				type("Lamp", []),
				type("Hall", [lamp, passage]),
				type("Passage", cell.orderOfPassage.map { heldByPassage[$0] }),
				type("Pole", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Post).self])", conformance: "\(prefix)Post, ", [("@Received", "lamp", "\(prefix)Lamp"), passage]),
				type("House", attribute: "@Instantiable(generateDependencyTree: true)", cell.orderOfHouse.map { house[$0] }),
			], dependencies: ["Doors"]),
			module("App", [
				type("Pane", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Window).self])", conformance: "\(prefix)Window, ", heldByPane),
				type("Root", attribute: "@Instantiable(isRoot: true)", [("@Instantiated", "house", "\(prefix)House")]),
			], dependencies: ["Doors", "Houses"]),
		]
	}

	/// The probe of `cell`'s graph, which counts the passages it reaches and names the ways to those whose window is wrong.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		let isRight = switch cell.receipt {
		case .none: "passage.window is \(prefix)Pane"
		case .required, .onlyIfAvailable: "(passage.window as? \(prefix)Pane)?.lamp === lamp"
		}
		let statements = [
			"let house = \(prefix)Root().house",
			"var count = 0",
			"var wrong = [String]()",
			"func read(_ passage: \(prefix)Passage?, beneath lamp: \(prefix)Lamp, way: String) { guard let passage else { wrong.append(way); return }; count += 1; if !(\(isRight)) { wrong.append(way) }; guard way.count < 4 else { return }; read(passage.porchBuilder.instantiate(), beneath: lamp, way: way + \"p\"); let hall = passage.hallBuilder.instantiate(); read(hall.passage, beneath: hall.lamp, way: way + \"h\") }",
			"func read(_ porch: \(prefix)Porch, beneath lamp: \(prefix)Lamp, way: String) { let pole = porch.post as? \(prefix)Pole; if pole?.lamp !== lamp { wrong.append(way + \"-pole\") }; read(pole?.passage, beneath: lamp, way: way) }",
			"read(house.porchBuilder.instantiate(), beneath: house.lamp, way: \"p\")",
			"read(house.hall.passage, beneath: house.hall.lamp, way: \"h\")",
			"return ([\"\\(count)\"] + wrong).joined(separator: \" \")",
		]
		return [.init(name: "windows", expression: "{ () -> String in \(statements.joined(separator: "; ")) }()", expected: "30")]
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "loop entered twice, cell \(cell.number)", modules: modules(of: cell), integration: cell.integration, probePaths: probePaths(of: cell))
	}
}
