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

/// The draw of a library type’s loop on which several types make a lamp anew (`GraphFuzzerLampMadeOnLoopDraw`), judged by the
/// template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue, and
///   `outcomes_areRightOrRefused_inTheFloorsSeeds` judges every seed.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test counts the graphs that
///   pass, and expects some of every shape.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…` and the check that a wrong expectation fails: they test the oracle, which is the
///   template’s own, in `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerLampMadeOnLoopDrawTests {
	typealias Drawing = GraphFuzzerLampMadeOnLoopDraw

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
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Drawing.draw(seed:))
		for shape in Drawing.Shape.allCases {
			#expect(draws.count { $0.shape == shape } >= 10, "\(shape)")
			for reading in Drawing.Reading.allCases {
				#expect(draws.contains { $0.shape == shape && $0.reading == reading }, "\(shape), lamp \(reading)")
			}
			// Every type of the shape but those that take no lamp of their own makes one in some graph, and none in another.
			#expect(draws.contains { $0.shape == shape && Self.typesMakingLamp(in: $0).contains("House") }, "\(shape), House makes a lamp")
			#expect(draws.contains { $0.shape == shape && !Self.typesMakingLamp(in: $0).contains("House") }, "\(shape), House makes no lamp")
			#expect(Set(draws.filter { $0.shape == shape }.map(Self.typesMakingLamp(in:))).count >= 2, "\(shape), makers of the lamp")
		}
		for windowForm in Drawing.WindowForm.allCases {
			#expect(draws.count { $0.windowForm == windowForm } >= 10, "window \(windowForm)")
		}
		for form in Drawing.Form.allCases {
			#expect(draws.count { Self.forms(in: $0).contains(form) } >= 10, "form \(form)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.count { $0.integration == integration } >= 10, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. SafeDI refuses most graphs whose pane reads the lamp, as a
	/// later round’s level holds only what is bound before the function that makes it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_areRightOrRefused_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Drawing.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(Drawing.graph(of:)))
		var passedByShape = [Drawing.Shape: Int]()
		for (draw, outcome) in zip(draws, outcomes) {
			switch outcome {
			case .passed:
				passedByShape[draw.shape, default: 0] += 1
			case let .rejected(causeLine):
				let prefix = draw.typePrefix
				let refusals = [
					"`\(prefix)Pane` receives `lamp: \(prefix)Lamp",
					"SafeDI cannot hand every `",
					"SafeDI cannot call the builder",
					"Dependency cycle: `",
					// `House` opens `Corner`, which requires the lamp, and makes none.
					"@Received property `lamp: \(prefix)Lamp` is not @Instantiated or @Forwarded in chain",
				]
				#expect(refusals.contains { causeLine.contains($0) }, "Seed \(draw.seed) is refused with another error: \(causeLine)")
			case .valuesNotJudged, .generatedCodeDoesNotCompile, .generatedCodeDrawsWarning, .probesDoNotRun, .readsOtherValues, .noProbes:
				Issue.record("Seed \(draw.seed), \(draw.shape), fails: \(outcome)")
			}
		}
		for shape in Drawing.Shape.allCases {
			#expect(passedByShape[shape, default: 0] >= 2, "\(shape)")
		}
		#expect(passedByShape.values.reduce(0, +) >= 30)
	}

	// MARK: Private

	/// How many seeds, from 0, the floor’s batch judges: twenty of each shape.
	private static let floorSeedCount: UInt64 = 140

	private static func typesMakingLamp(in draw: Drawing.Draw) -> Set<String> {
		Set((draw.doors + draw.houses).filter { $0.members.contains(.lamp) }.map(\.name))
	}

	private static func forms(in draw: Drawing.Draw) -> Set<Drawing.Form> {
		Set((draw.doors + draw.houses).flatMap(\.members).compactMap { member in
			switch member {
			case let .type(_, _, form): form
			case .lamp, .receivedLamp, .window, .place: nil
			}
		})
	}
}
