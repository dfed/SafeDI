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
	private static func countProbe(_ expression: String) -> DifferentialValueProbe {
		DifferentialValueProbe(name: "defaults evaluated by \(expression)", expression: "{ let before = DefaultCount.value; _ = \(expression); return DefaultCount.value - before }()")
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
}
