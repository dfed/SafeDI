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

/// The "hole on two cycles" draw (`GraphFuzzerHoleOnTwoCyclesDraw`): a public mock's hole built on two cycles through one
/// type, judged by `GraphFuzzerHoleOnTwoCyclesOracle`.
struct SafeDIToolGraphFuzzerHoleOnTwoCyclesDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerHoleOnTwoCyclesDraw.draw(seed: seed)
			let second = GraphFuzzerHoleOnTwoCyclesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerHoleOnTwoCyclesDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerHoleOnTwoCyclesDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerHoleOnTwoCyclesDraw.draw(seed:))
		// The family of the C-75 fixture `holeBuiltOnTwoCyclesThroughOneType`: cycle A closed on `Entry` by a
		// `SendableInstantiator`, cycle B closed on it by an `Instantiator`, and a member of cycle B holding `Host`.
		#expect(draws.contains { $0.sharedType == "Entry" && $0.closesCycleASendably && !$0.cycleB.isEmpty && !$0.closesCycleBSendably && $0.hostHolders.contains { $0.hasPrefix("CycleB") } })
		for cycleALength in 1...2 {
			#expect(draws.contains { $0.cycleA.count == cycleALength }, "cycle A of \(cycleALength)")
		}
		for cycleBLength in 0...2 {
			#expect(draws.contains { $0.cycleB.count == cycleBLength }, "cycle B of \(cycleBLength)")
		}
		for sharedType in ["Entry", "CycleA1", "CycleA2"] {
			#expect(draws.contains { $0.sharedType == sharedType && !$0.cycleB.isEmpty }, "cycles sharing \(sharedType)")
		}
		for closesCycleASendably in [false, true] {
			for closesCycleBSendably in [false, true] {
				#expect(draws.contains { !$0.cycleB.isEmpty && $0.closesCycleASendably == closesCycleASendably && $0.closesCycleBSendably == closesCycleBSendably }, "closers \(closesCycleASendably) \(closesCycleBSendably)")
			}
		}
		// The hole's place: at the root beside a cycle's, inside each cycle, and inside both.
		#expect(draws.contains { $0.hostHolders.contains("Root") })
		#expect(draws.contains { !$0.hostHolders.contains("Root") })
		#expect(draws.contains { $0.hostHolders.contains { $0.hasPrefix("CycleA") } && !$0.hostHolders.contains { $0.hasPrefix("CycleB") } })
		#expect(draws.contains { !$0.hostHolders.contains { $0.hasPrefix("CycleA") } && $0.hostHolders.contains { $0.hasPrefix("CycleB") } })
		#expect(draws.contains { $0.hostHolders.contains { $0.hasPrefix("CycleA") } && $0.hostHolders.contains { $0.hasPrefix("CycleB") } })
		for families in [[GraphFuzzerHoleOnTwoCyclesDraw.Family.plain], [.sendable], [.plain, .sendable]] {
			#expect(draws.contains { $0.builderFamilies == families }, "builders \(families)")
		}
		#expect(draws.contains { $0.fillsHoleInConsumer })
		#expect(draws.contains { !$0.fillsHoleInConsumer })
	}

	@Test
	func draw_drawsTheFixtureOfTheHoleBuiltOnTwoCyclesThroughOneType_forItsSeed() {
		// The fixture's exact shape, which the oracle batch judges too.
		#expect(GraphFuzzerHoleOnTwoCyclesDraw.draw(seed: Self.holeBuiltOnTwoCyclesThroughOneTypeSeed).isHoleBuiltOnTwoCyclesThroughOneType)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerHoleOnTwoCyclesOracle.isAccepted(GraphFuzzerHoleOnTwoCyclesDraw.draw(seed: seed))
		}
		let acceptedCount = accepted.count(where: \.self)
		#expect(acceptedCount >= Self.acceptedSeedFloor, "\(acceptedCount) of \(seeds.count) accepted")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcome_failsOnlyAsKnownIssues_forTheOracleBatch() async throws {
		let seeds = Self.oracleBatchSeeds
		let outcomes = try await GraphFuzzerHoleOnTwoCyclesOracle.outcomes(of: seeds.map(GraphFuzzerHoleOnTwoCyclesDraw.draw(seed:)))
		Self.expectOnlyKnownIssues(Dictionary(uniqueKeysWithValues: zip(seeds, outcomes)))
	}

	@Test(.enabled(if: HoleOnTwoCyclesLongRun.isRequested, "Set SAFEDI_HOLE_ON_TWO_CYCLES_FROM and SAFEDI_HOLE_ON_TWO_CYCLES_COUNT to run"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func longRun_findsNoUnknownFailures_whenEnabledByEnvironment() async throws {
		let configuration = try HoleOnTwoCyclesLongRun.requested()
		let seeds = configuration.seeds
		let outcomes = try await GraphFuzzerHoleOnTwoCyclesOracle.outcomes(of: seeds.map(GraphFuzzerHoleOnTwoCyclesDraw.draw(seed:)))
		for (seed, outcome) in zip(seeds, outcomes) where outcome != Self.expectedOutcome(ofSeed: seed) {
			print("hole-on-two-cycles seed \(seed): \(outcome)\n\(GraphFuzzerHoleOnTwoCyclesDraw.draw(seed: seed))")
		}
		print("hole-on-two-cycles seeds \(configuration.from)..<\(configuration.from + configuration.count): accepted \(outcomes.count(where: \.isAccepted)), passed \(outcomes.count { $0 == .passed })")
		Self.expectOnlyKnownIssues(Dictionary(uniqueKeysWithValues: zip(seeds, outcomes)))
	}

	@Test
	func longRunRequested_throwsNoSeeds_whenTheSeedCountIsZero() {
		#expect(throws: HoleOnTwoCyclesLongRun.ConfigurationError.noSeeds) {
			try HoleOnTwoCyclesLongRun.requested(environment: ["SAFEDI_HOLE_ON_TWO_CYCLES_FROM": "0", "SAFEDI_HOLE_ON_TWO_CYCLES_COUNT": "0"])
		}
	}

	@Test
	func longRunRequested_throwsUnreadable_whenAVariableIsMissingOrNotACount() {
		#expect(throws: HoleOnTwoCyclesLongRun.ConfigurationError.unreadable) {
			try HoleOnTwoCyclesLongRun.requested(environment: ["SAFEDI_HOLE_ON_TWO_CYCLES_FROM": "0", "SAFEDI_HOLE_ON_TWO_CYCLES_COUNT": "many"])
		}
		#expect(throws: HoleOnTwoCyclesLongRun.ConfigurationError.unreadable) {
			try HoleOnTwoCyclesLongRun.requested(environment: ["SAFEDI_HOLE_ON_TWO_CYCLES_COUNT": "10"])
		}
	}

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome: every one below 200, the seeds the long run last checked.
	/// A fix that clears one, or a change in how it fails, fails the long run over them, and the entry goes with the fix.
	/// The oracle batch runs only a few (`oracleBatchSeeds`), so a stale entry outside it fails the long run alone.
	static let knownIssues: [UInt64: GraphFuzzerHoleOnTwoCyclesOracle.Outcome] = [
		// Cycle B closes on `Entry` through a `SendableInstantiator` and cycle A through an `Instantiator`, and `Root` and
		// cycle A's member hold `Host`: `Root`'s mock reads a `@Sendable` builder of the hole that is not in scope.
		6: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:321:83: error: cannot find '__safeDI_h6_HoleProtocolSendableBuilder_cycleB1Builder_Sendable' in scope"),
		// Both cycles close on `Entry` through a `SendableInstantiator`, and cycle A's member holds `Host`: `Root`'s mock
		// reads a `@Sendable` builder of the hole that is not in scope. Seed 6 and these are open, tracked with the C-75
		// sendable hole builder cause.
		28: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:309:75: error: cannot find '__safeDI_h28_HoleProtocolSendableBuilder_entryBuilder' in scope"),
		85: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:309:75: error: cannot find '__safeDI_h85_HoleProtocolSendableBuilder_entryBuilder' in scope"),
		162: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:309:76: error: cannot find '__safeDI_h162_HoleProtocolSendableBuilder_entryBuilder' in scope"),
		183: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:309:76: error: cannot find '__safeDI_h183_HoleProtocolSendableBuilder_entryBuilder' in scope"),
		192: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:309:76: error: cannot find '__safeDI_h192_HoleProtocolSendableBuilder_entryBuilder' in scope"),
		// Two cycles through `Entry` whose places of the hole, held by a member of either cycle, the node records cannot lay
		// out: SafeDI refuses `Root`'s mock. Open, tracked with the C-75 notLaidOut cause.
		3: notLaidOut(3),
		4: notLaidOut(4),
		5: notLaidOut(5),
		13: notLaidOut(13),
		19: notLaidOut(19),
		25: notLaidOut(25),
		30: notLaidOut(30),
		32: notLaidOut(32),
		33: notLaidOut(33),
		44: notLaidOut(44),
		51: notLaidOut(51),
		55: notLaidOut(55),
		60: notLaidOut(60),
		66: notLaidOut(66),
		68: notLaidOut(68),
		70: notLaidOut(70),
		72: notLaidOut(72),
		86: notLaidOut(86),
		95: notLaidOut(95),
		103: notLaidOut(103),
		104: notLaidOut(104),
		105: notLaidOut(105),
		107: notLaidOut(107),
		117: notLaidOut(117),
		121: notLaidOut(121),
		122: notLaidOut(122),
		126: notLaidOut(126),
		140: notLaidOut(140),
		142: notLaidOut(142),
		143: notLaidOut(143),
		145: notLaidOut(145),
		147: notLaidOut(147),
		153: notLaidOut(153),
		154: notLaidOut(154),
		157: notLaidOut(157),
		159: notLaidOut(159),
		165: notLaidOut(165),
		170: notLaidOut(170),
		173: notLaidOut(173),
		178: notLaidOut(178),
		181: notLaidOut(181),
		195: notLaidOut(195),
	]

	/// The refusal of `seed`'s `Root` mock that node records cannot lay out.
	private static func notLaidOut(_ seed: UInt64) -> GraphFuzzerHoleOnTwoCyclesOracle.Outcome {
		.rejected(causeLine: "Root.swift:4:1: error: SafeDI cannot yet generate code for `\(GraphFuzzerHoleOnTwoCyclesDraw.draw(seed: seed).prefix)Root`: mock built after records refused (notLaidOut). Please file an issue with this graph.")
	}

	// MARK: Private

	private static let floorSeedCount: UInt64 = 200
	/// The first seed that draws the C-75 fixture `holeBuiltOnTwoCyclesThroughOneType` exactly.
	private static let holeBuiltOnTwoCyclesThroughOneTypeSeed: UInt64 = 323
	/// Half of the 158 of the 200 the tool accepts today.
	private static let acceptedSeedFloor = 79
	/// The seeds the oracle batch judges: the first 16, the fixture's seed, and a seed of each way a known issue fails –
	/// 3, refused as not laid out, 6, whose mock reads cycle B's `@Sendable` builder of the hole, and 28, whose mock reads
	/// `Entry`'s – so that each kind of outcome is judged exactly in every run. The other known issues run in the long run.
	private static let oracleBatchSeeds = Set(Array(UInt64(0)..<16) + [3, 6, 28, holeBuiltOnTwoCyclesThroughOneTypeSeed]).sorted()

	/// The outcome `seed` is due in this run: its known issue, or `passed`, as a run without compiles can see it.
	private static func expectedOutcome(ofSeed seed: UInt64) -> GraphFuzzerHoleOnTwoCyclesOracle.Outcome {
		let outcome = knownIssues[seed] ?? .passed
		return compileVerificationIsEnabled ? outcome : outcome.withoutCompiling
	}

	/// Records an issue for every seed whose outcome is not exactly the one it is due: a seed outside the known issues
	/// that fails, and a known issue that no longer fails, or fails otherwise than its entry says.
	private static func expectOnlyKnownIssues(_ outcomes: [UInt64: GraphFuzzerHoleOnTwoCyclesOracle.Outcome]) {
		for (seed, outcome) in outcomes.sorted(by: { $0.key < $1.key }) {
			let expectedOutcome = expectedOutcome(ofSeed: seed)
			if knownIssues[seed] == nil {
				#expect(outcome == expectedOutcome, "Seed \(seed) fails: \(outcome)")
			} else {
				#expect(outcome == expectedOutcome, "Seed \(seed) no longer fails as its known issue says (\(expectedOutcome)); it shows \(outcome)")
			}
		}
	}
}

