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

/// The "only if available on a cycle" draw (`GraphFuzzerOnlyIfAvailableOnCycleDraw`): a receive only if available of a
/// label on a type that a cycle builds again, judged by `GraphFuzzerOnlyIfAvailableOnCycleOracle`.
struct SafeDIToolGraphFuzzerOnlyIfAvailableOnCycleDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerOnlyIfAvailableOnCycleDraw.draw(seed: seed)
			let second = GraphFuzzerOnlyIfAvailableOnCycleDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerOnlyIfAvailableOnCycleDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerOnlyIfAvailableOnCycleDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerOnlyIfAvailableOnCycleDraw.probePaths(of: first) == GraphFuzzerOnlyIfAvailableOnCycleDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerOnlyIfAvailableOnCycleDraw.draw(seed:))
		for receivesErased in [false, true] {
			for receivesRenamed in [false, true] {
				for receiveComesFirst in [false, true] {
					#expect(draws.contains { $0.receivesErased == receivesErased && $0.receivesRenamed == receivesRenamed && $0.receiveComesFirst == receiveComesFirst }, "erased \(receivesErased) renamed \(receivesRenamed) first \(receiveComesFirst)")
				}
				for rootTarget in [nil, GraphFuzzerOnlyIfAvailableOnCycleDraw.Form.value, .lazy] {
					#expect(draws.contains { $0.receivesErased == receivesErased && $0.receivesRenamed == receivesRenamed && $0.rootTarget == rootTarget }, "erased \(receivesErased) renamed \(receivesRenamed) sibling \(String(describing: rootTarget))")
				}
			}
		}
		for cycleLength in 1...2 {
			#expect(draws.contains { $0.cycle.count == cycleLength }, "cycle of \(cycleLength)")
		}
		// Lazy and direct cycle edges: every edge an `Instantiator`, and a value on each side of the cycle.
		#expect(draws.contains { !$0.cycleForms.contains(.value) })
		#expect(draws.contains { $0.cycleForms.first == .value })
		#expect(draws.contains { $0.cycleForms.last == .value })
		for parentCount in 1...2 {
			#expect(draws.contains { $0.parentCount == parentCount }, "\(parentCount) parents")
		}
		for rootFlow in [nil, GraphFuzzerOnlyIfAvailableOnCycleDraw.Form.value, .instantiator] {
			#expect(draws.contains { $0.rootFlow == rootFlow }, "flow \(String(describing: rootFlow))")
		}
		for rootEditor in [nil, GraphFuzzerOnlyIfAvailableOnCycleDraw.Form.value, .instantiator] {
			#expect(draws.contains { $0.rootEditor == rootEditor }, "editor \(String(describing: rootEditor))")
		}
		#expect(draws.contains { $0.flowBuildsTargetLazily })
		#expect(draws.contains { !$0.flowBuildsTargetLazily })
		#expect(draws.contains { $0.editorReceivesFlow })
		#expect(draws.contains { $0.editorBuildsFlow })
		#expect(draws.contains { $0.rootOrderReversed })
		#expect(draws.contains { !$0.rootOrderReversed })
		#expect(draws.contains { $0.isOwnLabelBeneathLazySibling })
		#expect(draws.contains { $0.isErasedOwnLabelBesideSibling })
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerOnlyIfAvailableOnCycleOracle.isAccepted(GraphFuzzerOnlyIfAvailableOnCycleDraw.draw(seed: seed))
		}
		let acceptedCount = accepted.count(where: \.self)
		#expect(acceptedCount >= Self.acceptedSeedFloor, "\(acceptedCount) of \(seeds.count) accepted")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcome_failsOnlyAsKnownIssues_forTheOracleBatch() async throws {
		let seeds = Array(UInt64(0)..<Self.oracleBatchSize)
		let outcomes = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerOnlyIfAvailableOnCycleOracle.outcome(of: GraphFuzzerOnlyIfAvailableOnCycleDraw.draw(seed: seed))
		}
		Self.expectOnlyKnownIssues(Dictionary(uniqueKeysWithValues: zip(seeds, outcomes)))
	}

	@Test(arguments: Self.reFindingSeeds)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcome_passes_forTheSeedsThatReFindTheFixes(seed: UInt64) async throws {
		// With the fix that passes `nil` to a type built beneath its own label reverted, seeds 52 and 147 read `Root`'s lazy
		// `target` in the `Target` that `Editor` builds as `target`, which is still being built there. With the fix that hands
		// a cycle what a receive of its own label reads reverted, seeds 95, 121 and 149, whose `Target` receives `target`
		// erased under that same label, read `nil` in the `Target` the cycle builds again beneath `Flow`, where the first
		// `Target` reads the `target` above `Flow`.
		let outcome = try await GraphFuzzerOnlyIfAvailableOnCycleOracle.outcome(of: GraphFuzzerOnlyIfAvailableOnCycleDraw.draw(seed: seed))
		#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
	}

	@Test(.enabled(if: OnlyIfAvailableOnCycleLongRun.current != nil, "Set SAFEDI_ONLY_IF_AVAILABLE_ON_CYCLE_FROM and SAFEDI_ONLY_IF_AVAILABLE_ON_CYCLE_COUNT to run"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func longRun_findsNoUnknownFailures_whenEnabledByEnvironment() async throws {
		let configuration = try #require(OnlyIfAvailableOnCycleLongRun.current)
		let seeds = Array(configuration.from..<(configuration.from + configuration.count))
		let outcomes = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerOnlyIfAvailableOnCycleOracle.outcome(of: GraphFuzzerOnlyIfAvailableOnCycleDraw.draw(seed: seed))
		}
		for (seed, outcome) in zip(seeds, outcomes) where outcome != .passed {
			print("only-if-available-on-cycle seed \(seed): \(outcome)\n\(GraphFuzzerOnlyIfAvailableOnCycleDraw.draw(seed: seed))")
		}
		print("only-if-available-on-cycle seeds \(configuration.from)..<\(configuration.from + configuration.count): accepted \(outcomes.count(where: \.isAccepted)), passed \(outcomes.count { $0 == .passed })")
		Self.expectOnlyKnownIssues(Dictionary(uniqueKeysWithValues: zip(seeds, outcomes)))
	}

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome. A fix that clears one fails
	/// `outcome_failsOnlyAsKnownIssues_forTheOracleBatch`, so the entry goes with the fix.
	static let knownIssues: [UInt64: GraphFuzzerOnlyIfAvailableOnCycleOracle.Outcome] = [
		// `Target` receives `target` erased under that same label, declared before its edge into the cycle: the `Target` the
		// cycle builds again beneath `Flow` reads `nil`, where the first one reads the `target` above `Flow`. Declared after
		// the edge (seeds 95, 121, 149), it reads that `target`, as 2.4.5 does.
		17: .readsOtherValues(causeLine: #"Root editorBuilder flowBuilder targetBuilder detailBuilder targetBuilder: reads String "nil" where the draw reads n1.target"#),
		48: .readsOtherValues(causeLine: #"Root flowBuilder targetBuilder detail targetBuilder: reads String "nil" where the draw reads n0.target"#),
		94: .readsOtherValues(causeLine: #"Root flow targetBuilder detail panelBuilder targetBuilder: reads String "nil" where the draw reads n0.target"#),
		111: .readsOtherValues(causeLine: #"Root editor flowBuilder targetBuilder detailBuilder targetBuilder: reads String "nil" where the draw reads n1.target"#),
		151: .readsOtherValues(causeLine: #"Root flow targetBuilder detailBuilder targetBuilder: reads String "nil" where the draw reads n0.target"#),
		170: .readsOtherValues(causeLine: #"Root editorBuilder flowBuilder targetBuilder detail targetBuilder: reads String "nil" where the draw reads n1.target"#),
		172: .readsOtherValues(causeLine: #"Root flowBuilder targetBuilder detail targetBuilder: reads String "nil" where the draw reads n0.target"#),
		183: .readsOtherValues(causeLine: #"Root flow targetBuilder detailBuilder targetBuilder: reads String "nil" where the draw reads n0.target"#),
		// The erased receive under its own label, where `Flow` builds `Target` by value or `Root`'s `target` is lazy: the tool
		// rejects the label as hidden in the chain the cycle closes, where it accepts the same graph with `Flow`'s
		// `Instantiator` and `Root`'s `target` by value.
		2: .rejected(causeLine: "App.swift:33:5: error: @Received property `target: Target` is hidden in chain: Root -> Flow -> Instantiator<Target> -> Instantiator<Detail> -> Target. `Target` declares `target: (any Displayable)?` with the same label, so the types below `Target` receive `target: (any Displayable)?` instead. Give `target: (any Displayable)?` on `Target` a different label to fix."),
		7: .rejected(causeLine: "App.swift:32:5: error: @Received property `target: Target` is hidden in chain: Root -> Flow -> Target -> Detail -> Target. `Target` declares `target: (any Displayable)?` with the same label, so the types below `Target` receive `target: (any Displayable)?` instead. Give `target: (any Displayable)?` on `Target` a different label to fix."),
		14: .rejected(causeLine: "App.swift:33:5: error: @Received property `target: Target` is hidden in chain: Root -> Flow -> Target -> Detail -> Target. `Target` declares `target: (any Displayable)?` with the same label, so the types below `Target` receive `target: (any Displayable)?` instead. Give `target: (any Displayable)?` on `Target` a different label to fix."),
		// A production tree node records cannot lay out, all with `Root`'s `target` lazy: SafeDI refuses `Root`.
		4: .rejected(causeLine: "App.swift:5:1: error: SafeDI cannot yet generate code for `Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
	]

	// MARK: Private

	private static let floorSeedCount: UInt64 = 200
	/// Half of the 168 of the 200 the tool accepts today.
	private static let acceptedSeedFloor = 84
	private static let oracleBatchSize: UInt64 = 16
	/// The seeds that fail with a fix reverted and pass with it (`outcome_passes_forTheSeedsThatReFindTheFixes`).
	private static let reFindingSeeds: [UInt64] = [52, 95, 121, 147, 149]

	/// Records an issue for every seed whose outcome is not its known issue, and for every known issue among the seeds
	/// that no longer fails. A known failure is expected only while compiles are checked.
	private static func expectOnlyKnownIssues(_ outcomes: [UInt64: GraphFuzzerOnlyIfAvailableOnCycleOracle.Outcome]) {
		for (seed, outcome) in outcomes.sorted(by: { $0.key < $1.key }) {
			if let knownIssue = knownIssues[seed] {
				#expect(outcome == knownIssue || !compileVerificationIsEnabled, "Seed \(seed) no longer fails as its known issue says; it shows \(outcome)")
			} else {
				#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
			}
		}
	}
}

/// The seeds `SafeDIToolGraphFuzzerOnlyIfAvailableOnCycleDrawTests`' long run draws, read from
/// `SAFEDI_ONLY_IF_AVAILABLE_ON_CYCLE_FROM` and `SAFEDI_ONLY_IF_AVAILABLE_ON_CYCLE_COUNT`.
struct OnlyIfAvailableOnCycleLongRun {
	let from: UInt64
	let count: UInt64

	static var current: OnlyIfAvailableOnCycleLongRun? {
		let environment = ProcessInfo.processInfo.environment
		guard let from = environment["SAFEDI_ONLY_IF_AVAILABLE_ON_CYCLE_FROM"].flatMap(UInt64.init), let count = environment["SAFEDI_ONLY_IF_AVAILABLE_ON_CYCLE_COUNT"].flatMap(UInt64.init) else { return nil }
		return OnlyIfAvailableOnCycleLongRun(from: from, count: count)
	}
}
