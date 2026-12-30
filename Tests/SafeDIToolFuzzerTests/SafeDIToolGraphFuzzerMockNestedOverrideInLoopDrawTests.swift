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

/// `GraphFuzzerMockNestedOverrideInLoopDraw`’s floors and judge.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `draw_isTheSameGraph…`: `draw(seed:)` reads nothing but its seed’s stream.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `isJudged_isFalse…`: SafeDI refuses no graph of the draw, and
///   `outcomes_pass_forEverySeed` expects each to pass.
/// - `outcomes_sayNoProbes…`, `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…`: those outcomes belong to `GraphFuzzerNilMockArgumentsOracle`, which
///   `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerMockNestedOverrideInLoopDrawTests {
	typealias FuzzerDraw = GraphFuzzerMockNestedOverrideInLoopDraw

	@Test
	func draw_choosesEachFormOfTheLoop_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(FuzzerDraw.draw(seed:))
		for panelBuilderIsSendable in [false, true] {
			for screenBuilderIsSendable in [false, true] {
				let draws = draws.filter { $0.panelBuilderIsSendable == panelBuilderIsSendable && $0.screenBuilderIsSendable == screenBuilderIsSendable }
				for isChosen in [false, true] {
					#expect(draws.count { $0.isPublic == isChosen } >= 4, "public \(isChosen)")
					#expect(draws.count { $0.isReversed == isChosen } >= 4, "reversed \(isChosen)")
					#expect(draws.count { $0.hasTag == isChosen } >= 4, "a tag \(isChosen)")
					#expect(draws.count { $0.othersHaveDefaults == isChosen } >= 4, "defaults \(isChosen)")
					#expect(draws.count { $0.isEnteredTwice == isChosen } >= 4, "entered twice \(isChosen)")
				}
			}
		}
	}

	/// A loop of plain builders that a mock enters through a plain and a `Sendable` one has a plain and a `@Sendable` function
	/// for each type, and no other loop of the draw does.
	@Test
	func draw_entersLoopOfPlainBuildersThroughBothKinds_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(FuzzerDraw.draw(seed:)).filter { $0.isEnteredTwice && !$0.panelBuilderIsSendable && !$0.screenBuilderIsSendable }
		for isPublic in [false, true] {
			#expect(draws.count { $0.isPublic == isPublic } >= 3, "public \(isPublic)")
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEverySeed() async throws {
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: Self.seeds.map { FuzzerDraw.graph(of: FuzzerDraw.draw(seed: $0)) })
		for (seed, outcome) in zip(Self.seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// A rule that follows SafeDI 2.4.6 in place of an application fails here.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEveryKindOfBuilderMockAndOrder() async throws {
		let draws = FuzzerDraw.everyForm
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: draws.map(FuzzerDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "\(draw) fails: \(outcome)")
		}
	}

	/// The judge fails each graph in which a type drops a value set, in the probes that set it and in no other.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [
		("nested value", "self.isSet = isSet", "self.isSet = false", "nested"),
		("outer value", "self.note = note", "self.note = \"own\"", "outer"),
		("nested value beside the outer one", "self.isSet = isSet", "self.isSet = row.service.note == \"own\" && isSet", "both"),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenTypeDropsItsValue(fault: String, line: String, faultyLine: String, probe: String) async throws {
		let draw = FuzzerDraw.draw(seed: 0)
		let modules = FuzzerDraw.modules(of: draw).map { module in
			ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContentByFilePath: module.swiftFileContentByFilePath.mapValues { $0.replacing("\(line)\n", with: "\(faultyLine)\n") })
		}
		let graph = GraphFuzzerNilMockArgumentsOracle.Graph(name: fault, modules: modules, probePaths: FuzzerDraw.probePaths(of: draw))
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: [graph])
		guard case let .readsOtherValues(causeLine) = try #require(outcomes.first) else {
			Issue.record("\(fault): \(outcomes)")
			return
		}
		#expect(causeLine.prefix { $0 != ":" } == probe)
	}

	// MARK: Private

	private static let seeds = Array(UInt64(0)..<80)
}
