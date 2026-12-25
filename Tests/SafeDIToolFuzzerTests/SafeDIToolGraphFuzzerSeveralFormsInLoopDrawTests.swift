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
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: every app has its walk, so none is without a probe. The walk makes four
///   calls of builders in a row, which reach every reader of the loop’s second round.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…` test the template’s own oracle. The tests here of the first two names test
///   `UnrolledProductionTree.outcomes(of:)`, which returns `nil` where compile verification is off, which skips these tests.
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
	/// SafeDI refused all of these 40 apps but seeds 5 and 24 while it laid a root out from one value per label for each
	/// function, before it built app roots from each type’s own body (“SafeDI hands each `A` one value”).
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
		let report = try #require(try await Self.reportHandingInstanceReaderNil(isHeldInBuilder: false))
		#expect(report == """
		Feature path:
		probe S0
		Array<String>
		  0: String "root S0Root#1"
		  1: String "root.aBuilder() S0A#4"
		  2: String "root.aBuilder().reader0 S0Reader0#2"
		  3: String "root.aBuilder().reader0.x nil"
		  4: String "root.aBuilder().reader1 S0Reader1#3"
		  5: String "root.aBuilder().reader1.x nil"
		  6: String "root.aBuilder().s1Builder() S0S1#6"
		  7: String "root.aBuilder().s1Builder().x S0X#5"
		  8: String "root.aBuilder().s1Builder().aBuilder() S0A#9"
		  9: String "root.aBuilder().s1Builder().aBuilder().reader0 S0Reader0#7"
		  10: String "root.aBuilder().s1Builder().aBuilder().reader0.x nil"
		  11: String "root.aBuilder().s1Builder().aBuilder().reader1 S0Reader1#8"
		  12: String "root.aBuilder().s1Builder().aBuilder().reader1.x nil"
		  13: String "root.aBuilder().s1Builder().aBuilder().s1Builder() S0S1#11"
		  14: String "root.aBuilder().s1Builder().aBuilder().s1Builder().x S0X#10"
		Known-right path:
		probe S0
		Array<String>
		  0: String "root S0Root#1"
		  1: String "root.aBuilder() S0A#4"
		  2: String "root.aBuilder().reader0 S0Reader0#2"
		  3: String "root.aBuilder().reader0.x nil"
		  4: String "root.aBuilder().reader1 S0Reader1#3"
		  5: String "root.aBuilder().reader1.x nil"
		  6: String "root.aBuilder().s1Builder() S0S1#6"
		  7: String "root.aBuilder().s1Builder().x S0X#5"
		  8: String "root.aBuilder().s1Builder().aBuilder() S0A#9"
		  9: String "root.aBuilder().s1Builder().aBuilder().reader0 S0Reader0#7"
		  10: String "root.aBuilder().s1Builder().aBuilder().reader0.x S0X#5"
		  11: String "root.aBuilder().s1Builder().aBuilder().reader1 S0Reader1#8"
		  12: String "root.aBuilder().s1Builder().aBuilder().reader1.x nil"
		  13: String "root.aBuilder().s1Builder().aBuilder().s1Builder() S0S1#11"
		  14: String "root.aBuilder().s1Builder().aBuilder().s1Builder().x S0X#10"

		""")
	}

	/// A reader that the loop’s second round holds in a builder is walked too, though only the fourth call of a builder in a
	/// row makes it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_differ_whenGeneratedCodeHandsAReaderHeldInABuilderNil() async throws {
		let report = try #require(try await Self.reportHandingInstanceReaderNil(isHeldInBuilder: true))
		#expect(report == """
		Feature path:
		probe S0
		Array<String>
		  0: String "root S0Root#1"
		  1: String "root.aBuilder() S0A#3"
		  2: String "root.aBuilder().reader1 S0Reader1#2"
		  3: String "root.aBuilder().reader1.x nil"
		  4: String "root.aBuilder().reader0Builder() S0Reader0#4"
		  5: String "root.aBuilder().reader0Builder().x nil"
		  6: String "root.aBuilder().s1Builder() S0S1#6"
		  7: String "root.aBuilder().s1Builder().x S0X#5"
		  8: String "root.aBuilder().s1Builder().aBuilder() S0A#8"
		  9: String "root.aBuilder().s1Builder().aBuilder().reader1 S0Reader1#7"
		  10: String "root.aBuilder().s1Builder().aBuilder().reader1.x nil"
		  11: String "root.aBuilder().s1Builder().aBuilder().reader0Builder() S0Reader0#9"
		  12: String "root.aBuilder().s1Builder().aBuilder().reader0Builder().x nil"
		  13: String "root.aBuilder().s1Builder().aBuilder().s1Builder() S0S1#11"
		  14: String "root.aBuilder().s1Builder().aBuilder().s1Builder().x S0X#10"
		Known-right path:
		probe S0
		Array<String>
		  0: String "root S0Root#1"
		  1: String "root.aBuilder() S0A#3"
		  2: String "root.aBuilder().reader1 S0Reader1#2"
		  3: String "root.aBuilder().reader1.x nil"
		  4: String "root.aBuilder().reader0Builder() S0Reader0#4"
		  5: String "root.aBuilder().reader0Builder().x nil"
		  6: String "root.aBuilder().s1Builder() S0S1#6"
		  7: String "root.aBuilder().s1Builder().x S0X#5"
		  8: String "root.aBuilder().s1Builder().aBuilder() S0A#8"
		  9: String "root.aBuilder().s1Builder().aBuilder().reader1 S0Reader1#7"
		  10: String "root.aBuilder().s1Builder().aBuilder().reader1.x nil"
		  11: String "root.aBuilder().s1Builder().aBuilder().reader0Builder() S0Reader0#9"
		  12: String "root.aBuilder().s1Builder().aBuilder().reader0Builder().x S0X#5"
		  13: String "root.aBuilder().s1Builder().aBuilder().s1Builder() S0S1#11"
		  14: String "root.aBuilder().s1Builder().aBuilder().s1Builder().x S0X#10"

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Reads what the compiler says, which it is asked only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenGeneratedCodeBindsAValueItNeverReads() async throws {
		let outcomes = try #require(try await UnrolledProductionTree.outcomes(of: [(Self.shapesInALoop, "6")], editingGeneratedCode: { generatedCode in
			generatedCode.replacing("return ShapesInALoopA(", with: "let unreadShape = shape\nreturn ShapesInALoopA(")
		}))
		#expect(outcomes == [.generatedCodeDrawsWarning("initialization of immutable value 'unreadShape' was never used; consider replacing with assignment to '_' or removing it")])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Reads what the compiler says, which it is asked only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenGeneratedCodeDropsAnAny() async throws {
		let outcomes = try #require(try await UnrolledProductionTree.outcomes(of: [(Self.shapesInALoop, "6")], editingGeneratedCode: { generatedCode in
			generatedCode.replacing("let shape: any ShapesInALoopShape", with: "let shape: ShapesInALoopShape")
		}))
		#expect(outcomes == [.generatedCodeDrawsWarning("use of protocol 'ShapesInALoopShape' as a type must be written 'any ShapesInALoopShape'; this will be an error in a future Swift language mode")])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Reads what the compiler says, which it is asked only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenGeneratedCodeNamesAnUndeclaredType() async throws {
		let outcomes = try #require(try await UnrolledProductionTree.outcomes(of: [(Self.shapesInALoop, "6")], editingGeneratedCode: { generatedCode in
			generatedCode.replacing("ShapesInALoopCircle(", with: "ShapesInALoopSquare(")
		}))
		#expect(outcomes == [.generatedCodeDoesNotCompile("cannot find 'ShapesInALoopSquare' in scope")])
	}

	/// An app whose loop reads a value typed as a protocol, whose `any` generated code spells.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static var shapesInALoop: UnrolledProductionTree {
		UnrolledProductionTree("ShapesInALoop", """
		Root = + aBuilder: Instantiator<A>
		A = + shape: any Shape = Circle; + readerBuilder: Instantiator<Reader>
		Reader = - shape: any Shape = Circle; + aBuilder: Instantiator<A>
		Circle =
		""", reversesProperties: false)
	}

	/// How an app fares whose generated code hands its reader of the instance `nil` at every place, where only the places
	/// from the loop’s second round on have a value to read. Its other reader, held by value, finds nothing anywhere.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func reportHandingInstanceReaderNil(isHeldInBuilder: Bool) async throws -> String? {
		let draw = GraphFuzzerSeveralFormsInLoopDraw.Draw(
			seed: 0,
			rootForm: nil,
			declaredForms: [.instance],
			readers: [
				GraphFuzzerSeveralFormsInLoopDraw.Reader(form: .instance, isRequired: false, isRenamed: false, isHeldInBuilder: isHeldInBuilder),
				GraphFuzzerSeveralFormsInLoopDraw.Reader(form: .builder, isRequired: false, isRenamed: false, isHeldInBuilder: false),
			],
			hasTwoWaysIn: false,
			isSendable: false,
			reversesProperties: false,
		)
		let outcomes = try await UnrolledProductionTree.outcomes(of: [(GraphFuzzerSeveralFormsInLoopDraw.tree(of: draw), "6")], editingGeneratedCode: { generatedCode in
			generatedCode.replacing("S0Reader0(x: x)", with: "S0Reader0(x: nil)")
		})
		guard case let .differs(report) = outcomes?.first else { return nil }
		return report
	}

	private static let floorSeedCount: UInt64 = 40
	private static let floorDraws = (UInt64(0)..<floorSeedCount).map(GraphFuzzerSeveralFormsInLoopDraw.draw(seed:))
}
