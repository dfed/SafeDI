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
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Which mock worlds take rows where the mocks call their types' homes (`MockWorldsSharing.worldsLaidOut`): a world whose
/// root is one call of its own type's home takes none.
struct SafeDIToolMockWorldsLayoutTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests of the loop over generated relations

	/// What is true of the loop, over small relations of the kind it runs on: each world gives rows to the types of other
	/// worlds, and a candidate has its own home where the worlds laid out give its type exactly one row (`MockHomes`
	/// keeps a home only for a type with one row). From the must-lay-out worlds alone, (2) every candidate left out has its
	/// own home under the final set, and (3) the final set is the same for every order of the worlds; and every world is
	/// walked once. Property (1), that the final set holds the least final set from any start that holds the must-lay-out
	/// worlds, is true only for the starts the loop itself passes through (`starts_thatTheLoopPassesThrough…`): from an
	/// arbitrary larger start, a world laid out early can give a candidate whose rows are otherwise refused its only home
	/// row, and that candidate is then left out.
	@Test
	func worldsLaidOut_leavesOutOnlyHomedCandidatesAndFollowsNoOrder_whenRelationsAreGenerated() {
		var generator = SplitMix(seed: 20_261_129)
		for _ in 0..<500 {
			let relation = Relation(using: &generator)
			let (laidOut, walked) = relation.laidOut(startingFrom: relation.mustLayOut, order: Array(relation.worlds))
			for world in relation.worlds where !laidOut[world] {
				#expect(relation.isCandidate[world])
				#expect(relation.hasOwnHome(world, under: laidOut), "\(relation): \(world) is left out with no home")
			}
			#expect(walked.sorted() == relation.worlds.filter { laidOut[$0] }, "\(relation): each world laid out is walked once")
			for _ in 0..<6 {
				var order = Array(relation.worlds)
				order.shuffle(using: &generator)
				#expect(relation.laidOut(startingFrom: relation.mustLayOut, order: order).laidOut == laidOut, "\(relation) in order \(order)")
			}
		}
	}

	/// Property (1) over the starts the loop passes through from the must-lay-out worlds: each round's set leads to the
	/// least final set.
	@Test
	func worldsLaidOut_endsAtLeastFinalSet_whenStartingFromEachSetTheLoopPassesThrough() {
		var generator = SplitMix(seed: 1_544)
		for _ in 0..<500 {
			let relation = Relation(using: &generator)
			let least = relation.laidOut(startingFrom: relation.mustLayOut, order: Array(relation.worlds)).laidOut
			var start = relation.mustLayOut
			for world in relation.worlds where !relation.isCandidate[world] {
				start[world] = true
			}
			while true {
				let final = relation.laidOut(startingFrom: start, order: Array(relation.worlds)).laidOut
				#expect(final == least, "\(relation) from \(start)")
				let next = relation.worlds.map { start[$0] || !relation.hasOwnHome($0, under: start) }
				guard next != start else { break }
				start = next
			}
		}
	}

	// MARK: Tests through the pipeline

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesWorldOutOfRows_whenRootIsOneCallOfOwnHome() async throws {
		let (output, report) = try await layout(of: Self.homedFeatureFixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: ["Feature"], rounds: [["AlphaRoot", "BetaRoot", "Screen"]], differences: []))
		let everyWorld = try await layout(of: Self.homedFeatureFixture, laysOutEveryWorld: true).output
		#expect(output.mockFiles == everyWorld.mockFiles)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutWorldInLaterRound_whenCandidatesHomeCapturesValue() async throws {
		let (output, report) = try await layout(of: Self.sixRootFixture(names: Self.sixRootRoles))
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: ["Alpha", "Delta", "Gamma"], rounds: [["RootOne", "RootTwo"], ["Beta"]], differences: []))
		let everyWorld = try await layout(of: Self.sixRootFixture(names: Self.sixRootRoles), laysOutEveryWorld: true).output
		#expect(output.mockFiles == everyWorld.mockFiles)
	}

	/// Twenty orders of the six mocked types, given by renaming them, give the same mocks once the names are put back.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_generatesSameMocks_whenSixMockedTypesAreOrderedOtherwise() async throws {
		let reference = try await layout(of: Self.sixRootFixture(names: Self.sixRootRoles)).output.mockFiles
		var generator = SplitMix(seed: 2_793)
		let names = ["Qa", "Qb", "Qc", "Qd", "Qe", "Qf"]
		for _ in 0..<20 {
			var order = names
			order.shuffle(using: &generator)
			let roleByName = Dictionary(uniqueKeysWithValues: zip(order, Self.sixRootRoles))
			let files = try await layout(of: Self.sixRootFixture(names: order), skipsCompileVerification: true).output.mockFiles
			var renamed = [String: String]()
			for (file, content) in files {
				renamed[Self.renaming(file, by: roleByName)] = Self.renaming(content, by: roleByName)
			}
			#expect(renamed == reference, "Order \(order)")
		}
	}

	/// The worlds walked for rows: every root that is no one call of its own home, never a homed one.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_walksOnlyWorldsWithoutOwnHome_whenRootsOrChainsGrow() async throws {
		var counts = [Int]()
		for rootCount in [2, 4, 8] {
			try await counts.append(worldsWalked(in: Self.rootsFixture(rootCount: rootCount)))
		}
		for linkCount in [4, 8, 16] {
			try await counts.append(worldsWalked(in: Self.chainFixture(linkCount: linkCount)))
		}
		#expect(counts == [2, 4, 8, 1, 1, 1])
	}

	/// A module that writes no home, as a life-like one measured with layout, sharing and homes on does: its one type built
	/// beneath the roots is built inside a `@Sendable` function, so its configuration takes the `Sendable` form and its root
	/// is no candidate (`MockLowering.mayBeOneCallOfOwnHome(_:of:names:sendableConfigurationTypeNames:)`); every world is
	/// laid out in one round and walked once, as the pre-pass walked them before any world was left out.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_walksEveryWorldOnceInOneRound_whenModuleWritesNoHome() async throws {
		let fixture = Self.rootsFixture(rootCount: 4, featureType: "SendableInstantiator<Feature>")
		let (output, report) = try await layout(of: fixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: [], rounds: [["Feature", "Root0", "Root1", "Root2", "Root3"]], differences: []))
		#expect(!output.mockFiles.values.contains { $0.contains("__safeDI_mockBuilder") })
		#expect(try await worldsWalked(in: fixture) == 5)
	}

	/// The world laid out in the second round calls a variant a world of the first round calls once, which a shared graph of
	/// the worlds laid out would no longer call once; no home of the first round's moves.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsFirstRoundsHomes_whenLaterWorldCallsVariantFirstRoundCalledOnce() async throws {
		let fixture = Self.laterWorldFixture(featureType: "Feature")
		let (output, report) = try await layout(of: fixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: ["Feature"], rounds: [["Root"], ["Panel"]], differences: []))
		let everyWorld = try await layout(of: fixture, laysOutEveryWorld: true).output
		#expect(output.mockFiles == everyWorld.mockFiles)
	}

	/// The world laid out in the second round builds the first round's variant inside a `@Sendable` function: another
	/// variant, since a variant's family is part of its key, so no mark of the first round's moves, nor any home. That
	/// variant's type takes the `Sendable` form of configuration, so its own root is no candidate and is laid out first.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsFirstRoundsHomes_whenLaterWorldBuildsVariantInSendableFunction() async throws {
		let fixture = Self.laterWorldFixture(featureType: "SendableInstantiator<Feature>")
		let (output, report) = try await layout(of: fixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: [], rounds: [["Feature", "Root"], ["Panel"]], differences: []))
		let everyWorld = try await layout(of: fixture, laysOutEveryWorld: true).output
		#expect(output.mockFiles == everyWorld.mockFiles)
	}

	/// The rows the rows observer makes again once the roots are lowered are made from the worlds the pre-pass laid out, as
	/// the pre-pass's are: `Alpha`'s world, left out and first in world order, would otherwise meet `Xylo`'s row first and
	/// number the rows otherwise.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesRowsAfterLoweringFromWorldsLaidOut_whenWorldIsLeftOutOfRows() async throws {
		let (stream, continuation) = AsyncStream.makeStream(of: MockWorldsRowsReport.self)
		let (_, layoutReport) = try await MockWorldsRowsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await layout(of: Self.leftOutWorldFirstFixture, skipsCompileVerification: true)
		}
		continuation.finish()
		var differences = [String]()
		var reportCount = 0
		for await report in stream {
			differences += report.differences
			reportCount += 1
		}
		#expect(layoutReport.worldsLeftOut == ["Alpha"])
		#expect(reportCount > 0)
		#expect(differences == [])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The module's mocks and its layout report, with homes written, mock roots laid out from records and sharing on.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func layout(of fixture: [String], laysOutEveryWorld: Bool = false, skipsCompileVerification: Bool = false) async throws -> (output: TestOutput, report: MockWorldsLayoutReport) {
		let (stream, continuation) = AsyncStream.makeStream(of: MockWorldsLayoutReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
					try await MockWorldsLayoutObservation.$laysOutEveryWorld.withValue(laysOutEveryWorld) {
						try await MockWorldsLayoutObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
							try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade, skipCompileVerification: skipsCompileVerification)
						}
					}
				}
			}
		}
		continuation.finish()
		var reports = [MockWorldsLayoutReport]()
		for await report in stream {
			reports.append(report)
		}
		let report = try #require(reports.first)
		#expect(reports.allSatisfy { $0 == report }, "Every generation of the module lays its worlds out alike")
		return (output, report)
	}

	/// The worlds the module's mock generation walks for rows (`GenerationWork.Step.walkingMockWorldsForRows`) in one
	/// generation of `fixture`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func worldsWalked(in fixture: [String]) async throws -> Int {
		try await work(of: .walkingMockWorldsForRows, in: fixture)
	}

	/// The work the module's mock generation counts in `step` in one generation of `fixture`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func work(of step: GenerationWork.Step, in fixture: [String]) async throws -> Int {
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			_ = try await layout(of: fixture, skipsCompileVerification: true)
		}
		continuation.finish()
		var count = 0
		for await counted in stream where counted.step == step {
			count += counted.elementCount
		}
		return count
	}

	/// `Root` builds a `Page` that builds `Yarn` and then a homed `Alpha`, which builds a `Cog` that builds `Xylo`.
	private static let leftOutWorldFirstFixture = [
		"""
		@Instantiable(generateMock: true)
		public struct Root: Instantiable {
		    public init(page: Page) {
		        self.page = page
		    }

		    @Instantiated let page: Page
		}
		""",
		"""
		@Instantiable
		public struct Page: Instantiable {
		    public init(yarn: Yarn, alpha: Alpha) {
		        self.yarn = yarn
		        self.alpha = alpha
		    }

		    @Instantiated let yarn: Yarn
		    @Instantiated let alpha: Alpha
		}
		""",
		"""
		@Instantiable(generateMock: true)
		public struct Alpha: Instantiable {
		    public init(cog: Cog) {
		        self.cog = cog
		    }

		    @Instantiated let cog: Cog
		}
		""",
		"""
		@Instantiable
		public struct Cog: Instantiable {
		    public init(xylo: Xylo) {
		        self.xylo = xylo
		    }

		    @Instantiated let xylo: Xylo
		}
		""",
		"""
		@Instantiable
		public struct Xylo: Instantiable {
		    public init() {}
		}
		""",
		"""
		@Instantiable
		public struct Yarn: Instantiable {
		    public init() {}
		}
		""",
	]

	private static let homedFeatureFixture = [
		"""
		@Instantiable(generateMock: true)
		public struct AlphaRoot: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated let screen: Screen
		}
		""",
		"""
		@Instantiable(generateMock: true)
		public struct BetaRoot: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated let screen: Screen
		}
		""",
		"""
		@Instantiable(generateMock: true)
		public struct Screen: Instantiable {
		    public init(feature: Feature, mark: Mark) {
		        self.feature = feature
		        self.mark = mark
		    }

		    @Instantiated let feature: Feature
		    @Instantiated let mark: Mark
		}
		""",
		"""
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(mark: Mark) {
		        self.mark = mark
		    }

		    @Instantiated let mark: Mark
		}
		""",
		"""
		@Instantiable
		public struct Mark: Instantiable {
		    public init() {}
		}
		""",
	]

	/// The roles of the six mocked types of `sixRootFixture(names:)`, in the order its names are given.
	private static let sixRootRoles = ["RootOne", "RootTwo", "Alpha", "Beta", "Gamma", "Delta"]

	/// Two roots, each building a `Hub` that builds `Alpha` and `Beta`; `Alpha` builds `Gamma`, and `Beta`, which receives
	/// the roots' `Token`, builds `Delta`, so `Beta`'s home captures the token and its world is laid out in the second
	/// round. The six mocked types are named `names`, in the order of `sixRootRoles`.
	private static func sixRootFixture(names: [String]) -> [String] {
		let rootOne = names[0], rootTwo = names[1], alpha = names[2], beta = names[3], gamma = names[4], delta = names[5]
		var fixture = [rootOne, rootTwo].map { root in
			"""
			@Instantiable(generateMock: true)
			public struct \(root): Instantiable {
			    public init(token: Token, hub: Hub) {
			        self.token = token
			        self.hub = hub
			    }

			    @Instantiated let token: Token
			    @Instantiated let hub: Hub
			}
			"""
		}
		fixture += [
			"""
			@Instantiable
			public struct Hub: Instantiable {
			    public init(first: \(alpha), second: \(beta)) {
			        self.first = first
			        self.second = second
			    }

			    @Instantiated let first: \(alpha)
			    @Instantiated let second: \(beta)
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct \(alpha): Instantiable {
			    public init(third: \(gamma)) {
			        self.third = third
			    }

			    @Instantiated let third: \(gamma)
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct \(beta): Instantiable {
			    public init(token: Token, fourth: \(delta)) {
			        self.token = token
			        self.fourth = fourth
			    }

			    @Received let token: Token
			    @Instantiated let fourth: \(delta)
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct \(gamma): Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct \(delta): Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public struct Leaf: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public struct Token: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
		return fixture
	}

	/// `rootCount` roots, each building a `Screen` that builds a `Feature` as `featureType`: homed where it is built by value.
	private static func rootsFixture(rootCount: Int, featureType: String = "Feature") -> [String] {
		var fixture = (0..<rootCount).map { index in
			"""
			@Instantiable(generateMock: true)
			public struct Root\(index): Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}
			"""
		}
		fixture += [
			"""
			@Instantiable
			public struct Screen: Instantiable {
			    public init(feature: \(featureType)) {
			        self.feature = feature
			    }

			    @Instantiated let feature: \(featureType)
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct Feature: Instantiable, Sendable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public struct Leaf: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
		return fixture
	}

	/// One root building a `Screen` over a chain of `linkCount` mocked types, each building the next.
	private static func chainFixture(linkCount: Int) -> [String] {
		var fixture = [
			"""
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}
			""",
			"""
			@Instantiable
			public struct Screen: Instantiable {
			    public init(link0: Link0) {
			        self.link0 = link0
			    }

			    @Instantiated let link0: Link0
			}
			""",
		]
		for link in 0..<linkCount {
			let isLast = link + 1 == linkCount
			let dependency = isLast ? "leaf: Leaf" : "link\(link + 1): Link\(link + 1)"
			let label = String(dependency.prefix { $0 != ":" })
			fixture.append("""
			@Instantiable(generateMock: true)
			public struct Link\(link): Instantiable {
			    public init(\(dependency)) {
			        self.\(label) = \(label)
			    }

			    @Instantiated let \(dependency)
			}
			""")
		}
		fixture.append("""
		@Instantiable
		public struct Leaf: Instantiable {
		    public init() {}
		}
		""")
		return fixture
	}

	/// A root building a `Screen` that builds a homed `Feature`, and a `Panel` whose home captures the root's `Token`, laid
	/// out in the second round, which builds a `Holder` that builds a `Feature` again as `featureType`.
	private static func laterWorldFixture(featureType: String) -> [String] {
		[
			"""
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(token: Token, screen: Screen) {
			        self.token = token
			        self.screen = screen
			    }

			    @Instantiated let token: Token
			    @Instantiated let screen: Screen
			}
			""",
			"""
			@Instantiable
			public struct Screen: Instantiable {
			    public init(feature: Feature, panel: Panel) {
			        self.feature = feature
			        self.panel = panel
			    }

			    @Instantiated let feature: Feature
			    @Instantiated let panel: Panel
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct Feature: Instantiable, Sendable {
			    public init(mark: Mark) {
			        self.mark = mark
			    }

			    @Instantiated let mark: Mark
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct Panel: Instantiable {
			    public init(token: Token, holder: Holder) {
			        self.token = token
			        self.holder = holder
			    }

			    @Received let token: Token
			    @Instantiated let holder: Holder
			}
			""",
			"""
			@Instantiable
			public struct Holder: Instantiable {
			    public init(feature: \(featureType)) {
			        self.feature = feature
			    }

			    @Instantiated let feature: \(featureType)
			}
			""",
			"""
			@Instantiable
			public struct Mark: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public struct Token: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
	}

	/// `text` with each whole word `roleByName` names replaced by its role.
	private static func renaming(_ text: String, by roleByName: [String: String]) -> String {
		var renamed = text
		for (name, role) in roleByName {
			renamed = renamed.replacingOccurrences(of: "\\b\(name)\\b", with: "§\(role)§", options: .regularExpression)
		}
		return renamed.replacingOccurrences(of: "§", with: "")
	}
}

/// A relation the loop runs on: worlds, which must be laid out or are candidates, and the rows of each candidate's type
/// each world gives. A candidate's own world gives its type none, as no world builds its own root again beneath its top.
private struct Relation: CustomStringConvertible {
	let mustLayOut: [Bool]
	let isCandidate: [Bool]
	/// By world, the number of rows it gives each world's type.
	let rowsGiven: [[Int]]

	init(using generator: inout SplitMix) {
		let count = Int.random(in: 2...7, using: &generator)
		var mustLayOut = [Bool]()
		var isCandidate = [Bool]()
		for _ in 0..<count {
			let isMust = Int.random(in: 0..<3, using: &generator) == 0
			mustLayOut.append(isMust)
			isCandidate.append(!isMust)
		}
		self.mustLayOut = mustLayOut
		self.isCandidate = isCandidate
		rowsGiven = (0..<count).map { giver in
			(0..<count).map { type in
				giver == type ? 0 : [0, 0, 1, 1, 2].randomElement(using: &generator) ?? 0
			}
		}
	}

	var worlds: Range<Int> {
		0..<mustLayOut.count
	}

	func hasOwnHome(_ world: Int, under laidOut: [Bool]) -> Bool {
		worlds.filter { laidOut[$0] }.reduce(0) { $0 + rowsGiven[$1][world] } == 1
	}

	/// The loop's result from `start`, its worlds handed to it in `order`, and the worlds it walked, in `order`'s terms
	/// mapped back.
	func laidOut(startingFrom start: [Bool], order: [Int]) -> (laidOut: [Bool], walked: [Int]) {
		var walked = [Int]()
		let isLaidOut = MockWorldsSharing.worldsLaidOut(
			startingFrom: order.map { start[$0] },
			isCandidate: order.map { isCandidate[$0] },
			state: &walked,
			adding: { walked, added in walked += added.map { order[$0] } },
			ownHomes: { walked, leftOut in
				var laidOut = [Bool](repeating: false, count: order.count)
				for world in walked {
					laidOut[world] = true
				}
				return leftOut.map { hasOwnHome(order[$0], under: laidOut) }
			},
		)
		var result = [Bool](repeating: false, count: order.count)
		for (position, world) in order.enumerated() {
			result[world] = isLaidOut[position]
		}
		return (result, walked)
	}

	var description: String {
		"must \(mustLayOut), rows \(rowsGiven)"
	}
}

/// A seeded generator, so a failing relation is found again.
private struct SplitMix: RandomNumberGenerator {
	var state: UInt64

	init(seed: UInt64) {
		state = seed
	}

	mutating func next() -> UInt64 {
		state &+= 0x9E3779B97F4A7C15
		var value = state
		value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
		value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
		return value ^ (value >> 31)
	}
}
