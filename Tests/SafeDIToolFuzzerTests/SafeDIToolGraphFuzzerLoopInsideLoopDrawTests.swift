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

/// The draw of one loop inside another in a library type's tree (`GraphFuzzerLoopInsideLoopDraw`), judged by the template's
/// oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_acceptsAtLeastTheFloor…`: `outcomes_judgeAtLeastTheFloor…` asks more.
struct SafeDIToolGraphFuzzerLoopInsideLoopDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLoopInsideLoopDraw.draw(seed: seed)
			let second = GraphFuzzerLoopInsideLoopDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLoopInsideLoopDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLoopInsideLoopDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLoopInsideLoopDraw.probePaths(of: first) == GraphFuzzerLoopInsideLoopDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFirstSeeds() {
		let draws = (UInt64(0)..<Self.drawnSeedCount).map(GraphFuzzerLoopInsideLoopDraw.draw(seed:))
		for shape in GraphFuzzerLoopInsideLoopDraw.Shape.allCases {
			for form in GraphFuzzerLoopInsideLoopDraw.PlaceForm.allCases {
				#expect(draws.contains { $0.shape == shape && $0.placeForm == form }, "\(shape) \(form)")
			}
			for wayBack in GraphFuzzerLoopInsideLoopDraw.WayBack.allCases {
				#expect(draws.contains { $0.shape == shape && $0.wayBack1 == wayBack }, "\(shape) loop 1 \(wayBack)")
				#expect(draws.contains { $0.shape == shape && $0.wayBack2 == wayBack }, "\(shape) loop 2 \(wayBack)")
			}
		}
		for type in GraphFuzzerLoopInsideLoopDraw.LoopType.allCases {
			#expect(draws.contains { $0.entry == type }, "entry \(type)")
			#expect(draws.contains { $0.placeHolders.contains(type) }, "place in \(type)")
		}
		let owners: [GraphFuzzerLoopInsideLoopDraw.LampOwner] = [.nobody, .root, .house, .door(1), .door(2)]
		for owner in owners {
			#expect(draws.contains { $0.lampOwner == owner }, "lamp of \(owner)")
		}
		for read in [GraphFuzzerLoopInsideLoopDraw.LampRead.none, .required, .onlyIfAvailable] {
			#expect(draws.contains { $0.lampRead == read }, "read \(read)")
		}
		for read in [GraphFuzzerLoopInsideLoopDraw.LampRead.required, .onlyIfAvailable] {
			for owner in GraphFuzzerLoopInsideLoopDraw.OlderLampOwner.allCases {
				#expect(draws.contains { $0.olderLampOwner == owner && $0.lampRead == read }, "an older lamp in \(owner), read \(read)")
			}
			for form in [GraphFuzzerLoopInsideLoopDraw.PlaceForm.required, .onlyIfAvailable] {
				#expect(draws.contains { $0.shape.hasShedBesideLoop && $0.secondEntry == .shed && $0.placeHolders.contains(.shed) && $0.loopsMakeLamp && $0.placeForm == form && $0.lampRead == read }, "a place beside the loop that House reaches directly too, \(form), read \(read)")
			}
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.libraryBetweenFillsPlace == isDrawn && $0.hasLibraryBetween }, "filled between \(isDrawn)")
			#expect(draws.contains { $0.propertiesAreReversed == isDrawn }, "reversed \(isDrawn)")
			#expect(draws.contains { ($0.placeHolders.count == 2) == isDrawn }, "two places \(isDrawn)")
			#expect(draws.contains { !$0.shape.hasShedBesideLoop && ($0.secondEntry != nil) == isDrawn }, "entered at two types \(isDrawn)")
		}
		for isDeclaredFirst in [false, true] {
			for read in [GraphFuzzerLoopInsideLoopDraw.LampRead.required, .onlyIfAvailable] {
				#expect(draws.contains { $0.builderEntry?.isDeclaredFirst == isDeclaredFirst && $0.loopsMakeLamp && $0.lampRead == read }, "a builder of House, first \(isDeclaredFirst), read \(read)")
			}
			#expect(draws.contains { $0.builderEntry?.isDeclaredFirst == isDeclaredFirst && $0.olderLampOwner == .house }, "a builder of House beside its lamp, first \(isDeclaredFirst)")
		}
		for isDeclaredByRoot in [false, true] {
			for receives in [false, true] {
				#expect(draws.contains { $0.user?.isDeclaredByRoot == isDeclaredByRoot && ($0.user?.receiver != nil) == receives }, "a user of its own per opening, an older one \(isDeclaredByRoot), received on the way \(receives)")
			}
			#expect(draws.contains { $0.user?.isRequired == isDeclaredByRoot && $0.builderEntry != nil }, "a user, required \(isDeclaredByRoot), beside a builder of House")
			#expect(draws.contains { $0.user?.isDeclaredByRoot == isDeclaredByRoot && $0.secondEntry != nil }, "a user in loops entered at two types, an older one \(isDeclaredByRoot)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// What the probes expect is what the same types read in one module, where no place and no library type exists.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func expectations_areWhatOneModuleReads_inTheFloorsSeeds() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerLoopInsideLoopDraw.graph(of: GraphFuzzerLoopInsideLoopDraw.draw(seed: $0), inOneModule: true) })
		for (seed, outcome) in outcomes.enumerated() {
			#expect(outcome == .passed, "Seed \(seed): \(outcome)")
		}
	}

	@Test
	func refusals_areOfGraphsWhosePanesReadAValueOfTheirRound_forEveryEntry() {
		#expect(Self.refusals.keys.allSatisfy { $0 < Self.floorSeedCount }, "Every refusal is among the seeds judged")
		for seed in Self.refusals.keys.sorted() {
			let draw = GraphFuzzerLoopInsideLoopDraw.draw(seed: seed)
			#expect(draw.panesReadValueOfTheirRound, "Seed \(seed) is refused though no round has a `Lamp` or a `User` of its own that a `Pane` reads")
		}
	}

	/// Whether SafeDI builds a graph never depends on the order in which its types declare their properties. An error in one
	/// order alone is a fault by itself, whichever answer is right, and it is too rare to show in the floor's seeds. It has
	/// shown only where a `Pane` reads a value that each round has of its own, so the other seeds are left to the floor.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsBothPropertyOrdersOrNeither_inTheOrderSeeds() async throws {
		let draws = (0..<Self.orderSeedCount).map(GraphFuzzerLoopInsideLoopDraw.draw(seed:))
		for var draw in draws where draw.panesReadValueOfTheirRound {
			let isAccepted = try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerLoopInsideLoopDraw.graph(of: draw))
			draw.propertiesAreReversed.toggle()
			let isAcceptedInTheOtherOrder = try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerLoopInsideLoopDraw.graph(of: draw))
			#expect(isAccepted == isAcceptedInTheOtherOrder, "Seed \(draw.seed) is refused in one order of its properties alone: \(draw)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: SafeDI refuses exactly the graphs in `refusals`, and
	/// every other graph reads what one module reads.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrAreTheListedRefusals_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		for (seed, outcome) in zip(UInt64(0)..<Self.floorSeedCount, outcomes) {
			#expect(outcome == Self.refusals[seed] ?? .passed, "Seed \(seed) is judged otherwise than expected: \(outcome)")
		}
	}

	/// A draw whose oracle judges too few graphs fails here. It reads the same batch as the test above, compiled once.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_judgeAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let judgedCount = try await Self.floorOutcomes.value.count { $0.isJudged }
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) graphs judged")
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.passingSeeds.map { seed in
			let draw = GraphFuzzerLoopInsideLoopDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "seed \(seed)",
				modules: GraphFuzzerLoopInsideLoopDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLoopInsideLoopDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "no value") },
			)
		})
		for (seed, outcome) in zip(Self.passingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another value: \(outcome)")
				continue
			}
		}
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerLoopInsideLoopDraw.graph(of: GraphFuzzerLoopInsideLoopDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 80
	/// How many seeds, from 0, draw each shape. They aren’t compiled.
	private static let drawnSeedCount: UInt64 = 1_000
	/// How many seeds, from 0, are drawn for the test of both orders of their properties. They aren’t compiled.
	private static let orderSeedCount: UInt64 = 100
	/// Seeds of the floor that pass, for the check that the oracle can fail.
	private static let passingSeeds: [UInt64] = [1, 3, 16]
	/// The least graphs judged.
	private static let judgedSeedFloor = 55
	/// Seeds of the floor that SafeDI refuses, and its error. In most of them a later round’s `Pane` reads a `Lamp` or a `User`
	/// that a type on the way round makes or is handed anew, and `House`’s library, which hands its places on from one round to
	/// the next, would give it the round before’s. In some `House` receives the `User` only if available and `Pane` requires it.
	private static let refusals: [UInt64: GraphFuzzerTemplateOracle.Outcome] = [
		0: .rejected(causeLine: "App.swift:13:5: error: `S0_Pane` receives `user: S0_User`, which SafeDI hands the builder for `S0_Passage1`’s `windowBuilder: ErasedInstantiator<(), any S0_Window>` (`windowBuilder` of `s0_Pane_S0_WindowBuilder`) and `S0_Room`’s `windowBuilder: ErasedInstantiator<(), any S0_Window>` (`windowBuilder` of `s0_Pane_S0_WindowBuilder`) only as `user: S0_User?`, since `S0_House`’s tree receives it only if available. Declare `@Received let user: S0_User` on `S0_House`, or receive it on `S0_Pane` with `@Received(onlyIfAvailable: true) let user: S0_User?`."),
		9: .rejected(causeLine: "App.swift:11:5: error: `S9_Pane` receives `user: S9_User?`, which `S9_Door2` declares between where `S9_House` instantiates `room: S9_Room` and where `S9_Door2` instantiates it again. Inline, the `S9_Room` built again receives `S9_Door2`’s `user`, but SafeDI hands the builder for `S9_Room`’s `window: any S9_Window` (`window` of `s9_WindowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `S9_Window` in module `Home` or a module it lists among its SafeDI dependencies."),
		12: .rejected(causeLine: "App.swift:13:5: error: `S12_Pane` receives `user: S12_User`, which SafeDI hands the builder for `S12_Yard`’s `windowBuilder: ErasedInstantiator<(), any S12_Window>` (`windowBuilder` of `s12_Pane_S12_WindowBuilder`) only as `user: S12_User?`, since `S12_House`’s tree receives it only if available. Declare `@Received let user: S12_User` on `S12_House`, or receive it on `S12_Pane` with `@Received(onlyIfAvailable: true) let user: S12_User?`."),
		13: .rejected(causeLine: "App.swift:13:5: error: `S13_Pane` receives `user: S13_User`, which SafeDI hands the builder for `S13_Yard`’s `window: (any S13_Window)?` (`window` of `s13_WindowOptionalBuilder`) only as `user: S13_User?`, since `S13_House`’s tree receives it only if available. Declare `@Received let user: S13_User` on `S13_House`, or receive it on `S13_Pane` with `@Received(onlyIfAvailable: true) let user: S13_User?`."),
		14: .rejected(causeLine: "Town.swift:20:5: error: `S14_Pane` receives `lamp: S14_Lamp?`, which `S14_Door2` declares between where `S14_House` instantiates `passage1: S14_Passage1` and where `S14_Yard` instantiates it again. Inline, the `S14_Passage1` built again receives `S14_Door2`’s `lamp`, but SafeDI hands the builder for `S14_Passage1`’s `windowBuilder: ErasedInstantiator<(), any S14_Window>` (`windowBuilder` of `s14_Pane_S14_WindowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `S14_Pane` in module `Home` or a module it lists among its SafeDI dependencies."),
		19: .rejected(causeLine: "App.swift:12:5: error: `S19_Pane` receives `user: S19_User?`, which `S19_Door2` declares between where `S19_House` instantiates `passage1: S19_Passage1` and where `S19_Door1` instantiates it again. Inline, the `S19_Passage1` built again receives `S19_Door2`’s `user`, but SafeDI hands the builder for `S19_Attic`’s `window: any S19_Window` (`window` of `s19_WindowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `S19_Window` in module `Home` or a module it lists among its SafeDI dependencies."),
		21: .rejected(causeLine: "Town.swift:20:5: error: `S21_Pane` receives `user: S21_User`, which `S21_Door1` declares between where `S21_House` instantiates `passage1: S21_Passage1` and where `S21_Door1` instantiates it again. Inline, the `S21_Passage1` built again receives `S21_Door1`’s `user`, but SafeDI hands the builder for `S21_Shed`’s `window: (any S21_Window)?` (`window` of `s21_WindowOptionalBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `S21_Window` in module `Home` or a module it lists among its SafeDI dependencies."),
		23: .rejected(causeLine: "App.swift:12:5: error: `S23_Pane` receives `user: S23_User`, which `S23_Door2` declares between where `S23_Yard` instantiates `shed: S23_Shed` and where `S23_Door2` instantiates it again. Inline, the `S23_Shed` built again receives `S23_Door2`’s `user`, but SafeDI hands the builder for `S23_Shed`’s `window: (any S23_Window)?` (`window` of `s23_WindowOptionalBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `S23_Window` in module `Home` or a module it lists among its SafeDI dependencies."),
		24: .rejected(causeLine: "Home.swift:35:5: error: SafeDI cannot hand every `S24_Shed` in `S24_House`’s dependency tree what the caller of `S24_House` builds for `window: any S24_Window`: the tree builds `S24_Shed` again where the types on the way to it are not handed it. To fix this, declare an @Instantiable type that fulfills `S24_Window` in module `Home` or a module it lists among its SafeDI dependencies, so `S24_House`’s tree builds it."),
		27: .rejected(causeLine: "App.swift:11:5: error: `S27_Pane` receives `lamp: S27_Lamp?`, which `S27_Passage1` declares between where `S27_House` instantiates `shed: S27_Shed` and where `S27_Yard` instantiates it again. Inline, the `S27_Shed` built again receives `S27_Passage1`’s `lamp`, but SafeDI hands the builder for `S27_Shed`’s `windowBuilder: ErasedInstantiator<(), any S27_Window>` (`windowBuilder` of `s27_Pane_S27_WindowBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let lamp: S27_Lamp?` on `S27_Shed`, so each `S27_Shed` receives the `lamp` of its own level and hands it on, or declare an @Instantiable type that fulfills `S27_Pane` in module `Home` or a module it lists among its SafeDI dependencies."),
		31: .rejected(causeLine: "App.swift:11:5: error: `S31_Pane` receives `lamp: S31_Lamp?`, which `S31_Passage2` declares between where `S31_House` instantiates `shed: S31_Shed` and where `S31_Passage2` instantiates it again. Inline, the `S31_Shed` built again receives `S31_Passage2`’s `lamp`, but SafeDI hands the builder for `S31_Shed`’s `window: LazilyInstantiated<any S31_Window>` (`window` of `s31_Pane_S31_WindowBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let lamp: S31_Lamp?` on `S31_Shed`, so each `S31_Shed` receives the `lamp` of its own level and hands it on, or declare an @Instantiable type that fulfills `S31_Pane` in module `Home` or a module it lists among its SafeDI dependencies."),
		33: .rejected(causeLine: "App.swift:12:5: error: `S33_Pane` receives `user: S33_User`, which SafeDI hands the builder for `S33_Shed`’s `window: (any S33_Window)?` (`window` of `s33_WindowOptionalBuilder`) only as `user: S33_User?`, since `S33_House`’s tree receives it only if available. Declare `@Received let user: S33_User` on `S33_House`, or receive it on `S33_Pane` with `@Received(onlyIfAvailable: true) let user: S33_User?`."),
		36: .rejected(causeLine: "App.swift:13:5: error: `S36_Pane` receives `user: S36_User`, which `S36_Door1` declares between where `S36_House` instantiates `yard: S36_Yard` and where `S36_Door1` instantiates it again. Inline, the `S36_Yard` built again receives `S36_Door1`’s `user`, but SafeDI hands the builder for `S36_Passage2`’s `window: any S36_Window` (`window` of `s36_WindowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `S36_Window` in module `Home` or a module it lists among its SafeDI dependencies."),
		40: .rejected(causeLine: "App.swift:11:5: error: `S40_Pane` receives `user: S40_User?`, which `S40_Door1` declares between where `S40_House` instantiates `attic: S40_Attic` and where `S40_Door1` instantiates it again. Inline, the `S40_Attic` built again receives `S40_Door1`’s `user`, but SafeDI hands the builder for `S40_Passage2`’s `window: any S40_Window` (`window` of `s40_WindowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `S40_Window` in module `Home` or a module it lists among its SafeDI dependencies."),
		41: .rejected(causeLine: "App.swift:13:5: error: `S41_Pane` receives `lamp: S41_Lamp?`, which `S41_Passage1` declares between where `S41_Passage2` instantiates `room: S41_Room` and where `S41_Passage1` instantiates it again. Inline, the `S41_Room` built again receives `S41_Passage1`’s `lamp`, but SafeDI hands the builder for `S41_Passage2`’s `window: any S41_Window` (`window` of `s41_WindowBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let lamp: S41_Lamp?` on `S41_Room`, so each `S41_Room` receives the `lamp` of its own level and hands it on, or declare an @Instantiable type that fulfills `S41_Window` in module `Home` or a module it lists among its SafeDI dependencies."),
		46: .rejected(causeLine: "App.swift:11:5: error: `S46_Pane` receives `user: S46_User?`, which `S46_Door1` declares between where `S46_House` instantiates `passage1: S46_Passage1` and where `S46_Door1` instantiates it again. Inline, the `S46_Passage1` built again receives `S46_Door1`’s `user`, but SafeDI hands the builder for `S46_Shed`’s `window: LazilyInstantiated<any S46_Window>` (`window` of `s46_Pane_S46_WindowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `S46_Pane` in module `Home` or a module it lists among its SafeDI dependencies."),
		55: .rejected(causeLine: "App.swift:12:5: error: `S55_Pane` receives `lamp: S55_Lamp`, which `S55_Passage2` declares between where `S55_Passage2` instantiates `attic: S55_Attic` and where `S55_Passage2` instantiates it again. Inline, the `S55_Attic` built again receives `S55_Passage2`’s `lamp`, but SafeDI hands the builder for `S55_Yard`’s `window: LazilyInstantiated<any S55_Window>` (`window` of `s55_Pane_S55_WindowBuilder`) the same values at every level of that cycle. Declare `@Received let lamp: S55_Lamp` on `S55_Attic`, so each `S55_Attic` receives the `lamp` of its own level and hands it on, or declare an @Instantiable type that fulfills `S55_Pane` in module `Home` or a module it lists among its SafeDI dependencies."),
		62: .rejected(causeLine: "App.swift:11:5: error: `S62_Pane` receives `lamp: S62_Lamp`, which `S62_Door2` declares between where `S62_House` instantiates `yard: S62_Yard` and where `S62_Passage1` instantiates it again. Inline, the `S62_Yard` built again receives `S62_Door2`’s `lamp`, but SafeDI hands the builder for `S62_Yard`’s `window: (any S62_Window)?` (`window` of `s62_WindowOptionalBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `S62_Window` in module `Home` or a module it lists among its SafeDI dependencies."),
		66: .rejected(causeLine: "App.swift:12:5: error: `S66_Pane` receives `lamp: S66_Lamp?`, which `S66_Door2` declares between where `S66_Yard` instantiates `shed: S66_Shed` and where `S66_Door2` instantiates it again. Inline, the `S66_Shed` built again receives `S66_Door2`’s `lamp`, but SafeDI hands the builder for `S66_Shed`’s `window: (any S66_Window)?` (`window` of `s66_WindowOptionalBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `S66_Window` in module `Home` or a module it lists among its SafeDI dependencies."),
		79: .rejected(causeLine: "App.swift:12:5: error: `S79_Pane` receives `user: S79_User?`, which `S79_Door2` declares between where `S79_House` instantiates `passage2: S79_Passage2` and where `S79_Door2` instantiates it again. Inline, the `S79_Passage2` built again receives `S79_Door2`’s `user`, but SafeDI hands the builder for `S79_Room`’s `windowBuilder: ErasedInstantiator<(), any S79_Window>` (`windowBuilder` of `s79_Pane_S79_WindowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `S79_Pane` in module `Home` or a module it lists among its SafeDI dependencies."),
	]
}
