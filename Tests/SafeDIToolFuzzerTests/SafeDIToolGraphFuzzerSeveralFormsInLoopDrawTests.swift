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

/// The “several forms in a loop” draw (`GraphFuzzerSeveralFormsInLoopDraw`), judged by each app’s tree written out
/// (`UnrolledProductionTree`).
///
/// The draw is not built from the template, whose tests apply here so:
/// - `draw_isTheSameApp_whenDrawnTwiceFromOneSeed` is its `draw_isTheSameGraph…`, and
///   `outcomes_differ_whenGeneratedCodeHandsAReaderNil` its `outcomes_readOtherValues…`.
/// - `outcomes_holdTheSameInstances_inTheFloorsSeeds` requires every seed of the floor to be accepted, to compile and to hold
///   the right instances, so it stands for `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`,
///   `outcomes_failOnlyAsKnownIssues…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`. There is no known issue, so no
///   `knownIssues_…`.
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: every app has its walk of the whole tree, so none is without a probe.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…` test the template’s own oracle; `UnrolledProductionTree.outcomes(of:)` reports code
///   that does not compile as `.differs`, and `nil` where compile verification is off, which skips these tests.
struct SafeDIToolGraphFuzzerSeveralFormsInLoopDrawTests {
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func draw_isTheSameApp_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerSeveralFormsInLoopDraw.draw(seed: seed)
			let second = GraphFuzzerSeveralFormsInLoopDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerSeveralFormsInLoopDraw.tree(of: first).fixture == GraphFuzzerSeveralFormsInLoopDraw.tree(of: second).fixture, "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = Self.floorDraws
		#expect(draws.allSatisfy { draw in draw.readers.count >= 2 && draw.readers.indices.allSatisfy { index in !draw.readers[..<index].contains { $0.form == draw.readers[index].form } } })
		for form in GraphFuzzerSeveralFormsInLoopDraw.Form.allCases {
			#expect(draws.contains { $0.readers.contains { $0.form == form } }, "read as \(form)")
			#expect(draws.contains { $0.declaredForms.contains(form) }, "declared as \(form)")
			#expect(draws.contains { $0.rootForm == form }, "declared by the root as \(form)")
		}
		#expect(draws.contains { $0.rootForm == nil })
		#expect(draws.contains { draw in draw.declaredForms.contains { $0 != draw.declaredForms[0] } })
		for typeCount in 1...3 {
			#expect(draws.contains { $0.declaredForms.count == typeCount }, "\(typeCount) types between two rounds")
		}
		for readerCount in 2...3 {
			#expect(draws.contains { $0.readers.count == readerCount }, "\(readerCount) readers")
		}
		let readers = draws.flatMap(\.readers)
		for isTrue in [true, false] {
			#expect(readers.contains { $0.isRequired == isTrue }, "required \(isTrue)")
			#expect(readers.contains { $0.isRenamed == isTrue }, "renamed \(isTrue)")
			#expect(readers.contains { $0.isHeldInBuilder == isTrue }, "held in a builder \(isTrue)")
			#expect(draws.contains { $0.hasTwoWaysIn == isTrue }, "two ways in \(isTrue)")
			#expect(draws.contains { $0.isSendable == isTrue }, "Sendable \(isTrue)")
			#expect(draws.contains { $0.reversesProperties == isTrue }, "reversed \(isTrue)")
		}
		#expect(draws.count(where: \.readersPartAtTheDeclarations) >= 10)
	}

	/// Every seed is judged, so the floor of ten judged apps is the seeds themselves.
	///
	/// SafeDI refused 38 of these 40 apps while a root’s function took one value per label (“SafeDI hands each `A` one
	/// value”).
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_holdTheSameInstances_inTheFloorsSeeds() async throws {
		let draws = Self.floorDraws
		let outcomes = try #require(try await UnrolledProductionTree.outcomes(of: draws.map { (GraphFuzzerSeveralFormsInLoopDraw.tree(of: $0), "6") }))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .holdsTheSameInstances, "Seed \(draw.seed):\n\(GraphFuzzerSeveralFormsInLoopDraw.lines(of: draw))")
		}
	}

	/// An app whose generated code hands a reader another value fails, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_differ_whenGeneratedCodeHandsAReaderNil() async throws {
		let draw = GraphFuzzerSeveralFormsInLoopDraw.Draw(
			seed: 0,
			rootForm: nil,
			declaredForms: [.instance],
			readers: [
				GraphFuzzerSeveralFormsInLoopDraw.Reader(form: .instance, isRequired: false, isRenamed: false, isHeldInBuilder: false),
				GraphFuzzerSeveralFormsInLoopDraw.Reader(form: .builder, isRequired: false, isRenamed: false, isHeldInBuilder: false),
			],
			hasTwoWaysIn: false,
			isSendable: false,
			reversesProperties: false,
		)
		let outcomes = try #require(try await UnrolledProductionTree.outcomes(of: [(GraphFuzzerSeveralFormsInLoopDraw.tree(of: draw), "6")], editingGeneratedCode: { generatedCode in
			generatedCode.replacing("S0Reader0(x: x)", with: "S0Reader0(x: nil)")
		}))
		guard case let .differs(report) = try #require(outcomes.first) else {
			Issue.record("The edited code holds the same instances: \(outcomes)")
			return
		}
		#expect(report == """
		Feature path:
		\(Self.probe(secondRoundsInstanceReaderHolds: "nil"))
		Known-right path:
		\(Self.probe(secondRoundsInstanceReaderHolds: "S0X#5"))

		""")
	}

	/// What the comparison prints of the app `outcomes_differ_whenGeneratedCodeHandsAReaderNil` edits.
	private static func probe(secondRoundsInstanceReaderHolds value: String) -> String {
		let secondRound = "root.aBuilder().s1Builder().aBuilder()"
		let lines = [
			"root S0Root#1",
			"root.aBuilder() S0A#4",
			"root.aBuilder().reader0 S0Reader0#2",
			"root.aBuilder().reader0.x nil",
			"root.aBuilder().reader1 S0Reader1#3",
			"root.aBuilder().reader1.x nil",
			"root.aBuilder().s1Builder() S0S1#6",
			"root.aBuilder().s1Builder().x S0X#5",
			"\(secondRound) S0A#9",
			"\(secondRound).reader0 S0Reader0#7",
			"\(secondRound).reader0.x \(value)",
			"\(secondRound).reader1 S0Reader1#8",
			"\(secondRound).reader1.x nil",
		]
		return "probe S0\nArray<String>\n" + lines.enumerated().map { index, line in "  \(index): String \"\(line)\"" }.joined(separator: "\n")
	}

	private static let floorSeedCount: UInt64 = 40
	private static let floorDraws = (UInt64(0)..<floorSeedCount).map(GraphFuzzerSeveralFormsInLoopDraw.draw(seed:))
}
