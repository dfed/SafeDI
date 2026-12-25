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
import SafeDICore
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Which mocks give a type built in a `@Sendable` function the override `mock()` takes of a value that the type declares and
/// nothing provides (`MockUnprovidedValues`): an app gives it `nil`. Each shape’s answer is 2.4.6’s, compared by running it,
/// unless its test says otherwise.
struct SafeDIToolMockUnprovidedValueTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: shapesThatHandTheOverride)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToSendableFunction_whenShapeIs(_ shape: Shape) async throws {
		try await expectValues(of: shape)
	}

	@Test(arguments: shapesThatGiveNil)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_givesNilInSendableFunction_whenShapeIs(_ shape: Shape) async throws {
		try await expectValues(of: shape)
	}

	/// Published SafeDI 2.4.6 hands the override only to the receivers here, and `nil` to the type that declares the value.
	@Test(arguments: shapesWithAReceiver)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeThatDeclaresValue_whenTypeOutsideItReceivesOne(_ shape: Shape) async throws {
		try await expectValues(of: shape)
	}

	@Test(arguments: shapesWithoutAnOverride)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_givesNilToTypeThatDeclaresValue_whenMockOffersNoOverride(_ shape: Shape) async throws {
		try await expectValues(of: shape)
	}

	@Test(arguments: shapesWithoutAReceiverOutside)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeThatDeclaresValue_whenOnlyTypesBeneathOneReceiveIt(_ shape: Shape) async throws {
		try await expectValues(of: shape)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The types of a module, one a line: a name, `!` where it has a mock, `^` where it is an actor and `+` where its
	/// initializer takes a parameter with a default value, then its properties. `q` is the value that nothing provides, `>`
	/// marks a received property, `?` one received only if available and `<` a forwarded one, `=label/Type`
	/// after it names what it renames, and `SI`, `I` and `L` stand for the wrappers.
	struct Shape: CustomTestStringConvertible {
		let title: String
		let types: String
		/// What `Root`’s mock binds `q` to, in the order of its text: the override itself, what a function is handed, or `nil`.
		let valuesInDeclaredOrder: [String]
		let valuesInReversedOrder: [String]

		var testDescription: String {
			title
		}

		@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
		func swiftFileContent(reversed: Bool) -> [String] {
			["public protocol Q: Sendable {}"] + types.split(separator: "\n").map { Self.type($0, reversed: reversed) }
		}

		@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
		private static func type(_ line: Substring, reversed: Bool) -> String {
			let parts = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
			let name = parts[0].filter(\.isLetter)
			let declared = parts[1].split(separator: " ").map { property(String($0)) }
			let properties = reversed ? declared.reversed() : declared
			let parameters = properties.map { "\($0.label): \($0.type)" } + (parts[0].contains("+") ? ["hint: String? = nil"] : [])
			return """
			@Instantiable\(parts[0].contains("!") ? "(generateMock: true)" : "")
			public \(parts[0].contains("^") ? "actor \(name): Instantiable" : "final class \(name): Instantiable, @unchecked Sendable") {
			    public init(\(parameters.joined(separator: ", "))) {
			        \(properties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; "))
			    }

			    \(properties.map { "\($0.attribute) let \($0.label): \($0.type)" }.joined(separator: "\n    "))
			}
			"""
		}

		@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
		private static func property(_ text: String) -> (attribute: String, label: String, type: String) {
			let parts = text.split(separator: ":")
			guard parts.count == 2 else { return ("@Instantiated(onlyIfAvailable: true)", text, "Q?") }
			let renamed = parts[1].split(separator: "=").dropFirst().first?.split(separator: "/")
			let type = parts[1].prefix { $0 != "=" }.drop { "><?".contains($0) }
				.replacing("SI<", with: "SendableInstantiator<")
				.replacing(/^I</, with: "Instantiator<")
				.replacing(/^L</, with: "LazilyInstantiated<")
			let source = renamed.map { ["fulfilledByDependencyNamed: \"\($0[0])\", ofType: \($0[1]).self"] } ?? []
			let attribute = switch parts[1].first {
			case ">": source.isEmpty ? "@Received" : "@Received(\(source[0]))"
			case "?": "@Received(\((source + ["onlyIfAvailable: true"]).joined(separator: ", ")))"
			case "<": "@Forwarded"
			default: "@Instantiated"
			}
			return (attribute, String(parts[0]), String(type))
		}
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectValues(of shape: Shape) async throws {
		for (reversed, expected) in [(false, shape.valuesInDeclaredOrder), (true, shape.valuesInReversedOrder)] {
			let output = try await executeSafeDIToolTest(
				swiftFileContent: shape.swiftFileContent(reversed: reversed),
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
			let text = try #require(output.mockFiles["Root+SafeDIMock.swift"])
			#expect(text.matches(of: /let q: Q\? = (.*)/).map { String($0.output.1) } == expected, "Unexpected output \(text)")
		}
	}

	private static let shapesThatHandTheOverride = [
		Shape(
			title: "loop beside the builder, and a parameter with a default value",
			types: """
			Root!: page:I<Page> row:SI<Row> feed:Feed
			Page: list:I<List>
			List: page:I<Page>
			Row+: q
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "q_above"],
		),
		Shape(
			title: "loop in the mock, beside a type outside the builder that declares the value",
			types: """
			Root!: page:I<Page>
			Page: root:I<Root> top:Top feed:Feed
			Top: row:SI<Row>
			Row: q
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "q_above"],
		),
		Shape(
			title: "loop in the mock, beside a type of no properties that two calls build",
			types: """
			Root!: page:I<Page>
			Page: root:I<Root> top:Top feed:Feed leaf:Leaf
			Top: row:SI<Row> leaf:SI<Leaf>
			Row: q
			Feed: q
			Leaf:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "q_above"],
		),
		Shape(
			title: "loop in another mock that builds a type of this one",
			types: """
			Root!: q token:Token row:SI<Row>
			Row+: q
			Token+:
			Other!: screen:I<Screen>
			Screen: other:Other token:Token
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "type that also receives another value under its own label as an optional",
			types: """
			Root!: feed:Feed vault:Vault
			Vault: q feed:>Feed?=feed/Feed
			Feed:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "type outside every loop, built once in it",
			types: """
			Root!: feed:Feed row:SI<Row>
			Row: feed:Feed
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "q_above"],
		),
		Shape(
			title: "several types around the builder",
			types: """
			Root!: row:SI<Row> top:Top
			Top: feed:Feed
			Row: feed:Feed leaf:I<Leaf>
			Leaf:
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "q_above"],
		),
		Shape(
			title: "type with a mock built as two properties",
			types: """
			Root!: top:Top row:SI<Row>
			Top!: feed:I<Feed>
			Row: feed:L<Feed>
			Feed!: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "q_above"],
		),
		Shape(
			title: "mocked type built again beneath itself",
			types: """
			Root!: root:>SI<Root> feed:Feed q
			Feed: mid:Mid
			Mid:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "mocked type built again beneath itself, beside a type two mocks share",
			types: """
			Root!: root:>SI<Root> feed:Feed q
			Feed!: mid:Mid
			Mid:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "actor, and no parameter with a default value",
			types: """
			Root!: feed:Feed row:SI<Row> gate:Gate
			Row: feed:Feed
			Feed: q
			Gate^: leaf:L<Leaf>
			Leaf:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "q_above"],
		),
		Shape(
			title: "parameter with a default value, and no actor",
			types: """
			Root!: feed:Feed row:SI<Row> gate:Gate
			Row+: feed:Feed
			Feed: q
			Gate: leaf:L<Leaf>
			Leaf:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "q_above"],
		),
		Shape(
			title: "actor beside a default value outside every thread-safe builder",
			types: """
			Root!: feed:Feed row:SI<Row> gate:Gate leaf:Leaf
			Row: feed:Feed
			Feed: q
			Gate^:
			Leaf+:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "q_above"],
		),
		Shape(
			title: "type that one call beneath the builder builds, with a function of its own",
			types: """
			Root!: row:SI<Row> q
			Row: feed:Feed
			Feed: leaf:Leaf q
			Leaf+:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "type written in place beneath a builder that another type builds",
			types: """
			Root!: top:Top q
			Top: row:SI<Row>
			Row: leaf:Leaf q
			Leaf:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "type that two calls build beneath a builder that another type builds",
			types: """
			Root!: top:Top q
			Top: row:SI<Row> feed:Feed
			Row: feed:Feed
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "q_above"],
		),
		Shape(
			title: "override named apart from a property of its label",
			types: """
			Root!: feed:Feed row:SI<Row> top:Top
			Top: q:Leaf
			Row: feed:Feed
			Feed: q
			Leaf:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "q_above"],
		),
		Shape(
			title: "label that the mocked type builds a required value of",
			types: """
			Root!: q:>Leaf feed:Feed
			Feed: page:Page
			Page: q
			Leaf:
			""",
			valuesInDeclaredOrder: ["q_Q"],
			valuesInReversedOrder: ["q_Q"],
		),
		Shape(
			title: "label that a type beneath the mock requires in another form",
			types: """
			Root!: q:>SI<Root> feed:Feed
			Feed: q
			""",
			valuesInDeclaredOrder: ["q_Q_Q", "q_Q_Q"],
			valuesInReversedOrder: ["q_Q_Q", "q_Q_Q"],
		),
		Shape(
			title: "type three levels beneath the builder, beside a second mock",
			types: """
			Root!: row:SI<Row> q
			Row: column:Column
			Column: page:Page
			Page: feed:Feed
			Feed: q
			Other!:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "type beneath the builder that the mock builds and a mocked type another way",
			types: """
			Root!: leaf:Leaf top:I<Top>
			Top: feedB:Feed mid:Mid
			Mid!: feed:SI<Feed>
			Feed: leaf:Leaf q
			Leaf!: page:Page
			Page:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "q_above"],
		),
	]

	private static let shapesWithAReceiver = [
		Shape(
			title: "receiver beside the type, built in place",
			types: """
			Root!: side:Side vault:Vault
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "receiver beside the type, built in a builder",
			types: """
			Root!: side:Side vault:I<Vault>
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "receiver beside the type, built lazily",
			types: """
			Root!: side:Side vault:L<Vault>
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "receiver beside the type, built in a `Sendable` builder",
			types: """
			Root!: side:Side vault:SI<Vault>
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "mocked type that renames the value",
			types: """
			Root!: renamed:?Q?=q/Q? vault:Vault
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "mocked type receives the value",
			types: """
			Root!: q:?Q? vault:Vault
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "types between the mocked type and both",
			types: """
			Root!: mid:Mid
			Mid: side:Side vault:Vault
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "receiver around the type",
			types: """
			Root!: side:Side
			Side: q:?Q? mid:Mid
			Mid: vault:Vault
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "two types that declare the value",
			types: """
			Root!: side:Side wing:Wing
			Wing: q vault:Vault
			Vault: q
			Side: q:?Q?
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "q_above"],
		),
		Shape(
			title: "receiver beneath the type as well",
			types: """
			Root!: vault:Vault side:Side
			Vault: q lamp:Lamp
			Lamp: q:?Q?
			Side: q:?Q?
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
	]

	private static let shapesWithoutAnOverride = [
		Shape(
			title: "receiver that requires the value",
			types: """
			Root!: side:Side vault:Vault
			Side: q:>Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["nil"],
			valuesInReversedOrder: ["nil"],
		),
		Shape(
			title: "mocked type is forwarded the value",
			types: """
			Root!: q:<Q? vault:Vault
			Vault: q
			""",
			valuesInDeclaredOrder: ["nil"],
			valuesInReversedOrder: ["nil"],
		),
	]

	private static let shapesWithoutAReceiverOutside = [
		Shape(
			title: "receiver beneath the type",
			types: """
			Root!: vault:Vault
			Vault: q lamp:Lamp
			Lamp: q:?Q?
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "receiver beside a type, both beneath another that declares the value",
			types: """
			Root!: wing:Wing
			Wing: q mid:Mid
			Mid: side:Side vault:Vault
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "q_above"],
		),
		Shape(
			title: "mocked type declares the value",
			types: """
			Root!: q side:Side vault:Vault
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
		Shape(
			title: "receiver of a value forwarded beneath the mocked type",
			types: """
			Root!: pen:I<Pen> vault:Vault
			Pen: q:<Q? side:Side
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above"],
		),
	]

	private static let shapesThatGiveNil = [
		Shape(
			title: "loop beside the builder, and a type that two calls build",
			types: """
			Root!: page:I<Page> top:Top
			Page: list:I<List>
			List: page:I<Page>
			Top: row:SI<Row> feed:Feed
			Row: feed:Feed q
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil", "nil", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "nil", "nil"],
		),
		Shape(
			title: "loop in the mock, and a parameter with a default value",
			types: """
			Root!: page:I<Page>
			Page: root:I<Root> top:Top feed:Feed
			Top: row:SI<Row>
			Row+: q
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
		),
		Shape(
			title: "loop in the mock, and no type outside the builder that declares the value",
			types: """
			Root!: page:I<Page>
			Page: root:I<Root> top:Top
			Top: row:SI<Row>
			Row: q
			""",
			valuesInDeclaredOrder: ["nil"],
			valuesInReversedOrder: ["nil"],
		),
		Shape(
			title: "loop in the mock, and a type built as two properties",
			types: """
			Root!: page:I<Page>
			Page: root:I<Root> top:Top feed:Feed
			Top: row:SI<Row> rowB:Row
			Row: q
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil", "q_above", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "q_above", "nil"],
		),
		Shape(
			title: "loop that enters places",
			types: """
			Root!: page:I<Page>
			Page: row:I<Row> q
			Row: page:SI<Page>
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil", "q_above"],
		),
		Shape(
			title: "mocked type built again beneath itself, over a configured type two levels down",
			types: """
			Root!: root:>SI<Root> feed:Feed q
			Feed: mid:Mid
			Mid: leaf:Leaf
			Leaf:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
		),
		Shape(
			title: "mocked type built again beneath itself, over a wrapped type two levels down",
			types: """
			Root!: root:>SI<Root> feed:Feed q
			Feed: mid:L<Mid>
			Mid:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
		),
		Shape(
			title: "actor beside a default value in a thread-safe builder",
			types: """
			Root!: feed:Feed row:SI<Row> gate:Gate
			Row+: feed:Feed
			Feed: q
			Gate^:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil", "q_above"],
		),
		Shape(
			title: "thread-safe builder that two types build",
			types: """
			Root!: feed:Feed row:SI<Row> column:Column
			Column: row:SI<Row>
			Row: feed:Feed
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil", "q_above"],
		),
		Shape(
			title: "thread-safe builder within a thread-safe builder",
			types: """
			Root!: feed:Feed row:SI<Row>
			Row: column:SI<Column>
			Column: feed:Feed
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil", "q_above"],
		),
		Shape(
			title: "type two levels beneath the builder",
			types: """
			Root!: feed:Feed row:SI<Row>
			Row: column:Column
			Column: feed:Feed
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil", "q_above"],
		),
		Shape(
			title: "type two levels beneath the builder that the mock builds too, beside a second mock",
			types: """
			Root!: feed:Feed row:SI<Row>
			Row: column:Column
			Column: feed:Feed
			Feed: q
			Other!:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil", "q_above"],
		),
		Shape(
			title: "type beneath the builder that another type builds too",
			types: """
			Root!: feed:Feed row:SI<Row> leaf:Leaf
			Row: feed:Feed column:Column
			Column: leaf:Leaf
			Leaf:
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil", "q_above"],
		),
		Shape(
			title: "actor beneath the builder that is sent a wrapper",
			types: """
			Root!: feed:Feed row:SI<Row>
			Row: feed:Feed gate:Gate
			Gate^: leaf:L<Leaf>
			Leaf:
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil", "q_above"],
		),
		Shape(
			title: "type without a mock built as two properties",
			types: """
			Root!: feed:Feed row:SI<Row>
			Row: feed:I<Feed>
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil", "q_above"],
		),
		Shape(
			title: "type with a mock built as two properties by two types",
			types: """
			Root!: feed:Feed row:SI<Row> column:Column
			Row: feed:I<Feed>
			Column: feed:I<Feed>
			Feed!: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "nil"],
		),
		Shape(
			title: "type that declares the value and one call builds beneath a builder that another type builds",
			types: """
			Root!: top:Top
			Top: row:SI<Row> q
			Row: feed:Feed
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil", "q_above"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil", "q_above"],
		),
		Shape(
			title: "type in a wrapper that one call builds beneath a builder that another type builds",
			types: """
			Root!: top:Top q
			Top: row:SI<Row>
			Row: leaf:I<Leaf> q
			Leaf:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
		),
		Shape(
			title: "type that one call builds beneath a type that two calls build",
			types: """
			Root!: q row:SI<Row> feed:Feed
			Row: feed:Feed q
			Feed: leaf:Leaf
			Leaf+:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
		),
		Shape(
			title: "type with a mock built in a thread-safe builder and plainly",
			types: """
			Root!: top:Top row:SI<Row>
			Top: feed:SI<Feed>
			Row: feed:Feed
			Feed!: q
			""",
			valuesInDeclaredOrder: ["nil"],
			valuesInReversedOrder: ["nil"],
		),
		Shape(
			title: "type with a mock built lazily and plainly under one label",
			types: """
			Root!: top:Top row:SI<Row>
			Top: feed:L<Feed>
			Row: feed:Feed
			Feed!: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil", "q_above"],
		),
	]
}
