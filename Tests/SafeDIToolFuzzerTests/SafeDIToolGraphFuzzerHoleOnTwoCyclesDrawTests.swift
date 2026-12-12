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
@testable import SafeDIToolTestSupport

/// The "hole on two cycles" draw (`GraphFuzzerHoleOnTwoCyclesDraw`): a public mock's hole built on two cycles through one
/// type, judged by `GraphFuzzerHoleOnTwoCyclesOracle`.
struct SafeDIToolGraphFuzzerHoleOnTwoCyclesDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerHoleOnTwoCyclesDraw.draw(seed: seed)
			let second = GraphFuzzerHoleOnTwoCyclesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerHoleOnTwoCyclesDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerHoleOnTwoCyclesDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerHoleOnTwoCyclesDraw.draw(seed:))
		// The family of the C-75 fixture `holeBuiltOnTwoCyclesThroughOneType`: cycle A closed on `Entry` by a
		// `SendableInstantiator`, cycle B closed on it by an `Instantiator`, and a member of cycle B holding `Host`.
		#expect(draws.contains { $0.sharedType == "Entry" && $0.closesCycleASendably && !$0.cycleB.isEmpty && !$0.closesCycleBSendably && $0.hostHolders.contains { $0.hasPrefix("CycleB") } })
		for cycleALength in 1...2 {
			#expect(draws.contains { $0.cycleA.count == cycleALength }, "cycle A of \(cycleALength)")
		}
		for cycleBLength in 0...2 {
			#expect(draws.contains { $0.cycleB.count == cycleBLength }, "cycle B of \(cycleBLength)")
		}
		for sharedType in ["Entry", "CycleA1", "CycleA2"] {
			#expect(draws.contains { $0.sharedType == sharedType && !$0.cycleB.isEmpty }, "cycles sharing \(sharedType)")
		}
		for closesCycleASendably in [false, true] {
			for closesCycleBSendably in [false, true] {
				#expect(draws.contains { !$0.cycleB.isEmpty && $0.closesCycleASendably == closesCycleASendably && $0.closesCycleBSendably == closesCycleBSendably }, "closers \(closesCycleASendably) \(closesCycleBSendably)")
			}
		}
		// The hole's place: at the root beside a cycle's, inside each cycle, and inside both.
		#expect(draws.contains { $0.hostHolders.contains("Root") })
		#expect(draws.contains { !$0.hostHolders.contains("Root") })
		#expect(draws.contains { $0.hostHolders.contains { $0.hasPrefix("CycleA") } && !$0.hostHolders.contains { $0.hasPrefix("CycleB") } })
		#expect(draws.contains { !$0.hostHolders.contains { $0.hasPrefix("CycleA") } && $0.hostHolders.contains { $0.hasPrefix("CycleB") } })
		#expect(draws.contains { $0.hostHolders.contains { $0.hasPrefix("CycleA") } && $0.hostHolders.contains { $0.hasPrefix("CycleB") } })
		for families in [[GraphFuzzerHoleOnTwoCyclesDraw.Family.plain], [.sendable], [.plain, .sendable]] {
			#expect(draws.contains { $0.builderFamilies == families }, "builders \(families)")
		}
		#expect(draws.contains { $0.fillsHoleInConsumer })
		#expect(draws.contains { !$0.fillsHoleInConsumer })
	}

	@Test
	func draw_drawsTheFixtureOfTheHoleBuiltOnTwoCyclesThroughOneType_forItsSeed() {
		// The fixture's exact shape, which the oracle batch judges too.
		#expect(GraphFuzzerHoleOnTwoCyclesDraw.draw(seed: Self.holeBuiltOnTwoCyclesThroughOneTypeSeed).isHoleBuiltOnTwoCyclesThroughOneType)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerHoleOnTwoCyclesOracle.isAccepted(GraphFuzzerHoleOnTwoCyclesDraw.draw(seed: seed))
		}
		let acceptedCount = accepted.count(where: \.self)
		#expect(acceptedCount >= Self.acceptedSeedFloor, "\(acceptedCount) of \(seeds.count) accepted")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcome_failsOnlyAsKnownIssues_forTheOracleBatch() async throws {
		let seeds = Array(UInt64(0)..<Self.oracleBatchSize) + [Self.holeBuiltOnTwoCyclesThroughOneTypeSeed]
		let outcomes = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerHoleOnTwoCyclesOracle.outcome(of: GraphFuzzerHoleOnTwoCyclesDraw.draw(seed: seed))
		}
		Self.expectOnlyKnownIssues(Dictionary(uniqueKeysWithValues: zip(seeds, outcomes)))
	}

	@Test(.enabled(if: HoleOnTwoCyclesLongRun.current != nil, "Set SAFEDI_HOLE_ON_TWO_CYCLES_FROM and SAFEDI_HOLE_ON_TWO_CYCLES_COUNT to run"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func longRun_findsNoUnknownFailures_whenEnabledByEnvironment() async throws {
		let configuration = try #require(HoleOnTwoCyclesLongRun.current)
		let seeds = Array(configuration.from..<(configuration.from + configuration.count))
		let outcomes = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerHoleOnTwoCyclesOracle.outcome(of: GraphFuzzerHoleOnTwoCyclesDraw.draw(seed: seed))
		}
		for (seed, outcome) in zip(seeds, outcomes) where outcome != .passed {
			print("hole-on-two-cycles seed \(seed): \(outcome)\n\(GraphFuzzerHoleOnTwoCyclesDraw.draw(seed: seed))")
		}
		print("hole-on-two-cycles seeds \(configuration.from)..<\(configuration.from + configuration.count): accepted \(outcomes.count(where: \.isAccepted)), passed \(outcomes.count { $0 == .passed })")
		Self.expectOnlyKnownIssues(Dictionary(uniqueKeysWithValues: zip(seeds, outcomes)))
	}

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome. A fix that clears one fails
	/// `outcome_failsOnlyAsKnownIssues_forTheOracleBatch`, so the entry goes with the fix.
	static let knownIssues: [UInt64: GraphFuzzerHoleOnTwoCyclesOracle.Outcome] = [
		// C-75: cycle A closes on `Entry` through a `SendableInstantiator` and cycle B through an `Instantiator`, and a member of
		// cycle B holds `Host`. A path that goes round a cycle again leads to no site of the hole, yet its place is made of
		// that path's own record, so `Root`'s mock reads a `hole` that is not in scope. The fix makes such a place take the
		// variant's record, whose functions the tree re-enters there; these seeds then pass, and their entries go with it.
		15: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:462:68: error: cannot find 'hole' in scope"),
		29: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:355:68: error: cannot find 'hole' in scope"),
		37: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:359:68: error: cannot find 'hole' in scope"),
		// The fixture itself.
		323: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:330:68: error: cannot find 'hole' in scope"),
		// Cycle B closes on `Entry` through a `SendableInstantiator` and cycle A through an `Instantiator`, and `Root` and
		// cycle A's member hold `Host`: `Root`'s mock reads a `@Sendable` builder of the hole that is not in scope.
		6: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:321:80: error: cannot find '__safeDI_holeProtocolSendableBuilder_cycleB1Builder_Sendable' in scope"),
		// Both cycles close on `Entry` through a `SendableInstantiator`, and cycle A's member holds `Host`: `Root`'s mock
		// reads a `@Sendable` builder of the hole that is not in scope.
		28: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:309:71: error: cannot find '__safeDI_holeProtocolSendableBuilder_entryBuilder' in scope"),
		// Two cycles through `Entry` whose places of the hole the node records cannot lay out, mostly where only cycle A's
		// members hold `Host`: SafeDI refuses `Root`'s mock.
		3: notLaidOut,
		4: notLaidOut,
		5: notLaidOut,
		13: notLaidOut,
		19: notLaidOut,
		25: notLaidOut,
		30: notLaidOut,
		32: notLaidOut,
		33: notLaidOut,
	]

	private static let notLaidOut = GraphFuzzerHoleOnTwoCyclesOracle.Outcome.rejected(causeLine: "Root.swift:4:1: error: SafeDI cannot yet generate code for `Root`: mock built after records refused (notLaidOut). Please file an issue with this graph.")

	// MARK: Private

	private static let floorSeedCount: UInt64 = 200
	/// The first seed that draws the C-75 fixture `holeBuiltOnTwoCyclesThroughOneType` exactly.
	private static let holeBuiltOnTwoCyclesThroughOneTypeSeed: UInt64 = 323
	/// Half of the 158 of the 200 the tool accepts today.
	private static let acceptedSeedFloor = 79
	private static let oracleBatchSize: UInt64 = 16

	/// Records an issue for every seed whose outcome is not its known issue, and for every known issue among the seeds
	/// that no longer fails. A known failure is expected only while compiles are checked.
	private static func expectOnlyKnownIssues(_ outcomes: [UInt64: GraphFuzzerHoleOnTwoCyclesOracle.Outcome]) {
		for (seed, outcome) in outcomes.sorted(by: { $0.key < $1.key }) {
			if let knownIssue = knownIssues[seed] {
				#expect(outcome == knownIssue || !compileVerificationIsEnabled, "Seed \(seed) no longer fails as its known issue says; it shows \(outcome)")
			} else {
				#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
			}
		}
	}
}

/// The seeds `SafeDIToolGraphFuzzerHoleOnTwoCyclesDrawTests`' long run draws, read from `SAFEDI_HOLE_ON_TWO_CYCLES_FROM` and
/// `SAFEDI_HOLE_ON_TWO_CYCLES_COUNT`.
struct HoleOnTwoCyclesLongRun {
	let from: UInt64
	let count: UInt64

	static var current: HoleOnTwoCyclesLongRun? {
		let environment = ProcessInfo.processInfo.environment
		guard let from = environment["SAFEDI_HOLE_ON_TWO_CYCLES_FROM"].flatMap(UInt64.init), let count = environment["SAFEDI_HOLE_ON_TWO_CYCLES_COUNT"].flatMap(UInt64.init) else { return nil }
		return HoleOnTwoCyclesLongRun(from: from, count: count)
	}
}
