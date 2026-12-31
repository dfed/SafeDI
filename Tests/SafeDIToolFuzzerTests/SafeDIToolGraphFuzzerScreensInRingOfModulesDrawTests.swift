import Testing
@testable import SafeDIToolTestSupport

/// The draw of screens that open each other round a ring of modules (`GraphFuzzerScreensInRingOfModulesDraw`), judged by the
/// template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_judgeAtLeastTheFloor…`: `outcomes_passUnlessRefused_inTheFloorsSeeds`
///   names each seed that SafeDI refuses or leaves a window out of and expects every other one to pass, and only a judged graph passes. The error itself
///   is held by `SafeDIToolLibrariesInRingTests`.
struct SafeDIToolGraphFuzzerScreensInRingOfModulesDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerScreensInRingOfModulesDraw.draw(seed: seed)
			let second = GraphFuzzerScreensInRingOfModulesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerScreensInRingOfModulesDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerScreensInRingOfModulesDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerScreensInRingOfModulesDraw.probePaths(of: first) == GraphFuzzerScreensInRingOfModulesDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		for screenCount in [2, 3, 4] {
			let draws = Self.draws.filter { $0.screenCount == screenCount }
			#expect(Set(draws.map(\.screenBesideFoyer)) == (screenCount == 2 ? [nil] : Set([nil] + (1..<screenCount).map(Optional.some))))
			#expect(Set(draws.map(\.screenWithLamp)) == Set([nil] + (0..<screenCount).map(Optional.some)))
			#expect(Set(draws.map(\.screenWithNumberRead)) == Set([nil] + (0..<screenCount).map(Optional.some)))
			for screen in 0..<screenCount {
				#expect(draws.contains { $0.screensWithWindow.contains(screen) && !$0.screensWithForwardedValue.contains(screen) }, "\(screenCount), \(screen)")
				#expect(draws.contains { $0.screensWithForwardedValue.contains(screen) }, "\(screenCount), \(screen)")
			}
		}
		for integration in MultiModuleIntegration.allCases {
			for flag in [false, true] {
				let draws = Self.draws.filter { $0.integration == integration }
				#expect(draws.contains { $0.isNextModuleSeen == flag && $0.screenBesideFoyer != nil }, "\(integration), \(flag)")
				#expect(draws.contains { $0.isHouseBeneathRing == flag && $0.screenWithLamp != nil }, "\(integration), \(flag)")
				#expect(draws.contains { $0.isWindowOptional == flag && $0.areBuildersSendable }, "\(integration), \(flag)")
				#expect(draws.contains { $0.isReversed == flag && !$0.areBuildersSendable }, "\(integration), \(flag)")
			}
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. A seed that SafeDI accepts leaves no window
	/// out, but for `seedsWithoutAWindow`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passUnlessRefused_inTheFloorsSeeds() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.draws.map(GraphFuzzerScreensInRingOfModulesDraw.graph(of:)))
		var refusedSeeds = Set<UInt64>()
		var seedsWithoutAWindow = Set<UInt64>()
		for (draw, outcome) in zip(Self.draws, outcomes) {
			switch outcome {
			case .rejected:
				refusedSeeds.insert(draw.seed)
			case .readsOtherValues:
				seedsWithoutAWindow.insert(draw.seed)
			case .passed, .valuesNotJudged, .generatedCodeDoesNotCompile, .generatedCodeDrawsWarning, .probesDoNotRun, .noProbes:
				#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
			}
		}
		#expect(refusedSeeds == Self.refusedSeeds)
		#expect(seedsWithoutAWindow == Self.seedsWithoutAWindow)
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the windows were read.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = Self.draws.filter { !Self.refusedSeeds.union(Self.seedsWithoutAWindow).contains($0.seed) }.prefix(5)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "screens in ring of modules seed \(draw.seed)",
				modules: GraphFuzzerScreensInRingOfModulesDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerScreensInRingOfModulesDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "no window") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .readsOtherValues(causeLine: "the windows of every round: reads String \"every window\" where the draw reads no window"), "Seed \(draw.seed): \(outcome)")
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor holds.
	private static let floorSeedCount: UInt64 = 120
	/// Seeds in which `Pane` reads a value that a caller’s builder isn’t handed in every round. SafeDI names it, where release
	/// 2.4.6 refuses the graph too, writes code that doesn’t compile or, in seed 30, leaves out the forwarded value that `Pane` reads
	/// without a word. Seed 23 finds the fix again: without it, the lamp that the last screen makes is `nil` from the second round
	/// on. So does seed 78, for a value that a screen is forwarded.
	private static let refusedSeeds: Set<UInt64> = [0, 1, 2, 4, 7, 13, 15, 17, 18, 21, 23, 26, 30, 32, 35, 36, 43, 44, 46, 47, 50, 52, 56, 57, 59, 60, 64, 65, 67, 69, 70, 71, 72, 74, 78, 79, 81, 96, 103, 104, 105, 106, 107, 109, 110, 111, 114, 116, 118]
	/// Known issue: seeds in which a later round’s window is left out without a word, as release 2.4.6 leaves it.
	private static let seedsWithoutAWindow: Set<UInt64> = [8, 11, 48, 94, 115]
	private static let draws = (0..<floorSeedCount).map(GraphFuzzerScreensInRingOfModulesDraw.draw(seed:))
}
