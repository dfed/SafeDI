import Testing
@testable import SafeDIToolTestSupport

/// The draw of a library type that binds more than eight values before its places (`GraphFuzzerManyDoorsDraw`), judged by the
/// template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `outcomes_judgeAtLeastTheFloor…`: `outcomes_pass…` judges every graph.
struct SafeDIToolGraphFuzzerManyDoorsDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerManyDoorsDraw.draw(seed: seed)
			let second = GraphFuzzerManyDoorsDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerManyDoorsDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerManyDoorsDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerManyDoorsDraw.probePaths(of: first) == GraphFuzzerManyDoorsDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		for builder in GraphFuzzerManyDoorsDraw.Builder.allCases {
			#expect(Self.draws.contains { draw in draw.openIndices.contains { draw.builder(ofDoor: $0) == builder } }, "\(builder)")
		}
		for doorCount in 7...14 {
			#expect(Self.draws.contains { $0.doorCount == doorCount }, "\(doorCount) doors")
		}
		for openCount in 1...3 {
			#expect(Self.draws.contains { $0.openIndices.count == openCount }, "\(openCount) open")
		}
		for isDrawn in [false, true] {
			#expect(Self.draws.contains { $0.hasStreet && ($0.porchCount > 0) == isDrawn }, "porches \(isDrawn)")
			#expect(Self.draws.contains { $0.hasStreet == isDrawn && $0.declaresDoorsFirst }, "`Street` \(isDrawn)")
			#expect(Self.draws.contains { !$0.hasStreet && $0.declaresDoorsFirst == isDrawn }, "doors first \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(Self.draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.draws.map(GraphFuzzerManyDoorsDraw.graph(of:)))
		for (draw, outcome) in zip(Self.draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = Self.draws.prefix(3)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "many doors seed \(draw.seed)",
				modules: GraphFuzzerManyDoorsDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerManyDoorsDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another lamp and another badge") },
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

	/// How many seeds, from 0, the floor holds.
	private static let floorSeedCount: UInt64 = 40
	private static let draws = (0..<floorSeedCount).map(GraphFuzzerManyDoorsDraw.draw(seed:))
}
