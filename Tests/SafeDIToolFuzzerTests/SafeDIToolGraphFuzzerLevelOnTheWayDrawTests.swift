import Testing
@testable import SafeDIToolTestSupport

/// The draw of a library’s loop with types on the way that open it again (`GraphFuzzerLevelOnTheWayDraw`), judged by the
/// template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_judgeAtLeastTheFloor…`: `outcomes_passUnlessRefused_inTheFloorsSeeds`
///   names each seed that SafeDI refuses and expects every other one to pass, and only a judged graph passes. The error itself
///   is held by `SafeDIToolLibraryLevelMadeAnewTests`.
struct SafeDIToolGraphFuzzerLevelOnTheWayDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLevelOnTheWayDraw.draw(seed: seed)
			let second = GraphFuzzerLevelOnTheWayDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLevelOnTheWayDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLevelOnTheWayDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLevelOnTheWayDraw.probePaths(of: first) == GraphFuzzerLevelOnTheWayDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		for hall in GraphFuzzerLevelOnTheWayDraw.Hall.allCases {
			for attic in GraphFuzzerLevelOnTheWayDraw.Builder.allCases {
				#expect(Self.draws.contains { $0.hall == hall && $0.builder(of: .ladderToAttic) == attic && $0.hasCellar }, "\(hall), \(attic)")
			}
		}
		for step in GraphFuzzerLevelOnTheWayDraw.Step.allCases {
			let drawn = Set(Self.draws.map { $0.builder(of: step) })
			let expected: Set<GraphFuzzerLevelOnTheWayDraw.Builder> = switch step {
			case .roomToStair, .atticToGate, .hallToGate: [.instantiator, .sendableInstantiator]
			case .houseToRoom, .ladderToRoom, .ladderToAttic, .ladderToHall, .poleToAttic, .poleToRoom, .poleToCellar, .cellarToStair: [.instantiator, .sendableInstantiator, .lazy]
			}
			#expect(drawn == expected, "\(step)")
		}
		for read in GraphFuzzerLevelOnTheWayDraw.Read.allCases {
			for isReversed in [false, true] {
				#expect(Self.draws.contains { $0.read == read && $0.isReversed == isReversed }, "\(read), \(isReversed)")
			}
		}
		for integration in MultiModuleIntegration.allCases {
			for hasCellar in [false, true] {
				#expect(Self.draws.contains { $0.integration == integration && $0.hasCellar == hasCellar }, "\(integration), \(hasCellar)")
			}
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. No seed that SafeDI accepts leaves a `Room` without its
	/// window.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passUnlessRefused_inTheFloorsSeeds() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.draws.map(GraphFuzzerLevelOnTheWayDraw.graph(of:)))
		for (draw, outcome) in zip(Self.draws, outcomes) {
			guard case .rejected = outcome else {
				#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
				#expect(!Self.refusedSeeds.contains(draw.seed), "Seed \(draw.seed) is no longer refused")
				continue
			}
			#expect(Self.refusedSeeds.contains(draw.seed), "Seed \(draw.seed) is refused: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the windows were read.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = Self.draws.prefix(5)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "level on the way seed \(draw.seed)",
				modules: GraphFuzzerLevelOnTheWayDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLevelOnTheWayDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "no window") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .readsOtherValues(causeLine: "the windows of every room: reads String \"every window\" where the draw reads no window"), "Seed \(draw.seed): \(outcome)")
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor holds.
	private static let floorSeedCount: UInt64 = 120
	/// Seeds in which a level made anew leads to a level of a type on the way that leads to no `Room`, so that a later `Room` can
	/// be handed no window. SafeDI refuses them, where release 2.4.6 leaves the window out or writes code that doesn’t compile.
	private static let refusedSeeds: Set<UInt64> = [101]
	private static let draws = (0..<floorSeedCount).map(GraphFuzzerLevelOnTheWayDraw.draw(seed:))
}
