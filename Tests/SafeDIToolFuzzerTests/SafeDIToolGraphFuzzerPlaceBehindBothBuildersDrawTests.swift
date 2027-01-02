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

/// The draw of a library’s place that is reached inside and outside a `@Sendable` function and filled by another library
/// (`GraphFuzzerPlaceBehindBothBuildersDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without, since the template’s oracle judges the draw, and the suite’s own `draw_…` and
/// `outcomes_…` tests hold the rest:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: `outcomes_passOrAreRefused_inTheFloorsSeeds`
///   expects each seed to pass or to be refused, and the draw has no known issue.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test covers all of the
///   floor’s seeds.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerPlaceBehindBothBuildersDrawTests {
	typealias Drawing = GraphFuzzerPlaceBehindBothBuildersDraw

	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = Drawing.draw(seed: seed)
			let second = Drawing.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(Drawing.modules(of: first).map(\.swiftFileContentByFilePath) == Drawing.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(Drawing.probePath(of: first) == Drawing.probePath(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Drawing.draw(seed:))
		#expect(Set(draws.map(\.rooms.count)) == [2, 3])
		for type in ["Shelf", "Hall", "Den"] {
			#expect(Set(draws.map { $0.propertiesByType[type] == nil }) == [false, true], "\(type)")
		}
		for type in ["Attic", "House", "Lamp", "Hall", "Shop", "Root"] {
			for makesLock in [false, true] {
				#expect(draws.contains { $0.propertiesByType[type]?.contains(.lock(.makes)) == makesLock }, "\(type) makes a lock \(makesLock)")
			}
		}
		for type in ["Attic", "House"] {
			#expect(draws.contains { $0.propertiesByType[type]?.contains(.lock(.receivesIfAvailable)) == true }, "\(type) receives a lock")
		}
		#expect(draws.contains { $0.propertiesByType["Shade"] == [.lock(.receives)] }, "Shade receives a lock, not only if available")
		for holding in Drawing.Holding.allCases {
			#expect(draws.contains { $0.propertiesByType["Shop"]?.contains(.child(label: "house", type: "House", holding: holding)) == true }, "Shop holds the House as \(holding)")
			#expect(draws.contains { $0.propertiesByType["Hall"]?.contains(.child(label: "house", type: "House", holding: holding)) == true }, "Hall holds the House as \(holding)")
		}
		#expect(Set(draws.map(\.opensRoomsThroughBothBuilders)) == [false, true])
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, and one more, in one batch of the comparator: each graph that SafeDI builds hands every shade the nearest
	/// lock above it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrAreRefused_inTheFloorsSeeds() async throws {
		let draws = (Array(UInt64(0)..<Self.floorSeedCount) + [Self.seedOfOneBuilder]).map(Drawing.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(Drawing.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			if case .rejected = outcome, !(Self.reFindingSeeds + [Self.seedOfOneBuilder]).contains(draw.seed) {
				continue
			}
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
		#expect(zip(draws, outcomes).count { draw, outcome in draw.opensRoomsThroughBothBuilders && outcome == .passed } >= 10)
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = Self.reFindingSeeds.prefix(3).map(Drawing.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			let probePath = Drawing.probePath(of: draw)
			return GraphFuzzerTemplateOracle.Graph(
				name: "place behind both builders seed \(draw.seed)",
				modules: Drawing.modules(of: draw),
				integration: draw.integration,
				probePaths: [GraphFuzzerTemplateDraw.ProbePath(name: probePath.name, expression: probePath.expression, expected: "other locks")],
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects other values: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor’s batch judges.
	private static let floorSeedCount: UInt64 = 80

	/// SafeDI stopped these graphs, which build as one module, before a library filled a place behind each of the two builders.
	private static let reFindingSeeds: [UInt64] = [2, 25, 50, 67, 68, 79]

	/// Only one of the `House`’s builders leads to the place here. SafeDI stopped this graph while it asked of such a place too
	/// that every room hands on what the place reads.
	private static let seedOfOneBuilder: UInt64 = 1_000
}
