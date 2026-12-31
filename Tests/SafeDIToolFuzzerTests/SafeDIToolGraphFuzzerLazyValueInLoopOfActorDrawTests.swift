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

import Testing
@testable import SafeDIToolTestSupport

/// The draw of a library’s loop whose actor takes a value that the root holds (`GraphFuzzerLazyValueInLoopOfActorDraw`), judged by
/// the template’s oracle (`GraphFuzzerTemplateOracle`).
struct SafeDIToolGraphFuzzerLazyValueInLoopOfActorDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLazyValueInLoopOfActorDraw.draw(seed: seed)
			let second = GraphFuzzerLazyValueInLoopOfActorDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLazyValueInLoopOfActorDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLazyValueInLoopOfActorDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLazyValueInLoopOfActorDraw.probePath(of: first) == GraphFuzzerLazyValueInLoopOfActorDraw.probePath(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLazyValueInLoopOfActorDraw.draw(seed:))
		for isLampLazy in [false, true] {
			for isEntryBuilder in [false, true] {
				let draws = draws.filter { $0.typesAreInLibraries && $0.isLampLazy == isLampLazy && $0.isEntryBuilder == isEntryBuilder }
				let shape = "lazy lamp \(isLampLazy), builder \(isEntryBuilder)"
				for isDrawn in [false, true] {
					#expect(draws.contains { $0.opensStudyLater == isDrawn }, "\(shape), study later \(isDrawn)")
					#expect(draws.contains { $0.mayLampBeMissing == isDrawn }, "\(shape), only if available \(isDrawn)")
					#expect(draws.contains { $0.propertiesAreReversed == isDrawn }, "\(shape), reversed \(isDrawn)")
					#expect(draws.contains { $0.doesDenTakeLamp == isDrawn }, "\(shape), taken by the den \(isDrawn)")
				}
				for classesBetween in 0..<3 {
					#expect(draws.contains { $0.classesBetween == classesBetween }, "\(shape), \(classesBetween) classes")
				}
			}
		}
		#expect(draws.contains { !$0.typesAreInLibraries })
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLazyValueInLoopOfActorDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerLazyValueInLoopOfActorDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherCount() async throws {
		let draws = (UInt64(0)..<3).map(GraphFuzzerLazyValueInLoopOfActorDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			let probePath = GraphFuzzerLazyValueInLoopOfActorDraw.probePath(of: draw)
			return GraphFuzzerTemplateOracle.Graph(
				name: "lazy value in loop of actor seed \(draw.seed)",
				modules: GraphFuzzerLazyValueInLoopOfActorDraw.modules(of: draw),
				probePaths: [GraphFuzzerTemplateDraw.ProbePath(name: probePath.name, expression: probePath.expression, expected: "another count")],
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects another count: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor’s batch judges.
	private static let floorSeedCount: UInt64 = 60
}
