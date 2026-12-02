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

/// Acceptance cells of the lazy and cycle kinds, from the frozen mock writer's value tests: roots that enter a mocked
/// lazy cycle, laid out from node records and written by the mock's walk, compiled, and compared by value
/// (`MockKindsAcceptance`). Which edge of the cycle the walk leaves out (`computeCycleEdges`) follows the order of the
/// types' names, so a cell either fixes the naming that picks one edge or names the cycle's types in every order. Labels
/// never change with the names: every cycle link is `nextBuilder`, so only the order of type names moves.
struct SafeDIToolMockKindsLazyCycleValueTests: ~Copyable {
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
	mutating func mock_buildsWalksValues_whenRootEntersCycleAndLeftOutEdgeLeavesTypeThatBuildsBadge() async throws {
		// `Alpha` sorts first, so the depth-first walk starts there and leaves out `Bravo` → `Alpha`: the edge out of
		// the type that builds `Badge`.
		let fixture = Self.twoTypeCycle(entry: "Alpha", badgeHolder: "Bravo")
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: Self.twoTypeCycleProbes(entry: "Alpha", badgeHolder: "Bravo"), filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenRootEntersCycleAndLeftOutEdgeEntersTypeThatBuildsBadge() async throws {
		// `Alpha` builds `Badge` and sorts first, so the depth-first walk leaves out `Bravo` → `Alpha`: the edge into
		// the type that builds `Badge`.
		let fixture = Self.twoTypeCycle(entry: "Bravo", badgeHolder: "Alpha")
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: Self.twoTypeCycleProbes(entry: "Bravo", badgeHolder: "Alpha"), filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenThreeTypeCycleIsNamedInEveryOrder() async throws {
		for names in Self.permutations(of: ["Alpha", "Bravo", "Charlie"]) {
			let fixture = Self.threeTypeCycle(names: names)
			try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: Self.threeTypeCycleProbes(names: names), filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenRootsTreeAndPromotedTreeCloseLazyCycleAroundRedeclaration() async throws {
		// `Feature` promotes `t1Builder` twice, as the `Instantiator<T1>` its promoted `t3Builder`'s tree receives and as the
		// `T1` it receives itself, so the mock binds both apart (`t1Builder_Instantiator__T1`, `t1Builder_T1`). The laid-out
		// mock binds each under its name, or keeps the walk's body: a binding under the bare label redeclares the one the
		// cycle's function rebinds.
		let fixture = [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>", "@Instantiated let t3Builder: Instantiator<T3>"])
				.replacingOccurrences(of: "@Instantiable(isRoot: true)", with: "@Instantiable(isRoot: true, generateMock: true)"),
			"Feature.swift": seamFixtureType(named: "Feature", isFinalClass: true, declarations: ["@Received let t3Builder: Instantiator<T3>", "@Received let t1Builder: T1"])
				.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(generateMock: true)"),
			"T3.swift": seamFixtureType(named: "T3", isFinalClass: true, declarations: ["@Instantiated let t0Builder: Instantiator<T0>", "@Received let t1Builder: Instantiator<T1>"]),
			"T0.swift": seamFixtureType(named: "T0", isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>", "@Instantiated let t3Builder: Instantiator<T3>"]),
			"T1.swift": seamFixtureType(named: "T1", isFinalClass: true, declarations: []),
		]
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: [
			DifferentialValueProbe("{ let t1 = T1(); return Feature.mock(safeDIOverrides: .init(t1Builder_T1: { t1 })).t1Builder === t1 }()"),
			DifferentialValueProbe("{ let t1 = T1(); return Feature.mock(safeDIOverrides: .init(t1Builder_Instantiator__T1: { t1 })).t3Builder.instantiate().t1Builder.instantiate() === t1 }()"),
			DifferentialValueProbe("{ let t1 = T1(); return Feature.mock(safeDIOverrides: .init(t1Builder_Instantiator__T1: { t1 })).t3Builder.instantiate().t0Builder.instantiate().t3Builder.instantiate().t1Builder.instantiate() === t1 }()"),
			DifferentialValueProbe("{ let t1 = T1(); return Root.mock(safeDIOverrides: .init(t1Builder: { t1 })).t3Builder.instantiate().t1Builder.instantiate() === t1 }()"),
		], filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenReceiverIsReachedOnlyThroughSecondCycleClosedInsideFirst() async throws {
		// `W` and `U` build each other lazily, and `U` and `P` do too, so `P` closes the second cycle inside the first.
		// Each builder function of the laid-out mock takes the nearest configuration of `W` and `U`; every place reads
		// the override the walk's place reads, and `V` beneath `P` is handed `P`'s `l`.
		let fixture = [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let l: L", "@Instantiated let wBuilder: Instantiator<W>"])
				.replacingOccurrences(of: "@Instantiable(isRoot: true)", with: "@Instantiable(isRoot: true, generateMock: true)"),
			"W.swift": seamFixtureType(named: "W", isFinalClass: true, declarations: ["@Instantiated let uBuilder: Instantiator<U>", "@Instantiated let vBuilder: Instantiator<V>"]),
			"U.swift": seamFixtureType(named: "U", isFinalClass: true, declarations: ["@Instantiated let pBuilder: Instantiator<P>", "@Instantiated let wBuilder: Instantiator<W>"]),
			"P.swift": seamFixtureType(named: "P", isFinalClass: true, declarations: ["@Instantiated let l: L", "@Instantiated let uBuilder: Instantiator<U>"]),
			"V.swift": seamFixtureType(named: "V", isFinalClass: true, declarations: ["@Received let l: L"]),
			"L.swift": seamFixtureType(named: "L", isFinalClass: true, declarations: []),
		]
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: [
			DifferentialValueProbe("{ let l = L(); return Root.mock(safeDIOverrides: .init(l: { l })).wBuilder.instantiate().vBuilder.instantiate().l === l }()"),
			DifferentialValueProbe("{ let v = V(l: L()); return Root.mock(safeDIOverrides: .init(wBuilder: .init(vBuilder: { _ in v }))).wBuilder.instantiate().vBuilder.instantiate() === v }()"),
			DifferentialValueProbe("{ let v = V(l: L()); return Root.mock(safeDIOverrides: .init(wBuilder: .init(vBuilder: { _ in v }))).wBuilder.instantiate().uBuilder.instantiate().wBuilder.instantiate().vBuilder.instantiate() === v }()"),
			DifferentialValueProbe("{ let v = V(l: L()); return Root.mock(safeDIOverrides: .init(wBuilder: .init(vBuilder: { _ in v }))).wBuilder.instantiate().uBuilder.instantiate().pBuilder.instantiate().uBuilder.instantiate().wBuilder.instantiate().vBuilder.instantiate() === v }()"),
			DifferentialValueProbe("{ let p = Root.mock().wBuilder.instantiate().uBuilder.instantiate().pBuilder.instantiate(); return p.uBuilder.instantiate().wBuilder.instantiate().vBuilder.instantiate().l === p.l }()"),
			DifferentialValueProbe("{ let l = L(); return Root.mock(safeDIOverrides: .init(l: { l })).wBuilder.instantiate().uBuilder.instantiate().wBuilder.instantiate().vBuilder.instantiate().l === l }()"),
		], filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenCycleClosingCallPassesValueMockTakesUnderNameApartFromItsLabel() async throws {
		// No type builds `Mark`, so `Hub.mock()` takes it, and `Hub`, between `screenBuilder` and the `screenBuilder` that
		// closes the cycle on it, declares `mark` again, so the cycle's function takes `mark`. The mock names its own parameter
		// apart from the function's (`mark_Mark`), which the call that closes the cycle reads inside that function.
		let fixture = [
			"Hub.swift": seamFixtureType(named: "Hub", isFinalClass: true, declarations: ["@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let mark: Mark"])
				.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(generateMock: true)"),
			"Screen.swift": seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Instantiated let hubBuilder: Instantiator<Hub>", "@Received let mark: Mark"]),
			"Mark.swift": """
			public final class Mark {
			    public init() {}
			}
			""",
		]
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: fixture, probes: [
			DifferentialValueProbe("{ let mark = Mark(); return Hub.mock(mark_Mark: mark).screenBuilder.instantiate().mark === mark }()"),
			DifferentialValueProbe("{ let mark = Mark(); return Hub.mock(mark_Mark: mark).screenBuilder.instantiate().hubBuilder.instantiate().mark === mark }()"),
			DifferentialValueProbe("{ let mark = Mark(); return Hub.mock(mark_Mark: mark).screenBuilder.instantiate().hubBuilder.instantiate().screenBuilder.instantiate().mark === mark }()"),
		], filesToDelete: &filesToDelete)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesInWalksCreationOrder_whenTwinsOfCycleMemberReadValueAnsweredByLazyWrapperAndByValue(hubDeclaresMarkFirst: Bool) async throws {
		// `T` beneath `Hub` reads `mark` from `Hub`'s `LazilyInstantiated<Mark>`, and `T` beneath `C` reads `C`'s own `Mark`:
		// twins of one declaration whose one read is answered by a lazy wrapper's instance and by a value. Each `T` reads its
		// own place's `Mark`, `Mark` is created when its reader is built, after the `Sibling` built before it, and `Hub`'s
		// `Mark` is created only on a path that reads it.
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: Self.twinsOfLazyAndValueRead(hubDeclaresMarkFirst: hubDeclaresMarkFirst), probes: (0..<6).map { seed in
			DifferentialValueProbe("walks(seed: \(seed), depth: 6)")
		} + [
			DifferentialValueProbe("{ creationLog.entries = []; let hub = Hub.mock(); let c = hub.cBuilder.instantiate(); let t = c.tBuilder.instantiate(); return [t.reader.mark === c.mark ? \"same\" : \"apart\"] + creationLog.entries }()"),
			DifferentialValueProbe("{ creationLog.entries = []; let hub = Hub.mock(); let t = hub.tBuilder.instantiate(); let c = t.cBuilder.instantiate(); let inner = c.tBuilder.instantiate(); return [t.reader.mark === hub.mark.instance ? \"same\" : \"apart\", inner.reader.mark === c.mark ? \"same\" : \"apart\"] + creationLog.entries }()"),
		], judgesTextByValues: true, filesToDelete: &filesToDelete)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_runsOverridesWhereWalkRunsThem_whenTwinsOfCycleMemberReadValueAnsweredByLazyWrapperAndByValue(hubDeclaresMarkFirst: Bool) async throws {
		// An override of each `Mark`, and of the reader and sibling around it, logs when it runs: each runs at the same point
		// among the creations around it as in the walk, on a path through `Hub`'s lazy `Mark` and through `C`'s own.
		let overrides = """
		.init(mark: { creationLog.entries.append("Hub.mark override"); return Mark() }, \
		tBuilder: .init(sibling: { creationLog.entries.append("tBuilder.sibling override"); return Sibling() }, reader: { mark in creationLog.entries.append("tBuilder.reader override \\(mark.id)"); return MarkReader(mark: mark) }), \
		cBuilder: .init(mark: { creationLog.entries.append("cBuilder.mark override"); return Mark() }, tBuilder: .init(reader: { mark in creationLog.entries.append("cBuilder.tBuilder.reader override \\(mark.id)"); return MarkReader(mark: mark) })), \
		t: .init(reader: { mark in creationLog.entries.append("t.reader override \\(mark.id)"); return MarkReader(mark: mark) }))
		"""
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: Self.twinsOfLazyAndValueRead(hubDeclaresMarkFirst: hubDeclaresMarkFirst), probes: [
			DifferentialValueProbe("{ creationLog.entries = []; creationLog.nextMark = 0; let hub = Hub.mock(safeDIOverrides: \(overrides)); let t = hub.tBuilder.instantiate(); let c = t.cBuilder.instantiate(); let inner = c.tBuilder.instantiate(); return [t.reader.mark === hub.mark.instance ? \"same\" : \"apart\", inner.reader.mark === c.mark ? \"same\" : \"apart\"] + creationLog.entries }()"),
			DifferentialValueProbe("{ creationLog.entries = []; creationLog.nextMark = 0; let hub = Hub.mock(safeDIOverrides: \(overrides)); let c = hub.cBuilder.instantiate(); let t = c.tBuilder.instantiate(); let inner = t.cBuilder.instantiate().tBuilder.instantiate(); return [t.reader.mark === c.mark ? \"same\" : \"apart\", inner.reader.mark.id == t.reader.mark.id ? \"same id\" : \"other id\"] + creationLog.entries }()"),
		], judgesTextByValues: true, filesToDelete: &filesToDelete)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootFromNodeRecords_whenTwinsOfCycleMemberReadValueAnsweredByLazyWrapperAndByValue(hubDeclaresMarkFirst: Bool) async throws {
		let (reportStream, reportContinuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		_ = try await NodeRecordsChecks.$judgesMockTextByValues.withValue(true) {
			try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
				try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { reportContinuation.yield($0) }) {
					try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.twinsOfLazyAndValueRead(hubDeclaresMarkFirst: hubDeclaresMarkFirst), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
				}
			}
		}
		reportContinuation.finish()
		var mockRootReports = [NodeRecordsReport]()
		for await report in reportStream where report.isMockRoot {
			mockRootReports.append(report)
		}

		// The call beneath `C` closes the cycle on the `T` above it, whose function takes `mark` as a parameter, rather than
		// keeping a twin whose one read is answered apart.
		#expect(mockRootReports.map(\.refusal) == [nil], "\(mockRootReports.map { "\($0.root) \($0.refusal ?? "") \($0.everyRefusal)" })")
		#expect(mockRootReports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A cycle `T` → `C` → `T` beneath `Hub`, whose `T` receives `mark` through its `MarkReader`: beneath `Hub` from `Hub`'s
	/// `LazilyInstantiated<Mark>`, beneath `C` from `C`'s `Mark`. Every `Mark` and `Sibling` logs its creation, and
	/// `walks(seed:depth:)` walks a mock's values along a path the seed draws.
	private static func twinsOfLazyAndValueRead(hubDeclaresMarkFirst: Bool) -> [String: String] {
		let hubProperties = [
			("tBuilder", "Instantiator<T>"),
			("cBuilder", "Instantiator<C>"),
			("mark", "LazilyInstantiated<Mark>"),
			("t", "T"),
		]
		let ordered = hubDeclaresMarkFirst ? [hubProperties[2], hubProperties[0], hubProperties[1], hubProperties[3]] : hubProperties
		let parameters = ordered.map { "\($0.0): \($0.1)" }.joined(separator: ", ")
		let assignments = ordered.map { "        self.\($0.0) = \($0.0)" }.joined(separator: "\n")
		let declarations = ordered.map { "    @Instantiated public let \($0.0): \($0.1)" }.joined(separator: "\n")
		return [
			"Types.swift": """
			public final class CreationLog: @unchecked Sendable {
			    public init() {}
			    public var entries = [String]()
			    public var nextMark = 0
			}
			public let creationLog = CreationLog()

			@Instantiable
			public final class Mark: Instantiable {
			    public init() {
			        creationLog.nextMark += 1
			        id = creationLog.nextMark
			        creationLog.entries.append("Mark \\(id)")
			    }
			    public let id: Int
			}

			@Instantiable
			public final class Sibling: Instantiable {
			    public init() {
			        creationLog.entries.append("Sibling")
			    }
			}

			@Instantiable
			public final class MarkReader: Instantiable {
			    public init(mark: Mark) { self.mark = mark }
			    @Received public let mark: Mark
			}

			@Instantiable
			public final class T: Instantiable {
			    public init(sibling: Sibling, reader: MarkReader, cBuilder: Instantiator<C>) {
			        self.sibling = sibling
			        self.reader = reader
			        self.cBuilder = cBuilder
			    }
			    @Instantiated public let sibling: Sibling
			    @Instantiated public let reader: MarkReader
			    @Instantiated public let cBuilder: Instantiator<C>
			}

			@Instantiable
			public final class C: Instantiable {
			    public init(mark: Mark, tBuilder: Instantiator<T>) {
			        self.mark = mark
			        self.tBuilder = tBuilder
			    }
			    @Instantiated public let mark: Mark
			    @Instantiated public let tBuilder: Instantiator<T>
			}

			@Instantiable(generateMock: true)
			public final class Hub: Instantiable {
			    public init(\(parameters)) {
			\(assignments)
			    }
			\(declarations)
			}
			""",
			"Walks.swift": """
			struct WalkGenerator {
			    var state: UInt64
			    mutating func next(_ bound: Int) -> Int {
			        state = state &* 6364136223846793005 &+ 1442695040888963407
			        return Int((state >> 33) % UInt64(bound))
			    }
			}

			func walk(_ value: Hub, _ depth: Int, _ generator: inout WalkGenerator) {
			    switch generator.next(4) {
			    case 0: creationLog.entries.append("-> tBuilder"); walk(value.tBuilder.instantiate(), depth - 1, &generator)
			    case 1: creationLog.entries.append("-> cBuilder"); walk(value.cBuilder.instantiate(), depth - 1, &generator)
			    case 2: creationLog.entries.append("-> t"); walk(value.t, depth - 1, &generator)
			    default: creationLog.entries.append("hub.mark \\(value.mark.instance.id)")
			    }
			}

			func walk(_ value: T, _ depth: Int, _ generator: inout WalkGenerator) {
			    creationLog.entries.append("T.reader.mark \\(value.reader.mark.id)")
			    guard depth > 0 else { return }
			    creationLog.entries.append("-> cBuilder"); walk(value.cBuilder.instantiate(), depth - 1, &generator)
			}

			func walk(_ value: C, _ depth: Int, _ generator: inout WalkGenerator) {
			    creationLog.entries.append("C.mark \\(value.mark.id)")
			    guard depth > 0 else { return }
			    creationLog.entries.append("-> tBuilder"); walk(value.tBuilder.instantiate(), depth - 1, &generator)
			}

			#if DEBUG
			func walks(seed: Int, depth: Int) -> [String] {
			    creationLog.entries = []
			    creationLog.nextMark = 0
			    var generator = WalkGenerator(state: UInt64(seed) &* 0x9E37_79B9_7F4A_7C15 &+ 1)
			    walk(Hub.mock(), depth, &generator)
			    return creationLog.entries
			}
			#endif
			""",
		]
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
	    public init(title: String = "default") {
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
			"Badge.swift": badge,
			"Root.swift": root(entry: entry),
			"\(entry).swift": link(entry, next: badgeHolder, buildsBadge: false),
			"\(badgeHolder).swift": link(badgeHolder, next: entry, buildsBadge: true),
		]
	}

	private static func twoTypeCycleProbes(entry: String, badgeHolder: String) -> [DifferentialValueProbe] {
		[
			DifferentialValueProbe("Root.mock().entryBuilder.instantiate().nextBuilder.instantiate().badge.title"),
			DifferentialValueProbe("Root.mock().entryBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate().badge.title"),
			DifferentialValueProbe("\(badgeHolder).mock(safeDIOverrides: .init(badge: .init(title: \"holder\"))).nextBuilder.instantiate().nextBuilder.instantiate().badge.title"),
			DifferentialValueProbe("\(entry).mock(safeDIOverrides: .init(nextBuilder: .init(badge: .init(title: \"entry\")))).nextBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate().badge.title"),
		]
	}

	/// `Root` → `names[0]` → `names[1]` → `names[2]` → `names[0]` through `Instantiator`s, with `names[1]` building
	/// `Badge`. The roles never move: only which name each role has.
	private static func threeTypeCycle(names: [String]) -> [String: String] {
		[
			"Badge.swift": badge,
			"Root.swift": root(entry: names[0]),
			"\(names[0]).swift": link(names[0], next: names[1], buildsBadge: false),
			"\(names[1]).swift": link(names[1], next: names[2], buildsBadge: true),
			"\(names[2]).swift": link(names[2], next: names[0], buildsBadge: false),
		]
	}

	private static func threeTypeCycleProbes(names: [String]) -> [DifferentialValueProbe] {
		[
			DifferentialValueProbe("Root.mock().entryBuilder.instantiate().nextBuilder.instantiate().badge.title"),
			DifferentialValueProbe("Root.mock().entryBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate().badge.title"),
			DifferentialValueProbe("\(names[1]).mock(safeDIOverrides: .init(badge: .init(title: \"holder\"))).nextBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate().badge.title"),
			DifferentialValueProbe("\(names[0]).mock(safeDIOverrides: .init(nextBuilder: .init(badge: .init(title: \"entry\")))).nextBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate().nextBuilder.instantiate().badge.title"),
		]
	}
}
