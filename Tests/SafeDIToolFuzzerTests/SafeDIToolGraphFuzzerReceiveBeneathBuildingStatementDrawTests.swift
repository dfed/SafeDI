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

/// The "receive beneath a building statement" draw (`GraphFuzzerReceiveBeneathBuildingStatementDraw`): a receive only if
/// available of a label beneath the statement still building it, inside a cycle that closes above that statement, judged
/// by `GraphFuzzerReceiveBeneathBuildingStatementOracle`.
struct SafeDIToolGraphFuzzerReceiveBeneathBuildingStatementDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerReceiveBeneathBuildingStatementDraw.draw(seed: seed)
			let second = GraphFuzzerReceiveBeneathBuildingStatementDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerReceiveBeneathBuildingStatementDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerReceiveBeneathBuildingStatementDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerReceiveBeneathBuildingStatementDraw.probePaths(of: first) == GraphFuzzerReceiveBeneathBuildingStatementDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerReceiveBeneathBuildingStatementDraw.draw(seed:))
		for (before, after) in [(true, false), (false, true), (true, true)] {
			for receivesRenamed in [false, true] {
				#expect(draws.contains { $0.shelfBeforeTray == before && $0.shelfAfterTray == after && $0.receivesRenamed == receivesRenamed }, "before \(before) after \(after) renamed \(receivesRenamed)")
			}
		}
		for form in GraphFuzzerReceiveBeneathBuildingStatementDraw.Form.allCases {
			#expect(draws.contains { $0.trayShelf == form }, "tray's shelf \(form)")
			#expect(draws.contains { $0.shelfGadget == form }, "shelf's gadget \(form)")
			#expect(draws.contains { $0.rootHub == form }, "root's hub \(form)")
		}
		#expect(draws.contains { $0.shelfBeforeTray && $0.buildsWidget })
		#expect(draws.contains { $0.shelfBeforeTray && !$0.buildsWidget })
		#expect(draws.contains { $0.isReceiveBeneathBuildingStatementBesideBothBuilders })
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerReceiveBeneathBuildingStatementOracle.isAccepted(GraphFuzzerReceiveBeneathBuildingStatementDraw.draw(seed: seed))
		}
		let acceptedCount = accepted.count(where: \.self)
		#expect(acceptedCount >= Self.acceptedSeedFloor, "\(acceptedCount) of \(seeds.count) accepted")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsTheSeedsThatReFindTheFix() async throws {
		// With the fix that stops a production look-up at the statement still building the body reverted, these seeds are
		// refused: "production root tree (kind notLaidOut)".
		for seed in Self.reFindingSeeds {
			#expect(try await GraphFuzzerReceiveBeneathBuildingStatementOracle.isAccepted(GraphFuzzerReceiveBeneathBuildingStatementDraw.draw(seed: seed)), "Seed \(seed)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator, so that each failure is a known issue and each known
	/// issue still fails as it says.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let outcomes = try await GraphFuzzerReceiveBeneathBuildingStatementOracle.outcomes(of: seeds.map(GraphFuzzerReceiveBeneathBuildingStatementDraw.draw(seed:)))
		#expect(Self.knownIssues.keys.allSatisfy { $0 < Self.floorSeedCount }, "Every known issue is among the seeds judged")
		// The graphs whose values the oracle compared: a draw whose oracle judges nothing fails here.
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

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerReceiveBeneathBuildingStatementOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerReceiveBeneathBuildingStatementDraw.draw(seed:)))
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome. A fix that clears one fails
	/// `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`, so the entry goes with the fix.
	static let knownIssues: [UInt64: GraphFuzzerReceiveBeneathBuildingStatementOracle.Outcome] = [:]

	// MARK: Private

	private static let floorSeedCount: UInt64 = 60
	/// Half of the 60 the tool accepts today.
	private static let acceptedSeedFloor = 30
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// The seeds that are refused with the fix reverted and accepted with it (`isAccepted_acceptsTheSeedsThatReFindTheFix`).
	private static let reFindingSeeds: [UInt64] = [1, 7, 11, 48, 58]
}
