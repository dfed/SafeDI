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

/// The draw of a place in a library’s loop that several ways lead to (`GraphFuzzerLampBesidePlaceReachedTwiceDraw`), judged by
/// the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue, and
///   `outcomes_areRightOrRefused_inTheFloorsSeeds` judges every seed.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test names the seeds that
///   pass and that are refused because of a fix.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…` and the check that a wrong expectation fails: they test the oracle, which is the
///   template’s own, in `SafeDIToolGraphFuzzerTemplateDrawTests`.
///
/// The seeds that find a fault again, each with what became of its graph before the fix:
/// - 8, 20 and 39: a way on which a type makes a lamp nearer to the place was taken for one that loses the round’s, and SafeDI
///   refused the graph.
/// - 2 and 32: a call beside the loop that the same fill serves was taken for the loop coming round without its lamp, and SafeDI
///   refused the graph.
/// - 121, 127, 130, 136 and 142: only one of two ways to the handle makes a lamp of its own, and the handle on the other silently
///   got the root’s.
/// - 128, 149 and 161: a library type opens the place both in a `@Sendable` function and outside one, and SafeDI refused the graph.
/// - 135 and 156: another library’s `Sendable` builder leaves out the lamp of the round, and the handle silently got none.
/// - 181, 186, 190, 194, 195 and 206: a feature takes its caller’s lamp in a wrapper that a `Sendable` builder captures, and the
///   wrapper was a plain one, so that Swift refused the generated code.
struct SafeDIToolGraphFuzzerLampBesidePlaceReachedTwiceDrawTests {
	typealias Drawing = GraphFuzzerLampBesidePlaceReachedTwiceDraw

	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = Drawing.draw(seed: seed)
			let second = Drawing.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(Drawing.modules(of: first).map(\.swiftFileContentByFilePath) == Drawing.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(Drawing.probePaths(of: first) == Drawing.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		for makers in Drawing.Makers.allCases {
			#expect(Self.draws.count { $0.makers == makers } >= 5, "\(makers)")
		}
		for form in Drawing.Form.allCases {
			#expect(Self.draws.count { $0.doorForm == form } >= 10, "place \(form)")
		}
		for isDrawn in [false, true] {
			#expect(Self.draws.count { $0.handleRequiresLamp == isDrawn } >= 10, "required \(isDrawn)")
			#expect(Self.draws.contains { ($0.formsOfWaysBack.count == 2) == isDrawn }, "two ways back \(isDrawn)")
			for name in ["Bases", "Rooms"] {
				#expect(Self.draws.contains { $0.modules.map(\.name).contains(name) == isDrawn }, "\(name) \(isDrawn)")
			}
			for name in ["Annex", "Frame", "Passage", "Porch", "Study"] {
				#expect(Self.draws.contains { $0.modules.flatMap(\.types).map(\.name).contains(name) == isDrawn }, "\(name) \(isDrawn)")
			}
		}
		for family in Drawing.Family.allCases {
			#expect(Self.draws.count { $0.family == family } >= 15, "\(family)")
			for form in [Drawing.Form.instantiator, .sendableInstantiator] {
				#expect(Self.draws.contains { draw in
					draw.family == family && draw.modules.flatMap(\.types).flatMap(\.members).contains { member in
						switch member {
						case let .place(_, _, _, formOfPlace): formOfPlace == form
						case .lamp, .receivedLamp, .type: false
						}
					}
				}, "\(family), place \(form)")
			}
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(Self.draws.count { $0.integration == integration } >= 10, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. A graph that SafeDI doesn’t refuse hands every handle the
	/// lamp of the nearest type above that makes one.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_areRightOrRefused_inTheFloorsSeeds() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.draws.map(Drawing.graph(of:)))
		var passedSeeds = Set<UInt64>()
		for (draw, outcome) in zip(Self.draws, outcomes) {
			switch outcome {
			case .passed:
				passedSeeds.insert(draw.seed)
			case .rejected:
				continue
			case .valuesNotJudged, .generatedCodeDoesNotCompile, .generatedCodeDrawsWarning, .probesDoNotRun, .readsOtherValues, .noProbes:
				Issue.record("Seed \(draw.seed) fails: \(outcome)")
			}
		}
		#expect(passedSeeds == Self.passedSeeds, "Passed: \(passedSeeds.sorted())")
	}

	// MARK: Private

	/// How many seeds, from 0, the floor’s batch judges.
	private static let floorSeedCount: UInt64 = 230
	private static let passedSeeds: Set<UInt64> = [
		2, 4, 7, 8, 11, 14, 19, 20, 22, 26, 28, 29, 30, 31, 32, 33, 39, 40, 46, 48,
		51, 54, 55, 57, 62, 63, 66, 67, 69, 70, 75, 76, 77, 79, 81, 82, 83, 84, 87, 88,
		92, 93, 95, 96, 97, 98, 101, 102, 103, 107, 111, 112, 114, 115, 118, 122, 126, 128, 129, 131,
		146, 147, 148, 149, 150, 151, 153, 154, 155, 157, 158, 160, 161, 164, 165, 171, 172, 175, 176, 181,
		183, 185, 186, 188, 189, 190, 193, 194, 195, 198, 200, 201, 202, 203, 205, 206, 208, 209, 210, 211,
		214, 215, 216, 217, 218, 219, 222, 223, 224, 225, 226, 227, 228, 229,
	]
	private static let draws = (0..<floorSeedCount).map(Drawing.draw(seed:))
}
