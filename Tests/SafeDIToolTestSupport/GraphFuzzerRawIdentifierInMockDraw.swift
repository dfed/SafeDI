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

/// The small apps in which a type beneath a mock receives, only if available, a value whose label only backticks allow, such as
/// `` `a.b` ``. They are listed cell by cell rather than drawn by seed.
///
/// `Screen`’s mock builds `Reader`, itself or through a `Shelf`. `Reader` receives a `Mark` that nothing of the module provides, so
/// a test passes it to `mock()`, which binds it and, where `Reader` takes a lazy wrapper, a wrapper that reads it. The new mocks
/// once took the name that the wrapper reads up to its first dot, so that they left the value of `` `a.b` `` out and didn’t compile.
///
/// The probe reads whether `Reader` gets the `Mark` that the test passes, `nil` for the neighbor it doesn’t pass, and `nil` from a
/// mock that is passed nothing. SafeDI 2.4.6 reads the same in every cell.
///
/// Every type’s name starts with `K<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// Cells not listed, each with its reason:
/// - A label that holds a space: `mock()` spells it as it spells a label with a hyphen.
/// - A keyword as the label: `SafeDIToolMockKeywordLabelTests` and `SafeDIToolCallingMockKeywordLabelValueTests` check it.
/// - A required value: `mock()` takes it as a parameter, and no code reads its name from what a wrapper holds.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerRawIdentifierInMockDraw {
	/// How `Reader` takes the `Mark`.
	enum Form: CaseIterable, Equatable {
		case value
		case lazy
		case sendableLazy
		case builder
	}

	struct Cell: Equatable {
		let number: Int
		/// The label, without its backticks.
		let label: String
		let form: Form
		let mockIsPublic: Bool
		/// Whether a `Shelf` stands between `Screen` and `Reader`.
		let readerIsBeneathShelf: Bool
		/// Whether `Reader` declares the neighbor first.
		let isReversed: Bool

		var typePrefix: String {
			"K\(number)_"
		}

		/// Whether the new mocks left the passed value out: `mock()` takes a public mock’s wrapper as it is.
		var hasShapeOfFault: Bool {
			switch form {
			case .lazy, .sendableLazy: label.contains(".") && !mockIsPublic
			case .value, .builder: false
			}
		}
	}

	static let labels = ["a.b", "2.4", "a.b.c", "self.x", ".a", "b.", "a-b", "a:b", "1a", "😀"]

	static let cells: [Cell] = labels.flatMap { label in
		Form.allCases.flatMap { form in
			[false, true].map { (label: label, form: form, mockIsPublic: $0) }
		}
	}.enumerated().map { number, choices in
		Cell(
			number: number,
			label: choices.label,
			form: choices.form,
			mockIsPublic: choices.mockIsPublic,
			readerIsBeneathShelf: (number / 2 + number / 8) % 2 == 0,
			isReversed: (number / 4 + number / 16) % 2 == 0,
		)
	}

	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", _ properties: [(declaration: String, label: String, type: String)] = []) -> String {
			"""
			\(attribute)
			public final class \(prefix)\(name): Instantiable\(properties.isEmpty ? ", Sendable" : "") {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(properties.map { "    \($0.declaration) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let mark = switch cell.form {
		case .value: "\(prefix)Mark?"
		case .lazy, .sendableLazy, .builder: "\(wrapper(of: cell))<\(prefix)Mark>?"
		}
		let received = ["`\(cell.label)`", "neighbor"].map { (declaration: "@Received(onlyIfAvailable: true)", label: $0, type: mark) }
		let mocked = "@Instantiable(generateMock: \(cell.mockIsPublic ? ".public" : "true"))"
		let types = [
			type("Mark"),
			type("Reader", cell.isReversed ? received.reversed() : received),
		] + (
			cell.readerIsBeneathShelf
				? [type("Shelf", [("@Instantiated", "reader", "\(prefix)Reader")]), type("Screen", attribute: mocked, [("@Instantiated", "shelf", "\(prefix)Shelf")])]
				: [type("Screen", attribute: mocked, [("@Instantiated", "reader", "\(prefix)Reader")])]
		)
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + types.joined(separator: "\n")])]
	}

	/// The probe of `cell`’s graph.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		let label = "`\(cell.label)`"
		let passed = switch cell.form {
		case .builder: "\(wrapper(of: cell))<\(prefix)Mark> { mark }"
		case .lazy, .sendableLazy: cell.mockIsPublic ? "\(wrapper(of: cell))<\(prefix)Mark> { mark }" : "mark"
		case .value: "mark"
		}
		let argument = cell.mockIsPublic ? "\(label): \(passed)" : "safeDIOverrides: .init(\(label): \(passed))"
		let reader = cell.readerIsBeneathShelf ? "shelf.reader" : "reader"
		let read = switch cell.form {
		case .value: ""
		case .lazy, .sendableLazy: "?.instance"
		case .builder: "?.instantiate()"
		}
		let statements = [
			"let mark = \(prefix)Mark()",
			"let reader = \(prefix)Screen.mock(\(argument)).\(reader)",
			"let empty = \(prefix)Screen.mock().\(reader)",
			"return \"\\(reader.\(label)\(read) === mark) \\(reader.neighbor == nil) \\(empty.\(label) == nil)\"",
		]
		return [
			.init(
				name: "marks",
				expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
				expected: "true true true",
			),
		]
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "label in backticks in a mock, cell \(cell.number)", modules: modules(of: cell), probePaths: probePaths(of: cell))
	}

	/// The type that holds the `Mark` where `cell`’s reader takes no value itself.
	private static func wrapper(of cell: Cell) -> String {
		switch cell.form {
		case .value, .lazy: "LazilyInstantiated"
		case .sendableLazy: "SendableLazilyInstantiated"
		case .builder: "Instantiator"
		}
	}
}
