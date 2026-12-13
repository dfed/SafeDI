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

/// The "root builders sharing one loop function" draw (`GraphFuzzerSharedLoopFunctionDraw`): a production root whose
/// builders of one loop share one function, judged by `GraphFuzzerSharedLoopFunctionOracle`.
struct SafeDIToolGraphFuzzerSharedLoopFunctionDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerSharedLoopFunctionDraw.draw(seed: seed)
			let second = GraphFuzzerSharedLoopFunctionDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerSharedLoopFunctionDraw.files(of: first) == GraphFuzzerSharedLoopFunctionDraw.files(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsPinnedCountsOfEachShape_inTheFloorsSeeds() {
		// The draw is deterministic, so a change in its shares is a reviewed diff. Every count is above zero, so each shape
		// is drawn in the floor's seeds.
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerSharedLoopFunctionDraw.draw(seed:))
		let copyCounts = (1...3).map { copyCount in draws.count { $0.copyCount == copyCount } }
		#expect(copyCounts == [68, 69, 63])
		// Graphs holding a copy of one, two and three builders.
		let builderCounts = (1...3).map { builderCount in
			draws.count { draw in draw.builderCounts.firstIndex(of: builderCount) != nil }
		}
		#expect(builderCounts == [62, 122, 123])
		let sharingCount = draws.count { $0.sharesALoopFunction }
		#expect(sharingCount == 184)
		// A copy built by one builder beside a copy whose builders share a function.
		let sharingBesideSingleCount = draws.count { $0.sharesALoopFunction && $0.builderCounts.firstIndex(of: 1) != nil }
		#expect(sharingBesideSingleCount == 46)
		// Builders of two copies interleaved, and a copy's builders in an order other than their labels'.
		let interleavedCount = draws.count { draw in zip(draw.builders, draw.builders.dropFirst()).first { $0.copy > $1.copy } != nil }
		#expect(interleavedCount == 119)
		let kindsReorderedCount = draws.count { draw in zip(draw.builders, draw.builders.dropFirst()).first { $0.copy == $1.copy && $0.kind > $1.kind } != nil }
		#expect(kindsReorderedCount == 100)
		let ownFilesCount = draws.count { $0.declaresEachCopyInItsOwnFile }
		#expect(ownFilesCount == 81)
	}

	@Test
	func draw_drawsRowOneNinetysFixture_forItsSeed() {
		// Two builders of one copy, in `Root.swift`: the fixture the line before the nested layout refused
		// ("production root tree (kind notLaidOut)"), which the oracle batch judges too.
		let draw = GraphFuzzerSharedLoopFunctionDraw.draw(seed: Self.rowOneNinetySeed)
		#expect(draw.copyCount == 1)
		#expect(draw.builders.count == 2)
		#expect(!draw.declaresEachCopyInItsOwnFile)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerSharedLoopFunctionOracle.isAccepted(GraphFuzzerSharedLoopFunctionDraw.draw(seed: seed))
		}
		let acceptedCount = accepted.count(where: \.self)
		#expect(acceptedCount >= Self.acceptedSeedFloor, "\(acceptedCount) of \(seeds.count) accepted")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcome_passes_forTheOracleBatch() async throws {
		// Seeds 0 to 9, which hold row 190's seed.
		let seeds = Array(UInt64(0)..<Self.oracleBatchSize)
		#expect(seeds.contains(Self.rowOneNinetySeed))
		let outcomes = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerSharedLoopFunctionOracle.outcome(of: GraphFuzzerSharedLoopFunctionDraw.draw(seed: seed))
		}
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
		let judgedCount = outcomes.count { $0 == .passed }
		#expect(judgedCount >= Self.judgedGraphFloor, "\(judgedCount) of \(seeds.count) graphs judged and passed")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcome_readsOtherValues_whenSharedFunctionsLoopMateReadsAnotherT3() async throws {
		// Row 190's fixture, with the generated code edited so that `T6x1`, built inside the shared function, reads a fresh
		// `T3x1` as its `t3Alias` rather than the forwarded one: the three routes through `T6x1` read another value.
		let outcome = try await GraphFuzzerSharedLoopFunctionOracle.outcome(of: GraphFuzzerSharedLoopFunctionDraw.draw(seed: Self.rowOneNinetySeed)) {
			$0.replacingOccurrences(of: "let t3Alias: T3x1? = t3 // Declared as T6x1.t3Alias", with: "let t3Alias: T3x1? = T3x1() // Declared as T6x1.t3Alias")
		}
		#expect(outcome == .readsOtherValues(causeLine: "Expected:\nprobe copy 1\nString \"tttt tttt\"\nDescribed:\nprobe copy 1\nString \"tfff tfff\"\n"))
	}

	@Test(.enabled(if: SharedLoopFunctionLongRun.current != nil, "Set SAFEDI_SHARED_LOOP_FUNCTION_FROM and SAFEDI_SHARED_LOOP_FUNCTION_COUNT to run"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func longRun_findsNoFailures_whenEnabledByEnvironment() async throws {
		let configuration = try #require(SharedLoopFunctionLongRun.current)
		// A run of no seeds judges nothing, so it fails rather than passes.
		try #require(configuration.count >= 1, "SAFEDI_SHARED_LOOP_FUNCTION_COUNT must be at least 1")
		let seeds = Array(configuration.from..<(configuration.from + configuration.count))
		let outcomes = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerSharedLoopFunctionOracle.outcome(of: GraphFuzzerSharedLoopFunctionDraw.draw(seed: seed))
		}
		for (seed, outcome) in zip(seeds, outcomes) where outcome != .passed {
			print("shared-loop-function seed \(seed): \(outcome)\n\(GraphFuzzerSharedLoopFunctionDraw.draw(seed: seed))")
		}
		print("shared-loop-function seeds \(configuration.from)..<\(configuration.from + configuration.count): accepted \(outcomes.count(where: \.isAccepted)), passed \(outcomes.count { $0 == .passed })")
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	// MARK: Private

	private static let floorSeedCount: UInt64 = 200
	/// The first seed that draws row 190's fixture: two builders of one copy, in `Root.swift`.
	private static let rowOneNinetySeed: UInt64 = 6
	/// Every one of the 200, which the tool accepts today; the line before the nested layout accepted only the 16
	/// that share no function.
	private static let acceptedSeedFloor = 200
	/// The oracle batch: seeds 0 to 9.
	private static let oracleBatchSize: UInt64 = 10
	/// The fewest graphs whose values the oracle batch must judge and pass (fuzzer-corpora.md, "Floors beside the pins").
	private static let judgedGraphFloor = 10
}

/// The seeds `SafeDIToolGraphFuzzerSharedLoopFunctionDrawTests`' long run draws, read from
/// `SAFEDI_SHARED_LOOP_FUNCTION_FROM` and `SAFEDI_SHARED_LOOP_FUNCTION_COUNT`.
struct SharedLoopFunctionLongRun {
	let from: UInt64
	let count: UInt64

	static var current: SharedLoopFunctionLongRun? {
		let environment = ProcessInfo.processInfo.environment
		guard let from = environment["SAFEDI_SHARED_LOOP_FUNCTION_FROM"].flatMap(UInt64.init), let count = environment["SAFEDI_SHARED_LOOP_FUNCTION_COUNT"].flatMap(UInt64.init) else { return nil }
		return SharedLoopFunctionLongRun(from: from, count: count)
	}
}
