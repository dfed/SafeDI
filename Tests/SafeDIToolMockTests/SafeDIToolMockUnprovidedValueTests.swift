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
/// nothing provides (`MockUnprovidedValues`): an app gives it `nil`. Each shape’s answer is 2.4.6’s, compared by running it.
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

	@Test(arguments: shapesWithAReceiver)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_givesNilToTypeThatDeclaresValue_whenTypeOutsideItReceivesOne(_ shape: Shape) async throws {
		try await expectValues(of: shape)
	}

	@Test(arguments: shapesWithoutAReceiverOutside)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeThatDeclaresValue_whenOnlyTypesBeneathOneReceiveIt(_ shape: Shape) async throws {
		try await expectValues(of: shape)
	}

	/// 2.4.6 answers these by the order the types declare their properties in: it takes no override of the value in the first
	/// and the third, and hands the second’s to one place in either order.
	@Test(arguments: shapesOfLoopsWithAndWithoutSendableBuilder)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideOutsideSendableFunctions_whenSomeBuildersOfLoopAreSendable(_ shape: Shape) async throws {
		try await expectValues(of: shape)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTypeWithOverrideOutsideSendableBuilderOnly_whenOneBuilderOfLoopIsSendable(reversed: Bool) async throws {
		let shape = try #require(Self.shapesOfLoopsWithAndWithoutSendableBuilder.first)
		let content = shape.swiftFileContent(reversed: reversed) + ["public struct Given: Q { public init() {} }"]
		let fixtureFiles = Dictionary(uniqueKeysWithValues: content.enumerated().map { ("File\($0.offset).swift", $0.element) })
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let page = "Root.mock(safeDIOverrides: .init(q: Given())).page.instantiate()"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "first round", expression: "\(page).section.instantiate().q != nil"),
				DifferentialValueProbe(name: "second round", expression: "\(page).section.instantiate().page.instantiate().section.instantiate().q != nil"),
				DifferentialValueProbe(name: "in the `Sendable` builder", expression: "\(page).loader.loaded.instantiate().section.instantiate().q != nil"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe first round
		Bool true
		probe second round
		Bool true
		probe in the `Sendable` builder
		Bool false

		""")
	}

	/// `Plain`’s mock takes `outside` as a value and `ThreadSafe`’s as a `@Sendable` autoclosure, and both write one function of
	/// `Leaf`, which evaluates a closure: `Plain`’s mock makes one of its value. `Own` makes none, since no function of its mock
	/// evaluates it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsValueNothingBuilds_whenOneMockReadsItInsideSendableBuilderAndAnotherOutside() async throws {
		let fixtureFiles = [
			"Outside.swift": """
			public final class Outside {
			    public init(_ name: String) { self.name = name }
			    public let name: String
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(outside: Outside) { self.outside = outside }
			    @Instantiated public let outside: Outside
			}
			""",
			"Own.swift": """
			@Instantiable(generateMock: true)
			public final class Own: Instantiable {
			    public init(outside: Outside) { self.outside = outside }
			    @Instantiated public let outside: Outside
			}
			""",
			"Plain.swift": """
			@Instantiable(generateMock: true)
			public final class Plain: Instantiable {
			    public init(leaf: Leaf) { self.leaf = leaf }
			    @Instantiated public let leaf: Leaf
			}
			""",
			"ThreadSafe.swift": """
			@Instantiable(generateMock: true)
			public final class ThreadSafe: Instantiable {
			    public init(leafBuilder: SendableInstantiator<Leaf>) { self.leafBuilder = leafBuilder }
			    @Instantiated public let leafBuilder: SendableInstantiator<Leaf>
			}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Plain+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Plain {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leaf: ((Outside) -> Leaf)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf
		            )
		        }

		        var leaf: ((Outside) -> Leaf)? { __safeDI_storage.leaf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: ((Outside) -> Leaf)?
		            ) {
		                self.leaf = leaf
		            }

		            let leaf: ((Outside) -> Leaf)?
		        }
		    }

		    static func mock(
		        outside: Outside,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Plain {
		        let __safeDI_outside = { outside }
		        func __safeDI_leaf(safeDIBuilder: ((Outside) -> Leaf)?) -> Leaf {
		            let outside = __safeDI_outside()
		            return if let safeDIBuilder { safeDIBuilder(outside) } else { Leaf(outside: outside) }
		        }
		        let leaf: Leaf = __safeDI_leaf(safeDIBuilder: safeDIOverrides.leaf)
		        return Plain(leaf: leaf)
		    }
		}
		#endif
		""")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "outside", expression: "{ let outside = Outside(\"one\"); return Plain.mock(outside: outside).leaf.outside === outside }()"),
				DifferentialValueProbe(name: "in the `Sendable` builder", expression: "ThreadSafe.mock(outside: Outside(\"two\")).leafBuilder.instantiate().outside.name"),
				DifferentialValueProbe(name: "in the mocked type", expression: "Own.mock(outside: Outside(\"three\")).outside.name"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe outside
		Bool true
		probe in the `Sendable` builder
		String "two"
		probe in the mocked type
		String "three"

		""")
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

	private static let shapesOfLoopsWithAndWithoutSendableBuilder = [
		Shape(
			title: "loop with a second way round through a `Sendable` builder",
			types: """
			Root!: page:I<Page>
			Page: section:I<Section> loader:Loader
			Section: q page:I<Page>
			Loader: loaded:SI<Page>
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "nil"],
		),
		Shape(
			title: "type that the mocked type builds and that builds itself",
			types: """
			Root!: item:Item badge:I<Badge>
			Item: badge:I<Badge> next:I<Item> q
			Badge: inner:SI<Item>
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil", "q_above"],
		),
		Shape(
			title: "type built lazily as two properties",
			types: """
			Root!: gate:L<Gate> base:L<Gate>
			Gate: base:SI<Gate> shown:Shown
			Shown: base:I<Gate> q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "q_above", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "q_above", "nil"],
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
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
		),
		Shape(
			title: "receiver beside the type, built in a builder",
			types: """
			Root!: side:Side vault:I<Vault>
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
		),
		Shape(
			title: "receiver beside the type, built lazily",
			types: """
			Root!: side:Side vault:L<Vault>
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
		),
		Shape(
			title: "receiver beside the type, built in a `Sendable` builder",
			types: """
			Root!: side:Side vault:SI<Vault>
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
		),
		Shape(
			title: "mocked type that renames the value",
			types: """
			Root!: renamed:?Q?=q/Q? vault:Vault
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
		),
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
			title: "mocked type receives the value",
			types: """
			Root!: q:?Q? vault:Vault
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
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
		Shape(
			title: "types between the mocked type and both",
			types: """
			Root!: mid:Mid
			Mid: side:Side vault:Vault
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
		),
		Shape(
			title: "receiver around the type",
			types: """
			Root!: side:Side
			Side: q:?Q? mid:Mid
			Mid: vault:Vault
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
		),
		Shape(
			title: "two types that declare the value",
			types: """
			Root!: side:Side wing:Wing
			Wing: q vault:Vault
			Vault: q
			Side: q:?Q?
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil", "nil"],
		),
		Shape(
			title: "receiver beneath the type as well",
			types: """
			Root!: vault:Vault side:Side
			Vault: q lamp:Lamp
			Lamp: q:?Q?
			Side: q:?Q?
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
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
			title: "loop whose only way round is through a `Sendable` builder",
			types: """
			Root!: page:I<Page>
			Page: section:I<Section>
			Section: q page:SI<Page>
			""",
			valuesInDeclaredOrder: ["nil", "nil"],
			valuesInReversedOrder: ["nil", "nil"],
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
