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

/// The "kept type of a loop's name" draw (`GraphFuzzerKeptTypeOfLoopNameDraw`): a library above another keeps a type of the
/// name of one that the other's loop builds.
///
/// The draw's own oracle compares the app's code under two names and reads no value, so these tests of the template
/// (`SafeDIToolGraphFuzzerTemplateDrawTests`) aren't kept:
/// - Of probes and values, which the draw has none of: `outcomes_sayNoProbes…`, `isJudged_isFalse…`,
///   `outcomes_readOtherValues…` and `outcomes_sayValuesWereNotJudged…`.
/// - Of outcomes that `GraphFuzzerTemplateOracle` alone tells apart: `outcomes_sayGeneratedCodeDoesNotCompile…`,
///   `outcomes_failOnlyTheBrokenGraph…` and `outcomes_sayGeneratedCodeDrawsWarning…`. Here a graph that doesn't compile fails
///   `outcomes_pass_forTheSeedsThatReFindTheFix` itself.
/// - Of known issues, of which the draw has none: `knownIssues_areAmongTheFloorsSeeds…` and `outcomes_failOnlyAsKnownIssues…`.
/// - `isAccepted_acceptsAtLeastTheFloor…`, `outcomes_judgeAtLeastTheFloor…` and `draw_drawsTheFixShapeAtLeastTheJudgedFloor…`:
///   `outcomes_neverFollowTheName_inTheFloorsSeeds` counts the accepted graphs of the fix's shape against one floor.
/// - `reFindingSeeds_areOfTheFixShape…`: with the fix reverted each of those seeds fails, which only a graph of that shape does.
/// - `draw_isTheSameGraph…`: the draw is a struct of values read one after another from one seeded generator, with no set or
///   dictionary between.
struct SafeDIToolGraphFuzzerKeptTypeOfLoopNameDrawTests {
	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = Self.floorSeeds.map(GraphFuzzerKeptTypeOfLoopNameDraw.draw(seed:)).filter(\.isTheFixShape)
		for name in GraphFuzzerKeptTypeOfLoopNameDraw.LoopType.allCases {
			for isReversed in [false, true] {
				#expect(draws.contains { $0.name == name && $0.isReversed == isReversed }, "\(name), reversed \(isReversed)")
			}
			#expect(draws.contains { $0.name == name && $0.libraries.count == 2 }, "\(name) in two libraries")
		}
		for fillRead in GraphFuzzerKeptTypeOfLoopNameDraw.FillRead.allCases {
			#expect(draws.contains { $0.fillRead == fillRead }, "fill reads \(fillRead)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
		for property in [\GraphFuzzerKeptTypeOfLoopNameDraw.Draw.isHubsBuilderSendable, \.isAsBuilderSendable, \.isBsBuilderSendable, \.isPlaceInB, \.isTagOfBLazy, \.rootBuildsHub] {
			#expect(Set(draws.map { $0[keyPath: property] }) == [false, true], "\(property)")
		}
		#expect(draws.contains { draw in draw.libraries.contains { $0.namedPosition == 1 } })
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_neverFollowTheName_inTheFloorsSeeds() async throws {
		let draws = Self.floorSeeds.map(GraphFuzzerKeptTypeOfLoopNameDraw.draw(seed:))
		let outcomes = try await GraphFuzzerOracle.valuesInOrder(of: draws, concurrent: ProcessInfo.processInfo.activeProcessorCount) { draw in
			try await GraphFuzzerKeptTypeOfLoopNameOracle.outcome(of: draw)
		}
		#expect(zip(draws, outcomes).filter { $0.1 == .followsTheName }.map(\.0.seed) == [])
		let judgedCount = zip(draws, outcomes).count { $0.0.isTheFixShape && $0.1 == .passed }
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) judged; refused: \(zip(draws, outcomes).filter { $0.1 == .rejected }.map(\.0.seed))")
	}

	/// With the types that take a loop's label put back among the facts that decide whether two calls share a function
	/// (`LibraryLevelFacts.Case.loopParameters`), each of these seeds' apps writes a function twice under the drawn name and
	/// once under the other. With the fix each app also compiles.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		for seed in Self.reFindingSeeds {
			let outcome = try await GraphFuzzerKeptTypeOfLoopNameOracle.outcome(of: GraphFuzzerKeptTypeOfLoopNameDraw.draw(seed: seed), compileVerification: .recordingIssues)
			#expect(outcome == .passed, "Seed \(seed)")
		}
	}

	// MARK: Private

	private static let floorSeeds = Array(UInt64(0)..<60)
	private static let judgedSeedFloor = 20
	private static let reFindingSeeds: [UInt64] = [7, 21, 32, 42]
}
