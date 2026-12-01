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
	func worldsLaidOut_leavesOutOnlyHomedCandidatesAndFollowsNoOrder_whenRelationsAreGenerated() async {
		var generator = SplitMix(seed: 20_261_129)
		for _ in 0..<500 {
			let relation = Relation(using: &generator)
			let (laidOut, walked) = await relation.laidOut(startingFrom: relation.mustLayOut, order: Array(relation.worlds))
			for world in relation.worlds where !laidOut[world] {
				#expect(relation.isCandidate[world])
				#expect(relation.hasOwnHome(world, under: laidOut), "\(relation): \(world) is left out with no home")
			}
			#expect(walked.sorted() == relation.worlds.filter { laidOut[$0] }, "\(relation): each world laid out is walked once")
			for _ in 0..<6 {
				var order = Array(relation.worlds)
				order.shuffle(using: &generator)
				let laidOutInOrder = await relation.laidOut(startingFrom: relation.mustLayOut, order: order).laidOut
				#expect(laidOutInOrder == laidOut, "\(relation) in order \(order)")
			}
		}
	}

	/// Property (1) over the starts the loop passes through from the must-lay-out worlds: each round's set leads to the
	/// least final set.
	@Test
	func worldsLaidOut_endsAtLeastFinalSet_whenStartingFromEachSetTheLoopPassesThrough() async {
		var generator = SplitMix(seed: 1_544)
		for _ in 0..<500 {
			let relation = Relation(using: &generator)
			let least = await relation.laidOut(startingFrom: relation.mustLayOut, order: Array(relation.worlds)).laidOut
			var start = relation.mustLayOut
			for world in relation.worlds where !relation.isCandidate[world] {
				start[world] = true
			}
			while true {
				let final = await relation.laidOut(startingFrom: start, order: Array(relation.worlds)).laidOut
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

	/// `Beta`'s promotion binds the `Token` it receives, so its world is laid out in the first round, by ruling
	/// (`MockWorldsCandidacy.Reason.promotedCapture`), where its home, which captures the token, would have laid it out in the
	/// second.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutWorldInFirstRound_whenRootsPromotionBindsValue() async throws {
		let (output, report) = try await layout(of: Self.sixRootFixture(names: Self.sixRootRoles))
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: ["Alpha", "Delta", "Gamma"], rounds: [["Beta", "RootOne", "RootTwo"]], differences: []))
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

	/// The roots named: one per world laid out, as the worlds walked, and none whose world is left out of the rows, which is
	/// one call of its own type's home with no names.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesOnlyWorldsLaidOut_whenRootsOrChainsGrow() async throws {
		var counts = [[Int]]()
		for fixture in [2, 4, 8].map({ Self.rootsFixture(rootCount: $0) }) + [4, 8, 16].map({ Self.chainFixture(linkCount: $0) }) {
			try await counts.append(work(of: [.namingMockRoots, .walkingMockWorldsForRows, .namingMockRootsLeftOutOfRows], in: fixture))
		}
		#expect(counts == [[2, 2, 0], [4, 4, 0], [8, 8, 0], [1, 1, 0], [1, 1, 0], [1, 1, 0]])
	}

	/// A world left out reads no top graph before its root is named: its candidacy and its root are read from its type's
	/// declaration in the rows graph. Only the roots laid out read theirs, each a root whose type the rows graph does not
	/// build, refused for want of that fact; the rows graph is folded once for the module.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsNoTopGraphForWorldLeftOut_whenRootsOrChainsGrow() async throws {
		var counts = [[Int]]()
		for fixture in [2, 4, 8].map({ Self.rootsFixture(rootCount: $0) }) + [4, 8, 16].map({ Self.chainFixture(linkCount: $0) }) {
			try await counts.append(work(of: [.readingTopGraphsBeforeNames, .refusingMockWorldCandidatesForWantOfFact, .foldingRowsGraphForCandidacy, .namingMockRootsLeftOutOfRows], in: fixture))
		}
		#expect(counts == [[2, 2, 2, 0], [4, 4, 2, 0], [8, 8, 2, 0], [1, 1, 5, 0], [1, 1, 9, 0], [1, 1, 17, 0]])
	}

	/// A module that writes no home, as a life-like one measured with layout, sharing and homes on does: its one type built
	/// beneath the roots is built inside a `@Sendable` function, so its configuration takes the `Sendable` form and its root
	/// is no candidate (`MockWorldsCandidacy.Reason.sendableConfiguration`); every world is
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

	/// `Panel`, whose promotion binds the root's `Token`, is laid out in the first round, by ruling, beside the world that calls
	/// a variant it calls too; its home would have laid it out in the second. `Feature` keeps its home.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsHomes_whenPromotingWorldCallsVariantAnotherWorldCalls() async throws {
		let fixture = Self.laterWorldFixture(featureType: "Feature")
		let (output, report) = try await layout(of: fixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: ["Feature"], rounds: [["Panel", "Root"]], differences: []))
		let everyWorld = try await layout(of: fixture, laysOutEveryWorld: true).output
		#expect(output.mockFiles == everyWorld.mockFiles)
	}

	/// `Panel`, laid out in the first round by ruling, builds the other worlds' variant inside a `@Sendable` function: another
	/// variant, since a variant's family is part of its key. That variant's type takes the `Sendable` form of configuration,
	/// so its own root is no candidate and is laid out in the first round too.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutEveryWorldInFirstRound_whenPromotingWorldBuildsVariantInSendableFunction() async throws {
		let fixture = Self.laterWorldFixture(featureType: "SendableInstantiator<Feature>")
		let (output, report) = try await layout(of: fixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: [], rounds: [["Feature", "Panel", "Root"]], differences: []))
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

	/// `Feature`, whose type has a home under `Root`'s world, is laid out from the facts alone: its world holds a `@Forwarded` value, which `mock()` takes.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutWorldFromFacts_whenRootForwardsValue() async throws {
		let fixture = Self.homedFeatureFixture(screenProperty: "featureBuilder: Instantiator<Feature>", feature: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(name: String, mark: Mark) {
		        self.name = name
		        self.mark = mark
		    }

		    @Forwarded let name: String
		    @Instantiated let mark: Mark
		}
		""", extra: [
		])
		let (output, report) = try await layout(of: fixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: [], rounds: [["Feature", "Root"]], differences: []))
		let everyWorld = try await layout(of: fixture, laysOutEveryWorld: true).output
		#expect(output.mockFiles == everyWorld.mockFiles)
	}

	/// `Feature`, whose type has a home under `Root`'s world, is laid out from the facts alone: its world holds a default-valued argument, which `mock()` takes.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutWorldFromFacts_whenRootsInitializerTakesDefaultValuedArgument() async throws {
		let fixture = Self.homedFeatureFixture(screenProperty: "feature: Feature", feature: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(mark: Mark, count: Int = 1) {
		        self.mark = mark
		        self.count = count
		    }

		    @Instantiated let mark: Mark
		    let count: Int
		}
		""", extra: [
		])
		let (output, report) = try await layout(of: fixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: [], rounds: [["Feature", "Root"]], differences: []))
		let everyWorld = try await layout(of: fixture, laysOutEveryWorld: true).output
		#expect(output.mockFiles == everyWorld.mockFiles)
	}

	/// `Feature`, whose type has a home under `Root`'s world, is laid out from the facts alone: its world holds a dependency nothing builds, which `mock()` takes.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutWorldFromFacts_whenRootInstantiatesWhatNothingBuilds() async throws {
		let fixture = Self.homedFeatureFixture(screenProperty: "feature: Feature", feature: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(mark: Mark, clock: Clock) {
		        self.mark = mark
		        self.clock = clock
		    }

		    @Instantiated let mark: Mark
		    @Instantiated let clock: Clock
		}
		""", extra: [
			"""
			public struct Clock {
			    public init() {}
			}
			""",
		])
		// Not compiled: with homes written, the home of a type whose own dependency nothing builds passes it `nil`, a defect of
		// the homes line, whatever the layout, which its own change fixes.
		let (output, report) = try await layout(of: fixture, skipsCompileVerification: true)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: [], rounds: [["Feature", "Root"]], differences: []))
		let everyWorld = try await layout(of: fixture, laysOutEveryWorld: true, skipsCompileVerification: true).output
		#expect(output.mockFiles == everyWorld.mockFiles)
	}

	/// `Feature`, whose type has a home under `Root`'s world, is laid out from the facts alone: its world holds a dependency nothing builds beneath a frontier of its world, which `mock()` takes.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutWorldFromFacts_whenTypeBeneathFrontierInstantiatesWhatNothingBuilds() async throws {
		let fixture = Self.homedFeatureFixture(screenProperty: "feature: Feature", feature: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(panel: Panel) {
		        self.panel = panel
		    }

		    @Instantiated let panel: Panel
		}
		""", extra: [
			"""
			@Instantiable
			public struct Panel: Instantiable {
			    public init(gear: Gear) {
			        self.gear = gear
			    }

			    @Instantiated let gear: Gear
			}
			""",
			"""
			@Instantiable
			public struct Gear: Instantiable {
			    public init(clock: Clock) {
			        self.clock = clock
			    }

			    @Instantiated let clock: Clock
			}
			""",
			"""
			public struct Clock {
			    public init() {}
			}
			""",
		])
		// Not compiled: with homes written, the home of a type whose own dependency nothing builds passes it `nil`, a defect of
		// the homes line, whatever the layout, which its own change fixes.
		let (output, report) = try await layout(of: fixture, skipsCompileVerification: true)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: [], rounds: [["Feature", "Root"]], differences: []))
		let everyWorld = try await layout(of: fixture, laysOutEveryWorld: true, skipsCompileVerification: true).output
		#expect(output.mockFiles == everyWorld.mockFiles)
	}

	/// `Feature`, whose type has a home under `Root`'s world, is laid out from the facts alone: its world holds a dependency instantiated only if available that nothing fulfills, which `mock()` takes an override of.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutWorldFromFacts_whenRootInstantiatesOnlyIfAvailableWhatNothingFulfills() async throws {
		let fixture = Self.homedFeatureFixture(screenProperty: "feature: Feature", feature: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(mark: Mark, clock: (any Clock)?) {
		        self.mark = mark
		        self.clock = clock
		    }

		    @Instantiated let mark: Mark
		    @Instantiated(onlyIfAvailable: true) let clock: (any Clock)?
		}
		""", extra: [
			"""
			public protocol Clock {}
			""",
		])
		let (output, report) = try await layout(of: fixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: [], rounds: [["Feature", "Root"]], differences: []))
		let everyWorld = try await layout(of: fixture, laysOutEveryWorld: true).output
		#expect(output.mockFiles == everyWorld.mockFiles)
	}

	/// `Feature`, whose type has a home under `Root`'s world, is laid out from the facts alone: its world holds a dependency instantiated only if available that nothing fulfills beneath a frontier of its world, which `mock()` takes an override of.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutWorldFromFacts_whenTypeBeneathFrontierInstantiatesOnlyIfAvailableWhatNothingFulfills() async throws {
		let fixture = Self.homedFeatureFixture(screenProperty: "feature: Feature", feature: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(panel: Panel) {
		        self.panel = panel
		    }

		    @Instantiated let panel: Panel
		}
		""", extra: [
			"""
			@Instantiable
			public struct Panel: Instantiable {
			    public init(gear: Gear) {
			        self.gear = gear
			    }

			    @Instantiated let gear: Gear
			}
			""",
			"""
			@Instantiable
			public struct Gear: Instantiable {
			    public init(clock: (any Clock)?) {
			        self.clock = clock
			    }

			    @Instantiated(onlyIfAvailable: true) let clock: (any Clock)?
			}
			""",
			"""
			public protocol Clock {}
			""",
		])
		let (output, report) = try await layout(of: fixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: [], rounds: [["Feature", "Root"]], differences: []))
		let everyWorld = try await layout(of: fixture, laysOutEveryWorld: true).output
		#expect(output.mockFiles == everyWorld.mockFiles)
	}

	/// `Feature`, whose type has a home under `Root`'s world, is laid out from the facts alone: its world holds an actor and a configuration of the `Sendable` form with a field, which the walk reads whole.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutWorldFromFacts_whenWorldReadsSendableFieldBeneathActor() async throws {
		let fixture = Self.actorFeatureFixture
		let (output, report) = try await layout(of: fixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: [], rounds: [["Feature", "Root"]], differences: []))
		let everyWorld = try await layout(of: fixture, laysOutEveryWorld: true).output
		#expect(output.mockFiles == everyWorld.mockFiles)
	}

	/// `Feature`, whose type has a home under `Root`'s world, is laid out from the facts alone: it has no dependency, so its
	/// mock is one call of its construction, never of a home.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutWorldFromFacts_whenRootHasNoDependency() async throws {
		let fixture = Self.homedFeatureFixture(screenProperty: "feature: Feature", feature: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init() {}
		}
		""", extra: [])
		let (output, report) = try await layout(of: fixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: [], rounds: [["Feature", "Root"]], differences: []))
		let everyWorld = try await layout(of: fixture, laysOutEveryWorld: true).output
		#expect(output.mockFiles == everyWorld.mockFiles)
	}

	/// `Feature` is laid out from the facts alone: its own graph holds a cycle through its root, so its world is built whole.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutWorldFromFacts_whenCycleRunsThroughRoot() async throws {
		let fixture = Self.homedFeatureFixture(screenProperty: "feature: Feature", feature: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(childBuilder: Instantiator<Child>) {
		        self.childBuilder = childBuilder
		    }

		    @Instantiated let childBuilder: Instantiator<Child>
		}
		""", extra: [
			"""
			@Instantiable
			public struct Child: Instantiable {
			    public init(featureBuilder: Instantiator<Feature>) {
			        self.featureBuilder = featureBuilder
			    }

			    @Instantiated let featureBuilder: Instantiator<Feature>
			}
			""",
		])
		let (output, report) = try await layout(of: fixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: [], rounds: [["Feature", "Root"]], differences: []))
		let everyWorld = try await layout(of: fixture, laysOutEveryWorld: true).output
		#expect(output.mockFiles == everyWorld.mockFiles)
	}

	/// `Feature` is laid out for want of a fact: every other world builds it as a `FeatureProtocol`, with its hand-written
	/// `fake()`, which returns that type and is passed none of `Feature`'s dependencies, so the rows graph builds the type
	/// only with other children than its root's (`MockWorldsCandidacy.Reason.rootsDeclarationNotShared`).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutWorldForWantOfFact_whenOtherWorldsBuildRootsTypeWithHandWrittenMockPassedNoDependency() async throws {
		let fixture = Self.homedFeatureFixture(screenProperty: "feature: any FeatureProtocol", feature: """
		@Instantiable(fulfillingAdditionalTypes: [FeatureProtocol.self], generateMock: true)
		public struct Feature: Instantiable, FeatureProtocol {
		    public init(mark: Mark) {
		        self.mark = mark
		    }

		    @Instantiated let mark: Mark
		}
		""", extra: [
			"""
			public protocol FeatureProtocol {}
			""",
			"""
			@Instantiable(fulfillingAdditionalTypes: [FeatureProtocol.self], mockOnly: true, customMockName: "fake")
			extension Feature {
			    public static func fake() -> any FeatureProtocol {
			        Feature(mark: Mark())
			    }
			}
			""",
		])
		let (output, report) = try await layout(of: fixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: [], rounds: [["Feature", "Root"]], differences: []))
		let everyWorld = try await layout(of: fixture, laysOutEveryWorld: true).output
		#expect(output.mockFiles == everyWorld.mockFiles)
		#expect(try await work(of: .refusingMockWorldCandidatesForWantOfFact, in: fixture) == 2)
	}

	// MARK: Roots lowered with no names

	/// `Feature`'s world is left out of the rows, so its root is never named: its `mock()` is one call of its own type's
	/// home, lowered from its declaration and the home's row alone, the same text as when every world is laid out and its
	/// root is named, and the same as the oracle's lowering of the root named.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsOwnHomeWithNoNames_whenWorldIsLeftOutOfRows() async throws {
		let (output, report, differences) = try await layoutComparingRecords(of: Self.homedFeatureFixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: ["Feature"], rounds: [["AlphaRoot", "BetaRoot", "Screen"]], differences: []))
		#expect(differences == [])
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mark: (() -> Mark)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mark: mark
		            )
		        }

		        var mark: (() -> Mark)? { __safeDI_storage.mark }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mark: (() -> Mark)?
		            ) {
		                self.mark = mark
		            }

		            let mark: (() -> Mark)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        return Feature.__safeDI_mockBuilder(safeDIOverrides: .init(mark: safeDIOverrides.mark))
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            mark: (() -> Mark)? = nil,
		            _ safeDIBuilder: ((Mark) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mark: mark,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var mark: (() -> Mark)? { __safeDI_storage.mark }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Mark) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mark: (() -> Mark)?,
		                safeDIBuilder: ((Mark) -> Feature)?
		            ) {
		                self.mark = mark
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let mark: (() -> Mark)?
		            let safeDIBuilder: ((Mark) -> Feature)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    static func __safeDI_mockBuilder(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		        let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(mark) } else { Feature(mark: mark) }
		    }
		}
		#endif
		""")
		let everyWorld = try await layout(of: Self.homedFeatureFixture, laysOutEveryWorld: true).output
		#expect(output.mockFiles == everyWorld.mockFiles)
	}

	/// `Feature`'s world is left out of the rows, as in a module of its own, while `Feed`, a module `App` depends on, declares
	/// `Gadget`'s public mock and `Feature` builds `Gadget` inline: the candidate reads the types its declaration builds in the
	/// rows graph for another module's public mock types, and its `mock()` is still one call of its own type's home.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsOwnHomeWithNoNames_whenWorldLeftOutOfRowsBuildsTypeWithAnotherModulesPublicMockInline() async throws {
		let modules = Self.homedFeatureBuildingFeedGadgetModules
		let (output, reports) = try await layout(ofModules: modules)
		#expect(reports == [MockWorldsLayoutReport(worldsLeftOut: ["Feature"], rounds: [["AlphaRoot", "BetaRoot", "Screen"]], differences: [])])
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension AlphaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> AlphaRoot {
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let feature: Feature = Feature.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.feature)
		            let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature, mark) } else { Screen(feature: feature, mark: mark) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return AlphaRoot(screen: screen)
		    }
		}
		#endif

		#if DEBUG
		extension BetaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> BetaRoot {
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let feature: Feature = Feature.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.feature)
		            let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature, mark) } else { Screen(feature: feature, mark: mark) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return BetaRoot(screen: screen)
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mark: (() -> Mark)? = nil,
		            gadget: (() -> Gadget)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mark: mark,
		                gadget: gadget
		            )
		        }

		        var mark: (() -> Mark)? { __safeDI_storage.mark }
		        var gadget: (() -> Gadget)? { __safeDI_storage.gadget }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mark: (() -> Mark)?,
		                gadget: (() -> Gadget)?
		            ) {
		                self.mark = mark
		                self.gadget = gadget
		            }

		            let mark: (() -> Mark)?
		            let gadget: (() -> Gadget)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        return Feature.__safeDI_mockBuilder(safeDIOverrides: .init(mark: safeDIOverrides.mark, gadget: safeDIOverrides.gadget))
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            mark: (() -> Mark)? = nil,
		            gadget: (() -> Gadget)? = nil,
		            _ safeDIBuilder: ((Mark, Gadget) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mark: mark,
		                gadget: gadget,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var mark: (() -> Mark)? { __safeDI_storage.mark }
		        var gadget: (() -> Gadget)? { __safeDI_storage.gadget }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Mark, Gadget) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mark: (() -> Mark)?,
		                gadget: (() -> Gadget)?,
		                safeDIBuilder: ((Mark, Gadget) -> Feature)?
		            ) {
		                self.mark = mark
		                self.gadget = gadget
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let mark: (() -> Mark)?
		            let gadget: (() -> Gadget)?
		            let safeDIBuilder: ((Mark, Gadget) -> Feature)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    static func __safeDI_mockBuilder(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		        let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		        let gadget = if let safeDIBuilder = safeDIOverrides.gadget { safeDIBuilder() } else { Gadget() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(mark, gadget) } else { Feature(mark: mark, gadget: gadget) }
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            feature: Feature.SafeDIMockConfiguration = .init(),
		            mark: (() -> Mark)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                feature: feature,
		                mark: mark
		            )
		        }

		        var feature: Feature.SafeDIMockConfiguration { __safeDI_storage.feature }
		        var mark: (() -> Mark)? { __safeDI_storage.mark }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                feature: Feature.SafeDIMockConfiguration,
		                mark: (() -> Mark)?
		            ) {
		                self.feature = feature
		                self.mark = mark
		            }

		            let feature: Feature.SafeDIMockConfiguration
		            let mark: (() -> Mark)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_feature(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		            let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		            let gadget = if let safeDIBuilder = safeDIOverrides.gadget { safeDIBuilder() } else { Gadget() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(mark, gadget) } else { Feature(mark: mark, gadget: gadget) }
		        }
		        let feature: Feature = __safeDI_feature(safeDIOverrides: safeDIOverrides.feature)
		        let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		        return Screen(feature: feature, mark: mark)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            feature: Feature.SafeDIMockConfiguration = .init(),
		            mark: (() -> Mark)? = nil,
		            _ safeDIBuilder: ((Feature, Mark) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                feature: feature,
		                mark: mark,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var feature: Feature.SafeDIMockConfiguration { __safeDI_storage.feature }
		        var mark: (() -> Mark)? { __safeDI_storage.mark }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Feature, Mark) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                feature: Feature.SafeDIMockConfiguration,
		                mark: (() -> Mark)?,
		                safeDIBuilder: ((Feature, Mark) -> Screen)?
		            ) {
		                self.feature = feature
		                self.mark = mark
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let feature: Feature.SafeDIMockConfiguration
		            let mark: (() -> Mark)?
		            let safeDIBuilder: ((Feature, Mark) -> Screen)?
		        }
		    }
		}
		#endif
		"""])
		let everyWorld = try await layout(ofModules: modules, laysOutEveryWorld: true).output
		#expect(output.modules["App"]?.generatedFiles == everyWorld.modules["App"]?.generatedFiles)
	}

	/// `Feature`, whose world would be left out of the rows, holds an erased instantiator of `NamedService` whose first generic
	/// argument is not the `String` `NamedService` forwards: its root keeps its tree, whose build reports the mismatch, as
	/// without sharing, before the layout reads any root's candidacy, so a candidacy never asks whether the module holds one.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_reportsMismatchBeforeLayingOutWorlds_whenWorldHoldsErasedInstantiatorForwardingOtherProperties() async {
		var fixture = Self.homedFeatureFixture
		fixture[3] = """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(mark: Mark, serviceBuilder: ErasedInstantiator<Void, any Service>) {
		        self.mark = mark
		        self.serviceBuilder = serviceBuilder
		    }

		    @Instantiated let mark: Mark
		    @Instantiated(fulfilledByType: "NamedService") let serviceBuilder: ErasedInstantiator<Void, any Service>
		}
		"""
		fixture += [
			"""
			public protocol Service {}
			""",
			"""
			@Instantiable
			public struct NamedService: Service, Instantiable {
			    public init(name: String) {
			        self.name = name
			    }

			    @Forwarded let name: String
			}
			""",
		]
		let reports = await layoutReports(ofFixtureThatThrows: fixture) { fixtures in
			"""
			\(fixtures["Feature.swift"]):9:5: error: The first generic argument of `serviceBuilder: ErasedInstantiator<Void, any Service>` on `Feature` must be the @Forwarded properties of `NamedService`, which it builds. Declare it as `ErasedInstantiator<String, any Service>`.
			"""
		}
		#expect(reports == [])
	}

	/// `Feature`'s type takes the `Sendable` form of configuration, so its world is laid out and its root named, as before.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesRootLaidOut_whenRootsTypeTakesSendableConfigurationForm() async throws {
		let (output, report, differences) = try await layoutComparingRecords(of: Self.rootsFixture(rootCount: 2, featureType: "SendableInstantiator<Feature>"))
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: [], rounds: [["Feature", "Root0", "Root1"]], differences: []))
		#expect(differences == [])
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leaf: (() -> Leaf)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf
		            )
		        }

		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: (() -> Leaf)?
		            ) {
		                self.leaf = leaf
		            }

		            let leaf: (() -> Leaf)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        return Feature(leaf: leaf)
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            leaf: (@Sendable () -> Leaf)? = nil,
		            _ safeDIBuilder: (@Sendable (Leaf) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var leaf: (@Sendable () -> Leaf)? { __safeDI_storage.leaf }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Leaf) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                leaf: (@Sendable () -> Leaf)?,
		                safeDIBuilder: (@Sendable (Leaf) -> Feature)?
		            ) {
		                self.leaf = leaf
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let leaf: (@Sendable () -> Leaf)?
		            let safeDIBuilder: (@Sendable (Leaf) -> Feature)?
		        }
		    }
		}
		#endif
		""")
	}

	/// `Feature`'s world reads a field of a configuration of the `Sendable` form beneath an actor, so it is laid out and its
	/// root named, as before.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesRootLaidOut_whenWorldReadsSendableFieldBeneathActor() async throws {
		let (output, report, differences) = try await layoutComparingRecords(of: Self.actorFeatureFixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: [], rounds: [["Feature", "Root"]], differences: []))
		#expect(differences == [])
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            engine: Engine.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                engine: engine
		            )
		        }

		        var engine: Engine.SafeDIMockConfiguration { __safeDI_storage.engine }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                engine: Engine.SafeDIMockConfiguration
		            ) {
		                self.engine = engine
		            }

		            let engine: Engine.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        func __safeDI_engine() -> Engine {
		            let __safeDI_holder__overrides = safeDIOverrides.engine.holder
		            func __safeDI_holder() -> Holder {
		                @Sendable nonisolated func __safeDI_gizmoBuilder() -> Gizmo {
		                    if let safeDIBuilder = __safeDI_holder__overrides.gizmoBuilder.safeDIBuilder { safeDIBuilder(__safeDI_holder__overrides.gizmoBuilder.count()) } else { Gizmo(count: __safeDI_holder__overrides.gizmoBuilder.count()) }
		                }
		                let gizmoBuilder = SendableInstantiator<Gizmo>(__safeDI_gizmoBuilder)
		                return if let safeDIBuilder = __safeDI_holder__overrides.safeDIBuilder { safeDIBuilder(gizmoBuilder) } else { Holder(gizmoBuilder: gizmoBuilder) }
		            }
		            let holder: Holder = __safeDI_holder()
		            return if let safeDIBuilder = safeDIOverrides.engine.safeDIBuilder { safeDIBuilder(holder) } else { Engine(holder: holder) }
		        }
		        let engine: Engine = __safeDI_engine()
		        return Feature(engine: engine)
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            engine: Engine.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Engine) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                engine: engine,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var engine: Engine.SafeDIMockConfiguration { __safeDI_storage.engine }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Engine) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                engine: Engine.SafeDIMockConfiguration,
		                safeDIBuilder: ((Engine) -> Feature)?
		            ) {
		                self.engine = engine
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let engine: Engine.SafeDIMockConfiguration
		            let safeDIBuilder: ((Engine) -> Feature)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Engine {
		    static func __safeDI_mockBuilder(safeDIOverrides: Engine.SafeDIMockConfiguration) -> Engine {
		        let holder: Holder = Holder.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.holder)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(holder) } else { Engine(holder: holder) }
		    }
		}

		extension Feature {
		    static func __safeDI_mockBuilder(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		        let engine: Engine = Engine.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.engine)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(engine) } else { Feature(engine: engine) }
		    }
		}

		extension Holder {
		    static func __safeDI_mockBuilder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		        @Sendable nonisolated func __safeDI_gizmoBuilder(safeDIOverrides: Gizmo.SafeDIMockConfiguration) -> Gizmo {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.count()) } else { Gizmo(count: safeDIOverrides.count()) }
		        }
		        let __safeDI_gizmoBuilder__overrides = safeDIOverrides.gizmoBuilder
		        let gizmoBuilder = SendableInstantiator<Gizmo> {
		            __safeDI_gizmoBuilder(safeDIOverrides: __safeDI_gizmoBuilder__overrides)
		        }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gizmoBuilder) } else { Holder(gizmoBuilder: gizmoBuilder) }
		    }
		}
		#endif
		""")
	}

	/// `Root`'s root builds `Reader` through the `readerBuilder` it promotes, and `C`, which `Other`'s world shares, builds it
	/// too: `Reader` is a declaration `Root`'s world keeps top, whose shared variant `C`'s row calls. Its receive only if
	/// available of `value` reads the override `Root`'s root binds on both paths, as the world built whole hands it; the row
	/// of the shared variant, which finds no parent above it, would pass it `nil` beneath `C`. The row is refused, so the
	/// world is built whole and both `Reader`s read the override.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsRootsOverrideToEveryReader_whenWorldKeepsTopDeclarationSharedRowBuildsToo() async throws {
		let output = try await layout(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>) {
			        self.aBuilder = aBuilder
			        self.readerBuilder = readerBuilder
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			    @Received let readerBuilder: Instantiator<Reader>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(cBuilder: Instantiator<C>) {
			        self.cBuilder = cBuilder
			    }

			    @Instantiated let cBuilder: Instantiator<C>
			}
			""",
			"""
			@Instantiable
			public final class C: Instantiable {
			    public init(readerBuilder: Instantiator<Reader>) {
			        self.readerBuilder = readerBuilder
			    }

			    @Instantiated let readerBuilder: Instantiator<Reader>
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable {
			    public init(value: Value?) {
			        self.value = value
			    }

			    @Received(onlyIfAvailable: true) let value: Value?
			}
			""",
			"""
			@Instantiable
			public final class Value: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Other: Instantiable {
			    public init(c: C) {
			        self.c = c
			    }

			    @Instantiated let c: C
			}
			""",
		])
		#expect(output.output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            readerBuilder: ((Value?) -> Reader)? = nil,
		            value: Value? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder,
		                readerBuilder: readerBuilder
		            )
		            self.value = value
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        var readerBuilder: ((Value?) -> Reader)? { __safeDI_storage.readerBuilder }
		        let value: Value?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: A.SafeDIMockConfiguration,
		                readerBuilder: ((Value?) -> Reader)?
		            ) {
		                self.aBuilder = aBuilder
		                self.readerBuilder = readerBuilder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		            let readerBuilder: ((Value?) -> Reader)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let value: Value? = safeDIOverrides.value
		        func __safeDI_cBuilder(safeDIOverrides: C.SafeDIMockConfiguration) -> C {
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(safeDIOverrides: safeDIOverrides.readerBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(readerBuilder) } else { C(readerBuilder: readerBuilder) }
		        }
		        func __safeDI_readerBuilder(safeDIOverrides: ((Value?) -> Reader)?) -> Reader {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(value) } else { Reader(value: value) }
		        }
		        func __safeDI_aBuilder(safeDIOverrides: A.SafeDIMockConfiguration) -> A {
		            let cBuilder = Instantiator<C> {
		                __safeDI_cBuilder(safeDIOverrides: safeDIOverrides.cBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(cBuilder) } else { A(cBuilder: cBuilder) }
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder)
		        }
		        let readerBuilder = Instantiator<Reader> {
		            __safeDI_readerBuilder(safeDIOverrides: safeDIOverrides.readerBuilder)
		        }
		        return Root(aBuilder: aBuilder, readerBuilder: readerBuilder)
		    }
		}
		#endif
		""")
	}

	/// `Panel`'s promotion binds the `Token` it receives, so its world is laid out in the first round and its root named.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesRootInFirstRound_whenRootsPromotionBindsValue() async throws {
		let (output, report, differences) = try await layoutComparingRecords(of: Self.laterWorldFixture(featureType: "Feature"))
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: ["Feature"], rounds: [["Panel", "Root"]], differences: []))
		#expect(differences == [])
		#expect(output.mockFiles["Panel+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Panel {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init(),
		            token: (() -> Token)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder,
		                token: token
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }
		        var token: (() -> Token)? { __safeDI_storage.token }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration,
		                token: (() -> Token)?
		            ) {
		                self.holder = holder
		                self.token = token
		            }

		            let holder: Holder.SafeDIMockConfiguration
		            let token: (() -> Token)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let feature: Feature = Feature.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.feature)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature) } else { Holder(feature: feature) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        return Panel(token: token, holder: holder)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Token, Holder) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token, Holder) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration,
		                safeDIBuilder: ((Token, Holder) -> Panel)?
		            ) {
		                self.holder = holder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let holder: Holder.SafeDIMockConfiguration
		            let safeDIBuilder: ((Token, Holder) -> Panel)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Holder {
		    static func __safeDI_mockBuilder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		        let feature: Feature = Feature.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.feature)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature) } else { Holder(feature: feature) }
		    }
		}

		extension Panel {
		    static func __safeDI_mockBuilder(token: Token, safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		        let holder: Holder = Holder.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.holder)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, holder) } else { Panel(token: token, holder: holder) }
		    }
		}
		#endif
		""")
	}

	/// `Feature`'s home captures the `Mark` its tree receives only if available, so its root, which receives it too, is laid
	/// out in the first round and named.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesRootInFirstRound_whenHomeCaptures() async throws {
		let fixture = Self.homedFeatureFixture(screenProperty: "feature: Feature", feature: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(mark: Mark?) {
		        self.mark = mark
		    }

		    @Received(onlyIfAvailable: true) let mark: Mark?
		}
		""", extra: [])
		let (output, report, differences) = try await layoutComparingRecords(of: fixture)
		#expect(report == MockWorldsLayoutReport(worldsLeftOut: [], rounds: [["Feature", "Root"]], differences: []))
		#expect(differences == [])
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mark: Mark? = nil
		        ) {
		            self.mark = mark
		        }

		        let mark: Mark?
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        let mark: Mark? = safeDIOverrides.mark
		        return Feature(mark: mark)
		    }
		}
		#endif
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Feature` builds an actor `Engine` whose `Holder` builds a `Gizmo` in a `SendableInstantiator`.
	private static let actorFeatureFixture = homedFeatureFixture(screenProperty: "feature: Feature", feature: """
	@Instantiable(generateMock: true)
	public struct Feature: Instantiable {
	    public init(engine: Engine) {
	        self.engine = engine
	    }

	    @Instantiated let engine: Engine
	}
	""", extra: [
		"""
		@Instantiable
		public actor Engine: Instantiable {
		    public init(holder: Holder) {
		        self.holder = holder
		    }

		    @Instantiated let holder: Holder
		}
		""",
		"""
		@Instantiable
		public struct Holder: Instantiable {
		    public init(gizmoBuilder: SendableInstantiator<Gizmo>) {
		        self.gizmoBuilder = gizmoBuilder
		    }

		    @Instantiated let gizmoBuilder: SendableInstantiator<Gizmo>
		}
		""",
		"""
		@Instantiable
		public struct Gizmo: Instantiable {
		    public init(count: Int = 1) {
		        self.count = count
		    }

		    let count: Int
		}
		""",
	])

	/// `Root` builds a `Screen` that builds `Mark` and `Feature` as `screenProperty`, whose declaration is `feature`, beside
	/// `extra`.
	private static func homedFeatureFixture(screenProperty: String, feature: String, extra: [String]) -> [String] {
		let screenLabel = screenProperty.prefix { $0 != ":" }
		return [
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
			    public init(\(screenProperty), mark: Mark) {
			        self.\(screenLabel) = \(screenLabel)
			        self.mark = mark
			    }

			    @Instantiated let \(screenProperty)
			    @Instantiated let mark: Mark
			}
			""",
			feature,
			"""
			@Instantiable
			public struct Mark: Instantiable {
			    public init() {}
			}
			""",
		] + extra
	}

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

	/// Each module's generated files and the layout reports of the modules that lay worlds out, as
	/// `layout(of:laysOutEveryWorld:skipsCompileVerification:)` makes them, with `.safedi` files between the modules.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func layout(ofModules modules: [ModuleFixture], laysOutEveryWorld: Bool = false) async throws -> (output: MultiModuleTestOutput, reports: [MockWorldsLayoutReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: MockWorldsLayoutReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
					try await MockWorldsLayoutObservation.$laysOutEveryWorld.withValue(laysOutEveryWorld) {
						try await MockWorldsLayoutObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
							try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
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
		return (output, reports)
	}

	/// The layout reports of one generation of `fixture`, laid out as `layout(of:laysOutEveryWorld:skipsCompileVerification:)`
	/// lays it out, whose run throws the error `diagnostics` gives.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func layoutReports(ofFixtureThatThrows fixture: [String], diagnostics: (_ fixtures: FixturePaths) -> String) async -> [MockWorldsLayoutReport] {
		let (stream, continuation) = AsyncStream.makeStream(of: MockWorldsLayoutReport.self)
		var filesMade = [URL]()
		await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				await MockBuilderHomesObservation.$writesHomes.withValue(true) {
					await MockWorldsLayoutObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
						await assertThrowsError(diagnostics: diagnostics) {
							try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
						}
					}
				}
			}
		}
		filesToDelete += filesMade
		continuation.finish()
		var reports = [MockWorldsLayoutReport]()
		for await report in stream {
			reports.append(report)
		}
		return reports
	}

	/// The module's mocks and its layout report, as `layout(of:laysOutEveryWorld:skipsCompileVerification:)` makes them,
	/// with every difference the node records' oracle reports, which lowers each clean root from its world built whole too.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func layoutComparingRecords(of fixture: [String]) async throws -> (output: TestOutput, report: MockWorldsLayoutReport, differences: [String]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		let (output, report) = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await layout(of: fixture)
		}
		continuation.finish()
		var differences = [String]()
		for await nodeRecordsReport in stream {
			differences += nodeRecordsReport.differences
		}
		return (output, report, differences)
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
		try await work(of: [step], in: fixture)[0]
	}

	/// The work the module's mock generation counts in each of `steps` in one generation of `fixture`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func work(of steps: [GenerationWork.Step], in fixture: [String]) async throws -> [Int] {
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			_ = try await layout(of: fixture, skipsCompileVerification: true)
		}
		continuation.finish()
		var counts = [Int](repeating: 0, count: steps.count)
		for await counted in stream {
			if let index = steps.firstIndex(of: counted.step) {
				counts[index] += counted.elementCount
			}
		}
		return counts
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

	/// `homedFeatureFixture`'s module, `App`, where `Feature` also builds `Gadget`, whose public mock `Feed` declares.
	private static let homedFeatureBuildingFeedGadgetModules = [
		ModuleFixture(name: "Feed", packageName: "Feed", swiftFileContentByFilePath: ["Gadget.swift": """
		import SafeDI

		@Instantiable(generateMock: .public)
		public struct Gadget: Instantiable {
		    public init() {}
		}
		"""]),
		ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: ["AppTypes.swift": """
		import Feed
		import SafeDI

		@Instantiable(generateMock: true)
		public struct AlphaRoot: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated let screen: Screen
		}

		@Instantiable(generateMock: true)
		public struct BetaRoot: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated let screen: Screen
		}

		@Instantiable(generateMock: true)
		public struct Screen: Instantiable {
		    public init(feature: Feature, mark: Mark) {
		        self.feature = feature
		        self.mark = mark
		    }

		    @Instantiated let feature: Feature
		    @Instantiated let mark: Mark
		}

		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(mark: Mark, gadget: Gadget) {
		        self.mark = mark
		        self.gadget = gadget
		    }

		    @Instantiated let mark: Mark
		    @Instantiated let gadget: Gadget
		}

		@Instantiable
		public struct Mark: Instantiable {
		    public init() {}
		}
		"""], dependencies: ["Feed"], activeCompilationConditions: ["DEBUG"]),
	]

	/// The roles of the six mocked types of `sixRootFixture(names:)`, in the order its names are given.
	private static let sixRootRoles = ["RootOne", "RootTwo", "Alpha", "Beta", "Gamma", "Delta"]

	/// Two roots, each building a `Hub` that builds `Alpha` and `Beta`; `Alpha` builds `Gamma`, and `Beta`, which receives
	/// the roots' `Token`, builds `Delta`, so `Beta`'s promotion binds the token and its world is laid out in the first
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

	/// A root building a `Screen` that builds a homed `Feature`, and a `Panel` whose promotion binds the `Token` it receives
	/// from the root, laid out in the first round, which builds a `Holder` that builds a `Feature` again as `featureType`.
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
	func laidOut(startingFrom start: [Bool], order: [Int]) async -> (laidOut: [Bool], walked: [Int]) {
		var walked = [Int]()
		let isLaidOut = await MockWorldsSharing.worldsLaidOut(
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
