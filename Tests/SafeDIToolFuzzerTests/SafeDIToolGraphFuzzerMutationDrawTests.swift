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

/// The "mutate what we have" draw (`GraphFuzzerMutationDraw`): graphs the tests already hold, each mutated once or twice,
/// judged by every oracle of `GraphFuzzerOracle.results(of:)`. The oracles that draw a corpus graph's variants again from
/// its seed judge a graph of this draw through itself (`GraphFuzzerGenerator.isCorpusDraw(_:)`). A graph the tool refuses
/// because it cannot yet generate its code is a failure of this draw unless listed in `knownCannotYetGenerate`, since a
/// mutation of a graph the tool generates is a graph users write next.
struct SafeDIToolGraphFuzzerMutationDrawTests {
	@Test
	func fixture_isTheSameFixture_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			#expect(GraphFuzzerMutationDraw.mutant(forSeed: seed) == GraphFuzzerMutationDraw.mutant(forSeed: seed), "Seed \(seed)")
			#expect(GraphFuzzerMutationDraw.fixture(forSeed: seed) == GraphFuzzerMutationDraw.fixture(forSeed: seed), "Seed \(seed)")
		}
	}

	@Test
	func render_spellsTheSmallAndCrowdedDrawsText_forEachOfItsGraphsReadIntoTheModel() {
		// The seed graphs the small and crowded draw gives are its own graphs, unchanged, before a mutation.
		for seed in UInt64(0)..<Self.floorSeedCount {
			let graph = GraphFuzzerMutationDraw.graph(of: GraphFuzzerSmallCrowdedDraw.draw(seed: seed))
			#expect(GraphFuzzerMutationDraw.render(graph, seed: seed) == GraphFuzzerSmallCrowdedDraw.fixture(forSeed: seed), "Seed \(seed)")
		}
	}

	@Test
	func mutant_appliesEachOperatorToEachSeedGraph_inTheFirstSeeds() {
		let mutants = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerMutationDraw.mutant(forSeed:))
		for kind in GraphFuzzerMutationDraw.Operator.allCases {
			#expect(mutants.contains { $0.mutations.contains { $0.kind == kind } }, "\(kind)")
		}
		for seedGraph in GraphFuzzerMutationDraw.seedGraphs {
			#expect(mutants.contains { $0.seedGraphName == seedGraph.name }, "\(seedGraph.name)")
		}
		#expect(mutants.contains { $0.mutations.count == 1 })
		#expect(mutants.contains { $0.mutations.count == 2 })
		#expect(mutants.allSatisfy { mutant in
			mutant.graph != GraphFuzzerMutationDraw.seedGraphs.first { $0.name == mutant.seedGraphName }?.graph
		})
	}

	@Test
	func mutant_drawsASendableLazyBeneathAPublicMocksActor_fromTheReadReviewGraph() {
		// The public mock `S` builds the actor `T0`, whose argument `T2` builds `T4` as a `SendableLazilyInstantiated`: the
		// shape a read review's mutation of this seed graph showed the tool refuses (`knownCannotYetGenerate`).
		var expected = GraphFuzzerMutationDraw.headP8
		expected.types[4].properties[0].form = .sendableLazy
		let mutant = GraphFuzzerMutationDraw.mutant(forSeed: Self.sendableLazyBeneathActorSeed)
		#expect(mutant.seedGraphName == "read review head P8")
		#expect(mutant.mutations == [GraphFuzzerMutationDraw.Mutation(kind: .wrapper, description: "wrapper T2.t4: SendableInstantiator<T4> -> SendableLazilyInstantiated<T4>")])
		#expect(mutant.graph == expected)
	}

	@Test
	func mutant_drawsTheActorsLabelOnThePublicMocksInstantiator_fromTheReadReviewGraph() {
		// The public mock `S` labels its `SendableInstantiator<T4>` `t2`, the label of the actor `T0`'s argument: the other
		// mutation of this seed graph the read review found the tool refuses (`knownCannotYetGenerate`).
		var expected = GraphFuzzerMutationDraw.headP8
		expected.types[2].properties[1].label = "t2"
		let mutant = GraphFuzzerMutationDraw.mutant(forSeed: Self.actorsLabelOnPublicMocksInstantiatorSeed)
		#expect(mutant.seedGraphName == "read review head P8")
		#expect(mutant.mutations == [GraphFuzzerMutationDraw.Mutation(kind: .shareLabel, description: "share-label S.t4 -> t2 (kept type)")])
		#expect(mutant.graph == expected)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func toolOutcome_acceptsAtLeastTheFloor_ofTheFirstSeeds() async throws {
		var outcomes = [UInt64: GraphFuzzerToolOutcome]()
		try await withKnownIssue(isIntermittent: true) {
			outcomes = try await Self.toolOutcomes(of: Array(0..<Self.floorSeedCount))
		} matching: { issue in
			Self.isKnownRecordedIssue(issue)
		}
		let acceptedCount = outcomes.values.count { outcome in
			switch outcome {
			case .accepted:
				true
			case .rejected:
				false
			}
		}
		#expect(acceptedCount >= Self.acceptedSeedFloor, "\(acceptedCount) accepted")
		Self.expectOnlyKnownCannotYetGenerate(outcomes)
	}

	@Test(arguments: knownCannotYetGenerate.keys.sorted())
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func toolOutcome_refusesAsItsKnownIssueSays_forEachKnownCannotYetGenerateSeed(seed: UInt64) async throws {
		// A fix that lets the tool generate the graph fails here, so its entry goes with the fix.
		var outcomes = [UInt64: GraphFuzzerToolOutcome]()
		try await withKnownIssue(isIntermittent: true) {
			outcomes = try await Self.toolOutcomes(of: [seed])
		} matching: { issue in
			Self.isKnownRecordedIssue(issue)
		}
		Self.expectOnlyKnownCannotYetGenerate(outcomes)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func results_failOnlyAsKnownIssues_forTheOracleBatch() async throws {
		// The first forty seeds the tool accepts, through every oracle.
		var acceptedSeeds = [UInt64]()
		var seed = UInt64(0)
		while acceptedSeeds.count < Self.oracleBatchSize {
			let candidates = Array(seed..<(seed + 10))
			var outcomes = [UInt64: GraphFuzzerToolOutcome]()
			try await withKnownIssue(isIntermittent: true) {
				outcomes = try await Self.toolOutcomes(of: candidates)
			} matching: { issue in
				Self.isKnownRecordedIssue(issue)
			}
			for candidate in candidates {
				if case .accepted = outcomes[candidate] {
					acceptedSeeds.append(candidate)
				}
			}
			seed += 10
		}
		acceptedSeeds = Array(acceptedSeeds.prefix(Self.oracleBatchSize))
		var failures = [UInt64: [GraphFuzzerFailure]]()
		let seeds = acceptedSeeds
		try await withKnownIssue(isIntermittent: true) {
			failures = try await Self.failures(ofSeeds: seeds)
		} matching: { issue in
			Self.isKnownRecordedIssue(issue)
		}
		Self.expectOnlyKnownIssues(failures, amongSeeds: acceptedSeeds)
	}

	@Test(.enabled(if: MutationLongRun.current != nil, "Set SAFEDI_MUTATION_FROM and SAFEDI_MUTATION_COUNT to run"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func longRun_findsNoUnknownFailures_whenEnabledByEnvironment() async throws {
		let configuration = try #require(MutationLongRun.current)
		var acceptedCount = 0
		var refusedCount = 0
		var failuresBySeed = [UInt64: [GraphFuzzerFailure]]()
		var outcomesBySeed = [UInt64: GraphFuzzerToolOutcome]()
		var start = configuration.from
		let end = configuration.from + configuration.count
		while start < end {
			let batch = Array(start..<min(end, start + Self.longRunBatchSize))
			start += UInt64(batch.count)
			var toolRuns = [GraphFuzzerToolRuns]()
			var results = [GraphFuzzerResult]()
			try await withKnownIssue(isIntermittent: true) {
				toolRuns = try await GraphFuzzerOracle.valuesInOrder(of: batch, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
					try await GraphFuzzerOracle.toolRuns(of: GraphFuzzerMutationDraw.fixture(forSeed: seed))
				}
				results = try await GraphFuzzerOracle.results(of: toolRuns)
			} matching: { issue in
				Self.isKnownRecordedIssue(issue)
			}
			for (seed, runs) in zip(batch, toolRuns) {
				outcomesBySeed[seed] = runs.firstOutcome
				switch runs.firstOutcome {
				case .accepted:
					acceptedCount += 1
				case let .rejected(diagnostics):
					refusedCount += 1
					if diagnostics.contains(Self.cannotYetGenerateMarker) {
						print("mutation cannot-yet-generate \(seed) (\(GraphFuzzerMutationDraw.mutant(forSeed: seed).mutations.map(\.description).joined(separator: "; "))): \(Self.causeLine(of: Self.cannotYetGenerateLine(of: diagnostics)))")
					}
				}
			}
			for result in results {
				let failures = [result.failure].compactMap(\.self) + result.laterFailures
				if !failures.isEmpty {
					failuresBySeed[result.fixture.seed] = failures
					for failure in failures {
						print("mutation failure \(failure.seed) (\(GraphFuzzerMutationDraw.mutant(forSeed: failure.seed).mutations.map(\.description).joined(separator: "; "))) \(failure.kind.rawValue): \(Self.causeLine(of: failure.details))")
					}
				}
			}
		}
		print("mutation seeds \(configuration.from)..<\(end): accepted \(acceptedCount), refused \(refusedCount), failing \(failuresBySeed.count)")
		Self.expectOnlyKnownCannotYetGenerate(outcomesBySeed)
		Self.expectOnlyKnownIssues(failuresBySeed, amongSeeds: Array(configuration.from..<end))
	}

	// MARK: Known issues

	/// A failure a seed of the draw shows today: the kind of its first failure, and that failure's cause line, the first
	/// line of its details with every path cut to its file name (`causeLine(of:)`).
	struct KnownIssue {
		let kind: GraphFuzzerFailure.Kind
		let causeLine: String
	}

	/// The seeds whose graphs the tool accepts and an oracle fails today, each with its first failure. A fix that clears
	/// one fails `results_failOnlyAsKnownIssues_forTheOracleBatch`, so the entry goes with the fix.
	static let knownIssues: [UInt64: KnownIssue] = [
		// A `.public` root's mock hands a builder that is not `@Sendable` where a `@Sendable` one is taken; 2.4.5 generates
		// code that compiles for the graph.
		3: KnownIssue(kind: .generatedCodeDoesNotCompile, causeLine: "S3_T0+SafeDIMock.swift:86:75: error: converting non-Sendable function value to '@Sendable (sending S3_T2) -> S3_T3' may introduce data races"),
		// A mock, or production code, sends a non-`Sendable` wrapper it built into an actor's initializer, which Swift 6
		// rejects as a data race; 2.4.5 generates the same call.
		33: KnownIssue(kind: .generatedCodeDoesNotCompile, causeLine: "S33_T1+SafeDIMock.swift:56:75: error: sending 'v2Builder' risks causing data races [#SendingRisksDataRace]"),
		40: KnownIssue(kind: .generatedCodeDoesNotCompile, causeLine: "S40_T0+SafeDI.swift:29:20: error: sending 't4X' risks causing data races [#SendingRisksDataRace]"),
		// The tool refuses a public mock it cannot yet generate (`knownCannotYetGenerate`) and accepts its known-right path.
		37: KnownIssue(kind: .publicMockRejectsGraphKnownRightAccepts, causeLine: "As drawn:"),
		39: KnownIssue(kind: .publicMockRejectsGraphKnownRightAccepts, causeLine: "As drawn:"),
		// A remedy the tool offers leaves an error at the declaration it remedies: a lazy receive read inside a `@Sendable`
		// function, or a `SendableLazilyInstantiated` that is still being built on a cycle.
		53: KnownIssue(kind: .remedyLeavesErrorAtSite, causeLine: "The receive-suggested-property remedy, which receives `sXBuilder: LazilyInstantiated<S53_S>` in place of `S53_T1.s` in S53_T1.swift, leaves at `S53_T1.sXBuilder` in S53_T1.swift: @Received property `sXBuilder: LazilyInstantiated<S53_S>` cannot be received inside a `@Sendable` function in chain: S53_T0 -> S53_T2 -> S53_T1. SafeDI builds `v1Builder: SendableInstantiator<S53_T1>` on `S53_T2` in a `@Sendable` function, which cannot capture `sXBuilder: LazilyInstantiated<S53_S>` on `S53_T0`, because `LazilyInstantiated<S53_S>` is not `Sendable`. Declare `sXBuilder` on `S53_T0`, and this property, as `SendableLazilyInstantiated<S53_S>` to fix. A `SendableLazilyInstantiated` requires its instance type, `S53_S`, to be `Sendable`."),
		84: KnownIssue(kind: .remedyLeavesErrorAtSite, causeLine: "The declare-as-sendable-wrapper remedy, which declares `s` as `SendableLazilyInstantiated<S84_S>` on `S84_T1`, `S84_T3`, which declare or receive it as `LazilyInstantiated<S84_S>`, leaves at `S84_T1.s` in S84_T1.swift: Dependency cycle: `S84_S` -> `SendableInstantiator<S84_T1>` -> `S84_S`. `S84_T1` receives `s: SendableLazilyInstantiated<S84_S>`, which is still being built when `S84_T1` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required. A lazily instantiated dependency is created once, so it cannot break a dependency cycle: `s: SendableLazilyInstantiated<S84_S>` is validated as `s: S84_S`."),
		158: KnownIssue(kind: .remedyLeavesErrorAtSite, causeLine: "The declare-as-sendable-wrapper remedy, which declares `s` as `SendableLazilyInstantiated<S158_S>` on `S158_T1`, `S158_T3`, which declare or receive it as `LazilyInstantiated<S158_S>`, leaves at `S158_T1.s` in S158_T1.swift: Dependency cycle: `S158_S` -> `SendableInstantiator<S158_T1>` -> `S158_S`. `S158_T1` receives `s: SendableLazilyInstantiated<S158_S>`, which is still being built when `S158_T1` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required. A lazily instantiated dependency is created once, so it cannot break a dependency cycle: `s: SendableLazilyInstantiated<S158_S>` is validated as `s: S158_S`."),
		// Moving the type names across wrapper names changes which fields a generated mock's configuration has, as for the
		// small and crowded draw's seeds 88 and 89.
		88: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes which configuration fields its generated mock has, in S88_T0+SafeDIMock.swift."),
		199: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes which configuration fields its generated mock has, in S199_T0+SafeDIMock.swift."),
		// A public mock declares `nil` as the default of a `LazilyInstantiated` parameter; 2.4.5 generates the same default.
		197: KnownIssue(kind: .generatedCodeDoesNotCompile, causeLine: "S197_T4+SafeDIMock.swift:38:43: error: nil default argument value cannot be converted to type 'LazilyInstantiated<S197_T5>'"),
	]

	/// The seeds whose graphs the tool refuses because it cannot yet generate their code, each with its error's cause line
	/// (`causeLine(of:)`), where 2.4.5 generates code for the graph. A fix that lets the tool generate one fails
	/// `toolOutcome_refusesAsItsKnownIssueSays_forEachKnownCannotYetGenerateSeed`, so the entry goes with the fix.
	static let knownCannotYetGenerate: [UInt64: String] = [
		// A public mock whose actor's argument builds a `SendableLazilyInstantiated` value, or whose own lazy wrapper sits
		// beside that argument, takes for the lazy value's node the start of its own `@Sendable` extraction where that
		// function is built inside the actor's extraction. The fix "Start an actor argument's extraction at the actor where
		// the Sendable function is beneath the argument" (`publicMockActorExtractionStart`) makes the tool generate seeds 37,
		// 1517 and 8658, which then pass every oracle; 1517 and 8658 are the read review's two mutants of its graph.
		37: "S37_S.swift:1:1: error: SafeDI cannot yet generate code for `S37_S`: mock built after records refused (notLaidOut). Please file an issue with this graph.",
		1_517: "S1517_S.swift:1:1: error: SafeDI cannot yet generate code for `S1517_S`: mock built after records refused (notLaidOut). Please file an issue with this graph.",
		8_658: "S8658_S.swift:1:1: error: SafeDI cannot yet generate code for `S8658_S`: mock built after records refused (notLaidOut). Please file an issue with this graph.",
		// A public actor mock that receives the `Instantiator` its own argument builds, which that fix leaves refused.
		39: "S39_Store.swift:1:1: error: SafeDI cannot yet generate code for `S39_Store`: mock built after records refused (notLaidOut). Please file an issue with this graph.",
		// A mock whose records the `Sendable` check refuses: an actor, or a `.public` root, beneath or beside a lazy wrapper
		// or an instantiator.
		13: "S13_T3.swift:1:1: error: SafeDI cannot yet generate code for `S13_T3`: mock built after records refused (sendable). Please file an issue with this graph.",
		55: "S55_T0.swift:4:1: error: SafeDI cannot yet generate code for `S55_T0`: mock built after records refused (sendable). Please file an issue with this graph.",
		164: "S164_T0.swift:4:1: error: SafeDI cannot yet generate code for `S164_T0`: mock built after records refused (sendable). Please file an issue with this graph.",
		165: "S165_T0.swift:1:1: error: SafeDI cannot yet generate code for `S165_T0`: mock built after records refused (sendable). Please file an issue with this graph.",
	]

	/// The issues the tool's checks of a mock root's world (`MockRootTreeChecksOracle`) record while it generates a seed's
	/// graph, by seed, as the graph spells them.
	static let knownRecordedIssues: [UInt64: [String]] = [:]

	// MARK: Private

	private static let floorSeedCount: UInt64 = 200
	/// About half of the 147 seeds of the first 200 the tool accepts today.
	private static let acceptedSeedFloor = 74
	private static let oracleBatchSize = 40
	private static let longRunBatchSize: UInt64 = 20
	/// The seed whose mutant is the read review's graph with `T2.t4` a `SendableLazilyInstantiated`.
	private static let sendableLazyBeneathActorSeed: UInt64 = 8_658
	/// The seed whose mutant is the read review's graph with `S.t4` labeled `t2`.
	private static let actorsLabelOnPublicMocksInstantiatorSeed: UInt64 = 1_517

	/// Text of the error the tool reports for a graph whose code it cannot yet generate.
	private static let cannotYetGenerateMarker = "SafeDI cannot yet generate code"

	/// The first line of `details`, with every path cut to its file name, so that it names no directory of one run.
	static func causeLine(of details: String) -> String {
		String(details.prefix { $0 != "\n" }).replacingOccurrences(of: #"\S*/([^/\s]+\.swift)"#, with: "$1", options: .regularExpression)
	}

	/// The line of `diagnostics` that says the tool cannot yet generate the graph's code.
	private static func cannotYetGenerateLine(of diagnostics: String) -> String {
		diagnostics.split(separator: "\n").first { $0.contains(cannotYetGenerateMarker) }.map(String.init) ?? diagnostics
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func toolOutcomes(of seeds: [UInt64]) async throws -> [UInt64: GraphFuzzerToolOutcome] {
		let outcomes = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerOracle.toolOutcome(of: GraphFuzzerMutationDraw.fixture(forSeed: seed))
		}
		return Dictionary(uniqueKeysWithValues: zip(seeds, outcomes))
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func failures(ofSeeds seeds: [UInt64]) async throws -> [UInt64: [GraphFuzzerFailure]] {
		let toolRuns = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerOracle.toolRuns(of: GraphFuzzerMutationDraw.fixture(forSeed: seed))
		}
		var failuresBySeed = [UInt64: [GraphFuzzerFailure]]()
		for result in try await GraphFuzzerOracle.results(of: toolRuns) {
			let failures = [result.failure].compactMap(\.self) + result.laterFailures
			if !failures.isEmpty {
				failuresBySeed[result.fixture.seed] = failures
			}
		}
		return failuresBySeed
	}

	/// Records an issue for every seed of `outcomes` the tool refuses because it cannot yet generate its code that is not
	/// listed in `knownCannotYetGenerate` with that cause, and for every listed seed among them that it no longer refuses.
	private static func expectOnlyKnownCannotYetGenerate(_ outcomes: [UInt64: GraphFuzzerToolOutcome]) {
		for (seed, outcome) in outcomes.sorted(by: { $0.key < $1.key }) {
			let cause: String? = switch outcome {
			case .accepted:
				nil
			case let .rejected(diagnostics):
				diagnostics.contains(cannotYetGenerateMarker) ? causeLine(of: cannotYetGenerateLine(of: diagnostics)) : nil
			}
			let mutations = GraphFuzzerMutationDraw.mutant(forSeed: seed).mutations.map(\.description).joined(separator: "; ")
			if let knownCause = knownCannotYetGenerate[seed] {
				#expect(cause == knownCause, "Seed \(seed) (\(mutations)) no longer is refused as its known issue says; it shows \(cause ?? "no refusal for that cause")")
			} else {
				#expect(cause == nil, "Seed \(seed) (\(mutations)): \(cause ?? "")")
			}
		}
	}

	/// Records an issue for every seed of `seeds` whose first failure is not its known issue, and for every known issue
	/// among `seeds` that no longer fails. A known compile failure is expected only while compiles are checked.
	private static func expectOnlyKnownIssues(_ failuresBySeed: [UInt64: [GraphFuzzerFailure]], amongSeeds seeds: [UInt64]) {
		for seed in seeds {
			let failures = failuresBySeed[seed] ?? []
			let shown = failures.map { "\($0.kind): \(causeLine(of: $0.details))" }
			let mutations = GraphFuzzerMutationDraw.mutant(forSeed: seed).mutations.map(\.description).joined(separator: "; ")
			if let knownIssue = knownIssues[seed] {
				let matches = failures.first.map { $0.kind == knownIssue.kind && causeLine(of: $0.details) == knownIssue.causeLine } ?? false
				#expect(matches || !compileVerificationIsEnabled, "Seed \(seed) (\(mutations)) no longer fails as its known issue says; it shows \(shown)")
			} else {
				#expect(failures.isEmpty, "Seed \(seed) (\(mutations)) fails: \(shown)\n\(failures.map(\.details).joined(separator: "\n\n"))")
			}
		}
	}

	private static func isKnownRecordedIssue(_ issue: Issue) -> Bool {
		issue.comments.contains { comment in
			// A renaming that moves type names across wrapper names spells the prefix `A` or `Z`.
			let spelled = comment.rawValue.replacingOccurrences(of: #"\b[AZ](\d+_)"#, with: "S$1", options: .regularExpression)
			return knownRecordedIssues.values.contains { $0.contains(spelled) }
		}
	}
}

/// The seeds `SafeDIToolGraphFuzzerMutationDrawTests`' long run draws, read from `SAFEDI_MUTATION_FROM` and
/// `SAFEDI_MUTATION_COUNT`; `nil` when either is unset, so the long run does nothing.
struct MutationLongRun {
	let from: UInt64
	let count: UInt64

	static var current: MutationLongRun? {
		let environment = ProcessInfo.processInfo.environment
		guard let from = environment["SAFEDI_MUTATION_FROM"].flatMap(UInt64.init), let count = environment["SAFEDI_MUTATION_COUNT"].flatMap(UInt64.init) else { return nil }
		return MutationLongRun(from: from, count: count)
	}
}
