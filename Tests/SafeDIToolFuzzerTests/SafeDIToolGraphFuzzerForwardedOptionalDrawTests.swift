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

/// The draw of a mocked type that forwards an optional value which a type beneath it receives only if available
/// (`GraphFuzzerForwardedOptionalDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_judgeAtLeastTheFloor…` and `outcomes_readOtherValues…`: no graph of this draw passes yet (`knownIssues`).
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerForwardedOptionalDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerForwardedOptionalDraw.draw(seed: seed)
			let second = GraphFuzzerForwardedOptionalDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerForwardedOptionalDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerForwardedOptionalDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerForwardedOptionalDraw.probePaths(of: first) == GraphFuzzerForwardedOptionalDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerForwardedOptionalDraw.draw(seed:))
		for isDrawn in [false, true] {
			for wrapper in GraphFuzzerForwardedOptionalDraw.Wrapper.allCases {
				#expect(draws.contains { $0.deskWrapper == wrapper && $0.mockIsPublic == isDrawn }, "\(wrapper) public \(isDrawn)")
				#expect(draws.contains { $0.deskWrapper == wrapper && $0.alcoveForwardsAgain == isDrawn }, "\(wrapper) alcove \(isDrawn)")
				#expect(draws.contains { $0.deskWrapper == wrapper && $0.propertiesAreReversed == isDrawn }, "\(wrapper) reversed \(isDrawn)")
				if wrapper.isBuilder {
					#expect(draws.contains { $0.deskWrapper == wrapper && $0.isInLoop == isDrawn }, "\(wrapper) loop \(isDrawn)")
				}
			}
			for shelf in GraphFuzzerForwardedOptionalDraw.Shelf.allCases {
				#expect(draws.contains { $0.shelf == shelf && $0.mockIsPublic == isDrawn }, "shelf \(shelf) public \(isDrawn)")
				#expect(draws.contains { $0.shelf == shelf && $0.alcoveForwardsAgain == isDrawn }, "shelf \(shelf) alcove \(isDrawn)")
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_isFalse_onlyForTheSeedsThatAreRefusedToday() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerForwardedOptionalDraw.graph(of: GraphFuzzerForwardedOptionalDraw.draw(seed: seed)))
		}
		#expect(zip(seeds, accepted).filter { !$0.1 }.map(\.0) == Self.refusedSeeds)
	}

	@Test
	func knownIssues_areAmongTheFloorsSeeds_forEveryEntry() {
		#expect(Self.knownIssues.keys.allSatisfy { $0 < Self.floorSeedCount }, "Every known issue is among the seeds judged")
	}

	/// Judges every seed of the floor, in one batch of the comparator, so that each failure is a known issue and each known
	/// issue still fails as it says.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		for (seed, outcome) in zip(UInt64(0)..<Self.floorSeedCount, outcomes) {
			#expect(outcome == Self.knownIssues[seed] ?? .passed, "Seed \(seed) fails otherwise than its known issue says: \(outcome)")
		}
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerForwardedOptionalDraw.graph(of: GraphFuzzerForwardedOptionalDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
	/// Seeds of the floor whose graph the tool refuses today.
	private static let refusedSeeds: [UInt64] = []
	/// Seeds of the floor that fail today, and how: the mock of `Room` offers no `lamp_Lamp`, which 2.4.6 offers, so a probe
	/// that sets it does not compile. That is every seed until the mocks written from types' bodies offer it again. The probes
	/// then expect the forwarded lamp where a test sets no override; 2.4.6 hands the readers `nil` there.
	private static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = Dictionary(uniqueKeysWithValues: (0..<floorSeedCount).map { seed in
		let draw = GraphFuzzerForwardedOptionalDraw.draw(seed: seed)
		// The first probe that sets the value: the first one where `Shelf` requires it, and the second one otherwise. It is a
		// parameter of the mock itself where `Shelf` requires it or the mock is public, and an override otherwise.
		let line = draw.shelf == .required ? 8 : 10
		let column = (draw.mockIsPublic || draw.shelf == .required ? 132 : 155) + (seed < 10 ? 0 : 2)
		return (seed, .probesDoNotRun(causeLine: "main.swift:\(line):\(column): error: extra argument 'lamp_S\(seed)_Lamp' in call"))
	})
}
