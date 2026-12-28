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

	/// As in 2.4.6: a value that isn’t `Sendable` can’t be captured there, so the mock would not compile.
	@Test(arguments: shapesWhoseFunctionsEvaluateAValue)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_givesNilInSendableFunction_whenTypeBeneathEvaluatesValueInItsFunction(_ shape: Shape) async throws {
		try await expectValues(of: shape)
	}

	@Test(arguments: shapesWithoutAFunctionThatEvaluatesAValue)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToSendableFunction_whenNoTypeBeneathEvaluatesValueInItsFunction(_ shape: Shape) async throws {
		try await expectValues(of: shape)
	}

	/// `Radio` isn’t `Sendable`, so the mock compiles only if the builder’s function captures none.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTypeWithOverrideOutsideSendableFunctionOnly_whenValueIsNotSendable(reversed: Bool) async throws {
		let shape = Shape(
			title: "",
			types: """
			Garage!: carBuilder:SI<Car> car:Car
			Car: engine:Engine radio:Radio!
			""",
			valuesInDeclaredOrder: [],
			valuesInReversedOrder: [],
			constructionsWithValue: 2,
		)
		let content = shape.swiftFileContent(reversed: reversed) + [
			"public final class Radio { public init() {} }",
			"public final class Engine: Sendable { public init() {} }",
		]
		let fixtureFiles = Dictionary(uniqueKeysWithValues: content.enumerated().map { ("File\($0.offset).swift", $0.element) })
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let garage = "Garage.mock(engine: Engine(), safeDIOverrides: .init(radio: Radio()))"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "built by the mocked type", expression: "\(garage).car.radio != nil"),
				DifferentialValueProbe(name: "in the `Sendable` builder", expression: "\(garage).carBuilder.instantiate().radio != nil"),
			],
			filesToDelete: &filesToDelete,
		)
		#expect(description == """
		probe built by the mocked type
		Bool true
		probe in the `Sendable` builder
		Bool false

		""")
	}

	/// One entry of the overrides stands for each value of its label and type that the mock doesn’t build: the one that types
	/// outside `Vault` receive, and the one that `Vault` declares. SafeDI 2.4.6 leaves `Vault` without the test’s value there.
	@Test(arguments: shapesWithAReceiver)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeThatDeclaresValue_whenTypeOutsideItReceivesOverride(_ shape: Shape) async throws {
		try await expectValues(of: shape)
	}

	/// `Side` receives the entry that `Vault` declares too, so the function that builds `Shelf` captures it. `Lamp` isn’t
	/// `Sendable`, and Swift 5 lets the function hold it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToSendableFunction_whenValueIsNotSendableAndModuleIsInSwift5(reversed: Bool) async throws {
		let fixtureFiles = Self.fixtureFilesOfReaderInSendableBuilder(reversed: reversed)
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: fixtureFiles,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			verificationCompilerSettings: VerificationCompilerSettings(swiftLanguageMode: "5"),
		)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles), swiftLanguageMode: "5"),
			running: """
			let lamp = Lamp()
			let room = Room.mock(safeDIOverrides: .init(lamp: lamp))
			print([room.side.lamp, room.vault.lamp, room.vault.shelfBuilder.instantiate().lamp].map { $0 === lamp })
			""",
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == "[true, true, true]\n")
	}

	/// The same types in Swift 6, which lets no `@Sendable` function capture a value that isn’t `Sendable`. SafeDI can’t tell
	/// whether a type is `Sendable`, so Swift reports it, as with the code of SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesCodeSwiftRefuses_whenValueInSendableFunctionIsNotSendableAndModuleIsInSwift6(reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: Self.fixtureFilesOfReaderInSendableBuilder(reversed: reversed))],
			integration: .moduleInfo,
			compileVerification: .returningOutcomeOnly,
			filesToDelete: &filesToDelete,
		)
		guard compileVerificationIsEnabled else { return }
		let failure = try #require(output.compilation?.failure)
		#expect(failure.standardError.contains("capture of 'lamp' with non-Sendable type 'Lamp?' in a '@Sendable' local function"), "Unexpected compiler output \(failure.standardError)")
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

	/// As in 2.4.6: a `@Sendable` function that builds the type again can’t capture an override, so a test’s value would reach
	/// one way round the loop and not the other. `mock()` takes none, and the type gets `nil` on both.
	@Test(arguments: shapesOfLoopsEnteredThroughOneBuilder)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesNoOverride_whenLoopRunsWithAndWithoutSendableBuilder(_ shape: Shape) async throws {
		try await expectValues(of: shape)
	}

	/// The mocked type builds `Item` itself, outside every loop with a `Sendable` builder, so `mock()` takes the override, as in
	/// 2.4.6.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideOutsideSendableFunctions_whenMockedTypeBuildsTypeOfLoopItself() async throws {
		try await expectValues(of: Self.shapeOfLoopWhoseTypeTheMockedTypeBuilds)
	}

	/// The override reaches the `Item` that the mocked type builds and the one that its plain builder makes, and none that the
	/// `Sendable` builder leads to. 2.4.6 gives the second `nil`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTypeWithOverrideOutsideSendableBuilderOnly_whenMockedTypeBuildsTypeOfLoopItself(reversed: Bool) async throws {
		let content = Self.shapeOfLoopWhoseTypeTheMockedTypeBuilds.swiftFileContent(reversed: reversed) + ["public struct Given: Q { public init() {} }"]
		let fixtureFiles = Dictionary(uniqueKeysWithValues: content.enumerated().map { ("File\($0.offset).swift", $0.element) })
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let root = "Root.mock(safeDIOverrides: .init(q: Given()))"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "first round", expression: "\(root).item.q != nil"),
				DifferentialValueProbe(name: "second round", expression: "\(root).item.next.instantiate().q != nil"),
				DifferentialValueProbe(name: "in the `Sendable` builder", expression: "\(root).badge.instantiate().inner.instantiate().q != nil"),
			],
			filesToDelete: &filesToDelete,
		)
		#expect(description == """
		probe first round
		Bool true
		probe second round
		Bool true
		probe in the `Sendable` builder
		Bool false

		""")
	}

	/// `mock()` takes an override of `Badge`’s `q` by its label, as 2.4.6 does. One of `Section`’s, which has another type and
	/// which 2.4.6 doesn’t offer, would rename it to `q_Item`, and a test that sets `q` would no longer compile.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsNameOfOverride_whenLoopWithSendableBuilderDeclaresAnotherValueOfItsLabel(reversed: Bool) async throws {
		let shape = Shape(
			title: "loop with a second way round through a `Sendable` builder, beside a receiver of another value of the label",
			types: """
			Root!: page:I<Page> badge:Badge
			Page: section:I<Section> loader:Loader
			Section: q page:I<Page>
			Loader: loaded:SI<Page>
			Badge: q:?Item?
			Item:
			""",
			valuesInDeclaredOrder: [],
			valuesInReversedOrder: [],
			constructionsWithValue: 3,
		)
		let output = try await executeSafeDIToolTest(swiftFileContent: shape.swiftFileContent(reversed: reversed), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let text = try #require(output.mockFiles["Root+SafeDIMock.swift"])
		#expect(text.matches(of: /let (.*) = (.*safeDIOverrides\.q.*)/).map { "\($0.output.1) = \($0.output.2)" } == ["q: Item? = safeDIOverrides.q"], "Unexpected output \(text)")
		#expect(text.matches(of: /let q: Q\? = (.*)/).map { String($0.output.1) } == ["nil", "nil"], "Unexpected output \(text)")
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
		        func __safeDI_outside() -> Outside { outside }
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

	/// A mock takes a value for `Room` or `Leaf`, which instantiates it and no declaration builds it, where the same label
	/// stands for something else too. The type's function evaluates a closure of the value, which no declaration hides.
	@Test(arguments: valuesTakenBesideAnotherOfTheirLabel)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsValueNothingBuildsToTheTypeThatInstantiatesIt_whenItsLabelStandsForSomethingElseToo(_ value: TakenValue) async throws {
		let fixtureFiles = Dictionary(uniqueKeysWithValues: value.types.enumerated().map { ($0.offset == 1 ? "Hall.swift" : "Type\($0.offset).swift", $0.element) })
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Hall+SafeDIMock.swift"] == value.expectedMock)
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe(name: "names", expression: value.names)],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe names
		String "\(value.expectedNames)"

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Side` receives `lamp`, and `Vault` beside it declares the lamp itself, which nothing builds, and makes `Shelf`, which
	/// receives it, in a `Sendable` builder.
	private static func fixtureFilesOfReaderInSendableBuilder(reversed: Bool) -> [String: String] {
		func type(_ name: String, arguments: String = "", _ properties: [(macro: String, label: String, type: String)]) -> String {
			let properties = reversed ? properties.reversed() : properties
			return """
			@Instantiable\(arguments)
			public final class \(name): Instantiable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }
			\(properties.map { "    \($0.macro) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		return ["Types.swift": """
		import SafeDI
		public final class Lamp { public init() {} }

		""" + [
			type("Room", arguments: "(generateMock: true)", [("@Instantiated", "side", "Side"), ("@Instantiated", "vault", "Vault")]),
			type("Side", [("@Received(onlyIfAvailable: true)", "lamp", "Lamp?")]),
			type("Vault", [("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"), ("@Instantiated", "shelfBuilder", "SendableInstantiator<Shelf>")]),
			type("Shelf", [("@Received(onlyIfAvailable: true)", "lamp", "Lamp?")]),
		].joined()]
	}

	/// The types of a module, one a line: a name, `!` where it has a mock, `^` where it is an actor and `+` where its
	/// initializer takes a parameter with a default value, `*` where that is a `@Sendable` autoclosure and `&` for a library type, then its properties.
	/// `q` is the value that nothing provides, as is one whose type ends in `!`, and `Motor` a type that nothing builds. `>`
	/// marks a received property, `?` one received only if available and `<` a forwarded one, `=label/Type`
	/// after it names what it renames, and `SI`, `I` and `L` stand for the wrappers.
	struct Shape: CustomTestStringConvertible {
		let title: String
		let types: String
		/// What `Root`’s mock binds `q` to, in the order of its text: the override itself, which a function whose type gets it reads
		/// without a line of its own, or `nil`.
		let valuesInDeclaredOrder: [String]
		let valuesInReversedOrder: [String]
		/// How many expressions of `Root`’s mock construct a type with `q`, the same in either order.
		let constructionsWithValue: Int

		var testDescription: String {
			title
		}

		@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
		func swiftFileContent(reversed: Bool) -> [String] {
			["public protocol Q: Sendable {}", "public final class Motor: Sendable { public init() {} }"] + types.split(separator: "\n").map { Self.type($0, reversed: reversed) }
		}

		@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
		private static func type(_ line: Substring, reversed: Bool) -> String {
			let parts = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
			let name = parts[0].filter(\.isLetter)
			let declared = parts[1].split(separator: " ").map { property(String($0)) }
			let properties = reversed ? declared.reversed() : declared
			let parameters = properties.map { "\($0.label): \($0.type)" } + (parts[0].contains("+") ? ["hint: String? = nil"] : [])
				+ (parts[0].contains("*") ? ["hint: @autoclosure @escaping @Sendable () -> String = String()"] : [])
			let arguments = (parts[0].contains("&") ? ["generateDependencyTree: true"] : []) + (parts[0].contains("!") ? ["generateMock: true"] : [])
			return """
			@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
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
			guard !parts[1].hasSuffix("!") else { return ("@Instantiated(onlyIfAvailable: true)", String(parts[0]), "\(parts[1].dropLast())?") }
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

	struct TakenValue: CustomTestStringConvertible {
		let title: String
		/// `Outside`, `Hall`, which has the mock, and the other types.
		let types: [String]
		/// The names of the values a mocked `Hall` and the types beneath it hold.
		let names: String
		let expectedNames: String
		let expectedMock: String

		var testDescription: String {
			title
		}
	}

	private static let valuesTakenBesideAnotherOfTheirLabel = [
		TakenValue(
			title: "mocked type receives another value of its label and type",
			types: [
				"""
				public final class Outside {
				    public init(_ name: String) { self.name = name }
				    public let name: String
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Hall: Instantiable {
				    public init(outside: Outside, room: Room, desk: Desk) { self.outside = outside; self.room = room; self.desk = desk }
				    @Received public let outside: Outside
				    @Instantiated public let room: Room
				    @Instantiated public let desk: Desk
				}
				""",
				"""
				@Instantiable
				public final class Room: Instantiable {
				    public init(outside: Outside, desk: Desk) { self.outside = outside; self.desk = desk }
				    @Instantiated public let outside: Outside
				    @Instantiated public let desk: Desk
				}
				""",
				"""
				@Instantiable
				public final class Desk: Instantiable {
				    public init(outside: Outside) { self.outside = outside }
				    @Received public let outside: Outside
				}
				""",
			],
			names: #"{ let hall = Hall.mock(outside: Outside("hall"), outside_Outside: Outside("room")); return [hall.outside.name, hall.room.outside.name, hall.room.desk.outside.name, hall.desk.outside.name].joined(separator: " ") }()"#,
			expectedNames: "hall room room hall",
			expectedMock: """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Hall {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            room: Room.SafeDIMockConfiguration = .init(),
			            desk: ((Outside) -> Desk)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                room: room,
			                desk: desk
			            )
			        }

			        var room: Room.SafeDIMockConfiguration { __safeDI_storage.room }
			        var desk: ((Outside) -> Desk)? { __safeDI_storage.desk }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                room: Room.SafeDIMockConfiguration,
			                desk: ((Outside) -> Desk)?
			            ) {
			                self.room = room
			                self.desk = desk
			            }

			            let room: Room.SafeDIMockConfiguration
			            let desk: ((Outside) -> Desk)?
			        }
			    }

			    static func mock(
			        outside: Outside,
			        outside_Outside: Outside,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Hall {
			        func __safeDI_outside_Outside() -> Outside { outside_Outside }
			        func __safeDI_room(safeDIOverrides: Room.SafeDIMockConfiguration) -> Room {
			            let outside = __safeDI_outside_Outside()
			            let desk = if let safeDIBuilder = safeDIOverrides.desk { safeDIBuilder(outside) } else { Desk(outside: outside) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(outside, desk) } else { Room(outside: outside, desk: desk) }
			        }
			        let room: Room = __safeDI_room(safeDIOverrides: safeDIOverrides.room)
			        let desk = if let safeDIBuilder = safeDIOverrides.desk { safeDIBuilder(outside) } else { Desk(outside: outside) }
			        return Hall(outside: outside, room: room, desk: desk)
			    }
			}
			#endif
			""",
		),
		TakenValue(
			title: "type beneath the mock is forwarded another value of its label and type",
			types: [
				"""
				public final class Outside {
				    public init(_ name: String) { self.name = name }
				    public let name: String
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Hall: Instantiable {
				    public init(guestBuilder: Instantiator<Guest>, room: Room) { self.guestBuilder = guestBuilder; self.room = room }
				    @Instantiated public let guestBuilder: Instantiator<Guest>
				    @Instantiated public let room: Room
				}
				""",
				"""
				@Instantiable
				public final class Guest: Instantiable {
				    public init(outside: Outside, room: Room, desk: Desk) { self.outside = outside; self.room = room; self.desk = desk }
				    @Forwarded public let outside: Outside
				    @Instantiated public let room: Room
				    @Instantiated public let desk: Desk
				}
				""",
				"""
				@Instantiable
				public final class Room: Instantiable {
				    public init(outside: Outside, desk: Desk) { self.outside = outside; self.desk = desk }
				    @Instantiated public let outside: Outside
				    @Instantiated public let desk: Desk
				}
				""",
				"""
				@Instantiable
				public final class Desk: Instantiable {
				    public init(outside: Outside) { self.outside = outside }
				    @Received public let outside: Outside
				}
				""",
			],
			names: #"{ let hall = Hall.mock(outside_Outside: Outside("room")); let guest = hall.guestBuilder.instantiate(Outside("guest")); return [hall.room.outside.name, guest.outside.name, guest.room.outside.name, guest.room.desk.outside.name, guest.desk.outside.name].joined(separator: " ") }()"#,
			expectedNames: "room guest room room guest",
			expectedMock: """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Hall {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            guestBuilder: Guest.SafeDIMockConfiguration = .init(),
			            room: Room.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                guestBuilder: guestBuilder,
			                room: room
			            )
			        }

			        var guestBuilder: Guest.SafeDIMockConfiguration { __safeDI_storage.guestBuilder }
			        var room: Room.SafeDIMockConfiguration { __safeDI_storage.room }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                guestBuilder: Guest.SafeDIMockConfiguration,
			                room: Room.SafeDIMockConfiguration
			            ) {
			                self.guestBuilder = guestBuilder
			                self.room = room
			            }

			            let guestBuilder: Guest.SafeDIMockConfiguration
			            let room: Room.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        outside_Outside: Outside,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Hall {
			        func __safeDI_outside_Outside() -> Outside { outside_Outside }
			        func __safeDI_room(safeDIOverrides: Room.SafeDIMockConfiguration) -> Room {
			            let outside = __safeDI_outside_Outside()
			            let desk = if let safeDIBuilder = safeDIOverrides.desk { safeDIBuilder(outside) } else { Desk(outside: outside) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(outside, desk) } else { Room(outside: outside, desk: desk) }
			        }
			        func __safeDI_guestBuilder(outside: Outside, safeDIOverrides: Guest.SafeDIMockConfiguration) -> Guest {
			            let room: Room = __safeDI_room(safeDIOverrides: safeDIOverrides.room)
			            let desk = if let safeDIBuilder = safeDIOverrides.desk { safeDIBuilder(outside) } else { Desk(outside: outside) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(outside, room, desk) } else { Guest(outside: outside, room: room, desk: desk) }
			        }
			        let guestBuilder = Instantiator<Guest> {
			            __safeDI_guestBuilder(outside: $0, safeDIOverrides: safeDIOverrides.guestBuilder)
			        }
			        let room: Room = __safeDI_room(safeDIOverrides: safeDIOverrides.room)
			        return Hall(guestBuilder: guestBuilder, room: room)
			    }
			}
			#endif
			""",
		),
		TakenValue(
			title: "type beneath the mock renames another value to its label and type",
			types: [
				"""
				public final class Outside {
				    public init(_ name: String) { self.name = name }
				    public let name: String
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Hall: Instantiable {
				    public init(other: Outside, guest: Guest, room: Room) { self.other = other; self.guest = guest; self.room = room }
				    @Received public let other: Outside
				    @Instantiated public let guest: Guest
				    @Instantiated public let room: Room
				}
				""",
				"""
				@Instantiable
				public final class Guest: Instantiable {
				    public init(outside: Outside, room: Room, desk: Desk) { self.outside = outside; self.room = room; self.desk = desk }
				    @Received(fulfilledByDependencyNamed: "other", ofType: Outside.self) public let outside: Outside
				    @Instantiated public let room: Room
				    @Instantiated public let desk: Desk
				}
				""",
				"""
				@Instantiable
				public final class Room: Instantiable {
				    public init(outside: Outside, desk: Desk) { self.outside = outside; self.desk = desk }
				    @Instantiated public let outside: Outside
				    @Instantiated public let desk: Desk
				}
				""",
				"""
				@Instantiable
				public final class Desk: Instantiable {
				    public init(outside: Outside) { self.outside = outside }
				    @Received public let outside: Outside
				}
				""",
			],
			names: #"{ let hall = Hall.mock(other: Outside("other"), outside_Outside: Outside("room")); return [hall.other.name, hall.room.outside.name, hall.guest.outside.name, hall.guest.room.outside.name, hall.guest.room.desk.outside.name, hall.guest.desk.outside.name].joined(separator: " ") }()"#,
			expectedNames: "other room other room room other",
			expectedMock: """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Hall {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            guest: Guest.SafeDIMockConfiguration = .init(),
			            room: Room.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                guest: guest,
			                room: room
			            )
			        }

			        var guest: Guest.SafeDIMockConfiguration { __safeDI_storage.guest }
			        var room: Room.SafeDIMockConfiguration { __safeDI_storage.room }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                guest: Guest.SafeDIMockConfiguration,
			                room: Room.SafeDIMockConfiguration
			            ) {
			                self.guest = guest
			                self.room = room
			            }

			            let guest: Guest.SafeDIMockConfiguration
			            let room: Room.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        other: Outside,
			        outside_Outside: Outside,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Hall {
			        func __safeDI_outside_Outside() -> Outside { outside_Outside }
			        func __safeDI_room(safeDIOverrides: Room.SafeDIMockConfiguration) -> Room {
			            let outside = __safeDI_outside_Outside()
			            let desk = if let safeDIBuilder = safeDIOverrides.desk { safeDIBuilder(outside) } else { Desk(outside: outside) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(outside, desk) } else { Room(outside: outside, desk: desk) }
			        }
			        func __safeDI_guest(safeDIOverrides: Guest.SafeDIMockConfiguration) -> Guest {
			            let outside: Outside = other // Declared as Guest.outside
			            let room: Room = __safeDI_room(safeDIOverrides: safeDIOverrides.room)
			            let desk = if let safeDIBuilder = safeDIOverrides.desk { safeDIBuilder(outside) } else { Desk(outside: outside) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(outside, room, desk) } else { Guest(outside: outside, room: room, desk: desk) }
			        }
			        let guest: Guest = __safeDI_guest(safeDIOverrides: safeDIOverrides.guest)
			        let room: Room = __safeDI_room(safeDIOverrides: safeDIOverrides.room)
			        return Hall(other: other, guest: guest, room: room)
			    }
			}
			#endif
			""",
		),
		TakenValue(
			title: "function that builds a type is named for its label",
			types: [
				"""
				public final class Outside {
				    public init(_ name: String) { self.name = name }
				    public let name: String
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Hall: Instantiable {
				    public init(leaf: Leaf, side: Side, outsideBuilder: Instantiator<Built>) { self.leaf = leaf; self.side = side; self.outsideBuilder = outsideBuilder }
				    @Instantiated public let leaf: Leaf
				    @Instantiated public let side: Side
				    @Instantiated public let outsideBuilder: Instantiator<Built>
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Porch: Instantiable {
				    public init(leafBuilder: SendableInstantiator<Leaf>) { self.leafBuilder = leafBuilder }
				    @Instantiated public let leafBuilder: SendableInstantiator<Leaf>
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init(outside: Outside) { self.outside = outside }
				    @Instantiated public let outside: Outside
				}
				""",
				"""
				@Instantiable
				public final class Side: Instantiable {
				    public init(outside: Built, row: Row) { self.outside = outside; self.row = row }
				    @Instantiated public let outside: Built
				    @Instantiated public let row: Row
				}
				""",
				"""
				@Instantiable
				public final class Row: Instantiable {
				    public init(outside: Built) { self.outside = outside }
				    @Received public let outside: Built
				}
				""",
				"""
				@Instantiable
				public final class Built: Instantiable {
				    public init(seat: Seat) { self.seat = seat }
				    @Instantiated public let seat: Seat
				}
				""",
				"""
				@Instantiable
				public final class Seat: Instantiable {
				    public init() {}
				}
				""",
			],
			names: #"{ let hall = Hall.mock(outside: Outside("hall")); return "\(hall.leaf.outside.name) \(hall.side.outside === hall.side.row.outside)" }()"#,
			expectedNames: "hall true",
			expectedMock: """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Hall {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            leaf: ((Outside) -> Leaf)? = nil,
			            side: Side.SafeDIMockConfiguration = .init(),
			            outsideBuilder: Built.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                leaf: leaf,
			                side: side,
			                outsideBuilder: outsideBuilder
			            )
			        }

			        var leaf: ((Outside) -> Leaf)? { __safeDI_storage.leaf }
			        var side: Side.SafeDIMockConfiguration { __safeDI_storage.side }
			        var outsideBuilder: Built.SafeDIMockConfiguration { __safeDI_storage.outsideBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                leaf: ((Outside) -> Leaf)?,
			                side: Side.SafeDIMockConfiguration,
			                outsideBuilder: Built.SafeDIMockConfiguration
			            ) {
			                self.leaf = leaf
			                self.side = side
			                self.outsideBuilder = outsideBuilder
			            }

			            let leaf: ((Outside) -> Leaf)?
			            let side: Side.SafeDIMockConfiguration
			            let outsideBuilder: Built.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        outside: Outside,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Hall {
			        func __safeDI_outside() -> Outside { outside }
			        func __safeDI_leaf(safeDIBuilder: ((Outside) -> Leaf)?) -> Leaf {
			            let outside = __safeDI_outside()
			            return if let safeDIBuilder { safeDIBuilder(outside) } else { Leaf(outside: outside) }
			        }
			        let leaf: Leaf = __safeDI_leaf(safeDIBuilder: safeDIOverrides.leaf)
			        func __safeDI_outside_(safeDIOverrides: Built.SafeDIMockConfiguration) -> Built {
			            let seat = if let safeDIBuilder = safeDIOverrides.seat { safeDIBuilder() } else { Seat() }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(seat) } else { Built(seat: seat) }
			        }
			        func __safeDI_side(safeDIOverrides: Side.SafeDIMockConfiguration) -> Side {
			            let outside: Built = __safeDI_outside_(safeDIOverrides: safeDIOverrides.outside)
			            let row = if let safeDIBuilder = safeDIOverrides.row { safeDIBuilder(outside) } else { Row(outside: outside) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(outside, row) } else { Side(outside: outside, row: row) }
			        }
			        let side: Side = __safeDI_side(safeDIOverrides: safeDIOverrides.side)
			        let outsideBuilder = Instantiator<Built> {
			            __safeDI_outside_(safeDIOverrides: safeDIOverrides.outsideBuilder)
			        }
			        return Hall(leaf: leaf, side: side, outsideBuilder: outsideBuilder)
			    }
			}
			#endif
			""",
		),
	]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectValues(of shape: Shape) async throws {
		for (reversed, expected) in [(false, shape.valuesInDeclaredOrder), (true, shape.valuesInReversedOrder)] {
			let output = try await executeSafeDIToolTest(
				swiftFileContent: shape.swiftFileContent(reversed: reversed),
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// A library type takes builders of what its module doesn’t build only where SafeDI knows that module.
				moduleMembershipArguments: ["--module-name", "Garages"],
			)
			let text = try #require(output.mockFiles["Root+SafeDIMock.swift"])
			#expect(text.matches(of: /let q: Q\? = (.*)/).map { String($0.output.1) } == expected, "Unexpected output \(text)")
			#expect(text.matches(of: /\bq: q\b/).count == shape.constructionsWithValue, "Unexpected output \(text)")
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
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 3,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "type that also receives another value under its own label as an optional",
			types: """
			Root!: feed:Feed vault:Vault
			Vault: q feed:>Feed?=feed/Feed
			Feed:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 1,
		),
		Shape(
			title: "type outside every loop, built once in it",
			types: """
			Root!: feed:Feed row:SI<Row>
			Row: feed:Feed
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "type with a mock built as two properties",
			types: """
			Root!: top:Top row:SI<Row>
			Top!: feed:I<Feed>
			Row: feed:L<Feed>
			Feed!: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "mocked type built again beneath itself",
			types: """
			Root!: root:>SI<Root> feed:Feed q
			Feed: mid:Mid
			Mid:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "mocked type built again beneath itself, beside a type two mocks share",
			types: """
			Root!: root:>SI<Root> feed:Feed q
			Feed!: mid:Mid
			Mid:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "type that one call beneath the builder builds, with a function of its own",
			types: """
			Root!: row:SI<Row> q
			Row: feed:Feed
			Feed: leaf:Leaf q
			Leaf+:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "type written in place beneath a builder that another type builds",
			types: """
			Root!: top:Top q
			Top: row:SI<Row>
			Row: leaf:Leaf q
			Leaf:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "type that two calls build beneath a builder that another type builds",
			types: """
			Root!: top:Top q
			Top: row:SI<Row> feed:Feed
			Row: feed:Feed
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 3,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 3,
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
			constructionsWithValue: 3,
		),
		Shape(
			title: "label that a type beneath the mock requires in another form",
			types: """
			Root!: q:>SI<Root> feed:Feed
			Feed: q
			""",
			valuesInDeclaredOrder: ["q_Q", "q_Q"],
			valuesInReversedOrder: ["q_Q", "q_Q"],
			constructionsWithValue: 5,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
	]

	private static let shapesOfLoopsEnteredThroughOneBuilder = [
		Shape(
			title: "loop with a second way round through a `Sendable` builder",
			types: """
			Root!: page:I<Page>
			Page: section:I<Section> loader:Loader
			Section: q page:I<Page>
			Loader: loaded:SI<Page>
			""",
			valuesInDeclaredOrder: ["nil", "nil"],
			valuesInReversedOrder: ["nil", "nil"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "type built lazily as two properties",
			types: """
			Root!: gate:L<Gate> base:L<Gate>
			Gate: base:SI<Gate> shown:Shown
			Shown: base:I<Gate> q
			""",
			valuesInDeclaredOrder: ["nil", "nil"],
			valuesInReversedOrder: ["nil", "nil"],
			constructionsWithValue: 2,
		),
	]

	private static let shapeOfLoopWhoseTypeTheMockedTypeBuilds = Shape(
		title: "type that the mocked type builds and that builds itself",
		types: """
		Root!: item:Item badge:I<Badge>
		Item: badge:I<Badge> next:I<Item> q
		Badge: inner:SI<Item>
		""",
		valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
		valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
		constructionsWithValue: 2,
	)

	private static let shapesWithAReceiver = [
		Shape(
			title: "receiver beside the type, built in place",
			types: """
			Root!: side:Side vault:Vault
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "receiver beside the type, built in a builder",
			types: """
			Root!: side:Side vault:I<Vault>
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "receiver beside the type, built lazily",
			types: """
			Root!: side:Side vault:L<Vault>
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "mocked type that renames the value",
			types: """
			Root!: renamed:?Q?=q/Q? vault:Vault
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 1,
		),
		Shape(
			title: "mocked type receives the value",
			types: """
			Root!: q:?Q? vault:Vault
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "types between the mocked type and both",
			types: """
			Root!: mid:Mid
			Mid: side:Side vault:Vault
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "receiver around the type",
			types: """
			Root!: side:Side
			Side: q:?Q? mid:Mid
			Mid: vault:Vault
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "two types that declare the value",
			types: """
			Root!: side:Side wing:Wing
			Wing: q vault:Vault
			Vault: q
			Side: q:?Q?
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 3,
		),
		Shape(
			title: "receiver beneath the type as well",
			types: """
			Root!: vault:Vault side:Side
			Vault: q lamp:Lamp
			Lamp: q:?Q?
			Side: q:?Q?
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 3,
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
			constructionsWithValue: 2,
		),
		Shape(
			title: "mocked type is forwarded the value",
			types: """
			Root!: q:<Q? vault:Vault
			Vault: q
			""",
			valuesInDeclaredOrder: ["nil"],
			valuesInReversedOrder: ["nil"],
			constructionsWithValue: 2,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 3,
		),
		Shape(
			title: "mocked type declares the value",
			types: """
			Root!: q side:Side vault:Vault
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 3,
		),
		Shape(
			title: "receiver of a value forwarded beneath the mocked type",
			types: """
			Root!: pen:I<Pen> vault:Vault
			Pen: q:<Q? side:Side
			Side: q:?Q?
			Vault: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 3,
		),
	]

	private static let shapesWhoseFunctionsEvaluateAValue = [
		Shape(
			title: "type that instantiates one nothing builds",
			types: """
			Root!: garage:SI<Garage> spare:Garage
			Garage: q motor:Motor
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "type beside it that instantiates one nothing builds",
			types: """
			Root!: garage:SI<Garage> spare:Garage shed:SI<Shed>
			Garage: q
			Shed: motor:Motor
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "type whose parameter has one as its default",
			types: """
			Root!: garage:SI<Garage> spare:Garage
			Garage*: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "type outside `Sendable` builders whose parameter has one as its default",
			types: """
			Root!: garage:SI<Garage> spare:Garage shed:Shed
			Garage: q
			Shed*: motor:Motor
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "library type whose mock takes a `Sendable` builder of the value nothing builds",
			types: """
			Root&!: garage:SI<Garage> spare:Garage shed:SI<Shed>
			Garage: q
			Shed: motor:Motor
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
		),
	]

	private static let shapesWithoutAFunctionThatEvaluatesAValue = [
		Shape(
			title: "value nothing builds, instantiated outside `Sendable` builders",
			types: """
			Root!: garage:SI<Garage> spare:Garage shed:Shed
			Garage: q
			Shed: motor:Motor
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "mocked type whose own parameter has one as its default",
			types: """
			Root!*: garage:SI<Garage> spare:Garage
			Garage: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "value nothing builds that only another mock takes for a `Sendable` builder",
			types: """
			Root!: garage:SI<Garage> spare:Garage shed:Shed
			Garage: q
			Shed: motor:Motor
			Other!: shedBuilder:SI<Shed>
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "value nothing builds that another mocked type receives",
			types: """
			Root!: garage:SI<Garage> spare:Garage shed:Shed
			Garage: q
			Shed: motor:Motor
			Other!: shedBuilder:I<Shed> motor:>Motor
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "library type whose mock takes a builder of the value nothing builds",
			types: """
			Root&!: garage:SI<Garage> spare:Garage shed:Shed
			Garage: q
			Shed: motor:Motor
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "mock beside one of a library type that takes a builder of the value nothing builds",
			types: """
			Root!: garage:SI<Garage> spare:Garage shed:Shed
			Garage: q
			Shed: motor:Motor
			Other&!: shedBuilder:I<Shed>
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q"],
			valuesInReversedOrder: ["safeDIOverrides.q"],
			constructionsWithValue: 2,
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
			constructionsWithValue: 2,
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
			constructionsWithValue: 2,
		),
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
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil", "nil"],
			constructionsWithValue: 3,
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
			constructionsWithValue: 1,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 3,
		),
		Shape(
			title: "loop that enters places",
			types: """
			Root!: page:I<Page>
			Page: row:I<Row> q
			Row: page:SI<Page>
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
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
			constructionsWithValue: 2,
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
			constructionsWithValue: 2,
		),
		Shape(
			title: "actor beside a default value in a thread-safe builder",
			types: """
			Root!: feed:Feed row:SI<Row> gate:Gate
			Row+: feed:Feed
			Feed: q
			Gate^:
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "thread-safe builder that two types build",
			types: """
			Root!: feed:Feed row:SI<Row> column:Column
			Column: row:SI<Row>
			Row: feed:Feed
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "thread-safe builder within a thread-safe builder",
			types: """
			Root!: feed:Feed row:SI<Row>
			Row: column:SI<Column>
			Column: feed:Feed
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "type two levels beneath the builder",
			types: """
			Root!: feed:Feed row:SI<Row>
			Row: column:Column
			Column: feed:Feed
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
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
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "type without a mock built as two properties",
			types: """
			Root!: feed:Feed row:SI<Row>
			Row: feed:I<Feed>
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "type with a mock built as two properties by two types",
			types: """
			Root!: feed:Feed row:SI<Row> column:Column
			Row: feed:I<Feed>
			Column: feed:I<Feed>
			Feed!: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
		),
		Shape(
			title: "type that declares the value and one call builds beneath a builder that another type builds",
			types: """
			Root!: top:Top
			Top: row:SI<Row> q
			Row: feed:Feed
			Feed: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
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
			constructionsWithValue: 2,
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
			constructionsWithValue: 2,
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
			constructionsWithValue: 1,
		),
		Shape(
			title: "type with a mock built lazily and plainly under one label",
			types: """
			Root!: top:Top row:SI<Row>
			Top: feed:L<Feed>
			Row: feed:Feed
			Feed!: q
			""",
			valuesInDeclaredOrder: ["safeDIOverrides.q", "nil"],
			valuesInReversedOrder: ["safeDIOverrides.q", "nil"],
			constructionsWithValue: 2,
		),
	]
}
