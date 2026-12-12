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

	/// Judges every seed of the floor, in one batch of the comparator, so that each failure is a known issue and each known
	/// issue still fails as it says.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let outcomes = try await GraphFuzzerOnlyIfAvailableOnCycleOracle.outcomes(of: seeds.map(GraphFuzzerOnlyIfAvailableOnCycleDraw.draw(seed:)))
		#expect(Self.knownIssues.keys.allSatisfy { $0 < Self.floorSeedCount }, "Every known issue is among the seeds judged")
		// The graphs whose values the identity-read oracle compared: a draw whose oracle judges nothing fails here.
		let judgedCount = outcomes.count { outcome in
			switch outcome {
			case .passed, .readsOtherValues:
				true
			case .valuesNotJudged, .rejected, .generatedCodeDoesNotCompile, .probesDoNotRun:
				false
			}
		}
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) of \(seeds.count) judged")
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == Self.knownIssues[seed] ?? .passed, "Seed \(seed) fails otherwise than its known issue says: \(outcome)")
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFixes() async throws {
		// With the fix that passes `nil` to a type built beneath its own label reverted, seeds 52 and 147 read `Root`'s lazy
		// `target` in the `Target` that `Editor` builds as `target`, which is still being built there. With the fix that hands
		// a cycle what a receive of its own label reads reverted, seeds 95, 121 and 149, whose `Target` receives `target`
		// erased under that same label, read `nil` in the `Target` the cycle builds again beneath `Flow`, where the first
		// `Target` reads the `target` above `Flow`.
		let outcomes = try await GraphFuzzerOnlyIfAvailableOnCycleOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerOnlyIfAvailableOnCycleDraw.draw(seed:)))
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerOnlyIfAvailableOnCycleOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerOnlyIfAvailableOnCycleDraw.draw(seed:)))
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome. A fix that clears one fails
	/// `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`, so the entry goes with the fix.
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
		// The erased receive under its own label, declared again along the branch the cycle closes: the tool rejects the
		// label as hidden in that chain, as 2.4.5 rejects the unrolled form. Intended, so these stay listed with no fix to come.
		2: .rejected(causeLine: "App.swift:33:5: error: @Received property `target: S2_Target` is hidden in chain: S2_Root -> S2_Flow -> Instantiator<S2_Target> -> Instantiator<S2_Detail> -> S2_Target. `S2_Target` declares `target: (any S2_Displayable)?` with the same label, so the types below `S2_Target` receive `target: (any S2_Displayable)?` instead. Give `target: (any S2_Displayable)?` on `S2_Target` a different label to fix."),
		7: .rejected(causeLine: "App.swift:32:5: error: @Received property `target: S7_Target` is hidden in chain: S7_Root -> S7_Flow -> S7_Target -> S7_Detail -> S7_Target. `S7_Target` declares `target: (any S7_Displayable)?` with the same label, so the types below `S7_Target` receive `target: (any S7_Displayable)?` instead. Give `target: (any S7_Displayable)?` on `S7_Target` a different label to fix."),
		14: .rejected(causeLine: "App.swift:33:5: error: @Received property `target: S14_Target` is hidden in chain: S14_Root -> S14_Flow -> S14_Target -> S14_Detail -> S14_Target. `S14_Target` declares `target: (any S14_Displayable)?` with the same label, so the types below `S14_Target` receive `target: (any S14_Displayable)?` instead. Give `target: (any S14_Displayable)?` on `S14_Target` a different label to fix."),
		28: .rejected(causeLine: "App.swift:32:5: error: @Received property `target: S28_Target` is hidden in chain: S28_Root -> S28_Flow -> Instantiator<S28_Target> -> Instantiator<S28_Detail> -> S28_Panel -> S28_Target. `S28_Target` declares `target: (any S28_Displayable)?` with the same label, so the types below `S28_Target` receive `target: (any S28_Displayable)?` instead. Give `target: (any S28_Displayable)?` on `S28_Target` a different label to fix."),
		31: .rejected(causeLine: "App.swift:43:5: error: @Received property `target: S31_Target` is hidden in chain: S31_Root -> Instantiator<S31_Editor> -> Instantiator<S31_Flow> -> Instantiator<S31_Target> -> Instantiator<S31_Detail> -> Instantiator<S31_Panel> -> S31_Target. `S31_Target` declares `target: (any S31_Displayable)?` with the same label, so the types below `S31_Target` receive `target: (any S31_Displayable)?` instead. Give `target: (any S31_Displayable)?` on `S31_Target` a different label to fix."),
		43: .rejected(causeLine: "App.swift:41:5: error: @Received property `target: S43_Target` is hidden in chain: S43_Root -> Instantiator<S43_Editor> -> Instantiator<S43_Flow> -> S43_Target -> Instantiator<S43_Detail> -> S43_Target. `S43_Target` declares `target: (any S43_Displayable)?` with the same label, so the types below `S43_Target` receive `target: (any S43_Displayable)?` instead. Give `target: (any S43_Displayable)?` on `S43_Target` a different label to fix."),
		54: .rejected(causeLine: "App.swift:44:5: error: @Received property `target: S54_Target` is hidden in chain: S54_Root -> Instantiator<S54_Editor> -> Instantiator<S54_Flow> -> S54_Target -> S54_Detail -> S54_Target. `S54_Target` declares `target: (any S54_Displayable)?` with the same label, so the types below `S54_Target` receive `target: (any S54_Displayable)?` instead. Give `target: (any S54_Displayable)?` on `S54_Target` a different label to fix."),
		55: .rejected(causeLine: "App.swift:48:5: error: @Received property `target: S55_Target` is hidden in chain: S55_Root -> Instantiator<S55_Editor> -> Instantiator<S55_Flow> -> S55_Target -> S55_Detail -> S55_Target. `S55_Target` declares `target: (any S55_Displayable)?` with the same label, so the types below `S55_Target` receive `target: (any S55_Displayable)?` instead. Give `target: (any S55_Displayable)?` on `S55_Target` a different label to fix."),
		73: .rejected(causeLine: "App.swift:32:5: error: @Received property `target: S73_Target` is hidden in chain: S73_Root -> S73_Flow -> S73_Target -> Instantiator<S73_Detail> -> S73_Panel -> S73_Target. `S73_Target` declares `target: (any S73_Displayable)?` with the same label, so the types below `S73_Target` receive `target: (any S73_Displayable)?` instead. Give `target: (any S73_Displayable)?` on `S73_Target` a different label to fix."),
		77: .rejected(causeLine: "App.swift:47:5: error: @Received property `target: S77_Target` is hidden in chain: S77_Root -> S77_Flow -> S77_Target -> Instantiator<S77_Detail> -> Instantiator<S77_Panel> -> S77_Target. `S77_Target` declares `target: (any S77_Displayable)?` with the same label, so the types below `S77_Target` receive `target: (any S77_Displayable)?` instead. Give `target: (any S77_Displayable)?` on `S77_Target` a different label to fix."),
		91: .rejected(causeLine: "App.swift:33:5: error: @Received property `target: S91_Target` is hidden in chain: S91_Root -> S91_Flow -> S91_Target -> Instantiator<S91_Detail> -> S91_Target. `S91_Target` declares `target: (any S91_Displayable)?` with the same label, so the types below `S91_Target` receive `target: (any S91_Displayable)?` instead. Give `target: (any S91_Displayable)?` on `S91_Target` a different label to fix."),
		93: .rejected(causeLine: "App.swift:32:5: error: @Received property `target: S93_Target` is hidden in chain: S93_Root -> S93_Flow -> S93_Target -> Instantiator<S93_Detail> -> S93_Target. `S93_Target` declares `target: (any S93_Displayable)?` with the same label, so the types below `S93_Target` receive `target: (any S93_Displayable)?` instead. Give `target: (any S93_Displayable)?` on `S93_Target` a different label to fix."),
		98: .rejected(causeLine: "App.swift:32:5: error: @Received property `target: S98_Target` is hidden in chain: S98_Root -> Instantiator<S98_Flow> -> Instantiator<S98_Target> -> Instantiator<S98_Detail> -> S98_Target. `S98_Target` declares `target: (any S98_Displayable)?` with the same label, so the types below `S98_Target` receive `target: (any S98_Displayable)?` instead. Give `target: (any S98_Displayable)?` on `S98_Target` a different label to fix."),
		105: .rejected(causeLine: "App.swift:33:5: error: @Received property `target: S105_Target` is hidden in chain: S105_Root -> Instantiator<S105_Flow> -> Instantiator<S105_Target> -> Instantiator<S105_Detail> -> S105_Target. `S105_Target` declares `target: (any S105_Displayable)?` with the same label, so the types below `S105_Target` receive `target: (any S105_Displayable)?` instead. Give `target: (any S105_Displayable)?` on `S105_Target` a different label to fix."),
		106: .rejected(causeLine: "App.swift:48:5: error: @Received property `target: S106_Target` is hidden in chain: S106_Root -> Instantiator<S106_Editor> -> Instantiator<S106_Flow> -> S106_Target -> Instantiator<S106_Detail> -> S106_Target. `S106_Target` declares `target: (any S106_Displayable)?` with the same label, so the types below `S106_Target` receive `target: (any S106_Displayable)?` instead. Give `target: (any S106_Displayable)?` on `S106_Target` a different label to fix."),
		136: .rejected(causeLine: "App.swift:32:5: error: @Received property `target: S136_Target` is hidden in chain: S136_Root -> S136_Flow -> S136_Target -> Instantiator<S136_Detail> -> S136_Target. `S136_Target` declares `target: (any S136_Displayable)?` with the same label, so the types below `S136_Target` receive `target: (any S136_Displayable)?` instead. Give `target: (any S136_Displayable)?` on `S136_Target` a different label to fix."),
		158: .rejected(causeLine: "App.swift:44:5: error: @Received property `target: S158_Target` is hidden in chain: S158_Root -> Instantiator<S158_Editor> -> Instantiator<S158_Flow> -> S158_Target -> Instantiator<S158_Detail> -> S158_Target. `S158_Target` declares `target: (any S158_Displayable)?` with the same label, so the types below `S158_Target` receive `target: (any S158_Displayable)?` instead. Give `target: (any S158_Displayable)?` on `S158_Target` a different label to fix."),
		161: .rejected(causeLine: "App.swift:43:5: error: @Received property `target: S161_Target` is hidden in chain: S161_Root -> Instantiator<S161_Editor> -> Instantiator<S161_Flow> -> S161_Target -> Instantiator<S161_Detail> -> S161_Target. `S161_Target` declares `target: (any S161_Displayable)?` with the same label, so the types below `S161_Target` receive `target: (any S161_Displayable)?` instead. Give `target: (any S161_Displayable)?` on `S161_Target` a different label to fix."),
		164: .rejected(causeLine: "App.swift:42:5: error: @Received property `target: S164_Target` is hidden in chain: S164_Root -> Instantiator<S164_Editor> -> Instantiator<S164_Flow> -> Instantiator<S164_Target> -> Instantiator<S164_Detail> -> S164_Target. `S164_Target` declares `target: (any S164_Displayable)?` with the same label, so the types below `S164_Target` receive `target: (any S164_Displayable)?` instead. Give `target: (any S164_Displayable)?` on `S164_Target` a different label to fix."),
		174: .rejected(causeLine: "App.swift:32:5: error: @Received property `target: S174_Target` is hidden in chain: S174_Root -> S174_Flow -> Instantiator<S174_Target> -> S174_Detail -> Instantiator<S174_Panel> -> S174_Target. `S174_Target` declares `target: (any S174_Displayable)?` with the same label, so the types below `S174_Target` receive `target: (any S174_Displayable)?` instead. Give `target: (any S174_Displayable)?` on `S174_Target` a different label to fix."),
		182: .rejected(causeLine: "App.swift:43:5: error: @Received property `target: S182_Target` is hidden in chain: S182_Root -> Instantiator<S182_Flow> -> S182_Target -> Instantiator<S182_Detail> -> S182_Target. `S182_Target` declares `target: (any S182_Displayable)?` with the same label, so the types below `S182_Target` receive `target: (any S182_Displayable)?` instead. Give `target: (any S182_Displayable)?` on `S182_Target` a different label to fix."),
		191: .rejected(causeLine: "App.swift:47:5: error: @Received property `target: S191_Target` is hidden in chain: S191_Root -> Instantiator<S191_Editor> -> Instantiator<S191_Flow> -> S191_Target -> S191_Detail -> Instantiator<S191_Panel> -> S191_Target. `S191_Target` declares `target: (any S191_Displayable)?` with the same label, so the types below `S191_Target` receive `target: (any S191_Displayable)?` instead. Give `target: (any S191_Displayable)?` on `S191_Target` a different label to fix."),
		198: .rejected(causeLine: "App.swift:33:5: error: @Received property `target: S198_Target` is hidden in chain: S198_Root -> S198_Flow -> Instantiator<S198_Target> -> Instantiator<S198_Detail> -> Instantiator<S198_Panel> -> S198_Target. `S198_Target` declares `target: (any S198_Displayable)?` with the same label, so the types below `S198_Target` receive `target: (any S198_Displayable)?` instead. Give `target: (any S198_Displayable)?` on `S198_Target` a different label to fix."),
		// A production tree node records cannot lay out, all with `Root`'s `target` lazy: SafeDI refuses `Root`.
		4: .rejected(causeLine: "App.swift:5:1: error: SafeDI cannot yet generate code for `S4_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		25: .rejected(causeLine: "App.swift:5:1: error: SafeDI cannot yet generate code for `S25_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		26: .rejected(causeLine: "App.swift:5:1: error: SafeDI cannot yet generate code for `S26_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		40: .rejected(causeLine: "App.swift:5:1: error: SafeDI cannot yet generate code for `S40_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		58: .rejected(causeLine: "App.swift:5:1: error: SafeDI cannot yet generate code for `S58_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		86: .rejected(causeLine: "App.swift:5:1: error: SafeDI cannot yet generate code for `S86_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		99: .rejected(causeLine: "App.swift:5:1: error: SafeDI cannot yet generate code for `S99_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		101: .rejected(causeLine: "App.swift:5:1: error: SafeDI cannot yet generate code for `S101_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		169: .rejected(causeLine: "App.swift:5:1: error: SafeDI cannot yet generate code for `S169_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
	]

	// MARK: Private

	private static let floorSeedCount: UInt64 = 200
	/// Half of the 168 of the 200 the tool accepts today.
	private static let acceptedSeedFloor = 84
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// The seeds that fail with a fix reverted and pass with it (`outcomes_pass_forTheSeedsThatReFindTheFixes`).
	private static let reFindingSeeds: [UInt64] = [52, 95, 121, 147, 149]
}
