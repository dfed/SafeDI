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

/// The draw of a type beneath a library type's place that reads the builder of that library type (`GraphFuzzerBuilderReadBeneathItsPlaceDraw`), judged by the template's
/// oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_acceptsAtLeastTheFloor…`: `outcomes_judgeAtLeastTheFloor…` asks more.
struct SafeDIToolGraphFuzzerBuilderReadBeneathItsPlaceDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerBuilderReadBeneathItsPlaceDraw.draw(seed: seed)
			let second = GraphFuzzerBuilderReadBeneathItsPlaceDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerBuilderReadBeneathItsPlaceDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerBuilderReadBeneathItsPlaceDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerBuilderReadBeneathItsPlaceDraw.probePaths(of: first) == GraphFuzzerBuilderReadBeneathItsPlaceDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFirstSeeds() {
		let draws = (UInt64(0)..<Self.drawnSeedCount).map(GraphFuzzerBuilderReadBeneathItsPlaceDraw.draw(seed:))
		for reader in GraphFuzzerBuilderReadBeneathItsPlaceDraw.Reader.allCases {
			for read in GraphFuzzerBuilderReadBeneathItsPlaceDraw.Read.allCases {
				for form in [GraphFuzzerDrawnType.Opening.builder, .sendableBuilder] {
					#expect(draws.contains { $0.reader == reader && $0.builderRead == read && $0.builderForm == form }, "\(reader) reads the builder \(read) as \(form)")
				}
				#expect(draws.contains { $0.reader == reader && $0.ownerRead == read }, "\(reader) beneath an owner that reads the builder \(read)")
				#expect(draws.contains { $0.reader == reader && $0.readerReceivesLamp && $0.lampRead == read }, "\(reader) reads the lamp \(read)")
			}
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.reader == reader && $0.appFillsHall == isDrawn }, "\(reader), the app fills the hall \(isDrawn)")
				#expect(draws.contains { $0.reader == reader && $0.rootHoldsBuilder == isDrawn }, "\(reader), a builder in the root \(isDrawn)")
				#expect(draws.contains { $0.reader == reader && $0.propertiesAreReversed == isDrawn }, "\(reader), reversed \(isDrawn)")
			}
			#expect(draws.contains { $0.reader == reader && $0.ownerRead == nil }, "\(reader) beneath an owner that does not read the builder")
		}
		for owner in GraphFuzzerBuilderReadBeneathItsPlaceDraw.LampOwner.allCases {
			#expect(draws.contains { $0.lampOwner == owner }, "lamp of \(owner)")
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.hasLibraryBetween == isDrawn }, "a library between \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// What the probes expect is what the same types read in one module, where no place and no library type exists.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func expectations_areWhatOneModuleReads_inTheFloorsSeeds() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerBuilderReadBeneathItsPlaceDraw.graph(of: GraphFuzzerBuilderReadBeneathItsPlaceDraw.draw(seed: $0), inOneModule: true) })
		for (seed, outcome) in outcomes.enumerated() {
			#expect(outcome == .passed, "Seed \(seed): \(outcome)")
		}
	}

	/// Whether SafeDI builds a graph never depends on the order in which its types declare their properties. An error in one
	/// order alone is a fault by itself, whichever answer is right, and it is too rare to show in the floor's seeds.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsBothPropertyOrdersOrNeither_inTheOrderSeeds() async throws {
		for seed in 0..<Self.orderSeedCount {
			var draw = GraphFuzzerBuilderReadBeneathItsPlaceDraw.draw(seed: seed)
			let isAccepted = try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerBuilderReadBeneathItsPlaceDraw.graph(of: draw))
			draw.propertiesAreReversed.toggle()
			let isAcceptedInTheOtherOrder = try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerBuilderReadBeneathItsPlaceDraw.graph(of: draw))
			#expect(isAccepted == isAcceptedInTheOtherOrder, "Seed \(seed) is refused in one order of its properties alone: \(draw)")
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
			let draw = GraphFuzzerBuilderReadBeneathItsPlaceDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "seed \(seed)",
				modules: GraphFuzzerBuilderReadBeneathItsPlaceDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerBuilderReadBeneathItsPlaceDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "no value") },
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
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerBuilderReadBeneathItsPlaceDraw.graph(of: GraphFuzzerBuilderReadBeneathItsPlaceDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
	/// How many seeds, from 0, draw each shape. They aren’t compiled.
	private static let drawnSeedCount: UInt64 = 200
	/// How many seeds, from 0, are generated in both orders of their properties. They aren’t compiled.
	private static let orderSeedCount: UInt64 = 150
	/// Seeds of the floor that pass, for the check that the oracle can fail.
	private static let passingSeeds: [UInt64] = [0, 1, 3]
	/// The least graphs judged.
	private static let judgedSeedFloor = 38
	/// Seeds of the floor that SafeDI refuses, and its error. The reader in them requires a builder that the owner of its place
	/// receives only if available, or reads a value that the library which calls the place’s builder doesn’t hand it.
	private static let refusals: [UInt64: GraphFuzzerTemplateOracle.Outcome] = [
		2: .rejected(causeLine: "App.swift:14:5: error: `S2_Pane` receives `doorBuilder: Instantiator<S2_Door>?`, which `S2_House`’s tree is building where it calls the builder for `S2_Passage`’s `window: any S2_Window` (`window` of `s2_WindowBuilder`). Inline, `S2_Pane` can get an instantiator of its own, made from the function `S2_House`’s initializer declares for `doorBuilder`, which code generated outside module `Home` cannot refer to. Declare an @Instantiable type that fulfills `S2_Window` in module `Home` or a module it lists among its SafeDI dependencies."),
		7: .rejected(causeLine: "App.swift:23:5: error: `S7_Pane` receives `doorBuilder: Instantiator<S7_Door>`, which SafeDI hands the builder for `S7_Door`’s `hall: any S7_Hall` (`hall` of `s7_HallBuilder`) only as `doorBuilder: Instantiator<S7_Door>?`, since `S7_Door`’s tree receives it only if available. Declare `@Received let doorBuilder: Instantiator<S7_Door>` on `S7_Door`, or receive it on `S7_Pane` with `@Received(onlyIfAvailable: true) let doorBuilder: Instantiator<S7_Door>?`."),
		9: .rejected(causeLine: "App.swift:13:5: error: `S9_Passage` receives `doorBuilder: SendableInstantiator<S9_Door>`, which SafeDI hands the builder for `S9_Door`’s `hall: any S9_Hall` (`hall` of `s9_HallBuilder`) only as `doorBuilder: SendableInstantiator<S9_Door>?`, since `S9_Door`’s tree receives it only if available. Declare `@Received let doorBuilder: SendableInstantiator<S9_Door>` on `S9_Door`, or receive it on `S9_Passage` with `@Received(onlyIfAvailable: true) let doorBuilder: SendableInstantiator<S9_Door>?`."),
		12: .rejected(causeLine: "App.swift:13:5: error: `S12_Attic` receives `lamp: S12_Lamp?`, which `S12_House` builds where it calls `S12_Door`, but `S12_House` passes the builder for `S12_Door`’s `hall: any S12_Hall` (`hall` of `s12_HallBuilder`) on from its own caller, which cannot hand it `S12_House`’s values. Declare `@Received(onlyIfAvailable: true) let lamp: S12_Lamp?` on `S12_Door`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `S12_Hall` in module `Home` or a module it lists among its SafeDI dependencies, so `S12_House` fills the builder itself."),
		16: .rejected(causeLine: "App.swift:12:5: error: `S16_Passage` receives `lamp: S16_Lamp`, which `S16_House` builds where it calls `S16_Door`, but `S16_House` passes the builder for `S16_Door`’s `hall: any S16_Hall` (`hall` of `s16_HallBuilder`) on from its own caller, which cannot hand it `S16_House`’s values. Declare `@Received let lamp: S16_Lamp` on `S16_Door`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `S16_Hall` in module `Home` or a module it lists among its SafeDI dependencies, so `S16_House` fills the builder itself."),
		17: .rejected(causeLine: "App.swift:12:5: error: `S17_Pane` receives `doorBuilder: Instantiator<S17_Door>?`, which `S17_House`’s tree is building where it calls the builder for `S17_Passage`’s `window: any S17_Window` (`window` of `s17_WindowBuilder`). Inline, `S17_Pane` can get an instantiator of its own, made from the function `S17_House`’s initializer declares for `doorBuilder`, which code generated outside module `Home` cannot refer to. Declare an @Instantiable type that fulfills `S17_Window` in module `Home` or a module it lists among its SafeDI dependencies."),
		20: .rejected(causeLine: "App.swift:22:5: error: `S20_Pane` receives `doorBuilder: SendableInstantiator<S20_Door>?`, which `S20_House` builds where it calls `S20_Door`, but `S20_House` passes the builder for `S20_Door`’s `hall: any S20_Hall` (`hall` of `s20_HallBuilder`) on from its own caller, which cannot hand it `S20_House`’s values. Declare `@Received(onlyIfAvailable: true) let doorBuilder: SendableInstantiator<S20_Door>?` on `S20_Door`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `S20_Hall` in module `Home` or a module it lists among its SafeDI dependencies, so `S20_House` fills the builder itself."),
		23: .rejected(causeLine: "App.swift:12:5: error: `S23_Attic` receives `doorBuilder: Instantiator<S23_Door>`, which SafeDI hands the builder for `S23_Door`’s `hall: any S23_Hall` (`hall` of `s23_HallBuilder`) only as `doorBuilder: Instantiator<S23_Door>?`, since `S23_Door`’s tree receives it only if available. Declare `@Received let doorBuilder: Instantiator<S23_Door>` on `S23_Door`, or receive it on `S23_Attic` with `@Received(onlyIfAvailable: true) let doorBuilder: Instantiator<S23_Door>?`."),
		26: .rejected(causeLine: "App.swift:14:5: error: `S26_Pane` receives `doorBuilder: Instantiator<S26_Door>?`, which `S26_House`’s tree is building where it calls the builder for `S26_Passage`’s `window: any S26_Window` (`window` of `s26_WindowBuilder`). Inline, `S26_Pane` can get an instantiator of its own, made from the function `S26_House`’s initializer declares for `doorBuilder`, which code generated outside module `Home` cannot refer to. Declare an @Instantiable type that fulfills `S26_Window` in module `Home` or a module it lists among its SafeDI dependencies."),
		29: .rejected(causeLine: "App.swift:23:5: error: `S29_Pane` receives `doorBuilder: Instantiator<S29_Door>?`, which `S29_House` builds where it calls `S29_Door`, but `S29_House` passes the builder for `S29_Door`’s `hall: any S29_Hall` (`hall` of `s29_HallBuilder`) on from its own caller, which cannot hand it `S29_House`’s values. Declare `@Received(onlyIfAvailable: true) let doorBuilder: Instantiator<S29_Door>?` on `S29_Door`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `S29_Hall` in module `Home` or a module it lists among its SafeDI dependencies, so `S29_House` fills the builder itself."),
		35: .rejected(causeLine: "App.swift:11:5: error: `S35_Passage` receives `doorBuilder: Instantiator<S35_Door>`, which SafeDI hands the builder for `S35_Door`’s `hall: any S35_Hall` (`hall` of `s35_HallBuilder`) only as `doorBuilder: Instantiator<S35_Door>?`, since `S35_Door`’s tree receives it only if available. Declare `@Received let doorBuilder: Instantiator<S35_Door>` on `S35_Door`, or receive it on `S35_Passage` with `@Received(onlyIfAvailable: true) let doorBuilder: Instantiator<S35_Door>?`."),
		37: .rejected(causeLine: "App.swift:14:5: error: `S37_Pane` receives `doorBuilder: Instantiator<S37_Door>?`, which `S37_House`’s tree is building where it calls the builder for `S37_Passage`’s `window: any S37_Window` (`window` of `s37_WindowBuilder`). Inline, `S37_Pane` can get an instantiator of its own, made from the function `S37_House`’s initializer declares for `doorBuilder`, which code generated outside module `Home` cannot refer to. Declare an @Instantiable type that fulfills `S37_Window` in module `Home` or a module it lists among its SafeDI dependencies."),
		38: .rejected(causeLine: "App.swift:22:5: error: `S38_Pane` receives `doorBuilder: Instantiator<S38_Door>`, which `S38_House` builds where it calls `S38_Door`, but `S38_House` passes the builder for `S38_Door`’s `hall: any S38_Hall` (`hall` of `s38_HallBuilder`) on from its own caller, which cannot hand it `S38_House`’s values. Declare `@Received let doorBuilder: Instantiator<S38_Door>` on `S38_Door`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `S38_Hall` in module `Home` or a module it lists among its SafeDI dependencies, so `S38_House` fills the builder itself."),
		39: .rejected(causeLine: "App.swift:23:5: error: `S39_Pane` receives `lamp: S39_Lamp?`, which `S39_House` builds where it calls `S39_Door`, but `S39_House` passes the builder for `S39_Door`’s `hall: any S39_Hall` (`hall` of `s39_HallBuilder`) on from its own caller, which cannot hand it `S39_House`’s values. Declare `@Received(onlyIfAvailable: true) let lamp: S39_Lamp?` on `S39_Door`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `S39_Hall` in module `Home` or a module it lists among its SafeDI dependencies, so `S39_House` fills the builder itself."),
		50: .rejected(causeLine: "App.swift:14:5: error: `S50_Passage` receives `doorBuilder: Instantiator<S50_Door>`, which SafeDI hands the builder for `S50_Door`’s `hall: any S50_Hall` (`hall` of `s50_HallBuilder`) only as `doorBuilder: Instantiator<S50_Door>?`, since `S50_Door`’s tree receives it only if available. Declare `@Received let doorBuilder: Instantiator<S50_Door>` on `S50_Door`, or receive it on `S50_Passage` with `@Received(onlyIfAvailable: true) let doorBuilder: Instantiator<S50_Door>?`."),
		51: .rejected(causeLine: "App.swift:12:5: error: `S51_Attic` receives `lamp: S51_Lamp`, which `S51_House` builds where it calls `S51_Door`, but `S51_House` passes the builder for `S51_Door`’s `hall: any S51_Hall` (`hall` of `s51_HallBuilder`) on from its own caller, which cannot hand it `S51_House`’s values. Declare `@Received let lamp: S51_Lamp` on `S51_Door`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `S51_Hall` in module `Home` or a module it lists among its SafeDI dependencies, so `S51_House` fills the builder itself."),
		54: .rejected(causeLine: "App.swift:13:5: error: `S54_Passage` receives `lamp: S54_Lamp?`, which `S54_House` builds where it calls `S54_Door`, but `S54_House` passes the builder for `S54_Door`’s `hall: any S54_Hall` (`hall` of `s54_HallBuilder`) on from its own caller, which cannot hand it `S54_House`’s values. Declare `@Received(onlyIfAvailable: true) let lamp: S54_Lamp?` on `S54_Door`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `S54_Hall` in module `Home` or a module it lists among its SafeDI dependencies, so `S54_House` fills the builder itself."),
		55: .rejected(causeLine: "App.swift:12:5: error: `S55_Attic` receives `doorBuilder: Instantiator<S55_Door>?`, which `S55_House` builds where it calls `S55_Door`, but `S55_House` passes the builder for `S55_Door`’s `hall: any S55_Hall` (`hall` of `s55_HallBuilder`) on from its own caller, which cannot hand it `S55_House`’s values. Declare `@Received(onlyIfAvailable: true) let doorBuilder: Instantiator<S55_Door>?` on `S55_Door`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `S55_Hall` in module `Home` or a module it lists among its SafeDI dependencies, so `S55_House` fills the builder itself."),
		56: .rejected(causeLine: "App.swift:13:5: error: `S56_Passage` receives `doorBuilder: Instantiator<S56_Door>`, which SafeDI hands the builder for `S56_Door`’s `hall: any S56_Hall` (`hall` of `s56_HallBuilder`) only as `doorBuilder: Instantiator<S56_Door>?`, since `S56_Door`’s tree receives it only if available. Declare `@Received let doorBuilder: Instantiator<S56_Door>` on `S56_Door`, or receive it on `S56_Passage` with `@Received(onlyIfAvailable: true) let doorBuilder: Instantiator<S56_Door>?`."),
	]
}
