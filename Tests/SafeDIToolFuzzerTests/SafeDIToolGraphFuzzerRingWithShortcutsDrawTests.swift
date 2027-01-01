import Testing
@testable import SafeDIToolTestSupport

/// The draw of features that open each other in a ring with shortcuts (`GraphFuzzerRingWithShortcutsDraw`), judged by the
/// template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_judgeAtLeastTheFloor…`: `outcomes_passUnlessRefused_inTheFloorsSeeds`
///   names each seed that SafeDI refuses or leaves a window out of and expects every other one to pass, and only a judged graph
///   passes. The error itself is held by `SafeDIToolLibraryLoopRefusedBeforeTests`.
struct SafeDIToolGraphFuzzerRingWithShortcutsDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerRingWithShortcutsDraw.draw(seed: seed)
			let second = GraphFuzzerRingWithShortcutsDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerRingWithShortcutsDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerRingWithShortcutsDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerRingWithShortcutsDraw.probePaths(of: first) == GraphFuzzerRingWithShortcutsDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		#expect(Set(Self.draws.map(\.featuresOpened.count)) == Set(3...10))
		#expect(Set(Self.draws.map { $0.featuresOpened.joined().count - $0.featuresOpened.count }) == Set(0...3))
		#expect(Set(Self.draws.flatMap(\.lamps)) == Set(GraphFuzzerRingWithShortcutsDraw.Lamp.allCases))
		#expect(Self.draws.contains { draw in draw.featuresOpened.indices.contains { draw.featuresOpened[$0].contains($0) } })
		for integration in MultiModuleIntegration.allCases {
			let draws = Self.draws.filter { $0.integration == integration }
			#expect(draws.contains { $0.entrances.count == 1 }, "\(integration)")
			#expect(draws.contains { $0.entrances.count > 4 }, "\(integration)")
			#expect(draws.contains { $0.featuresOpened.count > 8 }, "\(integration)")
			#expect(draws.contains { !$0.sendableSteps.isEmpty }, "\(integration)")
			#expect(Set(draws.map(\.isReversed)) == [false, true], "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. A seed that SafeDI accepts leaves no window out.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passUnlessRefused_inTheFloorsSeeds() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.draws.map(GraphFuzzerRingWithShortcutsDraw.graph(of:)))
		var refusedSeeds = Set<UInt64>()
		for (draw, outcome) in zip(Self.draws, outcomes) {
			switch outcome {
			case .rejected:
				refusedSeeds.insert(draw.seed)
			case .passed, .readsOtherValues, .valuesNotJudged, .generatedCodeDoesNotCompile, .generatedCodeDrawsWarning, .probesDoNotRun, .noProbes:
				#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
			}
		}
		#expect(refusedSeeds == Self.refusedSeeds, "Refused: \(refusedSeeds.sorted())")
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the windows were read.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = Self.draws.filter { !Self.refusedSeeds.contains($0.seed) }.prefix(5)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "ring with shortcuts seed \(draw.seed)",
				modules: GraphFuzzerRingWithShortcutsDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerRingWithShortcutsDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "no window") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .readsOtherValues(causeLine: "the windows from entrance \(draw.entrances[0]): reads String \"every window\" where the draw reads no window"), "Seed \(draw.seed): \(outcome)")
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor holds.
	private static let floorSeedCount: UInt64 = 120
	/// Seeds in which a round can’t fill the window. SafeDI names it, and release 2.4.6 refuses each of them too but 46, 84, 111
	/// and 114, where it leaves the window out without a word. Seeds 8 and 65 find the fix again: without it, a later round’s
	/// window is `nil` without a word.
	private static let refusedSeeds: Set<UInt64> = [0, 6, 8, 22, 25, 46, 47, 49, 56, 58, 65, 70, 84, 111, 114]
	private static let draws = (0..<floorSeedCount).map(GraphFuzzerRingWithShortcutsDraw.draw(seed:))
}