/// The seeds `SafeDIToolGraphFuzzerHoleOnTwoCyclesDrawTests`' long run draws, read from `SAFEDI_HOLE_ON_TWO_CYCLES_FROM` and
/// `SAFEDI_HOLE_ON_TWO_CYCLES_COUNT`. Setting either requests the run, which fails unless both are counts and it draws at
/// least one seed, so that a mistyped request never passes having judged nothing.
struct HoleOnTwoCyclesLongRun {
	enum ConfigurationError: Error, Equatable {
		/// A variable is unset, or is not a count.
		case unreadable
		/// `SAFEDI_HOLE_ON_TWO_CYCLES_COUNT` is zero.
		case noSeeds
	}

	let from: UInt64
	let count: UInt64

	var seeds: [UInt64] {
		Array(from..<(from + count))
	}

	/// Whether the environment requests the long run.
	static var isRequested: Bool {
		let environment = ProcessInfo.processInfo.environment
		return environment[fromVariable] != nil || environment[countVariable] != nil
	}

	/// The long run `environment` requests.
	static func requested(environment: [String: String] = ProcessInfo.processInfo.environment) throws(ConfigurationError) -> HoleOnTwoCyclesLongRun {
		guard let from = environment[fromVariable].flatMap(UInt64.init), let count = environment[countVariable].flatMap(UInt64.init) else {
			throw .unreadable
		}
		guard count > 0 else {
			throw .noSeeds
		}
		return HoleOnTwoCyclesLongRun(from: from, count: count)
	}

	private static let fromVariable = "SAFEDI_HOLE_ON_TWO_CYCLES_FROM"
	private static let countVariable = "SAFEDI_HOLE_ON_TWO_CYCLES_COUNT"
}
