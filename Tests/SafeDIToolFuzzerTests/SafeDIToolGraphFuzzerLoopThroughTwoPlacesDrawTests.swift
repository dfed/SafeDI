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

/// The draw of a library loop that comes back through two places of another library’s inside a `@Sendable` function
/// (`GraphFuzzerLoopThroughTwoPlacesDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…`,
///   `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: SafeDI accepts every seed of the floor, none has a known issue, and
///   `outcomes_pass_inTheFloorsSeeds` judges them all.
struct SafeDIToolGraphFuzzerLoopThroughTwoPlacesDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLoopThroughTwoPlacesDraw.draw(seed: seed)
			let second = GraphFuzzerLoopThroughTwoPlacesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLoopThroughTwoPlacesDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLoopThroughTwoPlacesDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLoopThroughTwoPlacesDraw.probePaths(of: first) == GraphFuzzerLoopThroughTwoPlacesDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerLoopThroughTwoPlacesDraw.draw(seed: $0) }
		let choices: [(name: String, isDrawn: (GraphFuzzerLoopThroughTwoPlacesDraw.Draw) -> Bool)] = [
			("window required", { $0.requiresWindow }),
			("window of the bolt", { $0.boltHasWindow }),
			("bolt’s window first", { $0.declaresBoltsWindowFirst }),
			("attic’s window first", { $0.declaresAtticsWindowFirst }),
			("gate first", { $0.declaresGateFirst }),
			("attic of the pole", { $0.poleHoldsAttic }),
			("builder of the room", { $0.opensRoomWithBuilder }),
			("builder of the attic", { $0.opensAtticWithBuilder }),
			("builder of the bolt", { $0.opensBoltWithBuilder }),
			("lazy gate", { $0.opensGateLazily }),
			("lazy place", { $0.hasLazyPlace }),
			("the plugin’s way", { $0.integration == .swiftPackagePlugin }),
		]
		// SafeDI refused some of these apps in one order only, so each pair of choices is drawn together, and apart.
		for (index, choice) in choices.enumerated() {
			for other in choices.dropFirst(index + 1) {
				for isDrawn in [false, true] {
					#expect(draws.contains { choice.isDrawn($0) == isDrawn && other.isDrawn($0) }, "\(choice.name) \(isDrawn), \(other.name)")
					#expect(draws.contains { choice.isDrawn($0) == isDrawn && !other.isDrawn($0) }, "\(choice.name) \(isDrawn), not \(other.name)")
				}
			}
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. SafeDI once refused 13 of them, seeds 2 and 3 first, whose later rounds
	/// read a level that stands outside the function.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		try await Self.expectEachFloorSeedPasses(inOneModule: false)
	}

	/// The same types in one module hold what the probes expect, so the test above compares the libraries with one module.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenOneModuleDeclaresTheFloorsTypes() async throws {
		try await Self.expectEachFloorSeedPasses(inOneModule: true)
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let seeds = UInt64(0)..<5
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { seed in
			let draw = GraphFuzzerLoopThroughTwoPlacesDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "loop through two places seed \(seed)",
				modules: GraphFuzzerLoopThroughTwoPlacesDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLoopThroughTwoPlacesDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "no window") },
			)
		})
		for (seed, outcome) in zip(seeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another value: \(outcome)")
				continue
			}
		}
	}

	/// The cell that the draw leaves out. With the bolt’s window first, what leads from the bolt to its room takes the window, and
	/// the `@Sendable` functions of the loop have none to give it. With the room first SafeDI could build the app, but whether an
	/// app builds doesn’t depend on the order.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_areRejected_whenBoltHasOptionalWindowAndPoleHoldsAtticBesideRoomThatOpensOne(declaresBoltsWindowFirst: Bool) async throws {
		let draw = GraphFuzzerLoopThroughTwoPlacesDraw.Draw(
			seed: 7,
			requiresWindow: false,
			boltHasWindow: true,
			declaresBoltsWindowFirst: declaresBoltsWindowFirst,
			declaresAtticsWindowFirst: true,
			declaresGateFirst: true,
			poleHoldsAttic: true,
			opensRoomWithBuilder: false,
			opensAtticWithBuilder: true,
			opensBoltWithBuilder: false,
			opensGateLazily: false,
			hasLazyPlace: false,
			integration: .moduleInfo,
		)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [GraphFuzzerLoopThroughTwoPlacesDraw.graph(of: draw)])
		#expect(outcomes == [.rejected(causeLine: "App.swift:5:1: error: SafeDI cannot call the builders for `S7_Attic`’s `window: (any S7_Windowing)?` (`window` of `s7_WindowingOptionalBuilder`) and `S7_Attic`’s `window: (any S7_Windowing)?` (`window` of `s7_WindowingOptionalSendableBuilder`) everywhere: a cycle builds `S7_Room` again inside a `@Sendable` function, which cannot read them, so its value, `S7_Pane`, would be `nil` there. Declare an @Instantiable type that fulfills `S7_Windowing` in module `Feature` or a module it lists among its SafeDI dependencies.")])
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 48

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func expectEachFloorSeedPasses(inOneModule isOneModule: Bool) async throws {
		let seeds = UInt64(0)..<floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerLoopThroughTwoPlacesDraw.graph(of: GraphFuzzerLoopThroughTwoPlacesDraw.draw(seed: $0), isOneModule: isOneModule) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}
}
