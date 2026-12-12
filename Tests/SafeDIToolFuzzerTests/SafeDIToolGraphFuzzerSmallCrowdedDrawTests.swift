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

/// The "small and crowded" draw (`GraphFuzzerSmallCrowdedDraw`): small graphs whose types share a few labels in every
/// form, judged by every oracle of `GraphFuzzerOracle.results(of:)`. The oracles that draw a corpus graph's variants
/// again from its seed judge a graph of this draw through itself (`GraphFuzzerGenerator.isCorpusDraw(_:)`).
struct SafeDIToolGraphFuzzerSmallCrowdedDrawTests {
	@Test
	func fixture_isTheSameFixture_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			#expect(GraphFuzzerSmallCrowdedDraw.fixture(forSeed: seed) == GraphFuzzerSmallCrowdedDraw.fixture(forSeed: seed), "Seed \(seed)")
		}
	}

	@Test
	func fixture_drawsEachShapeOfTheDraw_inTheFirstTwoHundredSeeds() {
		// Every form, mode and roll of the draw lands in some graph of the seeds the floor counts.
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerSmallCrowdedDraw.draw(seed:))
		let edges = draws.flatMap { $0.edgesByTypeName.values.flatMap(\.self) }
		for form in GraphFuzzerSmallCrowdedDraw.InstantiatedForm.allCases {
			#expect(edges.contains { edge in
				guard case let .instantiated(edgeForm, _, _) = edge else { return false }
				return edgeForm == form
			}, "\(form)")
		}
		for form in GraphFuzzerSmallCrowdedDraw.ReceivedForm.allCases {
			#expect(edges.contains { edge in
				guard case let .received(edgeForm, _, _, _, _) = edge else { return false }
				return edgeForm == form
			}, "\(form)")
		}
		for mode in GraphFuzzerSmallCrowdedDraw.SecondModuleMode.allCases {
			#expect(draws.contains { $0.secondModuleMode == mode }, "\(mode)")
		}
		#expect(draws.contains { $0.secondModuleMode == nil })
		#expect(draws.contains { $0.secondModuleTypeNames.count == 2 })
		#expect(draws.contains { !$0.actorTypeNames.isEmpty })
		#expect(draws.contains { $0.drawsMistypedReceive })
		#expect(draws.contains { $0.typeNames.count == 3 && $0.labels.count == 3 })
		#expect(draws.contains { $0.typeNames.count == 6 })
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func toolOutcome_acceptsAtLeastTheFloor_ofTheFirstTwoHundredSeeds() async throws {
		// 83 of the 200 are accepted today. The tool's own checks of a mock root's world record the known issues
		// `knownRecordedIssues` lists as they run, which `toolOutcome_recordsEachKnownIssue_forItsSeed` holds to.
		var acceptedSeeds = [UInt64]()
		try await withKnownIssue(isIntermittent: true) {
			acceptedSeeds = try await Self.acceptedSeeds(in: Array(0..<Self.floorSeedCount))
		} matching: { issue in
			Self.isKnownRecordedIssue(issue)
		}
		#expect(acceptedSeeds.count >= Self.acceptedSeedFloor, "\(acceptedSeeds.count) accepted")
	}

	@Test(arguments: knownRecordedIssues.keys.sorted())
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func toolOutcome_recordsEachKnownIssue_forItsSeed(seed: UInt64) async throws {
		// A fix that clears the seed's issues fails here, so its entry goes with the fix.
		let comments = Self.knownRecordedIssues[seed] ?? []
		try await withKnownIssue {
			_ = try await GraphFuzzerOracle.toolOutcome(of: GraphFuzzerSmallCrowdedDraw.fixture(forSeed: seed))
		} matching: { issue in
			issue.comments.contains { comments.contains($0.rawValue) }
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func results_failOnlyAsKnownIssues_forTheOracleBatch() async throws {
		// The first forty seeds the tool accepts, through every oracle.
		var acceptedSeeds = [UInt64]()
		var seed = UInt64(0)
		while acceptedSeeds.count < Self.oracleBatchSize {
			let candidates = Array(seed..<(seed + 10))
			try await withKnownIssue(isIntermittent: true) {
				acceptedSeeds += try await Self.acceptedSeeds(in: candidates)
			} matching: { issue in
				Self.isKnownRecordedIssue(issue)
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

	@Test(.enabled(if: SmallCrowdedLongRun.current != nil, "Set SAFEDI_SMALL_CROWDED_FROM and SAFEDI_SMALL_CROWDED_COUNT to run"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func longRun_findsNoUnknownFailures_whenEnabledByEnvironment() async throws {
		let configuration = try #require(SmallCrowdedLongRun.current)
		var acceptedCount = 0
		var refusedCount = 0
		var failuresBySeed = [UInt64: [GraphFuzzerFailure]]()
		var start = configuration.from
		let end = configuration.from + configuration.count
		while start < end {
			let batch = Array(start..<min(end, start + Self.longRunBatchSize))
			start += UInt64(batch.count)
			var toolRuns = [GraphFuzzerToolRuns]()
			var results = [GraphFuzzerResult]()
			try await withKnownIssue(isIntermittent: true) {
				toolRuns = try await GraphFuzzerOracle.valuesInOrder(of: batch, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
					try await GraphFuzzerOracle.toolRuns(of: GraphFuzzerSmallCrowdedDraw.fixture(forSeed: seed))
				}
				results = try await GraphFuzzerOracle.results(of: toolRuns)
			} matching: { issue in
				Self.isKnownRecordedIssue(issue)
			}
			for runs in toolRuns {
				switch runs.firstOutcome {
				case .accepted:
					acceptedCount += 1
				case .rejected:
					refusedCount += 1
				}
			}
			for result in results {
				let failures = [result.failure].compactMap(\.self) + result.laterFailures
				if !failures.isEmpty {
					failuresBySeed[result.fixture.seed] = failures
					for failure in failures {
						print("small-crowded failure \(failure.seed) \(failure.kind.rawValue): \(Self.causeLine(of: failure.details))")
					}
				}
			}
		}
		print("small-crowded seeds \(configuration.from)..<\(end): accepted \(acceptedCount), refused \(refusedCount), failing \(failuresBySeed.count)")
		Self.expectOnlyKnownIssues(failuresBySeed, amongSeeds: Array(configuration.from..<end))
	}

	// MARK: Known issues

	/// A failure a seed of the draw shows today: the kind of its first failure, and that failure's cause line, the first
	/// line of its details with every path cut to its file name (`causeLine(of:)`).
	struct KnownIssue {
		let kind: GraphFuzzerFailure.Kind
		let causeLine: String
	}

	/// The seeds of the oracle batch whose graphs fail today, each with its first failure. A fix that clears one fails
	/// `results_failOnlyAsKnownIssues_forTheOracleBatch`, so the entry goes with the fix.
	static let knownIssues: [UInt64: KnownIssue] = [
		// The internal mock of an actor that receives a `LazilyInstantiated` sends a wrapper it built into the actor's
		// initializer, which Swift 6 rejects as a data race.
		2: KnownIssue(kind: .generatedCodeDoesNotCompile, causeLine: "S2_T5+SafeDIMock.swift:49:54: error: sending 'v1_lazilyInstantiated' risks causing data races [#SendingRisksDataRace]"),
		// Reversing the order of type names changes which fields a generated mock's configuration has.
		12: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Reversing its type names changes which configuration fields its generated mock has, in S12_T0+SafeDIMock.swift."),
		34: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Reversing its type names changes which configuration fields its generated mock has, in S34_T0+SafeDIMock.swift."),
		47: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Reversing its type names changes which configuration fields its generated mock has, in S47_T0+SafeDIMock.swift."),
		// The root's mock rejects a receive of a lazy wrapper beneath a `SendableInstantiator` that production accepts.
		38: KnownIssue(kind: .valueOracleFixtureRejected, causeLine: "S38_T2.swift:9:2: error: @Received property `v2: LazilyInstantiated<S38_T4>?` cannot be received inside a `@Sendable` function in chain: S38_T0 -> S38_T5 -> S38_T2. SafeDI builds `t5Builder: SendableInstantiator<S38_T5>` on `S38_T0` in a `@Sendable` function, which cannot capture `v2: LazilyInstantiated<S38_T4>?`, which the tree of `S38_T0` receives from outside it, because `LazilyInstantiated<S38_T4>` is not `Sendable`. Declare `v2` as `SendableLazilyInstantiated<S38_T4>` where it is declared and where it is received as `LazilyInstantiated<S38_T4>` to fix. A `SendableLazilyInstantiated` requires its instance type, `S38_T4`, to be `Sendable`."),
		// Intended, as for the base corpus's value oracle (`fuzzer-known-issues.md`): a root's mock rejects, as hidden, an
		// unfulfilled `onlyIfAvailable` receive of a label a closer declaration holds with another type.
		68: KnownIssue(kind: .valueOracleFixtureRejected, causeLine: "S68_T1.swift:7:2: error: @Received property `v1: LazilyInstantiated<S68_T2>?` is hidden in chain: S68_T0 -> S68_T1. `S68_T0` declares `v1: S68_T2` with the same label, so the types below `S68_T0` receive `v1: S68_T2` instead. Give `v1: S68_T2` on `S68_T0` a different label to fix."),
		// Seeds past the batch, which a long run of seeds 0..<91 reaches. Seeds 0, 18, 69 and 80 the tool rejects; the remedy
		// oracle judges them.
		// The receive-optionally-if-available remedy leaves a lazy receive read inside a `@Sendable` function.
		0: KnownIssue(kind: .remedyLeavesErrorAtSite, causeLine: "The receive-optionally-if-available remedy, which declares `S0_T1.v1` in S0_T1.swift as `@Received(onlyIfAvailable: true) let v1: LazilyInstantiated<S0_T2>?`, leaves at `S0_T1.v1` in S0_T1.swift: @Received property `v1: LazilyInstantiated<S0_T2>?` cannot be received inside a `@Sendable` function in chain: S0_T2 -> S0_T1. SafeDI builds `v3Builder: SendableInstantiator<S0_T1>` on `S0_T2` in a `@Sendable` function, which cannot capture `v1: LazilyInstantiated<S0_T2>?`, which the tree of `S0_T2` receives from outside it, because `LazilyInstantiated<S0_T2>` is not `Sendable`. Declare `v1` as `SendableLazilyInstantiated<S0_T2>` where it is declared and where it is received as `LazilyInstantiated<S0_T2>` to fix. A `SendableLazilyInstantiated` requires its instance type, `S0_T2`, to be `Sendable`."),
		// The instantiate-on-root remedy is accepted, and the remedied graph's generated code does not compile.
		18: KnownIssue(kind: .generatedCodeDoesNotCompile, causeLine: "The instantiate-on-root remedy, which declares `@Instantiated let v3: S18_T3` on `S18_T0`, is accepted at `S18_T2.v3` in S18_T2.swift, and the remedied graph's generated code does not compile:"),
		// The instantiate-on-root remedy leaves a non-`Sendable` instantiator read inside a `@Sendable` function.
		69: KnownIssue(kind: .remedyLeavesErrorAtSite, causeLine: "The instantiate-on-root remedy, which declares `@Instantiated let v2Builder: Instantiator<S69_T1>` on `S69_T0`, leaves at `S69_T2.v2Builder` in S69_T2.swift: @Received property `v2Builder: Instantiator<S69_T1>` cannot be received inside a `@Sendable` function in chain: S69_T0 -> S69_T2 -> S69_T1 -> S69_T2. SafeDI builds `v2: SendableLazilyInstantiated<S69_T1>` on `S69_T2` in a `@Sendable` function, which cannot capture `v2Builder: Instantiator<S69_T1>` on `S69_T0`, because `Instantiator<S69_T1>` is not `Sendable`. Declare `v2Builder` on `S69_T0`, and this property, as `SendableInstantiator<S69_T1>` to fix. `SendableInstantiator<S69_T1>` builds `S69_T1` in a `@Sendable` function, so what the tree of `S69_T1` receives from outside that function must be `Sendable` too."),
		// The receive-suggested-property remedy leaves a non-`Sendable` instantiator read inside a `@Sendable` function.
		80: KnownIssue(kind: .remedyLeavesErrorAtSite, causeLine: "The receive-suggested-property remedy, which receives `v2Builder: Instantiator<S80_T3>` in place of `S80_T1.v2Builder` in S80_T1.swift, leaves at `S80_T1.v2Builder` in S80_T1.swift: @Received property `v2Builder: Instantiator<S80_T3>` cannot be received inside a `@Sendable` function in chain: S80_T0 -> S80_T4 -> S80_T1. SafeDI builds `t1X: SendableLazilyInstantiated<S80_T1>` on `S80_T4` in a `@Sendable` function, which cannot capture `v2Builder: Instantiator<S80_T3>` on `S80_T0`, because `Instantiator<S80_T3>` is not `Sendable`. Declare `v2Builder` on `S80_T0`, and this property, as `SendableInstantiator<S80_T3>` to fix. `SendableInstantiator<S80_T3>` builds `S80_T3` in a `@Sendable` function, so what the tree of `S80_T3` receives from outside that function must be `Sendable` too."),
		// Moving the type names across wrapper names changes which fields a generated mock's configuration has.
		88: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes which configuration fields its generated mock has, in S88_T0+SafeDIMock.swift."),
		// Reversing the order of type names changes which fields a generated mock's configuration has.
		89: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Reversing its type names changes which configuration fields its generated mock has, in S89_T0+SafeDIMock.swift."),
	]

	/// The issues the tool's checks of a mock root's world (`MockRootTreeChecksOracle`) record while it generates a seed's
	/// graph, by seed, as the graph spells them: a renamed graph's issue is matched with its prefix spelled `S` again, and
	/// its reversed type names are listed beside the names (`T2` and `T7`, `T5` and `T4`). Seed 1: the fold over a mock
	/// root's subtrees clears the `Sendable` capture check where the fold over the root's world finds a capture.
	static let knownRecordedIssues: [UInt64: [String]] = [
		1: [
			"The fold clears the Sendable capture check of the mock of S1_T2, whose world finds a capture",
			"The fold clears the Sendable capture check of the mock of S1_T5, whose world finds a capture",
			"The fold clears the Sendable capture check of the mock of S1_T7, whose world finds a capture",
			"The fold clears the Sendable capture check of the mock of S1_T4, whose world finds a capture",
		],
	]

	// MARK: Private

	private static let floorSeedCount: UInt64 = 200
	/// About half of the 83 seeds of the first 200 the tool accepts today.
	private static let acceptedSeedFloor = 41
	private static let oracleBatchSize = 40
	private static let longRunBatchSize: UInt64 = 20

	/// The first line of `details`, with every path cut to its file name, so that it names no directory of one run.
	static func causeLine(of details: String) -> String {
		String(details.prefix { $0 != "\n" }).replacingOccurrences(of: #"\S*/([^/\s]+\.swift)"#, with: "$1", options: .regularExpression)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func failures(ofSeeds seeds: [UInt64]) async throws -> [UInt64: [GraphFuzzerFailure]] {
		let toolRuns = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerOracle.toolRuns(of: GraphFuzzerSmallCrowdedDraw.fixture(forSeed: seed))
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

	/// Records an issue for every seed of `seeds` whose first failure is not its known issue, and for every known issue
	/// among `seeds` that no longer fails. A known compile failure is expected only while compiles are checked.
	private static func expectOnlyKnownIssues(_ failuresBySeed: [UInt64: [GraphFuzzerFailure]], amongSeeds seeds: [UInt64]) {
		for seed in seeds {
			let failures = failuresBySeed[seed] ?? []
			let shown = failures.map { "\($0.kind): \(causeLine(of: $0.details))" }
			if let knownIssue = knownIssues[seed] {
				let matches = failures.first.map { $0.kind == knownIssue.kind && causeLine(of: $0.details) == knownIssue.causeLine } ?? false
				#expect(matches || !compileVerificationIsEnabled, "Seed \(seed) no longer fails as its known issue says; it shows \(shown)")
			} else {
				#expect(failures.isEmpty, "Seed \(seed) fails: \(shown)\n\(failures.map(\.details).joined(separator: "\n\n"))")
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

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func acceptedSeeds(in seeds: [UInt64]) async throws -> [UInt64] {
		let outcomes = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerOracle.toolOutcome(of: GraphFuzzerSmallCrowdedDraw.fixture(forSeed: seed))
		}
		return zip(seeds, outcomes).compactMap { seed, outcome in
			switch outcome {
			case .accepted:
				seed
			case .rejected:
				nil
			}
		}
	}
}

/// The seeds `SafeDIToolGraphFuzzerSmallCrowdedDrawTests`' long run draws, read from `SAFEDI_SMALL_CROWDED_FROM` and
/// `SAFEDI_SMALL_CROWDED_COUNT`; `nil` when either is unset, so the long run does nothing.
struct SmallCrowdedLongRun {
	let from: UInt64
	let count: UInt64

	static var current: SmallCrowdedLongRun? {
		let environment = ProcessInfo.processInfo.environment
		guard let from = environment["SAFEDI_SMALL_CROWDED_FROM"].flatMap(UInt64.init), let count = environment["SAFEDI_SMALL_CROWDED_COUNT"].flatMap(UInt64.init) else { return nil }
		return SmallCrowdedLongRun(from: from, count: count)
	}
}
