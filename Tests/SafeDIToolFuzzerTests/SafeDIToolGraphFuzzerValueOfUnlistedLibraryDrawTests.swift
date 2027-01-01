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

/// The draw of a value that only the run of an app that lists its top library alone can miss
/// (`GraphFuzzerValueOfUnlistedLibraryDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…` and
///   `outcomes_pass_forTheSeeds…`: `outcomes_passOrAreRefused_inTheFloorsSeeds` judges every seed of the floor, and the draw has
///   no known issue.
struct SafeDIToolGraphFuzzerValueOfUnlistedLibraryDrawTests {
	typealias Drawing = GraphFuzzerValueOfUnlistedLibraryDraw

	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for first in Self.draws {
			let second = Drawing.draw(seed: first.seed)
			#expect(first == second, "Seed \(first.seed)")
			#expect(Drawing.modules(of: first).map(\.swiftFileContentByFilePath) == Drawing.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(first.seed)")
			#expect(Drawing.probePath(of: first) == Drawing.probePath(of: second), "Seed \(first.seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		for appListsEveryModule in [false, true] {
			let draws = Self.draws.filter { $0.appListsEveryModule == appListsEveryModule }
			for maker in Drawing.Maker.allCases {
				for isDrawn in [false, true] {
					#expect(draws.contains { $0.makers.contains(maker) == isDrawn }, "\(maker) makes a ticket \(isDrawn), every module listed \(appListsEveryModule)")
				}
			}
			for holding in Drawing.Holding.allCases {
				#expect(draws.contains { $0.roomOfOakDoor == holding }, "OakDoor holds the Room as \(holding), every module listed \(appListsEveryModule)")
			}
			for holding in [Drawing.Holding.builder, .sendableBuilder] {
				#expect(draws.contains { $0.roomOfBay == holding }, "Bay holds the Room as \(holding), every module listed \(appListsEveryModule)")
			}
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.receivesOnlyIfAvailable == isDrawn }, "received only if available \(isDrawn), every module listed \(appListsEveryModule)")
				#expect(draws.contains { $0.hasWing == isDrawn }, "wing \(isDrawn), every module listed \(appListsEveryModule)")
				#expect(draws.contains { $0.isReversed == isDrawn }, "reversed \(isDrawn), every module listed \(appListsEveryModule)")
			}
		}
	}

	/// Each graph that SafeDI builds hands every lamp the nearest ticket, whether or not the app lists the modules that make it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrAreRefused_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.judged(Self.draws, as: .production)
		for (draw, outcome) in outcomes {
			if case .rejected = outcome {
				continue
			}
			#expect(outcome == .passed, "\(draw): \(outcome)")
		}
		#expect(outcomes.count { draw, outcome in !draw.appListsEveryModule && outcome == .passed } >= 10)
	}

	/// The seeds that find the fix again: SafeDI once built each of them, with a lamp that held no ticket, and refused the same app where
	/// it listed every module.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func rejection_namesTicketThatLampWouldLose_forSeedsThatReFindTheFix() async throws {
		for seed in Self.reFindingSeeds {
			let draw = Drawing.draw(seed: seed)
			#expect(!draw.appListsEveryModule, "Seed \(seed)")
			let rejection = try await GraphFuzzerTemplateOracle.rejection(of: Drawing.graph(of: draw))
			#expect(rejection?.contains("SafeDI cannot hand `T\(seed)_DeskLamp` ") == true, "\(draw): \(rejection ?? "built")")
		}
	}

	/// The same types in one module hold what the probe expects, so the tests above compare the libraries with one module.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenOneModuleDeclaresTheFloorsTypes() async throws {
		for (draw, outcome) in try await Self.judged(Self.draws, as: .oneModule) {
			#expect(outcome == .passed, "\(draw): \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the tickets were read.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = Array(Self.draws.prefix(5))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			let graph = Drawing.graph(of: draw, as: .oneModule)
			return GraphFuzzerTemplateOracle.Graph(
				name: graph.name,
				modules: graph.modules,
				integration: graph.integration,
				isToldOfModulesBeneath: graph.isToldOfModulesBeneath,
				probePaths: graph.probePaths.map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "no tickets") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects another value: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// The draws of the floor's seeds.
	private static let draws = (UInt64(0)..<100).map(Drawing.draw(seed:))

	private static let reFindingSeeds: [UInt64] = [38, 42, 44, 82, 83, 93, 94, 98]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func judged(_ draws: [Drawing.Draw], as tree: Drawing.Tree) async throws -> [(draw: Drawing.Draw, outcome: GraphFuzzerTemplateOracle.Outcome)] {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { Drawing.graph(of: $0, as: tree) })
		return Array(zip(draws, outcomes)).map { (draw: $0.0, outcome: $0.1) }
	}
}
