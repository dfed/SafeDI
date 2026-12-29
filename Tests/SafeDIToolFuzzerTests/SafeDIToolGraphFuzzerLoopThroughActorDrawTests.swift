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

struct SafeDIToolGraphFuzzerLoopThroughActorDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLoopThroughActorDraw.draw(seed: seed)
			let second = GraphFuzzerLoopThroughActorDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLoopThroughActorDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLoopThroughActorDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLoopThroughActorDraw.probePaths(of: first) == GraphFuzzerLoopThroughActorDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopThroughActorDraw.draw(seed:))
		// The shapes that SafeDI 2.4.7's first versions lost, and beside them those they built.
		#expect(draws.count(where: \.tookValueOfMainActor) >= 10)
		for tookValueOfMainActor in [false, true] {
			let draws = draws.filter { $0.tookValueOfMainActor == tookValueOfMainActor }
			for member in GraphFuzzerLoopThroughActorDraw.Member.allCases {
				#expect(draws.contains { $0.sendableBuilder?.holder == member }, "\(tookValueOfMainActor), held by \(member)")
				#expect(draws.contains { $0.sendableBuilder?.opened == member }, "\(tookValueOfMainActor), opens \(member)")
				#expect(draws.contains { $0.entered == member }, "\(tookValueOfMainActor), entered at \(member)")
			}
			for entry in GraphFuzzerLoopThroughActorDraw.Entry.allCases {
				#expect(draws.contains { $0.entry == entry }, "\(tookValueOfMainActor), entered by \(entry)")
			}
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.roomHoldsGateBuilder == isDrawn }, "\(tookValueOfMainActor), builder of the actor \(isDrawn)")
				#expect(draws.contains { $0.poleHoldsSendableRoomBuilder == isDrawn }, "\(tookValueOfMainActor), Sendable builder of the room \(isDrawn)")
				#expect(draws.contains { $0.token?.rootMakesOne == isDrawn }, "\(tookValueOfMainActor), token of the root \(isDrawn)")
				#expect(draws.contains { $0.typesAreInLibrary == isDrawn }, "\(tookValueOfMainActor), library \(isDrawn)")
				#expect(draws.contains { $0.propertiesAreReversed == isDrawn }, "\(tookValueOfMainActor), reversed \(isDrawn)")
			}
		}
		// Only here does a plain function have other values than its `Sendable` copy: a `nil`, or the root’s.
		for rootMakesOne in [false, true] {
			for readers in [[GraphFuzzerLoopThroughActorDraw.Member.gate], [.pole], [.gate, .pole]] {
				#expect(draws.contains { $0.tookValueOfMainActor && $0.poleHoldsSendableRoomBuilder && $0.token == .init(readers: readers, rootMakesOne: rootMakesOne) }, "token of the root \(rootMakesOne), read by \(readers)")
			}
		}
		for isRootOnMainActor in [false, true] {
			#expect(draws.contains { $0.sendableBuilder == nil && $0.isRootOnMainActor == isRootOnMainActor }, "no Sendable builder, main actor \(isRootOnMainActor)")
			#expect(draws.contains { $0.isPoleSendable && $0.isRootOnMainActor == isRootOnMainActor }, "Sendable value, main actor \(isRootOnMainActor)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator, and compiles each in the Swift 6 language mode.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopThroughActorDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerLoopThroughActorDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherCount() async throws {
		let draws = (UInt64(0)..<3).map(GraphFuzzerLoopThroughActorDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "loop through actor seed \(draw.seed)",
				modules: GraphFuzzerLoopThroughActorDraw.modules(of: draw),
				probePaths: GraphFuzzerLoopThroughActorDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another count") },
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

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 72
}
