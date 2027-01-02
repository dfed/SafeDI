import Testing
@testable import SafeDIToolTestSupport

/// The draw of feature modules that see only a base module (`GraphFuzzerSideBySideModulesDraw`), judged by the template’s
/// oracle (`GraphFuzzerTemplateOracle`), each seed side by side and stacked.
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_judgeAtLeastTheFloor…`: `outcomes_passButForOpenFaults_inTheFloorsSeeds`
///   names each seed that does not pass, with its fault, and expects every other one to pass; only a judged graph passes.
struct SafeDIToolGraphFuzzerSideBySideModulesDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerSideBySideModulesDraw.draw(seed: seed)
			let second = GraphFuzzerSideBySideModulesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			for layout in GraphFuzzerSideBySideModulesDraw.Layout.allCases {
				#expect(GraphFuzzerSideBySideModulesDraw.modules(of: first, layout: layout).map(\.swiftFileContentByFilePath) == GraphFuzzerSideBySideModulesDraw.modules(of: second, layout: layout).map(\.swiftFileContentByFilePath), "Seed \(seed), \(layout)")
			}
			#expect(GraphFuzzerSideBySideModulesDraw.probePaths(of: first) == GraphFuzzerSideBySideModulesDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func modules_letAFeatureSeeTheFeaturesOfItsLayout_inTheFloorsSeeds() {
		// A feature with two rooms sees what both of them see, so the draw’s fields don’t say its modules one by one.
		for draw in Self.draws where draw.addition?.roomSharingFeature == nil {
			let features = draw.isLastRoomBuiltFirst
				? (1...draw.rooms.count).reversed().map { "Feature\($0)" }
				: (1...draw.rooms.count).map { "Feature\($0)" }
			let sideBySide = GraphFuzzerSideBySideModulesDraw.modules(of: draw, layout: .sideBySide).filter { features.contains($0.name) }
			#expect(sideBySide.map(\.name) == features, "Seed \(draw.seed)")
			#expect(sideBySide.map(\.dependencies) == features.map { _ in ["Base"] }, "Seed \(draw.seed)")
			let stacked = GraphFuzzerSideBySideModulesDraw.modules(of: draw, layout: .stacked).filter { features.contains($0.name) }
			#expect(stacked.map(\.dependencies) == features.indices.map { ["Base"] + features[..<$0] }, "Seed \(draw.seed)")
			let withoutImports = GraphFuzzerSideBySideModulesDraw.modules(of: draw, layout: .stackedWithoutImports).filter { features.contains($0.name) }
			#expect(withoutImports.map(\.dependencies) == stacked.map(\.dependencies), "Seed \(draw.seed)")
			#expect(withoutImports.map { $0.swiftFileContentByFilePath.values.map { content in content.split(separator: "\n").filter { $0.hasPrefix("import ") } } } == features.map { _ in [["import Base", "import SafeDI"]] }, "Seed \(draw.seed)")
			let mixed = GraphFuzzerSideBySideModulesDraw.modules(of: draw, layout: .mixed).filter { features.contains($0.name) }
			#expect(mixed.map(\.dependencies) == draw.earlierFeaturesSeen.map { ["Base"] + $0.map { features[$0] } }, "Seed \(draw.seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		#expect(Set(Self.draws.map(\.rooms.count)) == [2, 3, 4])
		for window in GraphFuzzerSideBySideModulesDraw.Window.allCases {
			for isReversed in [false, true] {
				#expect(Self.draws.contains { $0.window == window && $0.isReversed == isReversed }, "\(window), \(isReversed)")
			}
			for entryIsInBase in [false, true] {
				#expect(Self.draws.contains { $0.window == window && $0.entryIsInBase == entryIsInBase }, "\(window), \(entryIsInBase)")
			}
			for buildTool in GraphFuzzerSideBySideModulesDraw.BuildTool.allCases {
				#expect(Self.draws.contains { $0.window == window && $0.buildTool == buildTool }, "\(window), \(buildTool)")
			}
		}
		for builder in GraphFuzzerSideBySideModulesDraw.Builder.allCases {
			#expect(Self.draws.contains { $0.entryBuilder == builder }, "\(builder)")
			#expect(Self.draws.contains { $0.rooms.contains { $0.doors.contains { $0.builder == builder } } }, "\(builder)")
		}
		for read in GraphFuzzerSideBySideModulesDraw.Read.allCases {
			#expect(Self.draws.contains { $0.rooms.contains { $0.read == read } }, "\(read)")
			#expect(Self.draws.contains { [.optionalAndFilled, .required].contains($0.window) && $0.paneRead == read }, "\(read)")
		}
		for isDrawn in [false, true] {
			#expect(Self.draws.contains { $0.rootMakesLamp == isDrawn }, "\(isDrawn)")
			#expect(Self.draws.contains { $0.rooms.contains { $0.hasHall == isDrawn } }, "\(isDrawn)")
			#expect(Self.draws.contains { $0.rooms.contains { $0.makesLamp == isDrawn } }, "\(isDrawn)")
			#expect(Self.draws.contains { $0.rooms.contains { ($0.doors.count == 2) == isDrawn } }, "\(isDrawn)")
		}
		// A feature that sees one of the two features before it, and not the other.
		for isLastRoomBuiltFirst in [false, true] {
			#expect(Self.draws.contains { $0.isLastRoomBuiltFirst == isLastRoomBuiltFirst && $0.rooms.count >= 3 && $0.earlierFeaturesSeen[2].count == 1 }, "\(isLastRoomBuiltFirst)")
		}
	}

	@Test
	func draw_drawsEachAddition_inTheFloorsSeeds() {
		let additions = Self.draws.compactMap(\.addition)
		#expect(additions.contains { !$0.roomsWithNumber.isEmpty })
		#expect(additions.contains { !$0.actorRooms.isEmpty })
		#expect(additions.map(\.isOnMainActor).contains(true))
		#expect(additions.contains { $0.featuresSeenByMiddle != nil })
		for shadeIsFilled in [false, true] {
			#expect(additions.contains { !$0.shadeRooms.isEmpty && $0.shadeIsFilled == shadeIsFilled }, "\(shadeIsFilled)")
		}
		#expect(additions.contains { $0.shadeRooms.count == 2 })
		#expect(additions.map(\.shadeIsLazy).contains(true))
		#expect(additions.contains { $0.roomOpenedByBlind != nil })
		#expect(additions.map(\.blindIsInMiddle).contains(true))
		#expect(additions.contains { !$0.mockedRooms.isEmpty })
		#expect(additions.contains { $0.roomReadingNumber != nil })
		#expect(additions.contains { $0.roomSharingFeature != nil })
		#expect(Self.draws.contains { [.optionalAndFilled, .required].contains($0.window) && $0.paneReadsNumber })
		#expect(Self.draws.contains { draw in draw.rooms.indices.contains { draw.rooms[$0].hasHall && draw.hallReadsNumber($0 + 1) } })
		// Two rooms that open each other, one way with a number and the other way with a `Sendable` builder.
		#expect(Self.draws.contains { draw in
			draw.rooms.indices.contains { index in
				draw.rooms[index].doors.contains { door in
					door.builder == .erased && draw.hasNumber(door.destination)
						&& draw.rooms[door.destination - 1].doors.contains { $0.destination == index + 1 && $0.builder == .sendableErased }
				}
			}
		})
	}

	/// Judges every seed of the floor in one layout, in one batch of the comparator. Only the seeds that `openFaults(in:)` names
	/// may do anything but pass, and each of them has to do what is said of it there, so a cure turns its seed red as well.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: GraphFuzzerSideBySideModulesDraw.Layout.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passButForOpenFaults_inTheFloorsSeeds(layout: GraphFuzzerSideBySideModulesDraw.Layout) async throws {
		let openFaults = Self.openFaults(in: layout)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.draws.map { GraphFuzzerSideBySideModulesDraw.graph(of: $0, layout: layout) })
		for (draw, outcome) in zip(Self.draws, outcomes) {
			#expect(Fault(outcome) == openFaults[draw.seed], "Seed \(draw.seed), \(layout), \(draw.buildTool): \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the rooms were read.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = Self.draws.filter { Self.openFaults(in: .stacked)[$0.seed] == nil }.prefix(5)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "modules seed \(draw.seed)",
				modules: GraphFuzzerSideBySideModulesDraw.modules(of: draw, layout: .stacked),
				integration: draw.integration,
				isToldOfModulesBeneath: draw.buildTool == .bazel,
				probePaths: GraphFuzzerSideBySideModulesDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another house") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .readsOtherValues(causeLine: "every room: reads String \"as drawn\" where the draw reads another house"), "Seed \(draw.seed): \(outcome)")
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor holds.
	private static let floorSeedCount: UInt64 = 60
	private static let draws = (0..<floorSeedCount).map(GraphFuzzerSideBySideModulesDraw.draw(seed:))

	/// What keeps a seed from passing.
	private enum Fault: Equatable {
		/// SafeDI refuses the graph, though it gives every room what it needs.
		case refused
		/// The generated code does not compile.
		case doesNotCompile
		/// A room holds `nil` where it is given a value.
		case holdsNil
		/// Anything else, which no seed may do.
		case other

		/// Nothing for a graph that passes.
		init?(_ outcome: GraphFuzzerTemplateOracle.Outcome) {
			switch outcome {
			case .passed: return nil
			case .rejected: self = .refused
			case .generatedCodeDoesNotCompile: self = .doesNotCompile
			case .readsOtherValues: self = .holdsNil
			case .valuesNotJudged, .generatedCodeDrawsWarning, .probesDoNotRun, .noProbes: self = .other
			}
		}
	}

	/// The floor's seeds that SafeDI does not build right in `layout`.
	private static func openFaults(in layout: GraphFuzzerSideBySideModulesDraw.Layout) -> [UInt64: Fault] {
		switch layout {
		case .sideBySide: [14: .refused, 35: .refused, 43: .refused, 51: .refused, 53: .refused]
		case .stacked, .stackedWithoutImports: [14: .refused, 27: .refused, 35: .refused, 39: .refused, 43: .refused, 51: .refused, 53: .refused]
		case .mixed: [1: .refused, 7: .doesNotCompile, 14: .refused, 35: .refused, 39: .refused, 43: .refused, 51: .refused, 53: .refused]
		}
	}
}
