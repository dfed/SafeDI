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

/// Acceptance cells of the builder loop kind, from the frozen mock writer's value tests: a loop of builders in a mock,
/// laid out from node records and written by the mock's walk, compiled, and compared by value with an override at every
/// place. The cell whose cycle closes on a member that takes the other members' configurations is
/// the writer's builder loop defect, reduced from its seeds.
struct SafeDIToolMockKindsLoopValueTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsRootsValue_whenChildRenamesLabelAsAnotherTypeUnderTheSameLabel() async throws {
		// `Child` receives the root's `value: Value` as `any Valuable` under the same label, so its function declares
		// `let value: any Valuable = value`, whose initializer reads the root's `value` above it, as 2.4.5 writes it. The
		// statement's own declaration of the label does not hide that read (graph families, gen2 mv: 59 graphs).
		let fixtureFiles = [
			"Types.swift": """
			public protocol Valuable {}

			@Instantiable
			public final class Value: Instantiable, Valuable {
			    public init() {}
			}

			@Instantiable
			public final class Child: Instantiable {
			    public init(value: any Valuable) {
			        self.value = value
			    }

			    @Received(fulfilledByDependencyNamed: "value", ofType: Value.self) let value: any Valuable
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(value: Value, child: Child) {
			        self.value = value
			        self.child = child
			    }

			    @Instantiated let value: Value
			    @Instantiated let child: Child
			}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Types+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            value: (() -> Value)? = nil,
		            child: ((any Valuable) -> Child)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                value: value,
		                child: child
		            )
		        }

		        var value: (() -> Value)? { __safeDI_storage.value }
		        var child: ((any Valuable) -> Child)? { __safeDI_storage.child }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                value: (() -> Value)?,
		                child: ((any Valuable) -> Child)?
		            ) {
		                self.value = value
		                self.child = child
		            }

		            let value: (() -> Value)?
		            let child: ((any Valuable) -> Child)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let value = if let safeDIBuilder = safeDIOverrides.value { safeDIBuilder() } else { Value() }
		        func __safeDI_child(value_above: Value, safeDIBuilder: ((any Valuable) -> Child)?) -> Child {
		            let value: any Valuable = value_above // Declared as Child.value
		            return if let safeDIBuilder { safeDIBuilder(value) } else { Child(value: value) }
		        }
		        let child: Child = __safeDI_child(value_above: value, safeDIBuilder: safeDIOverrides.child)
		        return Root(value: value, child: child)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Types+SafeDIMock.swift"] ?? "")")
		try await RecordedMockValues.expect(
			.digest("c07740fbdcedd98d"),
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("{ let root = Root.mock(); return (root.child.value as? Value) === root.value }()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesOnEveryTurn_whenLoopOfBuildersSitsBeneathTwoParents() async throws {
		// `Flow`'s `aBuilder` and `bBuilder` receive each other, and `P1` and `P2` each build a `Flow`: each turn of either
		// loop reads the overrides of its own `Flow`'s members.
		let fixtureFiles = Self.loopBeneathTwoParents(wrapper: "Instantiator", conformances: "")
		try await RecordedMockValues.expect(
			.text(#"""
			probe Root.mock(safeDIOverrides: .init(p1: .init(flow: .init(aBuilder: .init(leaf: .init(value: 7)))), p2: .init(flow: .init(aBuilder: .init(leaf: .init(value: 9)))))).p1.flow.aBuilder.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(p1: .init(flow: .init(aBuilder: .init(leaf: .init(value: 7)))), p2: .init(flow: .init(aBuilder: .init(leaf: .init(value: 9)))))).p2.flow.aBuilder.instantiate().leaf.value
			Int 9
			probe Root.mock(safeDIOverrides: .init(p1: .init(flow: .init(aBuilder: .init(leaf: .init(value: 7)))), p2: .init(flow: .init(aBuilder: .init(leaf: .init(value: 9)))))).p1.flow.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(p1: .init(flow: .init(aBuilder: .init(leaf: .init(value: 7)))), p2: .init(flow: .init(aBuilder: .init(leaf: .init(value: 9)))))).p2.flow.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value
			Int 9
			probe {\n    var calls = [String]()\n    let root = Root.mock(safeDIOverrides: .init(\n        p1: .init(flow: .init(bBuilder: { aBuilder in calls.append("p1"); return B(aBuilder: aBuilder) })),\n        p2: .init(flow: .init(bBuilder: { aBuilder in calls.append("p2"); return B(aBuilder: aBuilder) })),\n    ))\n    _ = root.p1.flow.bBuilder.instantiate()\n    _ = root.p1.flow.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()\n    _ = root.p2.flow.aBuilder.instantiate().bBuilder.instantiate()\n    return calls\n}()
			Array<String>
			  0: String "p1"
			  1: String "p1"
			  2: String "p1"
			  3: String "p2"

			"""#),
			ofMocksIn: fixtureFiles,
			probes: [
				DifferentialValueProbe("\(Self.overridingLeaves).p1.flow.aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(Self.overridingLeaves).p2.flow.aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(Self.overridingLeaves).p1.flow.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(Self.overridingLeaves).p2.flow.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value"),
				// An override closure at a member is called on the first turn and on the second.
				DifferentialValueProbe("""
				{
				    var calls = [String]()
				    let root = Root.mock(safeDIOverrides: .init(
				        p1: .init(flow: .init(bBuilder: { aBuilder in calls.append("p1"); return B(aBuilder: aBuilder) })),
				        p2: .init(flow: .init(bBuilder: { aBuilder in calls.append("p2"); return B(aBuilder: aBuilder) })),
				    ))
				    _ = root.p1.flow.bBuilder.instantiate()
				    _ = root.p1.flow.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
				    _ = root.p2.flow.aBuilder.instantiate().bBuilder.instantiate()
				    return calls
				}()
				"""),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesOnEveryTurn_whenLoopOfSendableBuildersSitsBeneathTwoParents() async throws {
		// The same loop of `SendableInstantiator`s: each member's function is `@Sendable`, so what it is handed crosses into it.
		let fixtureFiles = Self.loopBeneathTwoParents(wrapper: "SendableInstantiator", conformances: ", Sendable")
		try await RecordedMockValues.expect(
			.text(#"""
			probe Root.mock(safeDIOverrides: .init(p1: .init(flow: .init(aBuilder: .init(leaf: .init(value: 7)))), p2: .init(flow: .init(aBuilder: .init(leaf: .init(value: 9)))))).p1.flow.aBuilder.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(p1: .init(flow: .init(aBuilder: .init(leaf: .init(value: 7)))), p2: .init(flow: .init(aBuilder: .init(leaf: .init(value: 9)))))).p2.flow.aBuilder.instantiate().leaf.value
			Int 9
			probe Root.mock(safeDIOverrides: .init(p1: .init(flow: .init(aBuilder: .init(leaf: .init(value: 7)))), p2: .init(flow: .init(aBuilder: .init(leaf: .init(value: 9)))))).p1.flow.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(p1: .init(flow: .init(aBuilder: .init(leaf: .init(value: 7)))), p2: .init(flow: .init(aBuilder: .init(leaf: .init(value: 9)))))).p2.flow.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value
			Int 9
			probe {\n    let given = B(aBuilder: SendableInstantiator<A> { A(bBuilder: SendableInstantiator<B> { fatalError() }, leaf: Leaf(value: 0)) })\n    let root = Root.mock(safeDIOverrides: .init(p2: .init(flow: .init(bBuilder: { _ in given }))))\n    return [\n        root.p2.flow.aBuilder.instantiate().bBuilder.instantiate() === given,\n        root.p2.flow.bBuilder.instantiate() === given,\n        root.p1.flow.aBuilder.instantiate().bBuilder.instantiate() === given,\n    ]\n}()
			Array<Bool>
			  0: Bool true
			  1: Bool true
			  2: Bool false

			"""#),
			ofMocksIn: fixtureFiles,
			probes: [
				DifferentialValueProbe("\(Self.overridingLeaves).p1.flow.aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(Self.overridingLeaves).p2.flow.aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(Self.overridingLeaves).p1.flow.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(Self.overridingLeaves).p2.flow.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("""
				{
				    let given = B(aBuilder: SendableInstantiator<A> { A(bBuilder: SendableInstantiator<B> { fatalError() }, leaf: Leaf(value: 0)) })
				    let root = Root.mock(safeDIOverrides: .init(p2: .init(flow: .init(bBuilder: { _ in given }))))
				    return [
				        root.p2.flow.aBuilder.instantiate().bBuilder.instantiate() === given,
				        root.p2.flow.bBuilder.instantiate() === given,
				        root.p1.flow.aBuilder.instantiate().bBuilder.instantiate() === given,
				    ]
				}()
				"""),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: ["`default`", "`in`", "`class`", "any", "async", "🎨"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenLoopMemberReceivesKeywordLabel(label: String) async throws {
		// `A`, a member of `X`'s loop, receives the `Theme` its `P` declares under `label`, which the loop's function reads.
		let fixtureFiles = [
			"Root.swift": Self.type("Root", generateMock: true, properties: ["@Instantiated let p1: P1", "@Instantiated let p2: P2"]),
			"P1.swift": Self.type("P1", properties: ["@Instantiated let \(label): Theme", "@Instantiated let x: X"]),
			"P2.swift": Self.type("P2", properties: ["@Instantiated let \(label): Theme", "@Instantiated let x: X"]),
			"X.swift": Self.type("X", properties: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
			"A.swift": Self.type("A", properties: ["@Received let bBuilder: Instantiator<B>", "@Received let \(label): Theme"]),
			"B.swift": Self.type("B", properties: ["@Received let aBuilder: Instantiator<A>"]),
			"Theme.swift": Self.theme,
		]
		try await RecordedMockValues.expect(
			.digest(of: label, in: [
				"`class`": "db34c3f668702d4f",
				"`default`": "2523d459571db21b",
				"`in`": "b1818bc7fef6812d",
				"any": "e7ca42e641b1c703",
				"async": "2fca26ecf636998f",
				"🎨": "8daac0fd66be26d",
			]),
			ofMocksIn: fixtureFiles, probes: [
				DifferentialValueProbe("{ let root = Root.mock(); return root.p1.x.aBuilder.instantiate().\(label) === root.p1.\(label) }()"),
				DifferentialValueProbe("{ let root = Root.mock(); return root.p2.x.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().\(label) === root.p2.\(label) }()"),
			], filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: ["`default`", "`in`", "`class`", "any", "async", "🎨"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsNearestDeclarationOfKeywordLabel_whenLoopMemberReceivesLabelRootAlsoDeclares(label: String) async throws {
		// `Root` and `P1` both declare `label`: the `A` beneath `P1` receives `P1`'s, and the one beneath `P2` receives `Root`'s.
		let fixtureFiles = [
			"Root.swift": Self.type("Root", generateMock: true, properties: ["@Instantiated let \(label): Theme", "@Instantiated let p1: P1", "@Instantiated let p2: P2"]),
			"P1.swift": Self.type("P1", properties: ["@Instantiated let \(label): Theme", "@Instantiated let x: X"]),
			"P2.swift": Self.type("P2", properties: ["@Instantiated let x: X"]),
			"X.swift": Self.type("X", properties: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
			"A.swift": Self.type("A", properties: ["@Received let bBuilder: Instantiator<B>", "@Received let \(label): Theme"]),
			"B.swift": Self.type("B", properties: ["@Received let aBuilder: Instantiator<A>"]),
			"Theme.swift": Self.theme,
		]
		let overriding = "Root.mock(safeDIOverrides: .init(\(label.filter { $0 != "`" }): .init(value: 1), p1: .init(\(label.filter { $0 != "`" }): .init(value: 7))))"
		try await RecordedMockValues.expect(
			.digest(of: label, in: [
				"`class`": "aaa1d6013c0d9d31",
				"`default`": "341421bc42860c67",
				"`in`": "1709dc8ada5d1555",
				"any": "45194d490e8fcce5",
				"async": "810c3bae5cc885c1",
				"🎨": "9ade5fd4d6dc197d",
			]),
			ofMocksIn: fixtureFiles, probes: [
				DifferentialValueProbe("{ let root = Root.mock(); return root.p1.x.aBuilder.instantiate().\(label) === root.p1.\(label) }()"),
				DifferentialValueProbe("{ let root = Root.mock(); return root.p2.x.aBuilder.instantiate().\(label) === root.\(label) }()"),
				DifferentialValueProbe("\(overriding).p1.x.aBuilder.instantiate().\(label).value"),
				DifferentialValueProbe("\(overriding).p2.x.bBuilder.instantiate().aBuilder.instantiate().\(label).value"),
			], filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesAndBuildsWalksValues_whenCycleClosesOnLoopMemberThatTakesOtherMembersConfigurations() async throws {
		// `T2` and the `T5` behind `anyT5Builder` receive each other's `Sendable` builders, so each member's function takes the
		// other's configuration, and `T2` also builds itself: the closer of that cycle calls `T2`'s function with its own
		// configuration only, so `T2`'s place keeps the walk's body.
		let fixtureFiles = [
			"Root.swift": Self.type("Root", generateMock: true, conformances: ", Sendable", properties: [
				"@Instantiated let t2Builder: SendableInstantiator<T2>",
				#"@Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true) let anyT5Builder: SendableErasedInstantiator<(), AnyT5>"#,
			]),
			"T2.swift": Self.type("T2", conformances: ", Sendable", properties: [
				"@Instantiated let t2Builder: SendableInstantiator<T2>",
				"@Received(onlyIfAvailable: true) let anyT5Builder: SendableErasedInstantiator<(), AnyT5>?",
			]),
			"T5.swift": Self.type("T5", conformances: ", Sendable", properties: ["@Received let t2Builder: SendableInstantiator<T2>"]),
			"AnyT5.swift": """
			public final class AnyT5: Sendable {
			    public init(_ value: T5) {
			        self.value = value
			    }

			    public let value: T5
			}
			""",
		]
		try await RecordedMockValues.expect(
			.text("""
			probe Root.mock().t2Builder.instantiate().t2Builder.instantiate().anyT5Builder?.instantiate().value.t2Builder.instantiate().anyT5Builder != nil
			Bool true
			probe Root.mock().anyT5Builder.instantiate().value.t2Builder.instantiate().t2Builder.instantiate().anyT5Builder != nil
			Bool true

			"""),
			ofMocksIn: fixtureFiles,
			probes: [
				DifferentialValueProbe("Root.mock().t2Builder.instantiate().t2Builder.instantiate().anyT5Builder?.instantiate().value.t2Builder.instantiate().anyT5Builder != nil"),
				DifferentialValueProbe("Root.mock().anyT5Builder.instantiate().value.t2Builder.instantiate().t2Builder.instantiate().anyT5Builder != nil"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: [("Instantiator", true), ("Instantiator", false), ("SendableInstantiator", false)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsLoopMemberWhatItTakes_whenCycleClosesOnMemberAtTopOfItsOwnFunction(wrapper: String, levelIsRoot: Bool) async throws {
		// `A` and `B` receive each other's builders, and `A` builds itself again: the closer of that cycle, at the top of
		// `A`'s function, hands that function what it takes beside its own configuration from its own parameters.
		// A `@Sendable` member's level below the root binds the configuration it hands `A`'s function to a local, which the
		// struct it hands the loop's members is made of: the local is bound ahead of the struct and of both members' places.
		let fixtureFiles = Self.loopWhoseMemberBuildsItself(wrapper: wrapper, levelIsRoot: levelIsRoot, closesThroughChild: false)
		try await RecordedMockValues.expect(
			.digest(of: levelIsRoot ? "\(wrapper) at the root" : wrapper, in: [
				"Instantiator": "23fa65aae2437604",
				"Instantiator at the root": "9b870d055fbe7e14",
				"SendableInstantiator": "23fa65aae2437604",
			]),
			ofMocksIn: fixtureFiles, probes: Self.probesOfLoopWhoseMemberBuildsItself(levelIsRoot: levelIsRoot, closesThroughChild: false), filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenLevelOnCycleBuildsLoopMemberMockRootBindsNowhere() async throws {
		// `B`'s mock builds the `aBuilder` it receives, and the `bBuilder` `A` receives, which receive each other: `B`'s mock
		// binds only `aBuilder`, and `A` builds a `Holder` that builds both again, whose configuration leaves out its
		// `aBuilder`. `Holder` binds its own `bBuilder`, read from its own overrides, which the root binds nowhere.
		let fixtureFiles = [
			"B.swift": Self.type("B", generateMock: true, properties: ["@Received let aBuilder: Instantiator<A>"]),
			"Holder.swift": Self.type("Holder", properties: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
			"A.swift": Self.type("A", properties: ["@Received let bBuilder: Instantiator<B>", "@Instantiated let holderBuilder: Instantiator<Holder>", "@Instantiated let leaf: Leaf"]),
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(value: Int = 3) {
			        self.value = value
			    }

			    let value: Int
			}
			""",
		]
		let overriding = "B.mock(safeDIOverrides: .init(aBuilder: .init(leaf: .init(value: 7))))"
		try await RecordedMockValues.expect(
			.text(#"""
			probe B.mock(safeDIOverrides: .init(aBuilder: .init(leaf: .init(value: 7)))).aBuilder.instantiate().leaf.value
			Int 7
			probe B.mock(safeDIOverrides: .init(aBuilder: .init(leaf: .init(value: 7)))).aBuilder.instantiate().holderBuilder.instantiate().aBuilder.instantiate().leaf.value
			Int 7
			probe B.mock(safeDIOverrides: .init(aBuilder: .init(leaf: .init(value: 7)))).aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value
			Int 7
			probe B.mock(safeDIOverrides: .init(aBuilder: .init(leaf: .init(value: 7)))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value
			Int 7
			probe {\n    var calls = [String]()\n    let b = B.mock(safeDIOverrides: .init(\n        aBuilder: .init(holderBuilder: .init(bBuilder: { aBuilder in calls.append("holder"); return B(aBuilder: aBuilder) })),\n        bBuilder: { aBuilder in calls.append("root"); return B(aBuilder: aBuilder) },\n    ))\n    _ = b.aBuilder.instantiate().bBuilder.instantiate()\n    _ = b.aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate()\n    _ = b.aBuilder.instantiate().holderBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()\n    return calls\n}()
			Array<String>
			  0: String "root"
			  1: String "holder"
			  2: String "holder"

			"""#),
			ofMocksIn: fixtureFiles,
			probes: [
				DifferentialValueProbe("\(overriding).aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).aBuilder.instantiate().holderBuilder.instantiate().aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value"),
				// `Holder`'s override of its `bBuilder` is called where `Holder`'s builder is, and the root's elsewhere.
				DifferentialValueProbe("""
				{
				    var calls = [String]()
				    let b = B.mock(safeDIOverrides: .init(
				        aBuilder: .init(holderBuilder: .init(bBuilder: { aBuilder in calls.append("holder"); return B(aBuilder: aBuilder) })),
				        bBuilder: { aBuilder in calls.append("root"); return B(aBuilder: aBuilder) },
				    ))
				    _ = b.aBuilder.instantiate().bBuilder.instantiate()
				    _ = b.aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate()
				    _ = b.aBuilder.instantiate().holderBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
				    return calls
				}()
				"""),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenMockedTypeIsMadeAgainBeneathReceiveOfItsLabelAsAnotherType() async throws {
		// `Screen`'s mock binds its `items` apart (`items_lazilyInstantiated`), since `Holder` receives `items` as another type,
		// which `mock()` takes as a parameter of its own. `Holder` builds `Screen` again, whose `items` has `Holder`'s receive
		// of another type as the label's nearest declaration, so 2.4.5 passes it `nil`. The records pass it `nil` too,
		// rather than the wrapper the root binds apart (graph fuzzer base corpus, seed 265).
		let fixtureFiles = [
			"Types.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(rowBuilder: ErasedInstantiator<(), AnyRow>, items: LazilyInstantiated<Value>?, part: Part?) {
			        self.rowBuilder = rowBuilder
			        self.items = items
			        self.part = part
			    }

			    @Instantiated(fulfilledByType: "Row", erasedToConcreteExistential: true) let rowBuilder: ErasedInstantiator<(), AnyRow>
			    @Received(onlyIfAvailable: true) let items: LazilyInstantiated<Value>?
			    @Received(onlyIfAvailable: true) let part: Part?
			}

			@Instantiable
			public final class Row: Instantiable {
			    public init(pageBuilderAlias: Instantiator<Page>, part: Part) {
			        self.pageBuilderAlias = pageBuilderAlias
			        self.part = part
			    }

			    @Received(fulfilledByDependencyNamed: "pageBuilder", ofType: Instantiator<Page>.self) let pageBuilderAlias: Instantiator<Page>
			    @Received let part: Part
			}

			public final class AnyRow {
			    public init(_ value: Row) {
			        self.value = value
			    }

			    public let value: Row
			}

			@Instantiable
			public final class Page: Instantiable {
			    public init(part: Part, lazyHolder: LazilyInstantiated<Holder>, screenBuilder: Instantiator<Screen>?, token: Token) {
			        self.part = part
			        self.lazyHolder = lazyHolder
			        self.screenBuilder = screenBuilder
			        self.token = token
			    }

			    @Instantiated let part: Part
			    @Instantiated let lazyHolder: LazilyInstantiated<Holder>
			    @Received(onlyIfAvailable: true) let screenBuilder: Instantiator<Screen>?
			    @Received let token: Token
			}

			@Instantiable
			public final class Holder: Instantiable {
			    public init(pageBuilder: Instantiator<Page>, screenBuilder: Instantiator<Screen>, items: Instantiator<Value>, token: Token) {
			        self.pageBuilder = pageBuilder
			        self.screenBuilder = screenBuilder
			        self.items = items
			        self.token = token
			    }

			    @Instantiated let pageBuilder: Instantiator<Page>
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    @Received let items: Instantiator<Value>
			    @Instantiated let token: Token
			}

			@Instantiable
			public final class Part: Instantiable {
			    public init() {}
			}

			public final class Value: Instantiable {}

			public final class Token {}
			""",
		]
		let built = "Screen.mock(items_Instantiator__Value: Instantiator<Value> { Value() }, token: Token(), token_Token: Token(), safeDIOverrides: .init(items: Value()))"
		let madeAgain = "\(built).rowBuilder.instantiate().value.pageBuilderAlias.instantiate().lazyHolder.instance.screenBuilder.instantiate()"
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Types+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            part: (() -> Part)? = nil,
		            pageBuilder: Page.SafeDIMockConfiguration = .init(),
		            rowBuilder: ((Instantiator<Page>, Part) -> AnyRow)? = nil,
		            items: Value? = nil,
		            screenBuilder: Instantiator<Screen>? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                part: part,
		                pageBuilder: pageBuilder,
		                rowBuilder: rowBuilder
		            )
		            self.items = items
		            self.screenBuilder = screenBuilder
		        }

		        var part: (() -> Part)? { __safeDI_storage.part }
		        var pageBuilder: Page.SafeDIMockConfiguration { __safeDI_storage.pageBuilder }
		        var rowBuilder: ((Instantiator<Page>, Part) -> AnyRow)? { __safeDI_storage.rowBuilder }
		        let items: Value?
		        let screenBuilder: Instantiator<Screen>?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                part: (() -> Part)?,
		                pageBuilder: Page.SafeDIMockConfiguration,
		                rowBuilder: ((Instantiator<Page>, Part) -> AnyRow)?
		            ) {
		                self.part = part
		                self.pageBuilder = pageBuilder
		                self.rowBuilder = rowBuilder
		            }

		            let part: (() -> Part)?
		            let pageBuilder: Page.SafeDIMockConfiguration
		            let rowBuilder: ((Instantiator<Page>, Part) -> AnyRow)?
		        }
		    }

		    static func mock(
		        items_Instantiator__Value: Instantiator<Value>,
		        token: Token,
		        token_Token: Token,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let items: Value? = safeDIOverrides.items
		        let screenBuilder: Instantiator<Screen>? = safeDIOverrides.screenBuilder
		        let items_lazilyInstantiated = items.map { instance in LazilyInstantiated<Value> { instance } }
		        func __safeDI_token_Token() -> Token { token_Token }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let part = if let safeDIBuilder = safeDIOverrides.part { safeDIBuilder() } else { Part() }
		        func __safeDI_pageBuilder(screenBuilder: Instantiator<Screen>?, token: Token, __safeDI_entered: __safeDI_Entered<Page.SafeDIMockConfiguration>) -> Page {
		            let part = if let safeDIBuilder = __safeDI_entered.configuration.part { safeDIBuilder() } else { Part() }
		            let lazyHolder = LazilyInstantiated<Holder> {
		                __safeDI_lazyHolder(part: part, part_above: part, __safeDI_entered: __safeDI_entered.entering(1, Holder.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(part, lazyHolder, screenBuilder, token) } else { Page(part: part, lazyHolder: lazyHolder, screenBuilder: screenBuilder, token: token) }
		        }
		        func __safeDI_lazyHolder(part: Part?, part_above: Part, __safeDI_entered: __safeDI_Entered<Holder.SafeDIMockConfiguration>) -> Holder {
		            let token = __safeDI_token_Token()
		            func __safeDI_make_pageBuilder() -> Instantiator<Page> {
		                Instantiator<Page> {
		                    __safeDI_pageBuilder(screenBuilder: __safeDI_make_screenBuilder(), token: token, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.pageBuilder))
		                }
		            }
		            func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
		                Instantiator<Screen> {
		                    __safeDI_screenBuilder(part: part, pageBuilder: __safeDI_make_pageBuilder(), part_above: part_above, safeDIOverrides: __safeDI_entered.configuration.screenBuilder)
		                }
		            }
		            let pageBuilder = __safeDI_make_pageBuilder()
		            let screenBuilder = __safeDI_make_screenBuilder()
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(pageBuilder, screenBuilder, items_Instantiator__Value, token) } else { Holder(pageBuilder: pageBuilder, screenBuilder: screenBuilder, items: items_Instantiator__Value, token: token) }
		        }
		        func __safeDI_screenBuilder(part: Part?, pageBuilder: Instantiator<Page>, part_above: Part, safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let rowBuilder = ErasedInstantiator<(), AnyRow> {
		                __safeDI_rowBuilder(pageBuilder: pageBuilder, part: part_above, safeDIBuilder: safeDIOverrides.rowBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(rowBuilder, nil, part) } else { Screen(rowBuilder: rowBuilder, items: nil, part: part) }
		        }
		        func __safeDI_rowBuilder(pageBuilder: Instantiator<Page>, part: Part, safeDIBuilder: ((Instantiator<Page>, Part) -> AnyRow)?) -> AnyRow {
		            let pageBuilderAlias: Instantiator<Page> = pageBuilder // Declared as Row.pageBuilderAlias
		            return if let safeDIBuilder { safeDIBuilder(pageBuilderAlias, part) } else { AnyRow(Row(pageBuilderAlias: pageBuilderAlias, part: part)) }
		        }
		        let pageBuilder = Instantiator<Page> {
		            __safeDI_pageBuilder(screenBuilder: screenBuilder, token: token, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.pageBuilder))
		        }
		        let rowBuilder = ErasedInstantiator<(), AnyRow> {
		            __safeDI_rowBuilder(pageBuilder: pageBuilder, part: part, safeDIBuilder: safeDIOverrides.rowBuilder)
		        }
		        return Screen(rowBuilder: rowBuilder, items: items_lazilyInstantiated, part: part)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            rowBuilder: ((Instantiator<Page>, Part) -> AnyRow)? = nil,
		            _ safeDIBuilder: ((ErasedInstantiator<(), AnyRow>, LazilyInstantiated<Value>?, Part?) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                rowBuilder: rowBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var rowBuilder: ((Instantiator<Page>, Part) -> AnyRow)? { __safeDI_storage.rowBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((ErasedInstantiator<(), AnyRow>, LazilyInstantiated<Value>?, Part?) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                rowBuilder: ((Instantiator<Page>, Part) -> AnyRow)?,
		                safeDIBuilder: ((ErasedInstantiator<(), AnyRow>, LazilyInstantiated<Value>?, Part?) -> Screen)?
		            ) {
		                self.rowBuilder = rowBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let rowBuilder: ((Instantiator<Page>, Part) -> AnyRow)?
		            let safeDIBuilder: ((ErasedInstantiator<(), AnyRow>, LazilyInstantiated<Value>?, Part?) -> Screen)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Types+SafeDIMock.swift"] ?? "")")
		try await RecordedMockValues.expect(
			.digest("4cc6f25b0728c67c"),
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("\(built).items == nil"),
				DifferentialValueProbe("\(madeAgain).items == nil"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenLoopMemberMakesOnlyItselfAgainAndTakesItsOwnLabel() async throws {
		// `T0`'s mock builds `T3` in `t2Builder`, and `T3` receives the `t3Builder` it is built by and builds a `T0` that
		// builds it again: the member's one function takes its own label, so it is wrapped through a function that makes
		// itself again first, and each turn hands the next the builder it made.
		let fixtureFiles = [
			"Types.swift": """
			@Instantiable
			public final class T3: Instantiable {
			    public init(value: Value, t0Builder: SendableInstantiator<T0>, t3Builder: SendableInstantiator<T3>, leaf: Leaf) {
			        self.value = value
			        self.t0Builder = t0Builder
			        self.t3Builder = t3Builder
			        self.leaf = leaf
			    }

			    @Forwarded let value: Value
			    @Instantiated let t0Builder: SendableInstantiator<T0>
			    @Received let t3Builder: SendableInstantiator<T3>
			    @Instantiated let leaf: Leaf
			}

			public final class Value: Sendable {
			    public init(number: Int) {
			        self.number = number
			    }

			    let number: Int
			}

			@Instantiable
			public final class T0: Instantiable {
			    public init(t2Builder: SendableInstantiator<T3>) {
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t2Builder: SendableInstantiator<T3>
			}

			@Instantiable
			public final class Leaf: Instantiable {
			    public init(number: Int = 3) {
			        self.number = number
			    }

			    let number: Int
			}

			#SafeDIConfiguration(additionalMocksToGenerate: ["T0"])
			""",
		]
		let built = "T0.mock(safeDIOverrides: .init(t2Builder: .init(leaf: .init(number: 7)))).t2Builder.instantiate(Value(number: 1))"
		try await RecordedMockValues.expect(
			.text("""
			probe T0.mock(safeDIOverrides: .init(t2Builder: .init(leaf: .init(number: 7)))).t2Builder.instantiate(Value(number: 1)).leaf.number
			Int 7
			probe T0.mock(safeDIOverrides: .init(t2Builder: .init(leaf: .init(number: 7)))).t2Builder.instantiate(Value(number: 1)).t3Builder.instantiate(Value(number: 2)).leaf.number
			Int 3
			probe T0.mock(safeDIOverrides: .init(t2Builder: .init(leaf: .init(number: 7)))).t2Builder.instantiate(Value(number: 1)).t3Builder.instantiate(Value(number: 2)).t3Builder.instantiate(Value(number: 3)).value.number
			Int 3
			probe T0.mock(safeDIOverrides: .init(t2Builder: .init(leaf: .init(number: 7)))).t2Builder.instantiate(Value(number: 1)).t0Builder.instantiate().t2Builder.instantiate(Value(number: 4)).leaf.number
			Int 7
			probe T0.mock(safeDIOverrides: .init(t2Builder: .init(leaf: .init(number: 7)))).t2Builder.instantiate(Value(number: 1)).t0Builder.instantiate().t2Builder.instantiate(Value(number: 4)).t3Builder.instantiate(Value(number: 5)).leaf.number
			Int 3

			"""),
			ofMocksIn: fixtureFiles,
			probes: [
				DifferentialValueProbe("\(built).leaf.number"),
				DifferentialValueProbe("\(built).t3Builder.instantiate(Value(number: 2)).leaf.number"),
				DifferentialValueProbe("\(built).t3Builder.instantiate(Value(number: 2)).t3Builder.instantiate(Value(number: 3)).value.number"),
				DifferentialValueProbe("\(built).t0Builder.instantiate().t2Builder.instantiate(Value(number: 4)).leaf.number"),
				DifferentialValueProbe("\(built).t0Builder.instantiate().t2Builder.instantiate(Value(number: 4)).t3Builder.instantiate(Value(number: 5)).leaf.number"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenLoopMemberMadeAgainInsideLazyValueReadsLabelItsTypeDeclaresAfterRebindingIt() async throws {
		// `T3`'s mock builds `T0` again in `T4`'s `t9Builder`, beneath `lazyT5`, and that `T0` rebinds `t6Builder` before
		// its own `t7`. `T4`'s `T3` reads the `t7` of the `T0` it is built beneath, so `__safeDI_t6Builder` is nested
		// where that `t7` is in scope, as the walk nests it, rather than declared at the root and handed a `t7` the later
		// one hides.
		let fixtureFiles = [
			"Types.swift": """
			@Instantiable
			public final class T0: Instantiable {
			    public init(t7: T2, lazyT5: LazilyInstantiated<T4>, t6Builder: Instantiator<T3>?, t8: Unbuildable) {
			        self.t7 = t7
			        self.lazyT5 = lazyT5
			        self.t6Builder = t6Builder
			        self.t8 = t8
			    }

			    @Instantiated let t7: T2
			    @Instantiated let lazyT5: LazilyInstantiated<T4>
			    @Received(onlyIfAvailable: true) let t6Builder: Instantiator<T3>?
			    @Received let t8: Unbuildable
			}

			@Instantiable
			public final class T1: Instantiable {
			    public init(t9BuilderAlias: Instantiator<T0>, t7: T2) {
			        self.t9BuilderAlias = t9BuilderAlias
			        self.t7 = t7
			    }

			    @Received(fulfilledByDependencyNamed: "t9Builder", ofType: Instantiator<T0>.self) let t9BuilderAlias: Instantiator<T0>
			    @Received let t7: T2
			}

			@Instantiable(generateMock: true)
			public final class T3: Instantiable {
			    public init(t8Builder: Instantiator<T1>, t7: T2?) {
			        self.t8Builder = t8Builder
			        self.t7 = t7
			    }

			    @Instantiated let t8Builder: Instantiator<T1>
			    @Received(onlyIfAvailable: true) let t7: T2?
			}

			@Instantiable
			public final class T4: Instantiable {
			    public init(t9Builder: Instantiator<T0>, t6Builder: Instantiator<T3>, t8: Unbuildable) {
			        self.t9Builder = t9Builder
			        self.t6Builder = t6Builder
			        self.t8 = t8
			    }

			    @Instantiated let t9Builder: Instantiator<T0>
			    @Instantiated let t6Builder: Instantiator<T3>
			    @Instantiated let t8: Unbuildable
			}

			@Instantiable
			public final class T2: Instantiable {
			    public init() {}
			}

			public final class Unbuildable {
			    public init(number: Int) {
			        self.number = number
			    }

			    let number: Int
			}
			""",
		]
		let built = "T3.mock(t8: Unbuildable(number: 1), t8_Unbuildable: Unbuildable(number: 2))"
		let t0 = "\(built).t8Builder.instantiate().t9BuilderAlias.instantiate()"
		try await RecordedMockValues.expect(
			.text("""
			probe T3.mock(t8: Unbuildable(number: 1), t8_Unbuildable: Unbuildable(number: 2)).t8Builder.instantiate().t9BuilderAlias.instantiate().t8.number
			Int 1
			probe T3.mock(t8: Unbuildable(number: 1), t8_Unbuildable: Unbuildable(number: 2)).t8Builder.instantiate().t9BuilderAlias.instantiate().lazyT5.instance.t8.number
			Int 2
			probe { let t0 = T3.mock(t8: Unbuildable(number: 1), t8_Unbuildable: Unbuildable(number: 2)).t8Builder.instantiate().t9BuilderAlias.instantiate(); return t0.lazyT5.instance.t6Builder.instantiate().t7 === t0.t7 }()
			Bool true
			probe { let t0 = T3.mock(t8: Unbuildable(number: 1), t8_Unbuildable: Unbuildable(number: 2)).t8Builder.instantiate().t9BuilderAlias.instantiate(); return t0.lazyT5.instance.t9Builder.instantiate().t6Builder?.instantiate().t8Builder.instantiate().t9BuilderAlias.instantiate().t8.number }()
			Int 2
			probe { let t0 = T3.mock(t8: Unbuildable(number: 1), t8_Unbuildable: Unbuildable(number: 2)).t8Builder.instantiate().t9BuilderAlias.instantiate().lazyT5.instance.t9Builder.instantiate(); return t0.t6Builder?.instantiate().t7 === t0.t7 }()
			Bool false

			"""),
			ofMocksIn: fixtureFiles,
			probes: [
				DifferentialValueProbe("\(t0).t8.number"),
				DifferentialValueProbe("\(t0).lazyT5.instance.t8.number"),
				DifferentialValueProbe("{ let t0 = \(t0); return t0.lazyT5.instance.t6Builder.instantiate().t7 === t0.t7 }()"),
				DifferentialValueProbe("{ let t0 = \(t0); return t0.lazyT5.instance.t9Builder.instantiate().t6Builder?.instantiate().t8Builder.instantiate().t9BuilderAlias.instantiate().t8.number }()"),
				DifferentialValueProbe("{ let t0 = \(t0).lazyT5.instance.t9Builder.instantiate(); return t0.t6Builder?.instantiate().t7 === t0.t7 }()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenRootsCallOfSharedFunctionHandsValueItsFirstCallLacks() async throws {
		// `T2`'s mock builds `T3` beneath its `lazyT4`, before any `t1` is built, and in its own `t3Builder`, beside the
		// `t1` it promotes: one function builds both, and the root's call hands it the root's `t1` while the call beneath
		// `lazyT4` hands it `nil`.
		let fixtureFiles = [
			"Types.swift": """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(t1Builder: Instantiator<T1>, lazyT4: LazilyInstantiated<T4>) {
			        self.t1Builder = t1Builder
			        self.lazyT4 = lazyT4
			    }

			    @Instantiated let t1Builder: Instantiator<T1>
			    @Instantiated let lazyT4: LazilyInstantiated<T4>
			}

			@Instantiable
			public final class T1: Instantiable {
			    public init(t5Builder: Instantiator<T5>, lazyT4: LazilyInstantiated<T4>?, leaf: Leaf) {
			        self.t5Builder = t5Builder
			        self.lazyT4 = lazyT4
			        self.leaf = leaf
			    }

			    @Instantiated let t5Builder: Instantiator<T5>
			    @Received(onlyIfAvailable: true) let lazyT4: LazilyInstantiated<T4>?
			    @Instantiated let leaf: Leaf
			}

			@Instantiable(generateMock: true)
			public final class T2: Instantiable {
			    public init(t3BuilderAlias: Instantiator<T3>, t1: T1) {
			        self.t3BuilderAlias = t3BuilderAlias
			        self.t1 = t1
			    }

			    @Received(fulfilledByDependencyNamed: "t3Builder", ofType: Instantiator<T3>.self) let t3BuilderAlias: Instantiator<T3>
			    @Received let t1: T1
			}

			@Instantiable
			public final class T3: Instantiable {
			    public init(t4: T4, t1: T1?) {
			        self.t4 = t4
			        self.t1 = t1
			    }

			    @Instantiated let t4: T4
			    @Received(onlyIfAvailable: true) let t1: T1?
			}

			@Instantiable
			public final class T4: Instantiable {
			    public init(t3Builder: Instantiator<T3>) {
			        self.t3Builder = t3Builder
			    }

			    @Instantiated let t3Builder: Instantiator<T3>
			}

			@Instantiable
			public final class T5: Instantiable {
			    public init(t1: T1?, t3Builder: Instantiator<T3>, lazyT4: LazilyInstantiated<T4>) {
			        self.t1 = t1
			        self.t3Builder = t3Builder
			        self.lazyT4 = lazyT4
			    }

			    @Forwarded let t1: T1?
			    @Instantiated let t3Builder: Instantiator<T3>
			    @Received let lazyT4: LazilyInstantiated<T4>
			}

			@Instantiable
			public final class Leaf: Instantiable {
			    public init(number: Int = 3) {
			        self.number = number
			    }

			    let number: Int
			}
			""",
		]
		let mock = "T2.mock(safeDIOverrides: .init(t1: .init(leaf: .init(number: 7))))"
		try await RecordedMockValues.expect(
			.text("""
			probe T2.mock(safeDIOverrides: .init(t1: .init(leaf: .init(number: 7)))).t3BuilderAlias.instantiate().t1?.leaf.number
			Int 7
			probe T2.mock(safeDIOverrides: .init(t1: .init(leaf: .init(number: 7)))).t3BuilderAlias.instantiate().t4.t3Builder.instantiate().t1?.leaf.number
			Int 7
			probe T2.mock(safeDIOverrides: .init(t1: .init(leaf: .init(number: 7)))).t1.t5Builder.instantiate(nil).lazyT4.instance.t3Builder.instantiate().t1?.leaf.number
			nil
			probe T2.mock(safeDIOverrides: .init(t1: .init(leaf: .init(number: 7)))).t1.t5Builder.instantiate(nil).t3Builder.instantiate().t1?.leaf.number
			nil

			"""),
			ofMocksIn: fixtureFiles,
			probes: [
				DifferentialValueProbe("\(mock).t3BuilderAlias.instantiate().t1?.leaf.number"),
				DifferentialValueProbe("\(mock).t3BuilderAlias.instantiate().t4.t3Builder.instantiate().t1?.leaf.number"),
				DifferentialValueProbe("\(mock).t1.t5Builder.instantiate(nil).lazyT4.instance.t3Builder.instantiate().t1?.leaf.number"),
				DifferentialValueProbe("\(mock).t1.t5Builder.instantiate(nil).t3Builder.instantiate().t1?.leaf.number"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: ["Instantiator", "SendableInstantiator"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenLevelBuildsOnlySomeOfItsLoopsMembers(wrapper: String) async throws {
		// `Root` builds `aBuilder` and `bBuilder`, which receive each other, and a `Holder` that builds only `aBuilder`: the
		// `A` beneath `Holder` makes no member again and reads `Root`'s `bBuilder`, while the `A` at `Root` makes `B` again.
		let conformances = wrapper.hasPrefix("Sendable") ? ", Sendable" : ""
		let fixtureFiles = [
			"Root.swift": Self.type("Root", generateMock: true, conformances: conformances, properties: ["@Instantiated let aBuilder: \(wrapper)<A>", "@Instantiated let bBuilder: \(wrapper)<B>", "@Instantiated let holder: Holder"]),
			"Holder.swift": Self.type("Holder", conformances: conformances, properties: ["@Instantiated let aBuilder: \(wrapper)<A>"]),
			"A.swift": Self.type("A", conformances: conformances, properties: ["@Received let bBuilder: \(wrapper)<B>", "@Instantiated let leaf: Leaf"]),
			"B.swift": Self.type("B", conformances: conformances, properties: ["@Received let aBuilder: \(wrapper)<A>", "@Instantiated let leaf: Leaf"]),
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable\(conformances) {
			    public init(value: Int = 3) {
			        self.value = value
			    }

			    let value: Int
			}
			""",
		]
		let overriding = "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: .init(value: 7)), bBuilder: .init(leaf: .init(value: 5)), holder: .init(aBuilder: .init(leaf: .init(value: 9)))))"
		try await RecordedMockValues.expect(
			.digest(of: wrapper, in: [
				"Instantiator": "68e1e32b9984055e",
				"SendableInstantiator": "68e1e32b9984055e",
			]),
			ofMocksIn: fixtureFiles, probes: [
				DifferentialValueProbe("\(overriding).aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).aBuilder.instantiate().bBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).holder.aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).holder.aBuilder.instantiate().bBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("Root.mock().holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value"),
			], filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenLevelOnCycleLeavesOutLoopMemberRootHolds() async throws {
		// `Root` builds `aBuilder` and `bBuilder`, which receive each other, and `A` builds a `Holder` that builds both again:
		// `Holder`'s configuration leaves out its `aBuilder`, which closes the cycle through `A`, while `Root`'s overrides,
		// whose type the loop's level argument takes, hold it. `Holder` hands its loop a value of that type with `aBuilder`
		// left to its default, and the call that closes the cycle on `A` from `Holder` hands it too, so `A`'s function makes
		// its `bBuilder` again from `Holder`'s overrides, as the walk's `_received` function there does.
		let fixtureFiles = [
			"Root.swift": Self.type("Root", generateMock: true, properties: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
			"Holder.swift": Self.type("Holder", properties: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
			"A.swift": Self.type("A", properties: ["@Received let bBuilder: Instantiator<B>", "@Instantiated let holderBuilder: Instantiator<Holder>", "@Instantiated let leaf: Leaf"]),
			"B.swift": Self.type("B", properties: ["@Received let aBuilder: Instantiator<A>", "@Instantiated let leaf: Leaf"]),
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(value: Int = 3) {
			        self.value = value
			    }

			    let value: Int
			}
			""",
		]
		let overriding = "Root.mock(safeDIOverrides: .init(aBuilder: .init(holderBuilder: .init(bBuilder: .init(leaf: .init(value: 9))), leaf: .init(value: 7)), bBuilder: .init(leaf: .init(value: 5))))"
		try await RecordedMockValues.expect(
			.text("""
			probe Root.mock(safeDIOverrides: .init(aBuilder: .init(holderBuilder: .init(bBuilder: .init(leaf: .init(value: 9))), leaf: .init(value: 7)), bBuilder: .init(leaf: .init(value: 5)))).aBuilder.instantiate().holderBuilder.instantiate().aBuilder.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(aBuilder: .init(holderBuilder: .init(bBuilder: .init(leaf: .init(value: 9))), leaf: .init(value: 7)), bBuilder: .init(leaf: .init(value: 5)))).aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate().leaf.value
			Int 9
			probe Root.mock(safeDIOverrides: .init(aBuilder: .init(holderBuilder: .init(bBuilder: .init(leaf: .init(value: 9))), leaf: .init(value: 7)), bBuilder: .init(leaf: .init(value: 5)))).aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(aBuilder: .init(holderBuilder: .init(bBuilder: .init(leaf: .init(value: 9))), leaf: .init(value: 7)), bBuilder: .init(leaf: .init(value: 5)))).aBuilder.instantiate().holderBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(aBuilder: .init(holderBuilder: .init(bBuilder: .init(leaf: .init(value: 9))), leaf: .init(value: 7)), bBuilder: .init(leaf: .init(value: 5)))).bBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().leaf.value
			Int 9
			probe Root.mock().aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value
			Int 3

			"""),
			ofMocksIn: fixtureFiles,
			probes: [
				DifferentialValueProbe("\(overriding).aBuilder.instantiate().holderBuilder.instantiate().aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).aBuilder.instantiate().holderBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).bBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenLoopMemberThatMakesItselfAgainIsWrappedThroughReceivedFunction() async throws {
		// `Screen` receives the `screenBuilder` that builds it, a loop of one member, and `Detail`, which a `Screen` builds,
		// builds a `Screen` again through an erased instantiator, so the root's `Screen` is built two ways and its
		// `screenBuilder` is wrapped through a `_received` function, which makes the member again by calling itself.
		let fixtureFiles = [
			"Root.swift": Self.type("Root", generateMock: true, properties: ["@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let detail: Detail"]),
			"Screen.swift": Self.type("Screen", properties: ["@Instantiated let detailBuilder: Instantiator<Detail>", "@Received(onlyIfAvailable: true) let screenBuilder: Instantiator<Screen>?", "@Instantiated let leaf: Leaf"]),
			"Detail.swift": Self.type("Detail", properties: [#"@Instantiated(fulfilledByType: "Screen", erasedToConcreteExistential: true) let anyScreenBuilder: ErasedInstantiator<(), AnyScreen>"#]),
			"AnyScreen.swift": """
			public final class AnyScreen {
			    public init(_ value: Screen) {
			        self.value = value
			    }

			    public let value: Screen
			}
			""",
			"Leaf.swift": Self.leaf,
		]
		let overriding = "Root.mock(safeDIOverrides: .init(screenBuilder: .init(leaf: .init(value: 7))))"
		try await RecordedMockValues.expect(
			.text("""
			probe Root.mock(safeDIOverrides: .init(screenBuilder: .init(leaf: .init(value: 7)))).screenBuilder.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(screenBuilder: .init(leaf: .init(value: 7)))).screenBuilder.instantiate().screenBuilder?.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(screenBuilder: .init(leaf: .init(value: 7)))).screenBuilder.instantiate().screenBuilder?.instantiate().screenBuilder?.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(screenBuilder: .init(leaf: .init(value: 7)))).screenBuilder.instantiate().detailBuilder.instantiate().anyScreenBuilder.instantiate().value.leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(screenBuilder: .init(leaf: .init(value: 7)))).detail.anyScreenBuilder.instantiate().value.screenBuilder?.instantiate().leaf.value
			Int 7

			"""),
			ofMocksIn: fixtureFiles,
			probes: [
				DifferentialValueProbe("\(overriding).screenBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).screenBuilder.instantiate().screenBuilder?.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).screenBuilder.instantiate().screenBuilder?.instantiate().screenBuilder?.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).screenBuilder.instantiate().detailBuilder.instantiate().anyScreenBuilder.instantiate().value.leaf.value"),
				DifferentialValueProbe("\(overriding).detail.anyScreenBuilder.instantiate().value.screenBuilder?.instantiate().leaf.value"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenSendableLoopMemberIsMadeAgainBeneathTypeTheMockedTypeInstantiates() async throws {
		// `Screen` receives `detailBuilder` and `Detail` receives `screenBuilder`, a loop the mock promotes; `Panel`, which
		// `Screen` instantiates, builds both again, so each member's `_received` function is called from more than one level
		// and is handed that level's overrides by every call.
		let fixtureFiles = [
			"Screen.swift": Self.type("Screen", generateMock: true, conformances: ", @unchecked Sendable", properties: ["@Received let detailBuilder: SendableInstantiator<Detail>", "@Instantiated let panelBuilder: SendableInstantiator<Panel>", "@Instantiated let leaf: Leaf"]),
			"Detail.swift": Self.type("Detail", conformances: ", @unchecked Sendable", properties: ["@Received let screenBuilder: SendableInstantiator<Screen>"]),
			"Panel.swift": Self.type("Panel", conformances: ", @unchecked Sendable", properties: ["@Instantiated let screenBuilder: SendableInstantiator<Screen>", "@Instantiated let detailBuilder: SendableInstantiator<Detail>"]),
			"Leaf.swift": Self.leaf,
		]
		let overriding = "Screen.mock(safeDIOverrides: .init(leaf: .init(value: 7)))"
		try await RecordedMockValues.expect(
			.text("""
			probe Screen.mock(safeDIOverrides: .init(leaf: .init(value: 7))).leaf.value
			Int 7
			probe Screen.mock(safeDIOverrides: .init(leaf: .init(value: 7))).detailBuilder.instantiate().screenBuilder.instantiate().leaf.value
			Int 3
			probe Screen.mock(safeDIOverrides: .init(leaf: .init(value: 7))).panelBuilder.instantiate().screenBuilder.instantiate().leaf.value
			Int 3
			probe Screen.mock(safeDIOverrides: .init(leaf: .init(value: 7))).panelBuilder.instantiate().detailBuilder.instantiate().screenBuilder.instantiate().detailBuilder.instantiate().screenBuilder.instantiate().leaf.value
			Int 3
			probe Screen.mock(safeDIOverrides: .init(leaf: .init(value: 7))).panelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate().detailBuilder.instantiate().screenBuilder.instantiate().leaf.value
			Int 3

			"""),
			ofMocksIn: fixtureFiles,
			probes: [
				DifferentialValueProbe("\(overriding).leaf.value"),
				DifferentialValueProbe("\(overriding).detailBuilder.instantiate().screenBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).panelBuilder.instantiate().screenBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).panelBuilder.instantiate().detailBuilder.instantiate().screenBuilder.instantiate().detailBuilder.instantiate().screenBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(overriding).panelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate().detailBuilder.instantiate().screenBuilder.instantiate().leaf.value"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: [("Instantiator", false), ("SendableInstantiator", true)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsWalksBody_whenCycleClosesOnLoopMemberBeneathAnotherFunction(wrapper: String, levelIsRoot: Bool) async throws {
		// `A`'s `X` builds `A` again: the closer of that cycle is in `X`'s function, which takes nothing of `A`'s loop.
		let fixtureFiles = Self.loopWhoseMemberBuildsItself(wrapper: wrapper, levelIsRoot: levelIsRoot, closesThroughChild: true)
		try await RecordedMockValues.expect(
			.digest(of: levelIsRoot ? "\(wrapper) at the root" : wrapper, in: [
				"Instantiator": "75bad1e2915a302c",
				"SendableInstantiator at the root": "1b0d67e09aaf6c70",
			]),
			ofMocksIn: fixtureFiles, probes: Self.probesOfLoopWhoseMemberBuildsItself(levelIsRoot: levelIsRoot, closesThroughChild: true), filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsWalksBody_whenCycleClosesOnLoopMemberBeneathTwoOtherFunctions() async throws {
		// `A`'s `X` builds `Y`, which builds `A` again: `X`'s and `Y`'s functions each take `A`'s level to hand on.
		var fixtureFiles = Self.loopWhoseMemberBuildsItself(wrapper: "Instantiator", levelIsRoot: true, closesThroughChild: true)
		fixtureFiles["X.swift"] = Self.type("X", properties: ["@Instantiated let y: Y"])
		fixtureFiles["Y.swift"] = Self.type("Y", properties: ["@Instantiated let aBuilder: Instantiator<A>"])
		let level = "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: .init(value: 7))))"
		try await RecordedMockValues.expect(
			.text("""
			probe Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: .init(value: 7)))).aBuilder.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: .init(value: 7)))).aBuilder.instantiate().x.y.aBuilder.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: .init(value: 7)))).bBuilder.instantiate().aBuilder.instantiate().x.y.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value
			Int 7

			"""),
			ofMocksIn: fixtureFiles,
			probes: [
				DifferentialValueProbe("\(level).aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(level).aBuilder.instantiate().x.y.aBuilder.instantiate().leaf.value"),
				DifferentialValueProbe("\(level).bBuilder.instantiate().aBuilder.instantiate().x.y.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenLoopMemberAMateReceivesIsBuiltBeneathALevelThatDeclaresWhatItReceives(levelIsBuiltAgain: Bool) async throws {
		// `Flow`, a level of `Screen` and `Step`'s loop, builds the `Session` `Screen` receives, and `Detail`, beneath `Screen`,
		// receives `screenBuilder`: `Flow` binds `Screen` through its `_received` function, which takes `session` from `Flow`'s
		// body. Where `Tail` builds `Flow` again, the level is entered again too.
		var fixtureFiles = [
			"Root.swift": Self.type("Root", generateMock: true, properties: ["@Instantiated let flowBuilder: Instantiator<Flow>"]),
			"Flow.swift": Self.type("Flow", properties: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"] + (levelIsBuiltAgain ? ["@Instantiated let tail: Tail"] : [])),
			"Screen.swift": Self.type("Screen", properties: ["@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"]),
			"Step.swift": Self.type("Step", properties: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
			"Detail.swift": Self.type("Detail", properties: ["@Received let screenBuilder: Instantiator<Screen>"]),
			"Session.swift": Self.type("Session", properties: ["@Instantiated let leaf: Leaf"]),
			"Leaf.swift": Self.leaf,
		]
		if levelIsBuiltAgain {
			fixtureFiles["Tail.swift"] = Self.type("Tail", properties: ["@Instantiated let flowBuilder: Instantiator<Flow>"])
		}
		let root = "Root.mock(safeDIOverrides: .init(flowBuilder: .init(session: .init(leaf: .init(value: 7)), screenBuilder: .init(stepBuilder: .init(session: .init(leaf: .init(value: 5)))))))"
		var probes = [
			DifferentialValueProbe("\(root).flowBuilder.instantiate().screenBuilder.instantiate().session.leaf.value"),
			DifferentialValueProbe("\(root).flowBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().session.leaf.value"),
			DifferentialValueProbe("\(root).flowBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().session.leaf.value"),
			DifferentialValueProbe("\(root).flowBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().session.leaf.value"),
		]
		if levelIsBuiltAgain {
			probes.append(DifferentialValueProbe("\(root).flowBuilder.instantiate().tail.flowBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().session.leaf.value"))
		}
		try await RecordedMockValues.expect(
			.digest(of: levelIsBuiltAgain ? "level built again" : "level built once", in: [
				"level built again": "cce8b6c67977a10b",
				"level built once": "deffca88cf693be4",
			]),
			ofMocksIn: fixtureFiles, probes: probes, filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenErasedLoopMemberTakesPlacesItsCycleEnters() async throws {
		// Graph fuzzer seed 742: `Root`'s `anyT2Builder` and `t0Builder` receive each other, and `T2` builds `T3`, which builds
		// `T1`, which builds `T2` again: `T2`'s function takes the places its cycle enters, so `t0Builder`'s rebinding of
		// `anyT2Builder` hands them too.
		let fixtureFiles = [
			"Root.swift": Self.type("Root", generateMock: true, properties: [
				#"@Instantiated(fulfilledByType: "T2", erasedToConcreteExistential: true) let anyT2Builder: ErasedInstantiator<(), AnyT2>"#,
				"@Instantiated let t0Builder: Instantiator<T0>",
			]),
			"T0.swift": Self.type("T0", properties: ["@Received(onlyIfAvailable: true) let anyT2Builder: ErasedInstantiator<(), AnyT2>?"]),
			"T1.swift": Self.type("T1", properties: ["@Instantiated let t2Builder: Instantiator<T2>"]),
			"T2.swift": Self.type("T2", properties: ["@Instantiated let t3: T3", "@Instantiated let leaf: Leaf", "@Received(onlyIfAvailable: true) let t0Builder: Instantiator<T0>?"]),
			"T3.swift": Self.type("T3", properties: ["@Instantiated let t1Builder: Instantiator<T1>", "@Received(onlyIfAvailable: true) let t0Builder: Instantiator<T0>?"]),
			"AnyT2.swift": Self.eraser(of: "T2"),
			"Leaf.swift": Self.leaf,
		]
		let root = "Root.mock(safeDIOverrides: .init(anyT2Builder: .init(leaf: .init(value: 7))))"
		try await RecordedMockValues.expect(
			.text("""
			probe Root.mock(safeDIOverrides: .init(anyT2Builder: .init(leaf: .init(value: 7)))).anyT2Builder.instantiate().value.leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(anyT2Builder: .init(leaf: .init(value: 7)))).t0Builder.instantiate().anyT2Builder?.instantiate().value.leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(anyT2Builder: .init(leaf: .init(value: 7)))).anyT2Builder.instantiate().value.t0Builder?.instantiate().anyT2Builder?.instantiate().value.leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(anyT2Builder: .init(leaf: .init(value: 7)))).t0Builder.instantiate().anyT2Builder?.instantiate().value.t3.t1Builder.instantiate().t2Builder.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(anyT2Builder: .init(leaf: .init(value: 7)))).anyT2Builder.instantiate().value.t3.t1Builder.instantiate().t2Builder.instantiate().t0Builder?.instantiate().anyT2Builder?.instantiate().value.leaf.value
			Int 7

			"""),
			ofMocksIn: fixtureFiles,
			probes: [
				DifferentialValueProbe("\(root).anyT2Builder.instantiate().value.leaf.value"),
				DifferentialValueProbe("\(root).t0Builder.instantiate().anyT2Builder?.instantiate().value.leaf.value"),
				DifferentialValueProbe("\(root).anyT2Builder.instantiate().value.t0Builder?.instantiate().anyT2Builder?.instantiate().value.leaf.value"),
				DifferentialValueProbe("\(root).t0Builder.instantiate().anyT2Builder?.instantiate().value.t3.t1Builder.instantiate().t2Builder.instantiate().leaf.value"),
				DifferentialValueProbe("\(root).anyT2Builder.instantiate().value.t3.t1Builder.instantiate().t2Builder.instantiate().t0Builder?.instantiate().anyT2Builder?.instantiate().value.leaf.value"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenLoopMemberTakesPlacesItsCycleEntersThroughErasedTwinOfAnotherMember() async throws {
		// Graph fuzzer seed 4450: `Root`'s `t0Builder`, `anyT0Builder` and `t5Builder` receive one another, and `T5` builds `T3`,
		// which builds `T5` again behind `anyT5Builder`: `T5`'s function takes the places its cycle enters, so both `T0`
		// members' rebindings of `t5Builder` hand them too.
		let fixtureFiles = [
			"Root.swift": Self.type("Root", generateMock: true, properties: [
				"@Instantiated let t0Builder: Instantiator<T0>",
				"@Instantiated let t5Builder: Instantiator<T5>",
				#"@Instantiated(fulfilledByType: "T0", erasedToConcreteExistential: true) let anyT0Builder: ErasedInstantiator<(), AnyT0>"#,
			]),
			"T0.swift": Self.type("T0", properties: ["@Received(onlyIfAvailable: true) let t5Builder: Instantiator<T5>?"]),
			"T3.swift": Self.type("T3", properties: [
				#"@Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<(), AnyT5>"#,
				"@Received(onlyIfAvailable: true) let t0Builder: Instantiator<T0>?",
				"@Received(onlyIfAvailable: true) let anyT0Builder: ErasedInstantiator<(), AnyT0>?",
			]),
			"T5.swift": Self.type("T5", properties: [
				"@Instantiated let t3Builder: Instantiator<T3>",
				"@Received let anyT0Builder: ErasedInstantiator<(), AnyT0>",
				"@Received let t0Builder: Instantiator<T0>",
				"@Instantiated let leaf: Leaf",
			]),
			"AnyT0.swift": Self.eraser(of: "T0"),
			"AnyT5.swift": Self.eraser(of: "T5"),
			"Leaf.swift": Self.leaf,
		]
		let root = "Root.mock(safeDIOverrides: .init(t5Builder: .init(leaf: .init(value: 7))))"
		try await RecordedMockValues.expect(
			.text("""
			probe Root.mock(safeDIOverrides: .init(t5Builder: .init(leaf: .init(value: 7)))).t5Builder.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(t5Builder: .init(leaf: .init(value: 7)))).t0Builder.instantiate().t5Builder?.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(t5Builder: .init(leaf: .init(value: 7)))).anyT0Builder.instantiate().value.t5Builder?.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(t5Builder: .init(leaf: .init(value: 7)))).t5Builder.instantiate().t3Builder.instantiate().anyT5Builder.instantiate().value.leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(t5Builder: .init(leaf: .init(value: 7)))).t0Builder.instantiate().t5Builder?.instantiate().t3Builder.instantiate().anyT5Builder.instantiate().value.anyT0Builder.instantiate().value.t5Builder?.instantiate().leaf.value
			Int 7

			"""),
			ofMocksIn: fixtureFiles,
			probes: [
				DifferentialValueProbe("\(root).t5Builder.instantiate().leaf.value"),
				DifferentialValueProbe("\(root).t0Builder.instantiate().t5Builder?.instantiate().leaf.value"),
				DifferentialValueProbe("\(root).anyT0Builder.instantiate().value.t5Builder?.instantiate().leaf.value"),
				DifferentialValueProbe("\(root).t5Builder.instantiate().t3Builder.instantiate().anyT5Builder.instantiate().value.leaf.value"),
				DifferentialValueProbe("\(root).t0Builder.instantiate().t5Builder?.instantiate().t3Builder.instantiate().anyT5Builder.instantiate().value.anyT0Builder.instantiate().value.t5Builder?.instantiate().leaf.value"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenForwardingLoopMemberRebindsRenameOfMemberThatBuildsItself() async throws {
		// Graph fuzzer seed 1785: `Root`'s `t5Builder` and `anyT0Builder`, which forwards a `T3?`, receive each other, `T0`
		// through a rename, and `T5` builds itself again behind `t2Builder`: `T5`'s function takes the places its cycle
		// enters, so `anyT0Builder`'s rebinding of `t5Builder` hands them too, under the rename.
		let fixtureFiles = [
			"Root.swift": Self.type("Root", generateMock: true, properties: [
				"@Instantiated let t5Builder: Instantiator<T5>",
				#"@Instantiated(fulfilledByType: "T0", erasedToConcreteExistential: true) let anyT0Builder: ErasedInstantiator<T3?, AnyT0>"#,
			]),
			"T0.swift": Self.type("T0", properties: [
				"@Forwarded let t3: T3?",
				#"@Received(fulfilledByDependencyNamed: "t5Builder", ofType: Instantiator<T5>.self, onlyIfAvailable: true) let t5BuilderAlias: Instantiator<T5>?"#,
			]),
			"T3.swift": """
			public final class T3 {
			    public init() {}
			}
			""",
			"T5.swift": Self.type("T5", properties: [
				"@Instantiated let t2Builder: Instantiator<T5>",
				"@Received(onlyIfAvailable: true) let anyT0Builder: ErasedInstantiator<T3?, AnyT0>?",
				"@Instantiated let leaf: Leaf",
			]),
			"AnyT0.swift": Self.eraser(of: "T0"),
			"Leaf.swift": Self.leaf,
		]
		let root = "Root.mock(safeDIOverrides: .init(t5Builder: .init(leaf: .init(value: 7))))"
		try await RecordedMockValues.expect(
			.text("""
			probe Root.mock(safeDIOverrides: .init(t5Builder: .init(leaf: .init(value: 7)))).t5Builder.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(t5Builder: .init(leaf: .init(value: 7)))).anyT0Builder.instantiate(nil).value.t5BuilderAlias?.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(t5Builder: .init(leaf: .init(value: 7)))).anyT0Builder.instantiate(T3()).value.t3 != nil
			Bool true
			probe Root.mock(safeDIOverrides: .init(t5Builder: .init(leaf: .init(value: 7)))).t5Builder.instantiate().t2Builder.instantiate().leaf.value
			Int 7
			probe Root.mock(safeDIOverrides: .init(t5Builder: .init(leaf: .init(value: 7)))).t5Builder.instantiate().anyT0Builder?.instantiate(nil).value.t5BuilderAlias?.instantiate().t2Builder.instantiate().leaf.value
			Int 7

			"""),
			ofMocksIn: fixtureFiles,
			probes: [
				DifferentialValueProbe("\(root).t5Builder.instantiate().leaf.value"),
				DifferentialValueProbe("\(root).anyT0Builder.instantiate(nil).value.t5BuilderAlias?.instantiate().leaf.value"),
				DifferentialValueProbe("\(root).anyT0Builder.instantiate(T3()).value.t3 != nil"),
				DifferentialValueProbe("\(root).t5Builder.instantiate().t2Builder.instantiate().leaf.value"),
				DifferentialValueProbe("\(root).t5Builder.instantiate().anyT0Builder?.instantiate(nil).value.t5BuilderAlias?.instantiate().t2Builder.instantiate().leaf.value"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Root.mock()` with an override of the `Leaf` beneath each `Flow`'s `aBuilder`, other at each parent.
	private static let overridingLeaves = "Root.mock(safeDIOverrides: .init(p1: .init(flow: .init(aBuilder: .init(leaf: .init(value: 7)))), p2: .init(flow: .init(aBuilder: .init(leaf: .init(value: 9))))))"

	/// A `Leaf` whose `value` defaults to 3, a field of its configuration.
	private static let leaf = """
	@Instantiable
	public final class Leaf: Instantiable {
	    public init(value: Int = 3) {
	        self.value = value
	    }

	    let value: Int
	}
	"""

	/// The class `Any<name>` that erases `name`.
	private static func eraser(of name: String) -> String {
		"""
		public final class Any\(name) {
		    public init(_ value: \(name)) {
		        self.value = value
		    }

		    public let value: \(name)
		}
		"""
	}

	/// `Root` builds `P1` and `P2`, each of which builds a `Flow`, whose `aBuilder` and `bBuilder`, of `wrapper`, receive
	/// each other. `A` also builds a `Leaf`, whose `value` defaults to 3.
	private static func loopBeneathTwoParents(wrapper: String, conformances: String) -> [String: String] {
		[
			"Root.swift": type("Root", generateMock: true, properties: ["@Instantiated let p1: P1", "@Instantiated let p2: P2"]),
			"P1.swift": type("P1", properties: ["@Instantiated let flow: Flow"]),
			"P2.swift": type("P2", properties: ["@Instantiated let flow: Flow"]),
			"Flow.swift": type("Flow", properties: ["@Instantiated let aBuilder: \(wrapper)<A>", "@Instantiated let bBuilder: \(wrapper)<B>"]),
			"A.swift": type("A", conformances: conformances, properties: ["@Received let bBuilder: \(wrapper)<B>", "@Instantiated let leaf: Leaf"]),
			"B.swift": type("B", conformances: conformances, properties: ["@Received let aBuilder: \(wrapper)<A>"]),
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable\(conformances) {
			    public init(value: Int = 3) {
			        self.value = value
			    }

			    let value: Int
			}
			""",
		]
	}

	/// `Root`, or the `P` it builds, declares `aBuilder` and `bBuilder`, of `wrapper`, which receive each other. `A` builds
	/// itself again through its own `aBuilder`, or through the `aBuilder` of an `X` it builds, and a `Leaf`, whose `value`
	/// defaults to 3.
	private static func loopWhoseMemberBuildsItself(wrapper: String, levelIsRoot: Bool, closesThroughChild: Bool) -> [String: String] {
		let conformances = wrapper.hasPrefix("Sendable") ? ", Sendable" : ""
		let members = ["@Instantiated let aBuilder: \(wrapper)<A>", "@Instantiated let bBuilder: \(wrapper)<B>"]
		var files = [
			"Root.swift": type("Root", generateMock: true, conformances: conformances, properties: levelIsRoot ? members : ["@Instantiated let p: P"]),
			"A.swift": type("A", conformances: conformances, properties: ["@Received let bBuilder: \(wrapper)<B>", closesThroughChild ? "@Instantiated let x: X" : "@Instantiated let aBuilder: \(wrapper)<A>", "@Instantiated let leaf: Leaf"]),
			"B.swift": type("B", conformances: conformances, properties: ["@Received let aBuilder: \(wrapper)<A>"]),
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable\(conformances) {
			    public init(value: Int = 3) {
			        self.value = value
			    }

			    let value: Int
			}
			""",
		]
		if !levelIsRoot {
			files["P.swift"] = type("P", conformances: conformances, properties: members)
		}
		if closesThroughChild {
			files["X.swift"] = type("X", conformances: conformances, properties: ["@Instantiated let aBuilder: \(wrapper)<A>"])
		}
		return files
	}

	/// The source of a type that takes each of `properties` in its initializer.
	private static func type(_ name: String, kind: String = "final class", generateMock: Bool = false, conformances: String = "", properties: [String]) -> String {
		let labelsAndTypes = properties.map { property -> (label: String, type: String) in
			let declaration = property.components(separatedBy: " let ").last ?? property
			let parts = declaration.components(separatedBy: ": ")
			return (parts[0], parts.dropFirst().joined(separator: ": "))
		}
		let parameters = labelsAndTypes.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		let assignments = labelsAndTypes.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n")
		let declarations = properties.map { "    \($0)" }.joined(separator: "\n")
		return """
		@Instantiable\(generateMock ? "(generateMock: true)" : "")
		public \(kind) \(name): Instantiable\(conformances) {
		    public init(\(parameters)) {
		\(assignments)
		    }

		\(declarations)
		}
		"""
	}

	/// A `Theme` whose `value` defaults to 3, a field of its configuration.
	private static let theme = """
	@Instantiable
	public final class Theme: Instantiable {
	    public init(value: Int = 3) {
	        self.value = value
	    }

	    let value: Int
	}
	"""

	/// Probes of `loopWhoseMemberBuildsItself(wrapper:levelIsRoot:closesThroughChild:)` with an override of the `Leaf`
	/// beneath the level's `aBuilder`, on the first turn and on later ones.
	private static func probesOfLoopWhoseMemberBuildsItself(levelIsRoot: Bool, closesThroughChild: Bool) -> [DifferentialValueProbe] {
		let level = levelIsRoot ? "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: .init(value: 7))))" : "Root.mock(safeDIOverrides: .init(p: .init(aBuilder: .init(leaf: .init(value: 7))))).p"
		let again = closesThroughChild ? "x.aBuilder" : "aBuilder"
		return [
			DifferentialValueProbe("\(level).aBuilder.instantiate().leaf.value"),
			DifferentialValueProbe("\(level).aBuilder.instantiate().\(again).instantiate().leaf.value"),
			DifferentialValueProbe("\(level).bBuilder.instantiate().aBuilder.instantiate().\(again).instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value"),
			DifferentialValueProbe("\(level).aBuilder.instantiate().\(again).instantiate().\(again).instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf.value"),
		]
	}
}
