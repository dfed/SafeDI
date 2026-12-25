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

/// How often a mock laid out from node records evaluates a default beneath an edge the configurations leave out, against
/// the mock's walk (`MockKindsAcceptance`). Each default of these fixtures counts itself (`DefaultCount`), and each
/// probe is the number of defaults one call of a mock evaluates. The walk makes no configuration beneath such an edge: it
/// leaves each construction there to its initializer's own defaults, so a laid-out mock that makes a configuration
/// there and reads it, or makes one and never reads it, evaluates defaults the walk never does.
struct SafeDIToolMockLeftOutDefaultCountTests: ~Copyable {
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
	mutating func mock_evaluatesWalksDefaults_whenLeftOutEdgeEntersTypeThatBuildsBadge() async throws {
		// `Alpha` builds `Badge` and sorts first, so the configurations leave out `Bravo` → `Alpha`.
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(
			fixtureFiles: Self.twoTypeCycle(entry: "Bravo", badgeHolder: "Alpha"),
			probes: Self.cycleProbes(names: ["Bravo", "Alpha"], badgeHolder: "Alpha"),
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenThreeTypeCycleIsNamedInEveryOrder() async throws {
		for names in Self.permutations(of: ["Alpha", "Bravo", "Charlie"]) {
			try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(
				fixtureFiles: Self.threeTypeCycle(names: names),
				probes: Self.cycleProbes(names: names, badgeHolder: names[1]),
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenLeftOutTypeWithDefaultBuildsTypeWithoutConfiguration() async throws {
		// `Alpha` builds `Leaf`, whose one override is a closure `Alpha`'s configuration holds beside its own default, and sorts
		// first, so the configurations leave out `Bravo` → `Alpha`. Building `Leaf` there reads no override, and so evaluates no
		// default of `Alpha`'s.
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(
			fixtureFiles: [
				"Counter.swift": Self.counter,
				"Root.swift": Self.root(entry: "Bravo"),
				"Bravo.swift": Self.link("Bravo", next: "Alpha", buildsBadge: false),
				"Alpha.swift": """
				@Instantiable
				public final class Alpha: Instantiable {
				    public init(nextBuilder: Instantiator<Bravo>, leafBuilder: Instantiator<Leaf>, serial: Int = DefaultCount.next()) {
				        self.nextBuilder = nextBuilder
				        self.leafBuilder = leafBuilder
				        self.serial = serial
				    }

				    @Instantiated public let nextBuilder: Instantiator<Bravo>
				    @Instantiated public let leafBuilder: Instantiator<Leaf>
				    public let serial: Int
				}
				""",
				"Leaf.swift": """
				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}
				""",
			],
			probes: [
				Self.countProbe("Root.mock().entryBuilder.instantiate().nextBuilder.instantiate().leafBuilder.instantiate()"),
				Self.countProbe("Root.mock().entryBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate().leafBuilder.instantiate()"),
				Self.countProbe("Bravo.mock().nextBuilder.instantiate().leafBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenSendableAutoclosureDefaultIsBuiltBeneathCycleNamedInEitherOrder() async throws {
		// The names decide which edge of the cycle the configurations leave out: `Bravo` → `Alpha` where `Alpha` is the
		// entry, and `Alpha` → `Bravo` where `Bravo` is. In the second, `Poll`, whose construction passes a `@Sendable`
		// `@autoclosure` default, is reached only beneath the edge left out, so it has no configuration to read the
		// default's field of, and is built with its own default.
		for (entry, holder) in [("Alpha", "Bravo"), ("Bravo", "Alpha")] {
			try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(
				fixtureFiles: Self.sendableAutoclosureBeneathCycle(entry: entry, holder: holder),
				probes: [
					Self.countProbe("Root.mock().entryBuilder.instantiate().nextBuilder.instantiate().pollerBuilder.instantiate()"),
					Self.countProbe("Root.mock().entryBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate().pollerBuilder.instantiate()"),
					DifferentialValueProbe(name: "interval polled beneath the cycle", expression: "Root.mock().entryBuilder.instantiate().nextBuilder.instantiate().pollerBuilder.instantiate().poll.interval"),
				],
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenTypeWithHandWrittenMockIsBuiltWithInitTakingSendableAutoclosureDefault() async throws {
		// `Root` builds `Screen` with its hand-written mock, which takes only `flow`; `Flow` builds `Screen` again with `init`,
		// whose `@Sendable` `@autoclosure` default `Screen`'s configuration, its hand-written mock's, holds no field of. The
		// walk leaves that default to `init`, and so do the records: they start no extraction of a field the configuration
		// does not hold.
		let fixture = [
			"Counter.swift": Self.counter,
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(screen: ScreenProtocol) {
			        self.screen = screen
			    }

			    @Instantiated public let screen: ScreenProtocol
			}
			""",
			"Flow.swift": """
			extension Flow {
			    public static func unused() -> Flow {
			        Flow(screenBuilder: Instantiator { Screen(flow: Instantiator { unused() }) })
			    }
			}

			@Instantiable
			public final class Flow: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated public let screenBuilder: Instantiator<Screen>
			}
			""",
			"Screen.swift": """
			public protocol ScreenProtocol {}

			@Instantiable(fulfillingAdditionalTypes: [ScreenProtocol.self])
			public final class Screen: Instantiable, ScreenProtocol {
			    public init(flow: Instantiator<Flow>, countedDefault: @autoclosure @escaping @Sendable () -> Int = DefaultCount.next()) {
			        self.flow = flow
			        polled = countedDefault()
			    }

			    @Instantiated public let flow: Instantiator<Flow>
			    public let polled: Int
			}

			@Instantiable(fulfillingAdditionalTypes: [ScreenProtocol.self], mockOnly: true)
			extension Screen {
			    public static func mock(flow: Instantiator<Flow> = Instantiator { .unused() }) -> ScreenProtocol {
			        Screen(flow: flow, countedDefault: 0)
			    }
			}
			""",
		]
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: [
			Self.countProbe("(Root.mock().screen as! Screen).flow.instantiate().screenBuilder.instantiate()"),
			Self.countProbe("(Root.mock().screen as! Screen).flow.instantiate().screenBuilder.instantiate().flow.instantiate().screenBuilder.instantiate()"),
		], filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenTypeWithHandWrittenMockIsBuiltOnlyWithInitTakingSendableAutoclosureDefault() async throws {
		// No node uses `Badge`'s hand-written mock, so its configuration is `init`'s and holds the `@Sendable` `@autoclosure`
		// default as a field, which the mock reads as the walk does: through an extraction, not a capture of the overrides.
		let fixture = [
			"Counter.swift": Self.counter,
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(badge: Badge) {
			        self.badge = badge
			    }

			    @Instantiated public let badge: Badge
			}
			""",
			"Badge.swift": """
			public protocol BadgeProtocol {}

			@Instantiable(fulfillingAdditionalTypes: [BadgeProtocol.self])
			public final class Badge: Instantiable, BadgeProtocol {
			    public init(part: Part, countedDefault: @autoclosure @escaping @Sendable () -> Int = DefaultCount.next()) {
			        self.part = part
			        polled = countedDefault()
			    }

			    @Instantiated public let part: Part
			    public let polled: Int
			}

			@Instantiable(fulfillingAdditionalTypes: [BadgeProtocol.self], mockOnly: true)
			extension Badge {
			    public static func mock() -> BadgeProtocol {
			        Badge(part: Part(), countedDefault: 0)
			    }
			}

			@Instantiable
			public final class Part: Instantiable {
			    public init() {}
			}
			""",
		]
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: [
			Self.countProbe("Root.mock().badge"),
			Self.countProbe("Root.mock(safeDIOverrides: .init(badge: .init(countedDefault: 7))).badge"),
		], filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenSendableAutoclosureExtractionStartsBeneathAnother() async throws {
		// `Parent` and its child `Child` each take a `@Sendable` `@autoclosure` default, so each would start an extraction.
		// `Parent`'s extraction binds a local for `Child` too, in the root's body, and `Child` reads those: `Parent`'s body
		// is handed no overrides to bind locals of its own from.
		let fixture = [
			"Counter.swift": Self.counter,
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(parent: Parent) {
			        self.parent = parent
			    }

			    @Instantiated public let parent: Parent
			}
			""",
			"Parent.swift": """
			@Instantiable
			public final class Parent: Instantiable {
			    public init(child: Child, countedDefault: @autoclosure @escaping @Sendable () -> Int = DefaultCount.next()) {
			        self.child = child
			        polled = countedDefault()
			    }

			    @Instantiated public let child: Child
			    public let polled: Int
			}
			""",
			"Child.swift": """
			public final class Child {
			    init(polled: Int) {
			        self.polled = polled
			    }

			    public let polled: Int
			}

			@Instantiable
			extension Child: Instantiable {
			    public static func instantiate(countedDefault: @autoclosure @escaping @Sendable () -> Int = DefaultCount.next()) -> Child {
			        Child(polled: countedDefault())
			    }
			}
			""",
		]
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: [
			Self.countProbe("Root.mock()"),
			Self.countProbe("Root.mock(safeDIOverrides: .init(parent: .init(child: .init(countedDefault: 7))))"),
			DifferentialValueProbe(name: "child's value", expression: "Root.mock(safeDIOverrides: .init(parent: .init(child: .init(countedDefault: 7)))).parent.child.polled"),
		], filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenSendableAutoclosureExtractionStartsAtWrapperTheRootNamesApart() async throws {
		// `Token` is built at the root's level twice, as a `LazilyInstantiated` and a `SendableLazilyInstantiated`, so the
		// root names each apart and its overrides hold each under that name. The `LazilyInstantiated` one starts an
		// extraction of its `@Sendable` `@autoclosure` default beside `Source`'s, which starts one beneath another, and reads
		// its field under the name apart.
		let fixture = [
			"Counter.swift": Self.counter,
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(source: Source, pinner: Pinner, other: Other) {
			        self.source = source
			        self.pinner = pinner
			        self.other = other
			    }

			    @Instantiated public let source: Source
			    @Instantiated public let pinner: Pinner
			    @Instantiated public let other: Other
			}
			""",
			"Source.swift": """
			@Instantiable
			public final class Source: Instantiable {
			    public init(leaf: Leaf, countedDefault: @autoclosure @escaping @Sendable () -> Int = DefaultCount.next()) {
			        self.leaf = leaf
			        polled = countedDefault()
			    }

			    @Instantiated public let leaf: Leaf
			    public let polled: Int
			}

			@Instantiable
			public final class Leaf: Instantiable {
			    public init(countedDefault: @autoclosure @escaping @Sendable () -> Int = DefaultCount.next()) {
			        polled = countedDefault()
			    }

			    public let polled: Int
			}
			""",
			"Pinner.swift": """
			@Instantiable
			public final class Pinner: Instantiable {
			    public init(token: LazilyInstantiated<Token>) {
			        self.token = token
			    }

			    @Received public let token: LazilyInstantiated<Token>
			}

			@Instantiable
			public final class Other: Instantiable {
			    public init(token: SendableLazilyInstantiated<Token>) {
			        self.token = token
			    }

			    @Received public let token: SendableLazilyInstantiated<Token>
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable, Sendable {
			    public init(countedDefault: @autoclosure @escaping @Sendable () -> Int = DefaultCount.next()) {
			        polled = countedDefault()
			    }

			    public let polled: Int
			}
			""",
		]
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: [
			Self.countProbe("Root.mock()"),
			DifferentialValueProbe(name: "pinner's token", expression: "Root.mock(safeDIOverrides: .init(token_LazilyInstantiated__Token: .init(countedDefault: 7))).pinner.token.instance.polled"),
			DifferentialValueProbe(name: "other's token", expression: "Root.mock(safeDIOverrides: .init(token_SendableLazilyInstantiated__Token: .init(countedDefault: 8))).other.token.instance.polled"),
		], filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenLoopMemberTakesSendableAutoclosureFieldsAsArguments() async throws {
		// `T7`, built by the root and by `LoopLevel`, and on the loop `T7 -> T8 -> T7`, is handed its `@Sendable` `@autoclosure`
		// field as an argument of its function. The loop's call of that function, from `T8`'s builder, hands it too, read of
		// the loop's configuration.
		let fixture = [
			"Counter.swift": Self.counter,
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(loopLevel: LoopLevel, t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>) {
			        self.loopLevel = loopLevel
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }

			    @Instantiated public let loopLevel: LoopLevel
			    @Instantiated public let t7Builder: Instantiator<T7>
			    @Instantiated public let t8Builder: Instantiator<T8>
			}

			@Instantiable
			public final class LoopLevel: Instantiable {
			    public init(t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>) {
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }

			    @Instantiated public let t7Builder: Instantiator<T7>
			    @Instantiated public let t8Builder: Instantiator<T8>
			}
			""",
			"T7.swift": """
			@Instantiable
			public final class T7: Instantiable {
			    public init(t8Builder: Instantiator<T8>, countedDefault: @autoclosure @escaping @Sendable () -> Int = DefaultCount.next()) {
			        self.t8Builder = t8Builder
			        polled = countedDefault()
			    }

			    @Received public let t8Builder: Instantiator<T8>
			    public let polled: Int
			}

			@Instantiable
			public final class T8: Instantiable {
			    public init(t7Builder: Instantiator<T7>) {
			        self.t7Builder = t7Builder
			    }

			    @Received public let t7Builder: Instantiator<T7>
			}
			""",
		]
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: [
			Self.countProbe("Root.mock().t7Builder.instantiate().t8Builder.instantiate().t7Builder.instantiate()"),
			Self.countProbe("Root.mock().loopLevel.t8Builder.instantiate().t7Builder.instantiate()"),
			DifferentialValueProbe(name: "loop's value", expression: "Root.mock(safeDIOverrides: .init(t7Builder: .init(countedDefault: 7))).t8Builder.instantiate().t7Builder.instantiate().polled"),
		], filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenCycleIsReenteredBeneathSiblingWithDefault() async throws {
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(
			fixtureFiles: Self.reenteredCycle(followers: "followersBuilder: Instantiator<Followers>", followersRead: "followersBuilder.instantiate()"),
			probes: Self.reenteredProbes(followersRead: "followersBuilder.instantiate()"),
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenCycleIsReenteredThroughLazyWrapperBeneathSiblingWithDefault() async throws {
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(
			fixtureFiles: Self.reenteredCycle(followers: "followers: LazilyInstantiated<Followers>", followersRead: "followers.instance"),
			probes: Self.reenteredProbes(followersRead: "followers.instance"),
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenTypeWithDefaultIsBuiltAlongLeftOutEdge() async throws {
		let fixture = [
			"Counter.swift": Self.counter + Self.state,
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(parentBuilder: Instantiator<Parent>, childBuilder: Instantiator<Child>) {
			        self.parentBuilder = parentBuilder
			        self.childBuilder = childBuilder
			    }

			    @Instantiated let parentBuilder: Instantiator<Parent>
			    @Instantiated let childBuilder: Instantiator<Child>
			}
			""",
			"Parent.swift": """
			@Instantiable
			public final class Parent: Instantiable {
			    public init(childBuilder: Instantiator<Child>) {
			        self.childBuilder = childBuilder
			    }

			    @Instantiated let childBuilder: Instantiator<Child>
			}
			""",
			"Child.swift": """
			@Instantiable
			public final class Child: Instantiable {
			    public init(parentBuilder: Instantiator<Parent>, state: State = State()) {
			        self.parentBuilder = parentBuilder
			        self.state = state
			    }

			    @Instantiated let parentBuilder: Instantiator<Parent>
			    let state: State
			}
			""",
		]
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: [
			Self.countProbe("Root.mock().parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate()"),
			Self.countProbe("Root.mock().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate()"),
			Self.countProbe("Root.mock(safeDIOverrides: .init(childBuilder: .init(state: State()))).childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate()"),
		], filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesDefaultOnEveryBuild_whenPublicMockMemberRebuildsItselfInPlaceEnteredLeftOut() async throws {
		// `Middle` builds `Member` through `memberBuilder`, an edge the configurations leave out, and `Member` builds itself
		// again through the `memberBuilder` it receives. A public mock's construction function tries no alternative, so
		// where `Member`'s place is entered left out it reads `state`'s default itself on every build, as 2.4.5 does:
		// reading the configuration made afresh for the place would evaluate the default once and hand every later build
		// through the place that one `State`. 2.4.6 and the mock's walk share that defect, so the values are compared
		// with 2.4.5's code.
		let fixtureFiles = ["Counter.swift": Self.counter + Self.state, "Root.swift": Self.memberRebuildingItselfFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDIMock.swift"] == generatedFileHeader + Self.memberRebuildingItselfMockText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDIMock.swift": generatedFileHeader + Self.memberRebuildingItselfMockText245]) { $1 }),
			probes: [
				Self.countProbe("Root.mock().middle.memberBuilder.instantiate().memberBuilder.instantiate().memberBuilder.instantiate()"),
				Self.countProbe("Member.mock().middle.memberBuilder.instantiate().memberBuilder.instantiate()"),
				Self.countProbe("Middle.mock().memberBuilder.instantiate().memberBuilder.instantiate().memberBuilder.instantiate()"),
				DifferentialValueProbe("{ let member = Root.mock().middle.memberBuilder.instantiate(); return [member.state?.serial, member.memberBuilder.instantiate().state?.serial] }()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The laid-out mock builds other values than 2.4.5's for \(difference)\n\(comparison.report)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenTypeEnteredLeftOutBuildsChildWithHandWrittenMock() async throws {
		// `Child` builds `Tag` with its hand-written mock, which a closure of `Child`'s configuration overrides. The
		// configurations leave out `Parent` → `Child`, and where `Child` is entered so, the walk builds `Tag` with no
		// override: reading the closure there would make `Child`'s configuration, whose `parentBuilder` evaluates
		// `Parent`'s default, and discard it.
		let fixture = [
			"Counter.swift": Self.counter + Self.state,
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(parentBuilder: Instantiator<Parent>, childBuilder: Instantiator<Child>) {
			        self.parentBuilder = parentBuilder
			        self.childBuilder = childBuilder
			    }

			    @Instantiated let parentBuilder: Instantiator<Parent>
			    @Instantiated let childBuilder: Instantiator<Child>
			}
			""",
			"Parent.swift": """
			@Instantiable
			public final class Parent: Instantiable {
			    public init(childBuilder: Instantiator<Child>, state: State = State()) {
			        self.childBuilder = childBuilder
			        self.state = state
			    }

			    @Instantiated let childBuilder: Instantiator<Child>
			    let state: State
			}
			""",
			"Child.swift": """
			@Instantiable
			public final class Child: Instantiable {
			    public init(parentBuilder: Instantiator<Parent>, tagBuilder: Instantiator<Tag>, state: State = State()) {
			        self.parentBuilder = parentBuilder
			        self.tagBuilder = tagBuilder
			        self.state = state
			    }

			    @Instantiated let parentBuilder: Instantiator<Parent>
			    @Instantiated let tagBuilder: Instantiator<Tag>
			    let state: State
			}
			""",
			"Tag.swift": """
			@Instantiable
			public final class Tag: Instantiable {
			    public init() {}

			    public static func mock() -> Tag {
			        Tag()
			    }
			}
			""",
		]
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: [
			Self.countProbe("Root.mock().parentBuilder.instantiate().childBuilder.instantiate().tagBuilder.instantiate()"),
			Self.countProbe("Root.mock().parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate().tagBuilder.instantiate()"),
			Self.countProbe("Root.mock().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate().tagBuilder.instantiate()"),
			Self.countProbe("Root.mock(safeDIOverrides: .init(childBuilder: .init(tagBuilder: { Tag() }))).childBuilder.instantiate().tagBuilder.instantiate()"),
		], filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenTypeEnteredLeftOutHandsChildWithHandWrittenMockToItsFunction() async throws {
		// `Panel` builds `Tag` with its hand-written mock, which a closure of `Panel`'s configuration overrides, through
		// `Tag`'s own function, since `Tag` receives `Flow`'s `stepBuilder` under another label. The configurations leave
		// out `Step` → `Flow`, and where `Panel` is entered so, the call hands `Tag`'s function no override: the closure's
		// optional `nil`, where a configuration of `Tag`, a type that has none, did not compile.
		let fixture = [
			"Counter.swift": Self.counter + Self.state,
			"Flow.swift": """
			@Instantiable(generateMock: true)
			public final class Flow: Instantiable {
			    public init(panel: Panel, stepBuilder: Instantiator<Step>, state: State = State()) {
			        self.panel = panel
			        self.stepBuilder = stepBuilder
			        self.state = state
			    }

			    @Instantiated let panel: Panel
			    @Instantiated let stepBuilder: Instantiator<Step>
			    let state: State
			}
			""",
			"Step.swift": """
			@Instantiable
			public final class Step: Instantiable {
			    public init(flowBuilder: Instantiator<Flow>, state: State = State()) {
			        self.flowBuilder = flowBuilder
			        self.state = state
			    }

			    @Instantiated let flowBuilder: Instantiator<Flow>
			    let state: State
			}
			""",
			"Panel.swift": """
			@Instantiable
			public final class Panel: Instantiable {
			    public init(tagBuilder: Instantiator<Tag>, state: State = State()) {
			        self.tagBuilder = tagBuilder
			        self.state = state
			    }

			    @Instantiated let tagBuilder: Instantiator<Tag>
			    let state: State
			}
			""",
			"Tag.swift": """
			@Instantiable
			public final class Tag: Instantiable {
			    public init(nextStepBuilder: Instantiator<Step>, state: State = State()) {
			        self.nextStepBuilder = nextStepBuilder
			        self.state = state
			    }

			    @Received(fulfilledByDependencyNamed: "stepBuilder", ofType: Instantiator<Step>.self) let nextStepBuilder: Instantiator<Step>
			    let state: State

			    public static func mock(nextStepBuilder: Instantiator<Step>) -> Tag {
			        Tag(nextStepBuilder: nextStepBuilder)
			    }
			}
			""",
		]
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: [
			Self.countProbe("Flow.mock().panel.tagBuilder.instantiate()"),
			Self.countProbe("Flow.mock().stepBuilder.instantiate().flowBuilder.instantiate().panel.tagBuilder.instantiate()"),
			Self.countProbe("Flow.mock().stepBuilder.instantiate().flowBuilder.instantiate().panel.tagBuilder.instantiate().nextStepBuilder.instantiate()"),
			Self.countProbe("Flow.mock(safeDIOverrides: .init(panel: .init(tagBuilder: { Tag(nextStepBuilder: $0) }))).stepBuilder.instantiate().flowBuilder.instantiate().panel.tagBuilder.instantiate()"),
		], filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenTypeEnteredLeftOutBuildsChildWithHandWrittenMockInPlace() async throws {
		// As above, with `Tag` built in place in `Child`'s body. `Child` builds `Tag` with its hand-written mock, which a
		// closure of `Child`'s configuration overrides. The
		// configurations leave out `Parent` → `Child`, and where `Child` is entered so, the walk builds `Tag` with no
		// override: reading the closure there would make `Child`'s configuration, whose `parentBuilder` evaluates
		// `Parent`'s default, and discard it.
		let fixture = [
			"Counter.swift": Self.counter + Self.state,
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(parentBuilder: Instantiator<Parent>, childBuilder: Instantiator<Child>) {
			        self.parentBuilder = parentBuilder
			        self.childBuilder = childBuilder
			    }

			    @Instantiated let parentBuilder: Instantiator<Parent>
			    @Instantiated let childBuilder: Instantiator<Child>
			}
			""",
			"Parent.swift": """
			@Instantiable
			public final class Parent: Instantiable {
			    public init(childBuilder: Instantiator<Child>, state: State = State()) {
			        self.childBuilder = childBuilder
			        self.state = state
			    }

			    @Instantiated let childBuilder: Instantiator<Child>
			    let state: State
			}
			""",
			"Child.swift": """
			@Instantiable
			public final class Child: Instantiable {
			    public init(parentBuilder: Instantiator<Parent>, tag: Tag, state: State = State()) {
			        self.parentBuilder = parentBuilder
			        self.tag = tag
			        self.state = state
			    }

			    @Instantiated let parentBuilder: Instantiator<Parent>
			    @Instantiated let tag: Tag
			    let state: State
			}
			""",
			"Tag.swift": """
			@Instantiable
			public final class Tag: Instantiable {
			    public init() {}

			    public static func mock() -> Tag {
			        Tag()
			    }
			}
			""",
		]
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: [
			Self.countProbe("Root.mock().parentBuilder.instantiate().childBuilder.instantiate()"),
			Self.countProbe("Root.mock().parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate()"),
			Self.countProbe("Root.mock().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate()"),
			Self.countProbe("Root.mock(safeDIOverrides: .init(childBuilder: .init(tag: { Tag() }))).childBuilder.instantiate()"),
		], filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenTypeEnteredLeftOutBuildsChildWithHandWrittenMockInSendableInstantiator() async throws {
		// As above, with `Tag` built in `Child`'s body by a `SendableInstantiator`, whose `@Sendable` function reads the
		// override from a local `Child`'s body binds before it: that local reads `nil` where `Child` is entered along
		// the edge the configurations leave out, and the closure's override everywhere else.
		let fixture = [
			"Counter.swift": Self.counter + Self.state,
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(parentBuilder: Instantiator<Parent>, childBuilder: Instantiator<Child>) {
			        self.parentBuilder = parentBuilder
			        self.childBuilder = childBuilder
			    }

			    @Instantiated let parentBuilder: Instantiator<Parent>
			    @Instantiated let childBuilder: Instantiator<Child>
			}
			""",
			"Parent.swift": """
			@Instantiable
			public final class Parent: Instantiable {
			    public init(childBuilder: Instantiator<Child>, state: State = State()) {
			        self.childBuilder = childBuilder
			        self.state = state
			    }

			    @Instantiated let childBuilder: Instantiator<Child>
			    let state: State
			}
			""",
			"Child.swift": """
			@Instantiable
			public final class Child: Instantiable {
			    public init(parentBuilder: Instantiator<Parent>, tagBuilder: SendableInstantiator<Tag>, state: State = State()) {
			        self.parentBuilder = parentBuilder
			        self.tagBuilder = tagBuilder
			        self.state = state
			    }

			    @Instantiated let parentBuilder: Instantiator<Parent>
			    @Instantiated let tagBuilder: SendableInstantiator<Tag>
			    let state: State
			}
			""",
			"Tag.swift": """
			@Instantiable
			public final class Tag: Instantiable, Sendable {
			    public init() {
			        serial = 0
			    }

			    public init(serial: Int) {
			        self.serial = serial
			    }

			    public let serial: Int

			    public static func mock() -> Tag {
			        Tag(serial: -1)
			    }
			}
			""",
		]
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: [
			Self.countProbe("Root.mock().parentBuilder.instantiate().childBuilder.instantiate().tagBuilder.instantiate()"),
			Self.countProbe("Root.mock().parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate().tagBuilder.instantiate()"),
			Self.countProbe("Root.mock().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate().tagBuilder.instantiate()"),
			Self.countProbe("Root.mock(safeDIOverrides: .init(childBuilder: .init(tagBuilder: { Tag(serial: 7) }))).childBuilder.instantiate().tagBuilder.instantiate()"),
			DifferentialValueProbe(name: "the overridden tag", expression: "Root.mock(safeDIOverrides: .init(childBuilder: .init(tagBuilder: { Tag(serial: 7) }))).childBuilder.instantiate().tagBuilder.instantiate().serial"),
			DifferentialValueProbe(name: "the tag entered left out", expression: "Root.mock(safeDIOverrides: .init(childBuilder: .init(tagBuilder: { Tag(serial: 7) }))).parentBuilder.instantiate().childBuilder.instantiate().tagBuilder.instantiate().serial"),
		], filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenSendableInstantiatorCycleLeavesEdgeOut() async throws {
		// Every function of the cycle is `@Sendable`, so the places entered take their `Sendable` form, which makes a
		// configuration when its place is entered: its defaults are `@Sendable` closures, so making it evaluates none.
		let fixture = [
			"Counter.swift": Self.counter + Self.sendableState,
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, Sendable {
			    public init(parentBuilder: SendableInstantiator<Parent>, childBuilder: SendableInstantiator<Child>) {
			        self.parentBuilder = parentBuilder
			        self.childBuilder = childBuilder
			    }

			    @Instantiated let parentBuilder: SendableInstantiator<Parent>
			    @Instantiated let childBuilder: SendableInstantiator<Child>
			}
			""",
			"Parent.swift": """
			@Instantiable
			public final class Parent: Instantiable, Sendable {
			    public init(childBuilder: SendableInstantiator<Child>, state: State = State()) {
			        self.childBuilder = childBuilder
			        self.state = state
			    }

			    @Instantiated let childBuilder: SendableInstantiator<Child>
			    let state: State
			}
			""",
			"Child.swift": """
			@Instantiable
			public final class Child: Instantiable, Sendable {
			    public init(parentBuilder: SendableInstantiator<Parent>, state: State = State()) {
			        self.parentBuilder = parentBuilder
			        self.state = state
			    }

			    @Instantiated let parentBuilder: SendableInstantiator<Parent>
			    let state: State
			}
			""",
		]
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: [
			Self.countProbe("Root.mock()"),
			Self.countProbe("Root.mock().parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate()"),
			Self.countProbe("Root.mock().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate()"),
			Self.countProbe("Root.mock(safeDIOverrides: .init(childBuilder: .init(state: State()))).childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate()"),
			Self.countProbe("Root.mock(safeDIOverrides: .init(parentBuilder: .init(state: State()))).parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate()"),
		], filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesWalksDefaults_whenActorsCycleTakesSendablePlacesBesidePlainCycle() async throws {
		// The actor's cycle is handed `Sendable` places, declared beside the plain places of the cycle beneath no actor, and
		// each cycle builds a type that takes a default.
		let fixture = [
			"Counter.swift": Self.counter + Self.state + Self.dig,
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(store: Store, left: Left) {
			        self.store = store
			        self.left = left
			    }

			    @Instantiated let store: Store
			    @Instantiated let left: Left
			}
			""",
			"Store.swift": """
			@Instantiable
			public actor Store: Instantiable {
			    public init(worker: Worker) {
			        self.worker = worker
			    }

			    @Instantiated let worker: Worker
			}
			""",
			"Worker.swift": """
			@Instantiable
			public final class Worker: Instantiable {
			    public init(storeBuilder: Instantiator<Store>, state: State = State()) {
			        self.storeBuilder = storeBuilder
			        self.state = state
			    }

			    @Instantiated let storeBuilder: Instantiator<Store>
			    let state: State
			}
			""",
			"Left.swift": """
			@Instantiable
			public final class Left: Instantiable {
			    public init(rightBuilder: Instantiator<Right>) {
			        self.rightBuilder = rightBuilder
			    }

			    @Instantiated let rightBuilder: Instantiator<Right>
			}
			""",
			"Right.swift": """
			@Instantiable
			public final class Right: Instantiable {
			    public init(leftBuilder: Instantiator<Left>, state: State = State()) {
			        self.leftBuilder = leftBuilder
			        self.state = state
			    }

			    @Instantiated let leftBuilder: Instantiator<Left>
			    let state: State
			}
			""",
		]
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: [
			Self.countProbe("Root.mock()"),
			Self.countProbe(#"{ let worker: Worker = child("worker", of: Root.mock().store); let store = worker.storeBuilder.instantiate(); let again: Worker = child("worker", of: store); return again.storeBuilder.instantiate() }()"#),
			Self.countProbe(#"{ let worker: Worker = child("worker", of: Root.mock(safeDIOverrides: .init(store: .init(worker: .init(state: State())))).store); return worker.storeBuilder.instantiate() }()"#),
			Self.countProbe(#"{ let rightBuilder: Instantiator<Right> = child("rightBuilder", of: Root.mock().left); let leftBuilder: Instantiator<Left> = child("leftBuilder", of: rightBuilder.instantiate()); let again: Instantiator<Right> = child("rightBuilder", of: leftBuilder.instantiate()); return again.instantiate() }()"#),
			Self.countProbe(#"{ let rightBuilder: Instantiator<Right> = child("rightBuilder", of: Root.mock(safeDIOverrides: .init(left: .init(rightBuilder: .init(state: State())))).left); let leftBuilder: Instantiator<Left> = child("leftBuilder", of: rightBuilder.instantiate()); return leftBuilder.instantiate() }()"#),
		], filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsPublicMockWithNoOverride_whenPlaceEnteredAlongLeftOutEdgeHasNoConfiguration() async throws {
		// `ZLink` sorts last, so the configurations leave out `ZLink` → `ALink`: `ALink` is reached only along that edge
		// and has no configuration, and its call of `Cache`'s public mock reads no override there, as the walk's does.
		// Reading one would make `ALink`'s configuration afresh, whose defaults (each link's `AStamp`) nothing keeps.
		let modules = [
			ModuleFixture(name: "Feature", packageName: "shop", swiftFileContentByFilePath: ["Cache.swift": """
			import SafeDI

			@Instantiable(generateMock: .public)
			public final class Cache: Instantiable {
			    init(session: Session?) {
			        self.session = session
			    }

			    @Received(onlyIfAvailable: true) let session: Session?
			}

			@Instantiable
			public final class Session: Instantiable {
			    public init() {}
			}
			"""]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: ["Ring.swift": """
			import Feature
			import SafeDI

			public final class AStamp {
			    public init() {}
			}

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(zLink: ZLink) {
			        self.zLink = zLink
			    }

			    @Instantiated let zLink: ZLink
			}

			@Instantiable(generateMock: .public)
			public final class ZLink: Instantiable {
			    public init(cache: Cache, aLinkBuilder: Instantiator<ALink>, stamp: AStamp = AStamp()) {
			        self.cache = cache
			        self.aLinkBuilder = aLinkBuilder
			        self.stamp = stamp
			    }

			    @Instantiated let cache: Cache
			    @Instantiated let aLinkBuilder: Instantiator<ALink>
			    let stamp: AStamp
			}

			@Instantiable(generateMock: .public)
			public final class ALink: Instantiable {
			    public init(cache: Cache, bLinkBuilder: Instantiator<BLink>, stamp: AStamp = AStamp()) {
			        self.cache = cache
			        self.bLinkBuilder = bLinkBuilder
			        self.stamp = stamp
			    }

			    @Instantiated let cache: Cache
			    @Instantiated let bLinkBuilder: Instantiator<BLink>
			    let stamp: AStamp
			}

			@Instantiable(generateMock: .public)
			public final class BLink: Instantiable {
			    public init(zLinkBuilder: Instantiator<ZLink>, stamp: AStamp = AStamp()) {
			        self.zLinkBuilder = zLinkBuilder
			        self.stamp = stamp
			    }

			    @Instantiated let zLinkBuilder: Instantiator<ZLink>
			    let stamp: AStamp
			}
			"""], dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension ALink {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            cache: ((Session?) -> Cache)? = nil,
		            bLinkBuilder: __safeDI_App_BLink_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache,
		                bLinkBuilder: bLinkBuilder
		            )
		        }

		        public var cache: ((Session?) -> Cache)? { __safeDI_storage.cache }
		        public var bLinkBuilder: __safeDI_App_BLink_MockConfiguration { __safeDI_storage.bLinkBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cache: ((Session?) -> Cache)?,
		                bLinkBuilder: __safeDI_App_BLink_MockConfiguration
		            ) {
		                self.cache = cache
		                self.bLinkBuilder = bLinkBuilder
		            }

		            let cache: ((Session?) -> Cache)?
		            let bLinkBuilder: __safeDI_App_BLink_MockConfiguration
		        }
		    }

		    public static func mock(
		        stamp: AStamp? = nil,
		        session: Session? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> ALink {
		        ALink.__safeDI_mock(stamp: stamp, session: session, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        stamp: AStamp? = nil,
		        session: Session? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> ALink {
		        let stamp = stamp ?? (AStamp())
		        final class __safeDI_Made<Configuration> {
		            init(_ make: @escaping () -> Configuration) {
		                self.make = make
		            }
		            lazy var configuration: Configuration = make()
		            let make: () -> Configuration
		        }
		        struct __safeDI_Configured<Configuration> {
		            let made: __safeDI_Made<Configuration>
		        }
		        final class __safeDI_Place {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: Any
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let isLeftOut: Bool
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                self.isLeftOut = isLeftOut
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        struct __safeDI_Entered<Configuration> {
		            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		                self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		            }
		            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		                self.made = made
		                self.top = top
		                self.isLeftOut = isLeftOut
		            }
		            let made: __safeDI_Made<Configuration>
		            var configuration: Configuration { made.configuration }
		            let top: __safeDI_Place?
		            let isLeftOut: Bool
		            var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		                return found.made
		            }
		            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(made: place.isLeftOut && isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		                }
		                let made = __safeDI_Made(handed)
		                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        _ = Cache.__safeDI_Cache_mock_D4A974D59A93702C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let cache = if let safeDIBuilder = safeDIOverrides.cache { safeDIBuilder(session) } else { Cache.__safeDI_mock(session: session) }
		        func __safeDI_bLinkBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_BLink_MockConfiguration>) -> BLink {
		            let zLinkBuilder = Instantiator<ZLink> { __safeDI_zLinkBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? __safeDI_App_ZLink_MockConfiguration() : __safeDI_entered.configuration.zLinkBuilder)) }
		            return BLink.__safeDI_init(zLinkBuilder: zLinkBuilder, stamp: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.stamp, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_zLinkBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_ZLink_MockConfiguration>) -> ZLink {
		            _ = Cache.__safeDI_Cache_mock_D4A974D59A93702C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let cache = if let safeDIBuilder = __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.cache { safeDIBuilder(session) } else { Cache.__safeDI_mock(session: session) }
		            let aLinkBuilder = Instantiator<ALink> { __safeDI_aLinkBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(2, __safeDI_App_ALink_MockConfiguration())) }
		            return ZLink.__safeDI_init(cache: cache, aLinkBuilder: aLinkBuilder, stamp: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.stamp, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_aLinkBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_ALink_MockConfiguration>) -> ALink {
		            _ = Cache.__safeDI_Cache_mock_D4A974D59A93702C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let cache = Cache.__safeDI_mock(session: session)
		            let bLinkBuilder = Instantiator<BLink> { __safeDI_bLinkBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_BLink_MockConfiguration())) }
		            return ALink.__safeDI_init(cache: cache, bLinkBuilder: bLinkBuilder, stamp: nil, safeDIBuilder: nil)
		        }
		        let bLinkBuilder = Instantiator<BLink> { __safeDI_bLinkBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.bLinkBuilder)) }
		        return ALink(cache: cache, bLinkBuilder: bLinkBuilder, stamp: stamp)
		    }
		}

		extension ALink {
		    public enum __safeDI_ALink_mock_F37A1B8309E34AE5 {}
		}
		#endif

		#if DEBUG
		extension ALink {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            cache: ((Session?) -> Cache)? = nil,
		            bLinkBuilder: BLink.SafeDIMockConfiguration = .init(),
		            stamp: AStamp = AStamp(),
		            _ safeDIBuilder: ((Cache, Instantiator<BLink>, AStamp) -> ALink)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache,
		                bLinkBuilder: bLinkBuilder,
		                stamp: stamp,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var cache: ((Session?) -> Cache)? { __safeDI_storage.cache }
		        var bLinkBuilder: BLink.SafeDIMockConfiguration { __safeDI_storage.bLinkBuilder }
		        var stamp: AStamp { __safeDI_storage.stamp }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Cache, Instantiator<BLink>, AStamp) -> ALink)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cache: ((Session?) -> Cache)?,
		                bLinkBuilder: BLink.SafeDIMockConfiguration,
		                stamp: AStamp,
		                safeDIBuilder: ((Cache, Instantiator<BLink>, AStamp) -> ALink)?
		            ) {
		                self.cache = cache
		                self.bLinkBuilder = bLinkBuilder
		                self.stamp = stamp
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let cache: ((Session?) -> Cache)?
		            let bLinkBuilder: BLink.SafeDIMockConfiguration
		            let stamp: AStamp
		            let safeDIBuilder: ((Cache, Instantiator<BLink>, AStamp) -> ALink)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension BLink {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            zLinkBuilder: __safeDI_App_ZLink_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zLinkBuilder: zLinkBuilder
		            )
		        }

		        public var zLinkBuilder: __safeDI_App_ZLink_MockConfiguration { __safeDI_storage.zLinkBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zLinkBuilder: __safeDI_App_ZLink_MockConfiguration
		            ) {
		                self.zLinkBuilder = zLinkBuilder
		            }

		            let zLinkBuilder: __safeDI_App_ZLink_MockConfiguration
		        }
		    }

		    public static func mock(
		        stamp: AStamp? = nil,
		        session: Session? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> BLink {
		        BLink.__safeDI_mock(stamp: stamp, session: session, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        stamp: AStamp? = nil,
		        session: Session? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> BLink {
		        let stamp = stamp ?? (AStamp())
		        final class __safeDI_Made<Configuration> {
		            init(_ make: @escaping () -> Configuration) {
		                self.make = make
		            }
		            lazy var configuration: Configuration = make()
		            let make: () -> Configuration
		        }
		        struct __safeDI_Configured<Configuration> {
		            let made: __safeDI_Made<Configuration>
		        }
		        final class __safeDI_Place {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: Any
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let isLeftOut: Bool
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                self.isLeftOut = isLeftOut
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        struct __safeDI_Entered<Configuration> {
		            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		                self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		            }
		            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		                self.made = made
		                self.top = top
		                self.isLeftOut = isLeftOut
		            }
		            let made: __safeDI_Made<Configuration>
		            var configuration: Configuration { made.configuration }
		            let top: __safeDI_Place?
		            let isLeftOut: Bool
		            var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		                return found.made
		            }
		            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(made: place.isLeftOut && isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		                }
		                let made = __safeDI_Made(handed)
		                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_zLinkBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_ZLink_MockConfiguration>) -> ZLink {
		            _ = Cache.__safeDI_Cache_mock_D4A974D59A93702C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let cache = if let safeDIBuilder = __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.cache { safeDIBuilder(session) } else { Cache.__safeDI_mock(session: session) }
		            let aLinkBuilder = Instantiator<ALink> { __safeDI_aLinkBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, __safeDI_App_ALink_MockConfiguration())) }
		            return ZLink.__safeDI_init(cache: cache, aLinkBuilder: aLinkBuilder, stamp: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.stamp, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_aLinkBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_ALink_MockConfiguration>) -> ALink {
		            _ = Cache.__safeDI_Cache_mock_D4A974D59A93702C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let cache = Cache.__safeDI_mock(session: session)
		            let bLinkBuilder = Instantiator<BLink> { __safeDI_bLinkBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_App_BLink_MockConfiguration())) }
		            return ALink.__safeDI_init(cache: cache, bLinkBuilder: bLinkBuilder, stamp: nil, safeDIBuilder: nil)
		        }
		        func __safeDI_bLinkBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_BLink_MockConfiguration>) -> BLink {
		            let zLinkBuilder = Instantiator<ZLink> { __safeDI_zLinkBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_ZLink_MockConfiguration())) }
		            return BLink.__safeDI_init(zLinkBuilder: zLinkBuilder, stamp: nil, safeDIBuilder: nil)
		        }
		        let zLinkBuilder = Instantiator<ZLink> { __safeDI_zLinkBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.zLinkBuilder)) }
		        return BLink(zLinkBuilder: zLinkBuilder, stamp: stamp)
		    }
		}

		extension BLink {
		    public enum __safeDI_BLink_mock_F37A1B8309E34AE5 {}
		}
		#endif

		#if DEBUG
		extension BLink {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            zLinkBuilder: ZLink.SafeDIMockConfiguration = .init(),
		            stamp: AStamp = AStamp(),
		            _ safeDIBuilder: ((Instantiator<ZLink>, AStamp) -> BLink)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zLinkBuilder: zLinkBuilder,
		                stamp: stamp,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var zLinkBuilder: ZLink.SafeDIMockConfiguration { __safeDI_storage.zLinkBuilder }
		        var stamp: AStamp { __safeDI_storage.stamp }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<ZLink>, AStamp) -> BLink)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zLinkBuilder: ZLink.SafeDIMockConfiguration,
		                stamp: AStamp,
		                safeDIBuilder: ((Instantiator<ZLink>, AStamp) -> BLink)?
		            ) {
		                self.zLinkBuilder = zLinkBuilder
		                self.stamp = stamp
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let zLinkBuilder: ZLink.SafeDIMockConfiguration
		            let stamp: AStamp
		            let safeDIBuilder: ((Instantiator<ZLink>, AStamp) -> BLink)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            zLink: ZLink.SafeDIMockConfiguration = .init(),
		            session: Session? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zLink: zLink
		            )
		            self.session = session
		        }

		        var zLink: ZLink.SafeDIMockConfiguration { __safeDI_storage.zLink }
		        let session: Session?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zLink: ZLink.SafeDIMockConfiguration
		            ) {
		                self.zLink = zLink
		            }

		            let zLink: ZLink.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let session: Session? = safeDIOverrides.session
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_aLinkBuilder(__safeDI_entered: __safeDI_Entered<ALink.SafeDIMockConfiguration>) -> ALink {
		            _ = Cache.__safeDI_Cache_mock_D4A974D59A93702C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let cache = Cache.__safeDI_mock(session: session)
		            let bLinkBuilder = Instantiator<BLink> { __safeDI_bLinkBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? BLink.SafeDIMockConfiguration() : __safeDI_entered.configuration.bLinkBuilder)) }
		            return ALink(cache: cache, bLinkBuilder: bLinkBuilder)
		        }
		        func __safeDI_bLinkBuilder(__safeDI_entered: __safeDI_Entered<BLink.SafeDIMockConfiguration>) -> BLink {
		            let zLinkBuilder = Instantiator<ZLink> { __safeDI_zLinkBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.isLeftOut ? ZLink.SafeDIMockConfiguration() : __safeDI_entered.configuration.zLinkBuilder, nearestOfType: true)) }
		            return BLink(zLinkBuilder: zLinkBuilder)
		        }
		        func __safeDI_zLinkBuilder(__safeDI_entered: __safeDI_Entered<ZLink.SafeDIMockConfiguration>) -> ZLink {
		            _ = Cache.__safeDI_Cache_mock_D4A974D59A93702C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let cache = if let safeDIBuilder = __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.cache { safeDIBuilder(session) } else { Cache.__safeDI_mock(session: session) }
		            let aLinkBuilder = Instantiator<ALink> { __safeDI_aLinkBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, ALink.SafeDIMockConfiguration())) }
		            return if __safeDI_entered.isLeftOut { ZLink(cache: cache, aLinkBuilder: aLinkBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cache, aLinkBuilder, __safeDI_entered.configuration.stamp) } else { ZLink(cache: cache, aLinkBuilder: aLinkBuilder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_zLink(__safeDI_entered: __safeDI_Entered<ZLink.SafeDIMockConfiguration>) -> ZLink {
		            _ = Cache.__safeDI_Cache_mock_D4A974D59A93702C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let cache = if let safeDIBuilder = __safeDI_entered.configuration.cache { safeDIBuilder(session) } else { Cache.__safeDI_mock(session: session) }
		            let aLinkBuilder = Instantiator<ALink> { __safeDI_aLinkBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, ALink.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cache, aLinkBuilder, __safeDI_entered.configuration.stamp) } else { ZLink(cache: cache, aLinkBuilder: aLinkBuilder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        let zLink: ZLink = __safeDI_zLink(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.zLink))
		        return Screen(zLink: zLink)
		    }
		}
		#endif

		#if DEBUG
		extension ZLink {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            cache: ((Session?) -> Cache)? = nil,
		            aLinkBuilder: __safeDI_App_ALink_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache,
		                aLinkBuilder: aLinkBuilder
		            )
		        }

		        public var cache: ((Session?) -> Cache)? { __safeDI_storage.cache }
		        public var aLinkBuilder: __safeDI_App_ALink_MockConfiguration { __safeDI_storage.aLinkBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cache: ((Session?) -> Cache)?,
		                aLinkBuilder: __safeDI_App_ALink_MockConfiguration
		            ) {
		                self.cache = cache
		                self.aLinkBuilder = aLinkBuilder
		            }

		            let cache: ((Session?) -> Cache)?
		            let aLinkBuilder: __safeDI_App_ALink_MockConfiguration
		        }
		    }

		    public static func mock(
		        stamp: AStamp? = nil,
		        session: Session? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> ZLink {
		        ZLink.__safeDI_mock(stamp: stamp, session: session, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        stamp: AStamp? = nil,
		        session: Session? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> ZLink {
		        let stamp = stamp ?? (AStamp())
		        final class __safeDI_Made<Configuration> {
		            init(_ make: @escaping () -> Configuration) {
		                self.make = make
		            }
		            lazy var configuration: Configuration = make()
		            let make: () -> Configuration
		        }
		        struct __safeDI_Configured<Configuration> {
		            let made: __safeDI_Made<Configuration>
		        }
		        final class __safeDI_Place {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: Any
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let isLeftOut: Bool
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                self.isLeftOut = isLeftOut
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        struct __safeDI_Entered<Configuration> {
		            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		                self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		            }
		            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		                self.made = made
		                self.top = top
		                self.isLeftOut = isLeftOut
		            }
		            let made: __safeDI_Made<Configuration>
		            var configuration: Configuration { made.configuration }
		            let top: __safeDI_Place?
		            let isLeftOut: Bool
		            var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		                return found.made
		            }
		            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(made: place.isLeftOut && isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		                }
		                let made = __safeDI_Made(handed)
		                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        _ = Cache.__safeDI_Cache_mock_D4A974D59A93702C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let cache = if let safeDIBuilder = safeDIOverrides.cache { safeDIBuilder(session) } else { Cache.__safeDI_mock(session: session) }
		        func __safeDI_aLinkBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_ALink_MockConfiguration>) -> ALink {
		            _ = Cache.__safeDI_Cache_mock_D4A974D59A93702C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let cache = if let safeDIBuilder = __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.cache { safeDIBuilder(session) } else { Cache.__safeDI_mock(session: session) }
		            let bLinkBuilder = Instantiator<BLink> { __safeDI_bLinkBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? __safeDI_App_BLink_MockConfiguration() : __safeDI_entered.configuration.bLinkBuilder)) }
		            return ALink.__safeDI_init(cache: cache, bLinkBuilder: bLinkBuilder, stamp: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.stamp, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_bLinkBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_BLink_MockConfiguration>) -> BLink {
		            let zLinkBuilder = Instantiator<ZLink> { __safeDI_zLinkBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.isLeftOut ? __safeDI_App_ZLink_MockConfiguration() : __safeDI_entered.configuration.zLinkBuilder)) }
		            return BLink.__safeDI_init(zLinkBuilder: zLinkBuilder, stamp: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.stamp, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_zLinkBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_ZLink_MockConfiguration>) -> ZLink {
		            _ = Cache.__safeDI_Cache_mock_D4A974D59A93702C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let cache = if let safeDIBuilder = __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.cache { safeDIBuilder(session) } else { Cache.__safeDI_mock(session: session) }
		            let aLinkBuilder = Instantiator<ALink> { __safeDI_aLinkBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, __safeDI_App_ALink_MockConfiguration())) }
		            return ZLink.__safeDI_init(cache: cache, aLinkBuilder: aLinkBuilder, stamp: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.stamp, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let aLinkBuilder = Instantiator<ALink> { __safeDI_aLinkBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aLinkBuilder)) }
		        return ZLink(cache: cache, aLinkBuilder: aLinkBuilder, stamp: stamp)
		    }
		}

		extension ZLink {
		    public enum __safeDI_ZLink_mock_F37A1B8309E34AE5 {}
		}
		#endif

		#if DEBUG
		extension ZLink {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            cache: ((Session?) -> Cache)? = nil,
		            stamp: AStamp = AStamp(),
		            _ safeDIBuilder: ((Cache, Instantiator<ALink>, AStamp) -> ZLink)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache,
		                stamp: stamp,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var cache: ((Session?) -> Cache)? { __safeDI_storage.cache }
		        var stamp: AStamp { __safeDI_storage.stamp }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Cache, Instantiator<ALink>, AStamp) -> ZLink)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cache: ((Session?) -> Cache)?,
		                stamp: AStamp,
		                safeDIBuilder: ((Cache, Instantiator<ALink>, AStamp) -> ZLink)?
		            ) {
		                self.cache = cache
		                self.stamp = stamp
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let cache: ((Session?) -> Cache)?
		            let stamp: AStamp
		            let safeDIBuilder: ((Cache, Instantiator<ALink>, AStamp) -> ZLink)?
		        }
		    }
		}
		#endif

		#if DEBUG
		/// Configuration for how `ALink` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_ALink_MockConfiguration {
		    public init(
		        cache: ((Session?) -> Cache)? = nil,
		        bLinkBuilder: __safeDI_App_BLink_MockConfiguration = .init(),
		        stamp: AStamp? = nil,
		        _ safeDIBuilder: ((Cache, Instantiator<BLink>, AStamp) -> ALink)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            cache: cache,
		            bLinkBuilder: bLinkBuilder,
		            stamp: stamp,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var cache: ((Session?) -> Cache)? { __safeDI_storage.cache }
		    public var bLinkBuilder: __safeDI_App_BLink_MockConfiguration { __safeDI_storage.bLinkBuilder }
		    /// `nil` keeps the default of `ALink`’s `stamp`.
		    public var stamp: AStamp? { __safeDI_storage.stamp }
		    /// Overrides how `ALink` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Cache, Instantiator<BLink>, AStamp) -> ALink)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            cache: ((Session?) -> Cache)?,
		            bLinkBuilder: __safeDI_App_BLink_MockConfiguration,
		            stamp: AStamp?,
		            safeDIBuilder: ((Cache, Instantiator<BLink>, AStamp) -> ALink)?
		        ) {
		            self.cache = cache
		            self.bLinkBuilder = bLinkBuilder
		            self.stamp = stamp
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let cache: ((Session?) -> Cache)?
		        let bLinkBuilder: __safeDI_App_BLink_MockConfiguration
		        let stamp: AStamp?
		        let safeDIBuilder: ((Cache, Instantiator<BLink>, AStamp) -> ALink)?
		    }
		}

		extension ALink {
		    static func __safeDI_init(cache: Cache, bLinkBuilder: Instantiator<BLink>, stamp: AStamp?, safeDIBuilder: ((Cache, Instantiator<BLink>, AStamp) -> ALink)?) -> ALink {
		        let stamp = stamp ?? (AStamp())
		        return if let safeDIBuilder { safeDIBuilder(cache, bLinkBuilder, stamp) } else { ALink(cache: cache, bLinkBuilder: bLinkBuilder, stamp: stamp) }
		    }
		}

		/// Configuration for how `ZLink` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_ZLink_MockConfiguration {
		    public init(
		        cache: ((Session?) -> Cache)? = nil,
		        stamp: AStamp? = nil,
		        _ safeDIBuilder: ((Cache, Instantiator<ALink>, AStamp) -> ZLink)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            cache: cache,
		            stamp: stamp,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var cache: ((Session?) -> Cache)? { __safeDI_storage.cache }
		    /// `nil` keeps the default of `ZLink`’s `stamp`.
		    public var stamp: AStamp? { __safeDI_storage.stamp }
		    /// Overrides how `ZLink` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Cache, Instantiator<ALink>, AStamp) -> ZLink)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            cache: ((Session?) -> Cache)?,
		            stamp: AStamp?,
		            safeDIBuilder: ((Cache, Instantiator<ALink>, AStamp) -> ZLink)?
		        ) {
		            self.cache = cache
		            self.stamp = stamp
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let cache: ((Session?) -> Cache)?
		        let stamp: AStamp?
		        let safeDIBuilder: ((Cache, Instantiator<ALink>, AStamp) -> ZLink)?
		    }
		}

		extension ZLink {
		    static func __safeDI_init(cache: Cache, aLinkBuilder: Instantiator<ALink>, stamp: AStamp?, safeDIBuilder: ((Cache, Instantiator<ALink>, AStamp) -> ZLink)?) -> ZLink {
		        let stamp = stamp ?? (AStamp())
		        return if let safeDIBuilder { safeDIBuilder(cache, aLinkBuilder, stamp) } else { ZLink(cache: cache, aLinkBuilder: aLinkBuilder, stamp: stamp) }
		    }
		}

		/// Configuration for how `BLink` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_BLink_MockConfiguration {
		    public init(
		        zLinkBuilder: __safeDI_App_ZLink_MockConfiguration = .init(),
		        stamp: AStamp? = nil,
		        _ safeDIBuilder: ((Instantiator<ZLink>, AStamp) -> BLink)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            zLinkBuilder: zLinkBuilder,
		            stamp: stamp,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var zLinkBuilder: __safeDI_App_ZLink_MockConfiguration { __safeDI_storage.zLinkBuilder }
		    /// `nil` keeps the default of `BLink`’s `stamp`.
		    public var stamp: AStamp? { __safeDI_storage.stamp }
		    /// Overrides how `BLink` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Instantiator<ZLink>, AStamp) -> BLink)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            zLinkBuilder: __safeDI_App_ZLink_MockConfiguration,
		            stamp: AStamp?,
		            safeDIBuilder: ((Instantiator<ZLink>, AStamp) -> BLink)?
		        ) {
		            self.zLinkBuilder = zLinkBuilder
		            self.stamp = stamp
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let zLinkBuilder: __safeDI_App_ZLink_MockConfiguration
		        let stamp: AStamp?
		        let safeDIBuilder: ((Instantiator<ZLink>, AStamp) -> BLink)?
		    }
		}

		extension BLink {
		    static func __safeDI_init(zLinkBuilder: Instantiator<ZLink>, stamp: AStamp?, safeDIBuilder: ((Instantiator<ZLink>, AStamp) -> BLink)?) -> BLink {
		        let stamp = stamp ?? (AStamp())
		        return if let safeDIBuilder { safeDIBuilder(zLinkBuilder, stamp) } else { BLink(zLinkBuilder: zLinkBuilder, stamp: stamp) }
		    }
		}

		final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    lazy var configuration: Configuration = make()
		    let make: () -> Configuration
		}
		struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let isLeftOut: Bool
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        self.isLeftOut = isLeftOut
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		        self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		        self.made = made
		        self.top = top
		        self.isLeftOut = isLeftOut
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    let isLeftOut: Bool
		    var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: place.isLeftOut && isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		}
		#endif

		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesDefaultsAsOftenAsReleased_whenLeftOutTypeTakesSendableAutoclosureDefaultBesideItsOwn() async throws {
		// The configurations leave out whichever of the two names sorts first. The type that takes both defaults reads the
		// `@Sendable` `@autoclosure` one of its configuration into a local, which it may do only where it isn’t left out. The counts are those of published SafeDI 2.4.6.
		for (entry, holder, laterCount) in [("Alpha", "Bravo", 1), ("Bravo", "Alpha", 2)] {
			try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(
				fixtureFiles: [
					"Counter.swift": Self.counter,
					"Root.swift": Self.root(entry: entry),
					"Entry.swift": Self.link(entry, next: holder, buildsBadge: false),
					"Holder.swift": """
					@Instantiable
					public final class \(holder): Instantiable {
					    public init(nextBuilder: Instantiator<\(entry)>, leafBuilder: Instantiator<Leaf>, serial: Int = DefaultCount.next(), limit: @autoclosure @escaping @Sendable () -> Int = 5) {
					        self.nextBuilder = nextBuilder
					        self.leafBuilder = leafBuilder
					        self.serial = serial
					        self.limit = limit()
					    }

					    @Instantiated public let nextBuilder: Instantiator<\(entry)>
					    @Instantiated public let leafBuilder: Instantiator<Leaf>
					    public let serial: Int
					    public let limit: Int
					}
					""",
					"Leaf.swift": """
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}
					""",
				],
				probes: [
					Self.countProbe("Root.mock().entryBuilder.instantiate().nextBuilder.instantiate()", expected: 1),
					Self.countProbe("Root.mock().entryBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate()", expected: laterCount),
					DifferentialValueProbe(name: "limit in the second round", expression: "Root.mock().entryBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate().limit", knownRightExpression: "5"),
				],
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesDefaultsAsOftenAsReleased_whenLeftOutTypeDeclaresOnlyIfAvailableValueWithDefault(reversesProperties: Bool) async throws {
		// `Attic` declares its own lamp only if available, and `Reader` and `Alarm` receive the label as two types. The loop leaves
		// out one of its steps, whose configuration holds a lamp and its default. The counts are those of published SafeDI 2.4.6.
		func type(_ name: String, arguments: String = "", _ properties: [(macro: String, label: String, type: String)], hasDefault: Bool = false) -> String {
			let properties = reversesProperties ? properties.reversed() : properties
			return """
			@Instantiable\(arguments)
			public final class \(name): Instantiable {
			    public init(\((properties.map { "\($0.label): \($0.type)" } + (hasDefault ? ["serial: Int = DefaultCount.next()"] : [])).joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }
			\(properties.map { "    \($0.macro) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(
			fixtureFiles: ["Counter.swift": Self.counter, "Types.swift": [
				type("Screen", arguments: "(generateMock: true)", [
					("@Instantiated", "bravoBuilder", "Instantiator<Bravo>"),
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "alarm", "Alarm"),
				]),
				type("Bravo", [("@Instantiated", "atticBuilder", "Instantiator<Attic>")]),
				type("Attic", [
					("@Instantiated", "bravoBuilder", "Instantiator<Bravo>"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "shelf", "Shelf"),
				], hasDefault: true),
				type("Shelf", [("@Received(onlyIfAvailable: true)", "lamp", "Lamp?")]),
				type("Lamp", [], hasDefault: true),
				type("Badge", []),
				type("Reader", [("@Received(onlyIfAvailable: true)", "lamp", "Lamp?")]),
				type("Alarm", [("@Received(onlyIfAvailable: true)", "lamp", "Badge?")]),
			].joined()],
			probes: [
				Self.countProbe("Screen.mock()", expected: 0),
				Self.countProbe("Screen.mock().bravoBuilder.instantiate().atticBuilder.instantiate()", expected: 2),
				Self.countProbe("Screen.mock().bravoBuilder.instantiate().atticBuilder.instantiate().bravoBuilder.instantiate().atticBuilder.instantiate()", expected: 4),
			],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A count of the defaults evaluated: each default of the fixtures takes the next.
	private static let counter = """
	public enum DefaultCount {
	    nonisolated(unsafe) public static var value = 0
	    public static func next() -> Int {
	        value += 1
	        return value
	    }
	}

	"""

	private static let state = """
	public final class State {
	    public init() {
	        serial = DefaultCount.next()
	    }

	    public let serial: Int
	}

	"""

	private static let sendableState = """
	public final class State: Sendable {
	    public init() {
	        serial = DefaultCount.next()
	    }

	    public let serial: Int
	}

	"""

	/// Reads a stored property no other code can, as a probe reads the value an actor holds.
	private static let dig = """
	func child<Value>(_ label: String, of value: Any) -> Value {
	    Mirror(reflecting: value).children.first { $0.label == label }!.value as! Value
	}

	"""

	/// A probe whose value is the number of defaults `expression` evaluates.
	private static func countProbe(_ expression: String, expected: Int? = nil) -> DifferentialValueProbe {
		DifferentialValueProbe(name: "defaults evaluated by \(expression)", expression: "{ let before = DefaultCount.value; _ = \(expression); return DefaultCount.value - before }()", knownRightExpression: expected.map { "\($0)" })
	}

	/// Every order of `elements`, in a fixed order.
	private static func permutations(of elements: [String]) -> [[String]] {
		guard elements.count > 1 else { return [elements] }
		var result = [[String]]()
		for (index, element) in elements.enumerated() {
			var rest = elements
			rest.remove(at: index)
			for tail in permutations(of: rest) {
				result.append([element] + tail)
			}
		}
		return result
	}

	private static let badge = """
	@Instantiable
	public final class Badge: Instantiable {
	    public init(title: String = "default#\\(DefaultCount.next())") {
	        self.title = title
	    }

	    public let title: String
	}
	"""

	private static func root(entry: String) -> String {
		"""
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(entryBuilder: Instantiator<\(entry)>) {
		        self.entryBuilder = entryBuilder
		    }

		    @Instantiated public let entryBuilder: Instantiator<\(entry)>
		}
		"""
	}

	/// A cycle link: `name` builds `next` lazily, and `Badge` too when `buildsBadge`.
	private static func link(_ name: String, next: String, buildsBadge: Bool) -> String {
		if buildsBadge {
			"""
			@Instantiable(generateMock: true)
			public final class \(name): Instantiable {
			    public init(nextBuilder: Instantiator<\(next)>, badge: Badge) {
			        self.nextBuilder = nextBuilder
			        self.badge = badge
			    }

			    @Instantiated public let nextBuilder: Instantiator<\(next)>
			    @Instantiated public let badge: Badge
			}
			"""
		} else {
			"""
			@Instantiable(generateMock: true)
			public final class \(name): Instantiable {
			    public init(nextBuilder: Instantiator<\(next)>) {
			        self.nextBuilder = nextBuilder
			    }

			    @Instantiated public let nextBuilder: Instantiator<\(next)>
			}
			"""
		}
	}

	/// `Root` → `entry` ↔ `badgeHolder` through `Instantiator`s, with `badgeHolder` building `Badge`.
	private static func twoTypeCycle(entry: String, badgeHolder: String) -> [String: String] {
		[
			"Counter.swift": counter,
			"Badge.swift": badge,
			"Root.swift": root(entry: entry),
			"\(entry).swift": link(entry, next: badgeHolder, buildsBadge: false),
			"\(badgeHolder).swift": link(badgeHolder, next: entry, buildsBadge: true),
		]
	}

	/// `Root` receives `entry`'s builder, `entry` ↔ `holder` through `Instantiator`s, and `holder` builds a `Poller`, which
	/// builds a `Poll` whose construction takes a `@Sendable` `@autoclosure` with a default.
	private static func sendableAutoclosureBeneathCycle(entry: String, holder: String) -> [String: String] {
		[
			"Counter.swift": counter,
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(entryBuilder: Instantiator<\(entry)>) {
			        self.entryBuilder = entryBuilder
			    }

			    @Received public let entryBuilder: Instantiator<\(entry)>
			}
			""",
			"\(entry).swift": link(entry, next: holder, buildsBadge: false),
			"\(holder).swift": """
			@Instantiable
			public final class \(holder): Instantiable {
			    public init(nextBuilder: Instantiator<\(entry)>, pollerBuilder: Instantiator<Poller>) {
			        self.nextBuilder = nextBuilder
			        self.pollerBuilder = pollerBuilder
			    }

			    @Instantiated public let nextBuilder: Instantiator<\(entry)>
			    @Instantiated public let pollerBuilder: Instantiator<Poller>
			}
			""",
			"Poller.swift": """
			@Instantiable
			public final class Poller: Instantiable {
			    public init(poll: Poll) {
			        self.poll = poll
			    }

			    @Instantiated public let poll: Poll
			}

			public final class Poll {
			    public init(interval: Int) {
			        self.interval = interval
			    }

			    public let interval: Int
			}

			@Instantiable
			extension Poll: Instantiable {
			    public static func instantiate(interval: @autoclosure @escaping @Sendable () -> Int = DefaultCount.next()) -> Poll {
			        Poll(interval: interval())
			    }
			}
			""",
		]
	}

	/// `Root` → `names[0]` → `names[1]` → `names[2]` → `names[0]` through `Instantiator`s, with `names[1]` building
	/// `Badge`.
	private static func threeTypeCycle(names: [String]) -> [String: String] {
		[
			"Counter.swift": counter,
			"Badge.swift": badge,
			"Root.swift": root(entry: names[0]),
			"\(names[0]).swift": link(names[0], next: names[1], buildsBadge: false),
			"\(names[1]).swift": link(names[1], next: names[2], buildsBadge: true),
			"\(names[2]).swift": link(names[2], next: names[0], buildsBadge: false),
		]
	}

	/// Counts of the defaults evaluated by a lap and by several laps of a cycle of `names`, entered from `Root` and from
	/// each type's own mock, with no override, with the badge's title set, and with its builder set.
	private static func cycleProbes(names: [String], badgeHolder: String) -> [DifferentialValueProbe] {
		let laps = 2 * names.count + 1
		func instantiations(_ count: Int) -> String {
			String(repeating: ".nextBuilder.instantiate()", count: count)
		}
		var probes = [
			countProbe("Root.mock().entryBuilder.instantiate()\(instantiations(laps))"),
		]
		for name in names {
			probes.append(countProbe("\(name).mock()\(instantiations(laps))"))
		}
		probes.append(countProbe("\(badgeHolder).mock(safeDIOverrides: .init(badge: .init(title: \"holder\")))\(instantiations(laps))"))
		probes.append(countProbe("\(badgeHolder).mock(safeDIOverrides: .init(badge: .init { _ in Badge(title: \"built\") }))\(instantiations(laps))"))
		return probes
	}

	/// `AppScreen` → `Profile`, which builds `Followers`, which builds `Profile` again, and `Settings`, whose `state` has a
	/// default.
	private static func reenteredCycle(followers: String, followersRead _: String) -> [String: String] {
		let followersLabel = followers.prefix { $0 != ":" }
		return [
			"Counter.swift": counter + state,
			"AppScreen.swift": """
			@Instantiable(generateMock: true)
			public final class AppScreen: Instantiable {
			    public init(profile: Profile) {
			        self.profile = profile
			    }

			    @Instantiated let profile: Profile
			}
			""",
			"Profile.swift": """
			@Instantiable(generateMock: true)
			public final class Profile: Instantiable {
			    public init(\(followers), settingsBuilder: Instantiator<Settings>) {
			        self.\(followersLabel) = \(followersLabel)
			        self.settingsBuilder = settingsBuilder
			    }

			    @Instantiated let \(followers)
			    @Instantiated let settingsBuilder: Instantiator<Settings>
			}
			""",
			"Followers.swift": """
			@Instantiable
			public final class Followers: Instantiable {
			    public init(profileBuilder: Instantiator<Profile>) {
			        self.profileBuilder = profileBuilder
			    }

			    @Instantiated let profileBuilder: Instantiator<Profile>
			}
			""",
			"Settings.swift": """
			@Instantiable
			public final class Settings: Instantiable {
			    public init(state: State = State()) {
			        self.state = state
			    }

			    let state: State
			}
			""",
		]
	}

	private static func reenteredProbes(followersRead: String) -> [DifferentialValueProbe] {
		let lap = ".\(followersRead).profileBuilder.instantiate()"
		return [
			countProbe("AppScreen.mock().profile\(lap)\(lap)"),
			countProbe("AppScreen.mock().profile\(lap)\(lap).settingsBuilder.instantiate()"),
			countProbe("Profile.mock()\(lap)\(lap)"),
			countProbe("Profile.mock()\(lap)\(lap).settingsBuilder.instantiate()"),
			countProbe("Profile.mock(safeDIOverrides: .init(settingsBuilder: .init(state: State())))\(lap).settingsBuilder.instantiate()"),
		]
	}

	private static let memberRebuildingItselfFixture = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(middle: Middle, memberBuilder: Instantiator<Member>) {
	        self.middle = middle
	        self.memberBuilder = memberBuilder
	    }

	    @Instantiated let middle: Middle
	    @Instantiated let memberBuilder: Instantiator<Member>
	}

	@Instantiable(generateMock: .public)
	public final class Middle: Instantiable {
	    public init(memberBuilder: Instantiator<Member>) {
	        self.memberBuilder = memberBuilder
	    }

	    @Instantiated let memberBuilder: Instantiator<Member>
	}

	@Instantiable(generateMock: .public)
	public final class Member: Instantiable {
	    public init(middle: Middle, memberBuilder: Instantiator<Member>, state: State? = State()) {
	        self.middle = middle
	        self.memberBuilder = memberBuilder
	        self.state = state
	    }

	    @Instantiated let middle: Middle
	    @Received let memberBuilder: Instantiator<Member>
	    let state: State?
	}
	"""

	private static let memberRebuildingItselfMockText = """
	#if DEBUG
	extension Member {
	    @usableFromInline static func __safeDI_publicMockDefault_state() -> State? { State() }

	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            middle: __safeDI_Middle_MockConfiguration = .init(),
	            memberBuilder: __safeDI_Member_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                middle: middle,
	                memberBuilder: memberBuilder
	            )
	        }

	        public var middle: __safeDI_Middle_MockConfiguration { __safeDI_storage.middle }
	        public var memberBuilder: __safeDI_Member_MockConfiguration { __safeDI_storage.memberBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                middle: __safeDI_Middle_MockConfiguration,
	                memberBuilder: __safeDI_Member_MockConfiguration
	            ) {
	                self.middle = middle
	                self.memberBuilder = memberBuilder
	            }

	            let middle: __safeDI_Middle_MockConfiguration
	            let memberBuilder: __safeDI_Member_MockConfiguration
	        }
	    }

	    public static func mock(
	        state: State? = Member.__safeDI_publicMockDefault_state(),
	        memberBuilder: Instantiator<Member>? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Member {
	        Member.__safeDI_mock(state: state, memberBuilder: memberBuilder, safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        state: State? = Member.__safeDI_publicMockDefault_state(),
	        memberBuilder: Instantiator<Member>? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Member {
	        final class __safeDI_Made<Configuration> {
	            init(_ make: @escaping () -> Configuration) {
	                self.make = make
	            }
	            lazy var configuration: Configuration = make()
	            let make: () -> Configuration
	        }
	        struct __safeDI_Configured<Configuration> {
	            let made: __safeDI_Made<Configuration>
	        }
	        final class __safeDI_Place {
	            let slot: Int?
	            let isNearestOfType: Bool
	            let configured: Any
	            let above: __safeDI_Place?
	            let jump: __safeDI_Place?
	            let nearestOfTypeAbove: __safeDI_Place?
	            let configuredType: ObjectIdentifier
	            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
	            let depth: Int
	            let isLeftOut: Bool
	            let entered0: UInt64
	            init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
	                self.slot = slot
	                self.isNearestOfType = isNearestOfType
	                self.configured = configured
	                self.above = above
	                self.isLeftOut = isLeftOut
	                let depthAbove = above?.depth ?? 0
	                let near = above?.jump
	                let nearDepth = near?.depth ?? 0
	                depth = depthAbove + 1
	                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
	                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                nearestOfTypeAbove = nearestAbove
	                configuredType = ObjectIdentifier(type(of: configured))
	                if isNearestOfType, let nearestAbove {
	                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
	                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
	                    nearestOfEachTypeAbove = nearestOfEachType
	                } else {
	                    nearestOfEachTypeAbove = [:]
	                }
	                let word = slot.map { $0 >> 6 } ?? -1
	                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
	                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
	            }
	            func has(_ slot: Int) -> Bool {
	                let bit: UInt64 = 1 << UInt64(slot & 63)
	                switch slot >> 6 {
	                case 0: return entered0 & bit != 0
	                default: return false
	                }
	            }
	        }
	        struct __safeDI_Entered<Configuration> {
	            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
	                self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
	            }
	            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
	                self.made = made
	                self.top = top
	                self.isLeftOut = isLeftOut
	            }
	            let made: __safeDI_Made<Configuration>
	            var configuration: Configuration { made.configuration }
	            let top: __safeDI_Place?
	            let isLeftOut: Bool
	            var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
	            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
	                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
	                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                if let candidate = place, candidate.configuredType != type {
	                    place = candidate.nearestOfEachTypeAbove[type]
	                }
	                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
	                return found.made
	            }
	            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
	                if var place = top, place.has(slot) {
	                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
	                        place = next
	                    }
	                    if let found = place.configured as? __safeDI_Configured<Handed> {
	                        return .init(made: place.isLeftOut && isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
	                    }
	                }
	                if nearestOfType, let nearest = nearest(Handed.self) {
	                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
	                }
	                let made = __safeDI_Made(handed)
	                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
	            }
	        }
	        let __safeDI_entered = __safeDI_Entered(configuration: ())
	        func __safeDI_middle(__safeDI_entered: __safeDI_Entered<__safeDI_Middle_MockConfiguration>) -> Middle {
	            let memberBuilder = Instantiator<Member> { __safeDI_memberBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, __safeDI_Member_MockConfiguration())) }
	            return Middle.__safeDI_init(memberBuilder: memberBuilder, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
	        }
	        func __safeDI_memberBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_Member_MockConfiguration>) -> Member {
	            let memberBuilder = if let memberBuilder { memberBuilder } else { Instantiator<Member> { __safeDI_memberBuilder(__safeDI_entered: __safeDI_entered) } }
	            let middle: Middle = __safeDI_middle(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.isLeftOut ? __safeDI_Middle_MockConfiguration() : __safeDI_entered.configuration.middle))
	            return Member.__safeDI_init(middle: middle, memberBuilder: memberBuilder, state: __safeDI_entered.isLeftOut ? Member.__safeDI_mockDefault_state() : __safeDI_entered.configuration.state, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
	        }
	        let middle: Middle = __safeDI_middle(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.middle))
	        let memberBuilder = Instantiator<Member> { __safeDI_memberBuilder(__safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.memberBuilder)) }
	        return Member(middle: middle, memberBuilder: memberBuilder, state: state)
	    }
	}

	extension Member {
	    public enum __safeDI_Member_mock_C49D6CA7D98B737D {}
	}
	#endif

	#if DEBUG
	extension Middle {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            memberBuilder: __safeDI_Member_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                memberBuilder: memberBuilder
	            )
	        }

	        public var memberBuilder: __safeDI_Member_MockConfiguration { __safeDI_storage.memberBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                memberBuilder: __safeDI_Member_MockConfiguration
	            ) {
	                self.memberBuilder = memberBuilder
	            }

	            let memberBuilder: __safeDI_Member_MockConfiguration
	        }
	    }

	    public static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Middle {
	        Middle.__safeDI_mock(safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Middle {
	        final class __safeDI_Made<Configuration> {
	            init(_ make: @escaping () -> Configuration) {
	                self.make = make
	            }
	            lazy var configuration: Configuration = make()
	            let make: () -> Configuration
	        }
	        struct __safeDI_Configured<Configuration> {
	            let made: __safeDI_Made<Configuration>
	        }
	        final class __safeDI_Place {
	            let slot: Int?
	            let isNearestOfType: Bool
	            let configured: Any
	            let above: __safeDI_Place?
	            let jump: __safeDI_Place?
	            let nearestOfTypeAbove: __safeDI_Place?
	            let configuredType: ObjectIdentifier
	            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
	            let depth: Int
	            let isLeftOut: Bool
	            let entered0: UInt64
	            init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
	                self.slot = slot
	                self.isNearestOfType = isNearestOfType
	                self.configured = configured
	                self.above = above
	                self.isLeftOut = isLeftOut
	                let depthAbove = above?.depth ?? 0
	                let near = above?.jump
	                let nearDepth = near?.depth ?? 0
	                depth = depthAbove + 1
	                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
	                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                nearestOfTypeAbove = nearestAbove
	                configuredType = ObjectIdentifier(type(of: configured))
	                if isNearestOfType, let nearestAbove {
	                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
	                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
	                    nearestOfEachTypeAbove = nearestOfEachType
	                } else {
	                    nearestOfEachTypeAbove = [:]
	                }
	                let word = slot.map { $0 >> 6 } ?? -1
	                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
	                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
	            }
	            func has(_ slot: Int) -> Bool {
	                let bit: UInt64 = 1 << UInt64(slot & 63)
	                switch slot >> 6 {
	                case 0: return entered0 & bit != 0
	                default: return false
	                }
	            }
	        }
	        struct __safeDI_Entered<Configuration> {
	            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
	                self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
	            }
	            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
	                self.made = made
	                self.top = top
	                self.isLeftOut = isLeftOut
	            }
	            let made: __safeDI_Made<Configuration>
	            var configuration: Configuration { made.configuration }
	            let top: __safeDI_Place?
	            let isLeftOut: Bool
	            var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
	            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
	                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
	                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                if let candidate = place, candidate.configuredType != type {
	                    place = candidate.nearestOfEachTypeAbove[type]
	                }
	                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
	                return found.made
	            }
	            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
	                if var place = top, place.has(slot) {
	                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
	                        place = next
	                    }
	                    if let found = place.configured as? __safeDI_Configured<Handed> {
	                        return .init(made: place.isLeftOut && isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
	                    }
	                }
	                if nearestOfType, let nearest = nearest(Handed.self) {
	                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
	                }
	                let made = __safeDI_Made(handed)
	                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
	            }
	        }
	        let __safeDI_entered = __safeDI_Entered(configuration: ())
	        func __safeDI_memberBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_Member_MockConfiguration>) -> Member {
	            let memberBuilder = Instantiator<Member> { __safeDI_memberBuilder(__safeDI_entered: __safeDI_entered) }
	            let middle: Middle = __safeDI_middle(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? __safeDI_Middle_MockConfiguration() : __safeDI_entered.configuration.middle))
	            return Member.__safeDI_init(middle: middle, memberBuilder: memberBuilder, state: __safeDI_entered.isLeftOut ? Member.__safeDI_mockDefault_state() : __safeDI_entered.configuration.state, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
	        }
	        func __safeDI_middle(__safeDI_entered: __safeDI_Entered<__safeDI_Middle_MockConfiguration>) -> Middle {
	            let memberBuilder = Instantiator<Member> { __safeDI_memberBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, __safeDI_Member_MockConfiguration())) }
	            return Middle.__safeDI_init(memberBuilder: memberBuilder, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
	        }
	        let memberBuilder = Instantiator<Member> { __safeDI_memberBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.memberBuilder)) }
	        return Middle(memberBuilder: memberBuilder)
	    }
	}

	extension Middle {
	    public enum __safeDI_Middle_mock_51799E6AA5E7B634 {}
	}
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            middle: __safeDI_Middle_MockConfiguration = .init(),
	            memberBuilder: __safeDI_Member_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                middle: middle,
	                memberBuilder: memberBuilder
	            )
	        }

	        public var middle: __safeDI_Middle_MockConfiguration { __safeDI_storage.middle }
	        public var memberBuilder: __safeDI_Member_MockConfiguration { __safeDI_storage.memberBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                middle: __safeDI_Middle_MockConfiguration,
	                memberBuilder: __safeDI_Member_MockConfiguration
	            ) {
	                self.middle = middle
	                self.memberBuilder = memberBuilder
	            }

	            let middle: __safeDI_Middle_MockConfiguration
	            let memberBuilder: __safeDI_Member_MockConfiguration
	        }
	    }

	    public static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        final class __safeDI_Made<Configuration> {
	            init(_ make: @escaping () -> Configuration) {
	                self.make = make
	            }
	            lazy var configuration: Configuration = make()
	            let make: () -> Configuration
	        }
	        struct __safeDI_Configured<Configuration> {
	            let made: __safeDI_Made<Configuration>
	        }
	        final class __safeDI_Place {
	            let slot: Int?
	            let isNearestOfType: Bool
	            let configured: Any
	            let above: __safeDI_Place?
	            let jump: __safeDI_Place?
	            let nearestOfTypeAbove: __safeDI_Place?
	            let configuredType: ObjectIdentifier
	            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
	            let depth: Int
	            let isLeftOut: Bool
	            let entered0: UInt64
	            init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
	                self.slot = slot
	                self.isNearestOfType = isNearestOfType
	                self.configured = configured
	                self.above = above
	                self.isLeftOut = isLeftOut
	                let depthAbove = above?.depth ?? 0
	                let near = above?.jump
	                let nearDepth = near?.depth ?? 0
	                depth = depthAbove + 1
	                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
	                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                nearestOfTypeAbove = nearestAbove
	                configuredType = ObjectIdentifier(type(of: configured))
	                if isNearestOfType, let nearestAbove {
	                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
	                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
	                    nearestOfEachTypeAbove = nearestOfEachType
	                } else {
	                    nearestOfEachTypeAbove = [:]
	                }
	                let word = slot.map { $0 >> 6 } ?? -1
	                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
	                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
	            }
	            func has(_ slot: Int) -> Bool {
	                let bit: UInt64 = 1 << UInt64(slot & 63)
	                switch slot >> 6 {
	                case 0: return entered0 & bit != 0
	                default: return false
	                }
	            }
	        }
	        struct __safeDI_Entered<Configuration> {
	            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
	                self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
	            }
	            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
	                self.made = made
	                self.top = top
	                self.isLeftOut = isLeftOut
	            }
	            let made: __safeDI_Made<Configuration>
	            var configuration: Configuration { made.configuration }
	            let top: __safeDI_Place?
	            let isLeftOut: Bool
	            var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
	            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
	                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
	                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                if let candidate = place, candidate.configuredType != type {
	                    place = candidate.nearestOfEachTypeAbove[type]
	                }
	                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
	                return found.made
	            }
	            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
	                if var place = top, place.has(slot) {
	                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
	                        place = next
	                    }
	                    if let found = place.configured as? __safeDI_Configured<Handed> {
	                        return .init(made: place.isLeftOut && isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
	                    }
	                }
	                if nearestOfType, let nearest = nearest(Handed.self) {
	                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
	                }
	                let made = __safeDI_Made(handed)
	                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
	            }
	        }
	        let __safeDI_entered = __safeDI_Entered(configuration: ())
	        func __safeDI_middle(__safeDI_entered: __safeDI_Entered<__safeDI_Middle_MockConfiguration>) -> Middle {
	            let memberBuilder = Instantiator<Member> { __safeDI_memberBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, __safeDI_Member_MockConfiguration())) }
	            return Middle.__safeDI_init(memberBuilder: memberBuilder, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
	        }
	        func __safeDI_memberBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_Member_MockConfiguration>) -> Member {
	            let memberBuilder = Instantiator<Member> { __safeDI_memberBuilder(__safeDI_entered: __safeDI_entered) }
	            let middle: Middle = __safeDI_middle(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.isLeftOut ? __safeDI_Middle_MockConfiguration() : __safeDI_entered.configuration.middle))
	            return Member.__safeDI_init(middle: middle, memberBuilder: memberBuilder, state: __safeDI_entered.isLeftOut ? Member.__safeDI_mockDefault_state() : __safeDI_entered.configuration.state, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
	        }
	        let middle: Middle = __safeDI_middle(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.middle))
	        let memberBuilder = Instantiator<Member> { __safeDI_memberBuilder(__safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.memberBuilder)) }
	        return Root(middle: middle, memberBuilder: memberBuilder)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
	}
	#endif
	"""

	private static let memberRebuildingItselfMockText245 = """
	#if DEBUG
	extension Member {
	    @usableFromInline static func __safeDI_publicMockDefault_state() -> State? { State() }

	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            middle: __safeDI_Middle_MockConfiguration = .init(),
	            memberBuilder: __safeDI_Member_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                middle: middle,
	                memberBuilder: memberBuilder
	            )
	        }

	        public var middle: __safeDI_Middle_MockConfiguration { __safeDI_storage.middle }
	        public var memberBuilder: __safeDI_Member_MockConfiguration { __safeDI_storage.memberBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                middle: __safeDI_Middle_MockConfiguration,
	                memberBuilder: __safeDI_Member_MockConfiguration
	            ) {
	                self.middle = middle
	                self.memberBuilder = memberBuilder
	            }

	            let middle: __safeDI_Middle_MockConfiguration
	            let memberBuilder: __safeDI_Member_MockConfiguration
	        }
	    }

	    public static func mock(
	        state: State? = Member.__safeDI_publicMockDefault_state(),
	        memberBuilder: Instantiator<Member>? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Member {
	        Member.__safeDI_mock(state: state, memberBuilder: memberBuilder, safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        state: State? = Member.__safeDI_publicMockDefault_state(),
	        memberBuilder: Instantiator<Member>? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Member {
	        func __safeDI_middle() -> Middle {
	            func __safeDI_memberBuilder() -> Member {
	                let memberBuilder = Instantiator<Member>(__safeDI_memberBuilder)
	                let middle: Middle = __safeDI_middle()
	                return Member.__safeDI_init(middle: middle, memberBuilder: memberBuilder, state: Member.__safeDI_mockDefault_state(), safeDIBuilder: nil)
	            }
	            let memberBuilder = Instantiator<Member>(__safeDI_memberBuilder)
	            return Middle.__safeDI_init(memberBuilder: memberBuilder, safeDIBuilder: safeDIOverrides.middle.safeDIBuilder)
	        }
	        let middle: Middle = __safeDI_middle()
	        func __safeDI_memberBuilder() -> Member {
	            let memberBuilder = if let memberBuilder { memberBuilder } else { Instantiator<Member>(__safeDI_memberBuilder) }
	            func __safeDI_middle() -> Middle {
	                let memberBuilder = Instantiator<Member>(__safeDI_memberBuilder)
	                return Middle.__safeDI_init(memberBuilder: memberBuilder, safeDIBuilder: safeDIOverrides.memberBuilder.middle.safeDIBuilder)
	            }
	            let middle: Middle = __safeDI_middle()
	            return Member.__safeDI_init(middle: middle, memberBuilder: memberBuilder, state: safeDIOverrides.memberBuilder.state, safeDIBuilder: safeDIOverrides.memberBuilder.safeDIBuilder)
	        }
	        let memberBuilder = if let memberBuilder { memberBuilder } else { Instantiator<Member>(__safeDI_memberBuilder) }
	        return Member(middle: middle, memberBuilder: memberBuilder, state: state)
	    }
	}

	extension Member {
	    public enum __safeDI_Member_mock_C49D6CA7D98B737D {}
	}
	#endif

	#if DEBUG
	extension Middle {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            memberBuilder: __safeDI_Member_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                memberBuilder: memberBuilder
	            )
	        }

	        public var memberBuilder: __safeDI_Member_MockConfiguration { __safeDI_storage.memberBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                memberBuilder: __safeDI_Member_MockConfiguration
	            ) {
	                self.memberBuilder = memberBuilder
	            }

	            let memberBuilder: __safeDI_Member_MockConfiguration
	        }
	    }

	    public static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Middle {
	        Middle.__safeDI_mock(safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Middle {
	        func __safeDI_memberBuilder() -> Member {
	            let memberBuilder = Instantiator<Member>(__safeDI_memberBuilder)
	            func __safeDI_middle() -> Middle {
	                let memberBuilder = Instantiator<Member>(__safeDI_memberBuilder)
	                return Middle.__safeDI_init(memberBuilder: memberBuilder, safeDIBuilder: safeDIOverrides.memberBuilder.middle.safeDIBuilder)
	            }
	            let middle: Middle = __safeDI_middle()
	            return Member.__safeDI_init(middle: middle, memberBuilder: memberBuilder, state: safeDIOverrides.memberBuilder.state, safeDIBuilder: safeDIOverrides.memberBuilder.safeDIBuilder)
	        }
	        let memberBuilder = Instantiator<Member>(__safeDI_memberBuilder)
	        return Middle(memberBuilder: memberBuilder)
	    }
	}

	extension Middle {
	    public enum __safeDI_Middle_mock_51799E6AA5E7B634 {}
	}
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            middle: __safeDI_Middle_MockConfiguration = .init(),
	            memberBuilder: __safeDI_Member_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                middle: middle,
	                memberBuilder: memberBuilder
	            )
	        }

	        public var middle: __safeDI_Middle_MockConfiguration { __safeDI_storage.middle }
	        public var memberBuilder: __safeDI_Member_MockConfiguration { __safeDI_storage.memberBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                middle: __safeDI_Middle_MockConfiguration,
	                memberBuilder: __safeDI_Member_MockConfiguration
	            ) {
	                self.middle = middle
	                self.memberBuilder = memberBuilder
	            }

	            let middle: __safeDI_Middle_MockConfiguration
	            let memberBuilder: __safeDI_Member_MockConfiguration
	        }
	    }

	    public static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        func __safeDI_middle() -> Middle {
	            func __safeDI_memberBuilder() -> Member {
	                let memberBuilder = Instantiator<Member>(__safeDI_memberBuilder)
	                let middle: Middle = __safeDI_middle()
	                return Member.__safeDI_init(middle: middle, memberBuilder: memberBuilder, state: Member.__safeDI_mockDefault_state(), safeDIBuilder: nil)
	            }
	            let memberBuilder = Instantiator<Member>(__safeDI_memberBuilder)
	            return Middle.__safeDI_init(memberBuilder: memberBuilder, safeDIBuilder: safeDIOverrides.middle.safeDIBuilder)
	        }
	        let middle: Middle = __safeDI_middle()
	        func __safeDI_memberBuilder() -> Member {
	            let memberBuilder = Instantiator<Member>(__safeDI_memberBuilder)
	            func __safeDI_middle() -> Middle {
	                let memberBuilder = Instantiator<Member>(__safeDI_memberBuilder)
	                return Middle.__safeDI_init(memberBuilder: memberBuilder, safeDIBuilder: safeDIOverrides.memberBuilder.middle.safeDIBuilder)
	            }
	            let middle: Middle = __safeDI_middle()
	            return Member.__safeDI_init(middle: middle, memberBuilder: memberBuilder, state: safeDIOverrides.memberBuilder.state, safeDIBuilder: safeDIOverrides.memberBuilder.safeDIBuilder)
	        }
	        let memberBuilder = Instantiator<Member>(__safeDI_memberBuilder)
	        return Root(middle: middle, memberBuilder: memberBuilder)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
	}
	#endif
	"""
}
