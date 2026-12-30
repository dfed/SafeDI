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

/// The draw of a library type that opens several others, each forwarded values of its own (`GraphFuzzerValuesForwardedToRoomsDraw`), judged by the
/// template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…` and `outcomes_judgeAtLeastTheFloor…`: none has a known issue, and
///   `outcomes_pass_inTheFloorsSeeds` judges each that SafeDI accepts.
struct SafeDIToolGraphFuzzerValuesForwardedToRoomsDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerValuesForwardedToRoomsDraw.draw(seed: seed)
			let second = GraphFuzzerValuesForwardedToRoomsDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerValuesForwardedToRoomsDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerValuesForwardedToRoomsDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerValuesForwardedToRoomsDraw.probePaths(of: first) == GraphFuzzerValuesForwardedToRoomsDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerValuesForwardedToRoomsDraw.draw(seed: $0) }
		for roomCount in 2...5 {
			#expect(draws.contains { $0.rooms.count == roomCount }, "\(roomCount) rooms")
		}
		for value in GraphFuzzerValuesForwardedToRoomsDraw.labels.indices {
			#expect(draws.contains { $0.valueRead == value }, "value \(value) read")
			for source in GraphFuzzerValuesForwardedToRoomsDraw.Source.allCases {
				#expect(draws.contains { draw in draw.rooms.contains { $0[value] == source } }, "value \(value), \(source)")
			}
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.manorBuilds[value] == isDrawn }, "manor builds value \(value) \(isDrawn)")
			}
		}
		for forwardedCount in 0...GraphFuzzerValuesForwardedToRoomsDraw.labels.count {
			#expect(draws.contains { draw in draw.rooms.contains { room in room.count { $0 == .forwarded } == forwardedCount } }, "\(forwardedCount) forwarded values")
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.readsOnlyIfAvailable == isDrawn }, "read only if available \(isDrawn)")
			#expect(draws.contains { $0.isReadByView == isDrawn }, "read by the view \(isDrawn)")
			#expect(draws.contains { $0.isPlaceSendable == isDrawn }, "`Sendable` place \(isDrawn)")
			#expect(draws.contains { $0.isManorBuilderSendable == isDrawn }, "`Sendable` builder of the manor \(isDrawn)")
			#expect(draws.contains { $0.hasTown == isDrawn }, "town \(isDrawn)")
			for type in 0..<6 {
				#expect(draws.contains { $0.isReversed[type] == isDrawn }, "type \(type) reversed \(isDrawn)")
			}
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Whether SafeDI accepts an app doesn’t depend on the order of properties.
	///
	/// The count is exact, so that an app which SafeDI refuses anew shows, though no value of it is wrong.
	/// It also holds the error for a fill inside a fill that can’t read a value of the library above
	/// (`FillFindingsFromFacts.refusedFills`), which looks at the ways to a place in 117 of the seeds: without it SafeDI accepts 28
	/// more, 7, 10 and 27 the first of them, and each hands `Picture` a value from too far out.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func rejection_isOfTheSameSeeds_inBothOrdersOfTheProperties() async throws {
		var acceptedCount = 0
		for draw in (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerValuesForwardedToRoomsDraw.draw(seed:)) {
			let refusal = try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerValuesForwardedToRoomsDraw.graph(of: draw))
			let refusalOfReversed = try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerValuesForwardedToRoomsDraw.graph(of: draw.withPropertiesReversed))
			#expect((refusal == nil) == (refusalOfReversed == nil), "Seed \(draw.seed): \(refusal ?? "accepted") / \(refusalOfReversed ?? "accepted")")
			if refusal == nil {
				acceptedCount += 1
			}
		}
		#expect(acceptedCount == 88)
	}

	/// Judges every seed of the floor that SafeDI accepts, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = try await Self.acceptedDraws(among: Self.floorSeedCount)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerValuesForwardedToRoomsDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = try await Self.acceptedDraws(among: 15).prefix(5)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "values forwarded to rooms seed \(draw.seed)",
				modules: GraphFuzzerValuesForwardedToRoomsDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerValuesForwardedToRoomsDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another value") },
			)
		})
		#expect(!outcomes.isEmpty)
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects another value: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor holds.
	private static let floorSeedCount: UInt64 = 200

	/// The draws of the first `seedCount` seeds that SafeDI accepts.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func acceptedDraws(among seedCount: UInt64) async throws -> [GraphFuzzerValuesForwardedToRoomsDraw.Draw] {
		var accepted = [GraphFuzzerValuesForwardedToRoomsDraw.Draw]()
		for draw in (UInt64(0)..<seedCount).map(GraphFuzzerValuesForwardedToRoomsDraw.draw(seed:)) where try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerValuesForwardedToRoomsDraw.graph(of: draw)) == nil {
			accepted.append(draw)
		}
		return accepted
	}
}
