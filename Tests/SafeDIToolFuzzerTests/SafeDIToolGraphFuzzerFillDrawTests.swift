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

/// The fill draw (`GraphFuzzerFillDraw`): calls of another module's public mock or seam whose holes and receives the
/// caller fills, at one place or several, across two or three modules, beside cycles, only-if-available and renamed
/// receives and `Sendable` wrappers, judged by every oracle of `GraphFuzzerOracle.results(of:)`. The oracles judge a
/// graph of this draw through itself (`GraphFuzzerGenerator.isCorpusDraw(_:)`).
struct SafeDIToolGraphFuzzerFillDrawTests {
	@Test
	func fixture_isTheSameFixture_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			#expect(GraphFuzzerFillDraw.fixture(forSeed: seed) == GraphFuzzerFillDraw.fixture(forSeed: seed), "Seed \(seed)")
		}
	}

	@Test
	func fixture_isNoCorpusDraw_forAnySeedOfTheFloor() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			#expect(!GraphFuzzerGenerator.isCorpusDraw(GraphFuzzerFillDraw.fixture(forSeed: seed)), "Seed \(seed)")
		}
	}

	@Test
	func fixture_drawsEachShapeOfTheDraw_inTheFirstTwoHundredSeeds() {
		// Every mode, form and roll of the draw lands in some graph of the seeds the floor counts.
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerFillDraw.draw(seed:))
		for mode in GraphFuzzerFillDraw.CalledMode.allCases {
			#expect(draws.contains { $0.calledMode == mode }, "\(mode)")
		}
		for mode in [GraphFuzzerFillDraw.CalledMode.publicMock, .seam] {
			#expect(draws.contains { $0.innerMode == mode }, "inner \(mode)")
		}
		#expect(draws.contains { $0.innerMode == nil })
		let edges = draws.flatMap { $0.types.flatMap(\.edges) }
		for form in GraphFuzzerFillDraw.ReceivedForm.allCases {
			#expect(edges.contains { edge in
				guard case let .received(edgeForm, _, _, _, _) = edge else { return false }
				return edgeForm == form
			}, "\(form)")
		}
		let callerEdges = draws.flatMap { $0.types.filter { $0.module == .app }.flatMap(\.edges) }.filter(\.instantiatesCalledType)
		for form in GraphFuzzerFillDraw.InstantiatedForm.allCases {
			#expect(callerEdges.contains { edge in
				guard case let .instantiated(edgeForm, _, _, _) = edge else { return false }
				return edgeForm == form
			}, "caller \(form)")
		}
		// A hole is never held in an `Instantiator`, which builds only an `Instantiable` type.
		for form in GraphFuzzerFillDraw.InstantiatedForm.allCases where !form.isInstantiator {
			#expect(edges.contains { edge in
				guard case let .instantiated(edgeForm, _, _, isExistential) = edge else { return false }
				return isExistential && edgeForm == form
			}, "hole \(form)")
		}
		#expect(draws.contains { $0.drawsHole })
		#expect(draws.contains { !$0.drawsHole })
		#expect(draws.contains { $0.callerTypeNames.count >= 2 })
		#expect(draws.contains { $0.closesCycleThroughCalledType })
		#expect(draws.contains { $0.types.contains { type in type.name == "Impl" && type.edges.contains { $0.instantiatesCalledType } } })
		#expect(draws.contains { $0.mockedTypeNames.contains("Impl") })
		#expect(draws.contains { $0.types.contains { type in type.name == "Impl" && type.edges.contains { $0.label.hasPrefix("v") && !$0.isReceived } } })
		#expect(draws.contains { $0.callsPublicMockOnly })
		#expect(draws.contains { $0.types.contains { type in type.name == "Impl" && type.edges.contains { $0.label.hasPrefix("t") } } })
		#expect(draws.contains { $0.types.contains { $0.name == GraphFuzzerFillDraw.innerTypeName && $0.initializerIsInternal } })
		#expect(draws.contains { $0.mockedTypeNames.contains(GraphFuzzerFillDraw.rootTypeName) })
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func toolOutcome_acceptsAtLeastTheFloor_ofTheFirstTwoHundredSeeds() async throws {
		// About 132 of the 200 are accepted today: 37 of them public mocks whose app mocks build `H` only by calling its public
		// mock, 40 with an inner module, and 79 with a hole `Impl` fills. Each floor is about half of today's count.
		let acceptedSeeds = try await Self.acceptedSeeds(in: Array(0..<Self.floorSeedCount))
		let acceptedDraws = acceptedSeeds.map(GraphFuzzerFillDraw.draw(seed:))
		#expect(acceptedSeeds.count >= Self.acceptedSeedFloor, "\(acceptedSeeds.count) accepted")
		#expect(acceptedDraws.count { $0.callsPublicMockOnly } >= 18, "\(acceptedDraws.count { $0.callsPublicMockOnly }) call the public mock only")
		#expect(acceptedDraws.count { $0.drawsInnerModule } >= 20, "\(acceptedDraws.count { $0.drawsInnerModule }) with an inner module")
		#expect(acceptedDraws.count { $0.drawsHole } >= 39, "\(acceptedDraws.count { $0.drawsHole }) with a hole")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func results_failOnlyAsKnownIssues_forTheOracleBatch() async throws {
		// The first seeds the tool accepts, through every oracle.
		let acceptedSeeds = try await Array(Self.acceptedSeeds(in: Array(0..<Self.floorSeedCount)).prefix(Self.oracleBatchSize))
		let failures = try await Self.failures(ofSeeds: acceptedSeeds)
		Self.expectOnlyKnownIssues(failures, amongSeeds: acceptedSeeds)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func results_failNoOracle_whenFillBuildsLeafWhoseConfigurationIsMadeAfresh() async throws {
		// Seed 367: `T0`'s mock calls `H`'s public mock, whose hole `Impl` fills, and the fill builds `v1Builder`, a leaf the
		// app's types build too, in a body only the fill's tree writes, handing the leaf's function a configuration made
		// afresh; `H`'s public mock calls `G`'s, of the inner module, whose hole `QImpl` fills. With
		// the configuration stored as an optional closure made afresh as `(() -> V1)?()` rather than `nil`
		// (`configurationMadeAfresh(_:handedAsPlacesEntered:)` reverted), the generated mock does not compile.
		let draw = GraphFuzzerFillDraw.draw(seed: Self.fillOnlyLeafSeed)
		#expect(draw.callsPublicMockOnly && draw.drawsHole)
		let failures = try await Self.failures(ofSeeds: [Self.fillOnlyLeafSeed])
		#expect(failures.isEmpty, "\(failures.values.flatMap(\.self).map(\.details))")
	}

	@Test(.enabled(if: FillDrawLongRun.current != nil, "Set SAFEDI_FILL_DRAW_FROM and SAFEDI_FILL_DRAW_COUNT to run"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func longRun_findsNoUnknownFailures_whenEnabledByEnvironment() async throws {
		let configuration = try #require(FillDrawLongRun.current)
		var acceptedCount = 0
		var refusedCount = 0
		var failuresBySeed = [UInt64: [GraphFuzzerFailure]]()
		var start = configuration.from
		let end = configuration.from + configuration.count
		while start < end {
			let batch = Array(start..<min(end, start + Self.longRunBatchSize))
			start += UInt64(batch.count)
			let toolRuns = try await GraphFuzzerOracle.valuesInOrder(of: batch, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
				try await GraphFuzzerOracle.toolRuns(of: GraphFuzzerFillDraw.fixture(forSeed: seed))
			}
			let results = try await GraphFuzzerOracle.results(of: toolRuns)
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
						print("fill-draw failure \(failure.seed) \(failure.kind.rawValue): \(SafeDIToolGraphFuzzerSmallCrowdedDrawTests.causeLine(of: failure.details))")
					}
				}
			}
		}
		print("fill-draw seeds \(configuration.from)..<\(end): accepted \(acceptedCount), refused \(refusedCount), failing \(failuresBySeed.count)")
		Self.expectOnlyKnownIssues(failuresBySeed, amongSeeds: Array(configuration.from..<end))
	}

	// MARK: Known issues

	/// A failure a seed of the draw shows today: the kind of its first failure, and that failure's cause line
	/// (`SafeDIToolGraphFuzzerSmallCrowdedDrawTests.causeLine(of:)`).
	struct KnownIssue {
		let kind: GraphFuzzerFailure.Kind
		let causeLine: String
	}

	/// The seeds of the oracle batch whose graphs fail today, each with its first failure. A fix that clears one fails
	/// `results_failOnlyAsKnownIssues_forTheOracleBatch`, so the entry goes with the fix.
	static let knownIssues: [UInt64: KnownIssue] = [
		// Reversing the type names, or moving them across wrapper names, changes which fields a generated mock's configuration
		// has, as the small and crowded draw's seeds 12, 34, 47, 88 and 89 show it does under 2.4.5 too.
		0: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes which configuration fields its generated mock has, in S0_T0+SafeDIMock.swift."),
		14: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Reversing its type names changes which configuration fields its generated mock has, in S14_T1+SafeDIMock.swift."),
		23: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Reversing its type names changes which configuration fields its generated mock has, in S23_T0+SafeDIMock.swift."),
		44: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes which configuration fields its generated mock has, in S44_H+SafeDIMock.swift."),
		// A seam's initializer that only generated code calls takes the carrier of its hole of an existential type, which the
		// builder surface oracle reads as a generated type a person would name; 2.4.5 generates the same initializer.
		1: KnownIssue(kind: .builderSurfaceNamesGeneratedType, causeLine: "S1_G+SafeDI.swift: public S1_G.init(…) takes `s1_QBuilder: S1_G.__safeDI_S1_QCarrier<any S1_Q>`, which names the generated type `__safeDI_S1_QCarrier`"),
		21: KnownIssue(kind: .builderSurfaceNamesGeneratedType, causeLine: "S21_G+SafeDI.swift: public S21_G.init(…) takes `s21_QBuilder: S21_G.__safeDI_S21_QCarrier<any S21_Q>`, which names the generated type `__safeDI_S21_QCarrier`"),
		19: KnownIssue(kind: .builderSurfaceNamesGeneratedType, causeLine: "S19_H+SafeDI.swift: public S19_H.init(…) takes `s19_PBuilder: S19_H.__safeDI_S19_PCarrier<any S19_P>`, which names the generated type `__safeDI_S19_PCarrier`"),
		22: KnownIssue(kind: .builderSurfaceNamesGeneratedType, causeLine: "S22_H+SafeDI.swift: public S22_H.init(…) takes `s22_PBuilder: S22_H.__safeDI_S22_PCarrier<any S22_P>`, which names the generated type `__safeDI_S22_PCarrier`"),
		28: KnownIssue(kind: .builderSurfaceNamesGeneratedType, causeLine: "S28_H+SafeDI.swift: public S28_H.init(…) takes `s28_PSendableBuilder: S28_H.__safeDI_S28_PSendableCarrier<any S28_P>`, which names the generated type `__safeDI_S28_PSendableCarrier`"),
		34: KnownIssue(kind: .builderSurfaceNamesGeneratedType, causeLine: "S34_H+SafeDI.swift: public S34_H.init(…) takes `s34_PBuilder: S34_H.__safeDI_S34_PCarrier<any S34_P>`, which names the generated type `__safeDI_S34_PCarrier`"),
		39: KnownIssue(kind: .builderSurfaceNamesGeneratedType, causeLine: "S39_H+SafeDI.swift: public S39_H.init(…) takes `s39_PBuilder: S39_H.__safeDI_S39_PCarrier<any S39_P>`, which names the generated type `__safeDI_S39_PCarrier`"),
		45: KnownIssue(kind: .builderSurfaceNamesGeneratedType, causeLine: "S45_H+SafeDI.swift: public S45_H.init(…) takes `s45_PBuilder: S45_H.__safeDI_S45_PCarrier<any S45_P>`, which names the generated type `__safeDI_S45_PCarrier`"),
		// `H`'s public mock hands the scope of its hole's place `v1: V1?`, which a type of its tree receives only if available,
		// where the scope holds `v1` as `LazilyInstantiated<V1>?`, which another type receives; 2.4.5 writes the same call.
		5: KnownIssue(kind: .generatedCodeDoesNotCompile, causeLine: "S5_H+SafeDIMock.swift:254:119: error: cannot convert value of type 'S5_V1?' to expected argument type 'LazilyInstantiated<S5_V1>?'"),
	]

	// MARK: Private

	private static let fillOnlyLeafSeed: UInt64 = 367
	private static let floorSeedCount: UInt64 = 200
	private static let acceptedSeedFloor = 66
	private static let oracleBatchSize = 30
	private static let longRunBatchSize: UInt64 = 20

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func failures(ofSeeds seeds: [UInt64]) async throws -> [UInt64: [GraphFuzzerFailure]] {
		let toolRuns = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerOracle.toolRuns(of: GraphFuzzerFillDraw.fixture(forSeed: seed))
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
			let shown = failures.map { "\($0.kind): \(SafeDIToolGraphFuzzerSmallCrowdedDrawTests.causeLine(of: $0.details))" }
			if let knownIssue = knownIssues[seed] {
				let matches = failures.first.map { $0.kind == knownIssue.kind && SafeDIToolGraphFuzzerSmallCrowdedDrawTests.causeLine(of: $0.details) == knownIssue.causeLine } ?? false
				#expect(matches || !compileVerificationIsEnabled, "Seed \(seed) no longer fails as its known issue says; it shows \(shown)")
			} else {
				#expect(failures.isEmpty, "Seed \(seed) fails: \(shown)\n\(failures.map(\.details).joined(separator: "\n\n"))")
			}
		}
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func acceptedSeeds(in seeds: [UInt64]) async throws -> [UInt64] {
		let outcomes = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerOracle.toolOutcome(of: GraphFuzzerFillDraw.fixture(forSeed: seed))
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

/// The seeds `SafeDIToolGraphFuzzerFillDrawTests`' long run draws, read from `SAFEDI_FILL_DRAW_FROM` and
/// `SAFEDI_FILL_DRAW_COUNT`; `nil` when either is unset, so the long run does nothing.
struct FillDrawLongRun {
	let from: UInt64
	let count: UInt64

	static var current: FillDrawLongRun? {
		let environment = ProcessInfo.processInfo.environment
		guard let from = environment["SAFEDI_FILL_DRAW_FROM"].flatMap(UInt64.init), let count = environment["SAFEDI_FILL_DRAW_COUNT"].flatMap(UInt64.init) else { return nil }
		return FillDrawLongRun(from: from, count: count)
	}
}
