import Testing
@testable import SafeDIToolTestSupport

/// The draw of a library type that is handed a value inside another library type (`GraphFuzzerForwardedInsideLibraryDraw`),
/// judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `outcomes_judgeAtLeastTheFloor…`: `outcomes_passUnlessRefused…` judges every graph that SafeDI accepts.
struct SafeDIToolGraphFuzzerForwardedInsideLibraryDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerForwardedInsideLibraryDraw.draw(seed: seed)
			let second = GraphFuzzerForwardedInsideLibraryDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerForwardedInsideLibraryDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerForwardedInsideLibraryDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerForwardedInsideLibraryDraw.probePaths(of: first) == GraphFuzzerForwardedInsideLibraryDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let accepted = Self.draws.filter { !$0.sendableFunctionHidesLamp }
		for source in GraphFuzzerForwardedInsideLibraryDraw.Source.allCases {
			for place in GraphFuzzerForwardedInsideLibraryDraw.Place.allCases {
				#expect(Self.draws.contains { $0.source == source && $0.place == place }, "\(source), \(place)")
			}
		}
		for landing in GraphFuzzerForwardedInsideLibraryDraw.Landing.allCases {
			for depth in 0...2 {
				#expect(accepted.contains { $0.landing == landing && $0.depth == depth && $0.source == .forwarded }, "\(landing), \(depth)")
			}
		}
		for manorStandsApart in [false, true] {
			for estateStandsApart in [false, true] {
				#expect(accepted.contains { $0.depth == 2 && $0.manorStandsApart == manorStandsApart && $0.estateStandsApart == estateStandsApart }, "\(manorStandsApart), \(estateStandsApart)")
			}
		}
		for isDrawn in [false, true] {
			#expect(Self.draws.contains { $0.source == .forwarded && $0.place == .sendableBuilder && $0.depth > 0 && $0.outermostLibrarySeesRoom == isDrawn }, "library sees `Room` \(isDrawn)")
			let forwarding = accepted.filter { $0.source == .forwarded && $0.place == .sendableBuilder && $0.depth > 0 }
			#expect(forwarding.contains { $0.kidBuilderIsSendable == isDrawn }, "`Sendable` builder of `Kid` \(isDrawn)")
			#expect(forwarding.contains { $0.readIsOnlyIfAvailable == isDrawn }, "only if available \(isDrawn)")
			#expect(forwarding.contains { $0.manorReceivesLamp == isDrawn }, "`Manor` receives \(isDrawn)")
			#expect(forwarding.contains { $0.hasNeighbor == isDrawn }, "neighbor \(isDrawn)")
			#expect(forwarding.contains { $0.declaresLampFirst == isDrawn }, "lamp first \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(accepted.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// An app in which `Estates` fills a `Sendable` place of a `Kid` that another library calls is drawn in both property orders,
	/// or the error could hold in one alone.
	@Test
	func draw_drawsLibraryThatFillsPlaceOfForwardedLampInBothOrders_inTheFloorsSeeds() {
		let filling = Self.draws.filter { $0.source == .forwarded && $0.place == .sendableBuilder && $0.outermostLibrarySeesRoom && $0.estateStandsApart }
		#expect(Set(filling.map(\.declaresLampFirst)) == [false, true])
	}

	/// Judges every seed of the floor, in one batch of the comparator: SafeDI refuses the seeds whose `lamp` can’t reach the
	/// `Picture`, and every other one hands it the right `lamp`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passUnlessRefused_inTheFloorsSeeds() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.draws.map(GraphFuzzerForwardedInsideLibraryDraw.graph(of:)))
		for (draw, outcome) in zip(Self.draws, outcomes) {
			guard case .rejected = outcome else {
				#expect(!draw.sendableFunctionHidesLamp, "Seed \(draw.seed) is accepted: \(outcome)")
				#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
				continue
			}
			#expect(draw.sendableFunctionHidesLamp, "Seed \(draw.seed) is refused: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = Self.draws.filter { !$0.sendableFunctionHidesLamp }.prefix(5)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "forwarded inside library seed \(draw.seed)",
				modules: GraphFuzzerForwardedInsideLibraryDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerForwardedInsideLibraryDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another lamp") },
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
	private static let floorSeedCount: UInt64 = 120
	private static let draws = (0..<floorSeedCount).map(GraphFuzzerForwardedInsideLibraryDraw.draw(seed:))
}
