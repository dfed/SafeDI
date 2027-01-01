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

/// The small modules whose public mock takes a builder labeled with one of Swift's keywords. They are listed cell by cell
/// rather than drawn by seed.
///
/// `Desk` has a public mock and receives a builder of `Lamp`, which receives a builder of `Desk`. So `Desk.mock(…)` takes
/// both builders, and `SafeDIOverrides` has a member of each label. Where a test passes the builder of `Lamp` itself, the
/// mock leaves the override of that label out, in a function whose parameters bear the labels. A label may be a keyword
/// that Swift reads as a name in a call (`default`, `in`), or `self`, which names the overrides themselves there. No type can take
/// a parameter named `self` in an initializer, so that `Lamp` is instantiated by a function of an extension.
///
/// The probes open `Lamp`, `Desk` and `Lamp` again and read each one's name: with nothing set, with both overrides set, and
/// with the builder of `Lamp` passed beside the overrides, of which the lamp's then loses to the builder. SafeDI
/// 2.4.6 gives the same names in every cell.
///
/// Every type's name starts with `C<number>_`, so that the comparator compiles many cells' graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// Cells not listed, each with its reason:
/// - `Desk`'s builder labeled `self`: a type with a mock of its own needs an initializer.
/// - One label for both builders: `mock(…)` then takes two values of one label, which `GraphFuzzerInventedNameDraw` draws.
/// - Builders of the two forms mixed, and a longer loop: neither changes how a label is written.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerKeywordLabelInMockLoopDraw {
	/// How each type receives the builder of the other.
	enum Builder: String, CaseIterable, Equatable {
		case plain = "Instantiator"
		case sendable = "SendableInstantiator"
	}

	struct Cell: Equatable {
		let number: Int
		/// `Desk`'s label of the builder of `Lamp`.
		let lampLabel: String
		/// `Lamp`'s label of the builder of `Desk`.
		let deskLabel: String
		let builder: Builder

		var typePrefix: String {
			"C\(number)_"
		}
	}

	static let cells: [Cell] = ["lampBuilder", "default", "in"].flatMap { lampLabel in
		["deskBuilder", "default", "repeat", "self"].filter { $0 != lampLabel }.flatMap { deskLabel in
			Builder.allCases.map { (lampLabel: lampLabel, deskLabel: deskLabel, builder: $0) }
		}
	}.enumerated().map { number, choices in
		Cell(number: number, lampLabel: choices.lampLabel, deskLabel: choices.deskLabel, builder: choices.builder)
	}

	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func builder(of type: String) -> String {
			"\(cell.builder.rawValue)<\(prefix)\(type)>"
		}
		func type(_ name: String, attribute: String, label: String, building other: String) -> String {
			"""
			\(attribute)
			public final class \(prefix)\(name): Instantiable, @unchecked Sendable {
			    public init(`\(label)`: \(builder(of: other))) {
			        self.`\(label)` = `\(label)`
			        name = "own"
			    }

			    public init(`\(label)`: \(builder(of: other)), name: String) {
			        self.`\(label)` = `\(label)`
			        self.name = name
			    }

			    @Received public let `\(label)`: \(builder(of: other))
			    public let name: String
			}

			"""
		}
		let lampReceivingSelf = """
		public final class \(prefix)Lamp: @unchecked Sendable {
		    public init(self builder: \(builder(of: "Desk")), name: String) {
		        self.`self` = builder
		        self.name = name
		    }

		    public let `self`: \(builder(of: "Desk"))
		    public let name: String
		}

		@Instantiable
		extension \(prefix)Lamp: Instantiable {
		    public static func instantiate(`self`: \(builder(of: "Desk"))) -> \(prefix)Lamp { \(prefix)Lamp(self: `self`, name: "own") }
		}

		"""
		return [
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": [
				"import SafeDI\n",
				type("Desk", attribute: "@Instantiable(generateMock: .public)", label: cell.lampLabel, building: "Lamp"),
				cell.deskLabel == "self" ? lampReceivingSelf : type("Lamp", attribute: "@Instantiable", label: cell.deskLabel, building: "Desk"),
			].joined(separator: "\n")]),
		]
	}

	/// The probes of `cell`'s graph, each reading the names of `Lamp`, `Desk` and `Lamp` on the way round from the mock.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		func probe(_ name: String, arguments: [String], expected: String) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			let statements = [
				"let lamp = \(prefix)Desk.mock(\(arguments.joined(separator: ", "))).`\(cell.lampLabel)`.instantiate()",
				"let desk = lamp.`\(cell.deskLabel)`.instantiate()",
				"return [lamp.name, desk.name, desk.`\(cell.lampLabel)`.instantiate().name].joined(separator: \" \")",
			]
			return .init(name: name, expression: "{ () -> String in \(statements.joined(separator: "; ")) }()", expected: expected)
		}
		func builder(of type: String, _ body: String) -> String {
			"\(cell.builder.rawValue)<\(prefix)\(type)> { \(body) }"
		}
		let overrides = "safeDIOverrides: .init(\(cell.lampLabel): { \(prefix)Lamp(\(cell.deskLabel): $0, name: \"set\") }, \(cell.deskLabel): { \(prefix)Desk(\(cell.lampLabel): $0, name: \"set\") })"
		let passedDesk = builder(of: "Desk", "\(prefix)Desk.mock()")
		let passedLamp = builder(of: "Lamp", "\(prefix)Lamp(\(cell.deskLabel): \(passedDesk), name: \"passed\")")
		return [
			probe("nothing set", arguments: [], expected: "own own own"),
			probe("overrides", arguments: [overrides], expected: "set set set"),
			probe("builder beside overrides", arguments: ["\(cell.lampLabel): \(passedLamp)", overrides], expected: "passed own own"),
		]
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "keyword label in a mock's loop, cell \(cell.number)", modules: modules(of: cell), probePaths: probePaths(of: cell))
	}
}
