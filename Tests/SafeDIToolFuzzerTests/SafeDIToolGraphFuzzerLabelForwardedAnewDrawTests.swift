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

/// The draw of a library type that forwards a label and is opened again by the fill of one of its places
/// (`GraphFuzzerLabelForwardedAnewDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_acceptsAtLeastTheFloor…`: `isAccepted_isTrue…` asks more, of every seed.
/// - `knownIssues_areAmongTheFloorsSeeds…`: no seed fails today.
struct SafeDIToolGraphFuzzerLabelForwardedAnewDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLabelForwardedAnewDraw.draw(seed: seed)
			let second = GraphFuzzerLabelForwardedAnewDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLabelForwardedAnewDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLabelForwardedAnewDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLabelForwardedAnewDraw.probePaths(of: first) == GraphFuzzerLabelForwardedAnewDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLabelForwardedAnewDraw.draw(seed:))
		let forms = GraphFuzzerLabelForwardedAnewDraw.PlaceForm.allCases
		for guest in forms {
			for host in forms {
				#expect(draws.contains { $0.guest == guest && $0.host == host }, "\(guest) \(host)")
			}
		}
		for declaring in GraphFuzzerLabelForwardedAnewDraw.Declaring.allCases {
			#expect(draws.contains { $0.isTheFixShape && $0.declaring == declaring }, "declared by \(declaring)")
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.declaring == declaring && $0.integration == integration }, "declared by \(declaring) \(integration)")
			}
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.isTheFixShape && $0.hasDesk == isDrawn }, "desk \(isDrawn)")
			#expect(draws.contains { $0.isTheFixShape && $0.readIsOnlyIfAvailable == isDrawn }, "only if available \(isDrawn)")
			#expect(draws.contains { $0.isTheFixShape && $0.roomsPropertiesAreReversed == isDrawn }, "room reversed \(isDrawn)")
			#expect(draws.contains { $0.isTheFixShape && $0.hostsPropertiesAreReversed == isDrawn }, "host reversed \(isDrawn)")
			#expect(draws.contains { $0.rootsBuilderIsSendable == isDrawn }, "root's builder \(isDrawn)")
			#expect(draws.contains { $0.doorsBuilderIsSendable == isDrawn }, "door's builder \(isDrawn)")
		}
	}

	/// The tool accepts every seed: the graphs it once refused, since `guest` would have read another round's `pass`, too.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_isTrue_forEachOfTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerLabelForwardedAnewDraw.graph(of: GraphFuzzerLabelForwardedAnewDraw.draw(seed: seed)))
		}
		#expect(zip(seeds, accepted).filter { !$0.1 }.map(\.0) == [])
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inEachOfTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		for (seed, outcome) in zip(UInt64(0)..<Self.floorSeedCount, outcomes) {
			#expect(outcome == .passed, "Seed \(seed): \(outcome)")
		}
	}

	/// A draw whose oracle judges too few graphs fails here. It reads the same batch as the test above, compiled once.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_judgeAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let judgedCount = try await Self.floorOutcomes.value.count { $0.isJudged }
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) graphs judged")
	}

	/// Where the fault is, each round after the first silently reads a `pass` of the app's in these seeds.
	@Test
	func reFindingSeeds_areOfTheFixShape_whenDrawn() {
		#expect(!Self.reFindingSeeds.isEmpty)
		for draw in Self.reFindingSeeds.map(GraphFuzzerLabelForwardedAnewDraw.draw(seed:)) {
			#expect(draw.isTheFixShape && draw.declaring != .nobody, "Seed \(draw.seed) is not of the fault's shape")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.passingSeeds.map { seed in
			let draw = GraphFuzzerLabelForwardedAnewDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "seed \(seed)",
				modules: GraphFuzzerLabelForwardedAnewDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLabelForwardedAnewDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "no value") },
			)
		})
		for (seed, outcome) in zip(Self.passingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another value: \(outcome)")
				continue
			}
		}
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerLabelForwardedAnewDraw.graph(of: GraphFuzzerLabelForwardedAnewDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 100
	/// Seeds of the floor that fail where the fault is.
	private static let reFindingSeeds: [UInt64] = [7, 9, 10, 12]
	/// Seeds of the floor that pass, for the check that the oracle can fail.
	private static let passingSeeds: [UInt64] = [0, 1, 3]
	/// The least graphs judged.
	private static let judgedSeedFloor = 100
}
