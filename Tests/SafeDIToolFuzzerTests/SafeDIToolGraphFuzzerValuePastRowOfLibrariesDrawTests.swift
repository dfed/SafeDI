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

/// The draw of a value on the way to a place that lies behind several library types (`GraphFuzzerValuePastRowOfLibrariesDraw`), judged by the
/// template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…` and `outcomes_judgeAtLeastTheFloor…`: none has a known issue, and
///   `outcomes_pass_inTheFloorsSeeds` judges each that SafeDI accepts.
struct SafeDIToolGraphFuzzerValuePastRowOfLibrariesDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerValuePastRowOfLibrariesDraw.draw(seed: seed)
			let second = GraphFuzzerValuePastRowOfLibrariesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerValuePastRowOfLibrariesDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerValuePastRowOfLibrariesDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerValuePastRowOfLibrariesDraw.probePaths(of: first) == GraphFuzzerValuePastRowOfLibrariesDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerValuePastRowOfLibrariesDraw.draw(seed: $0) }
		for wing in GraphFuzzerValuePastRowOfLibrariesDraw.WingKind.allCases {
			for isLibraryType in [false, true] {
				#expect(draws.contains { $0.wings.contains(wing) && $0.areWingsLibraryTypes == isLibraryType }, "wing \(wing), library type \(isLibraryType)")
			}
			for isFirst in [false, true] {
				#expect(draws.contains { draw in draw.wings.count > 1 && (isFirst ? draw.wings.first : draw.wings.last) == wing }, "wing \(wing), first \(isFirst)")
			}
		}
		for wingCount in 1...3 {
			#expect(draws.contains { $0.wings.count == wingCount }, "\(wingCount) wings")
		}
		for link in GraphFuzzerValuePastRowOfLibrariesDraw.Link.allCases {
			#expect(draws.contains { $0.manor == link }, "manor \(link)")
			#expect(draws.contains { $0.street == link } == (link != .receivesOnlyIfAvailable), "street \(link)")
			#expect(draws.contains { $0.house == link } == (link != .builds), "house \(link)")
			#expect(draws.contains { $0.room == link } == (link != .builds), "room \(link)")
		}
		for reader in GraphFuzzerValuePastRowOfLibrariesDraw.ReaderInPlace.allCases {
			for isPlaceSendable in [false, true] {
				#expect(draws.contains { $0.readerInPlace == reader && $0.isPlaceSendable == isPlaceSendable }, "reader \(reader), `Sendable` place \(isPlaceSendable)")
			}
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.holdsBuilderOfRoom == isDrawn }, "builder of the room \(isDrawn)")
			#expect(draws.contains { $0.readsOnlyIfAvailable == isDrawn }, "read only if available \(isDrawn)")
			#expect(draws.contains { $0.wings.contains(.isForwarded) && $0.isForwardingBuilderSendable == isDrawn }, "`Sendable` builder of a wing \(isDrawn)")
			for type in 0..<7 {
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
	/// (`FillFindingsFromFacts.refusedFills`): without it SafeDI accepts seeds 9, 25, 31, 37, 46, 84, 88, 192, 193, 241, 269 and
	/// 284 too, and all but 269, which has no code in one module, hand `Picture` a `lamp` from too far out.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func rejection_isOfTheSameSeeds_inBothOrdersOfTheProperties() async throws {
		var acceptedCount = 0
		for draw in (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerValuePastRowOfLibrariesDraw.draw(seed:)) {
			let refusal = try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerValuePastRowOfLibrariesDraw.graph(of: draw))
			let refusalOfReversed = try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerValuePastRowOfLibrariesDraw.graph(of: draw.withPropertiesReversed))
			#expect((refusal == nil) == (refusalOfReversed == nil), "Seed \(draw.seed): \(refusal ?? "accepted") / \(refusalOfReversed ?? "accepted")")
			if refusal == nil {
				acceptedCount += 1
			}
		}
		#expect(acceptedCount == 147)
	}

	/// Judges every seed of the floor that SafeDI accepts, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = try await Self.acceptedDraws(among: Self.floorSeedCount)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerValuePastRowOfLibrariesDraw.graph(of:)))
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
				name: "value past a row of libraries seed \(draw.seed)",
				modules: GraphFuzzerValuePastRowOfLibrariesDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerValuePastRowOfLibrariesDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another lamp") },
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
	private static let floorSeedCount: UInt64 = 300

	/// The draws of the first `seedCount` seeds that SafeDI accepts.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func acceptedDraws(among seedCount: UInt64) async throws -> [GraphFuzzerValuePastRowOfLibrariesDraw.Draw] {
		var accepted = [GraphFuzzerValuePastRowOfLibrariesDraw.Draw]()
		for draw in (UInt64(0)..<seedCount).map(GraphFuzzerValuePastRowOfLibrariesDraw.draw(seed:)) where try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerValuePastRowOfLibrariesDraw.graph(of: draw)) == nil {
			accepted.append(draw)
		}
		return accepted
	}
}
