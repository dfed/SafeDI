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

/// The "small random" draw (`GraphFuzzerSmallRandomDraw`): a small graph beneath a public mock root whose types build one
/// another through instantiators, with one or two hole types, judged by `GraphFuzzerSmallRandomOracle`.
struct SafeDIToolGraphFuzzerSmallRandomDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerSmallRandomDraw.draw(seed: seed)
			let second = GraphFuzzerSmallRandomDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerSmallRandomDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerSmallRandomDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerSmallRandomDraw.draw(seed:))
		for typeCount in 3...5 {
			#expect(draws.contains { $0.types.count == typeCount }, "\(typeCount) types")
		}
		#expect(draws.allSatisfy { $0.types.last?.name == GraphFuzzerSmallRandomDraw.rootName })
		#expect(draws.allSatisfy { $0.types.allSatisfy { $0.edges.count <= 3 } })
		#expect(draws.allSatisfy { !$0.holeTypes.isEmpty })
		#expect(draws.allSatisfy { !$0.edges(of: GraphFuzzerSmallRandomDraw.rootName).contains { $0.form == .hole } })
		#expect(draws.contains { $0.holeTypes == ["Engine"] })
		#expect(draws.contains { $0.holeTypes.count == 2 })
		// An instantiator of `Two`, of the type itself, and a value of a later type.
		#expect(draws.contains { $0.types.contains { type in type.name != GraphFuzzerSmallRandomDraw.rootName && type.edges.contains { $0.type == GraphFuzzerSmallRandomDraw.rootName } } })
		#expect(draws.contains { $0.types.contains { type in type.edges.contains { $0.type == type.name } } })
		#expect(draws.contains { $0.types.contains { $0.edges.contains { $0.form == .value } } })
		#expect(draws.contains { $0.types.contains(where: \.edges.isEmpty) })
	}

	@Test
	func draw_drawsTheSpecOfEachPinnedFailure_forItsSeed() {
		for (seed, spec) in Self.pinnedSpecs {
			#expect(GraphFuzzerSmallRandomDraw.draw(seed: seed).spec == spec, "Seed \(seed)")
		}
	}

	@Test
	func modules_spellTheGraphAsSwift_forAPinnedSeed() {
		let modules = GraphFuzzerSmallRandomDraw.modules(of: GraphFuzzerSmallRandomDraw.draw(seed: Self.redeclaredBuilderSeed))
		#expect(modules.map(\.swiftFileContentByFilePath) == [["Graph.swift": Self.redeclaredBuilderSource]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerSmallRandomOracle.isAccepted(GraphFuzzerSmallRandomDraw.draw(seed: seed))
		}
		let acceptedCount = accepted.count(where: \.self)
		#expect(acceptedCount >= Self.acceptedSeedFloor, "\(acceptedCount) of \(seeds.count) accepted")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcome_failsOnlyAsKnownIssues_forTheOracleBatch() async throws {
		let seeds = Array(UInt64(0)..<Self.oracleBatchSize) + Self.pinnedSpecs.map(\.seed)
		let outcomes = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerSmallRandomOracle.outcome(of: GraphFuzzerSmallRandomDraw.draw(seed: seed))
		}
		Self.expectOnlyKnownIssues(Dictionary(uniqueKeysWithValues: zip(seeds, outcomes)))
	}

	@Test(.enabled(if: SmallRandomLongRun.current != nil, "Set SAFEDI_SMALL_RANDOM_FROM and SAFEDI_SMALL_RANDOM_COUNT to run"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func longRun_findsNoUnknownFailures_whenEnabledByEnvironment() async throws {
		let configuration = try #require(SmallRandomLongRun.current)
		let seeds = Array(configuration.from..<(configuration.from + configuration.count))
		let outcomes = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerSmallRandomOracle.outcome(of: GraphFuzzerSmallRandomDraw.draw(seed: seed))
		}
		for (seed, outcome) in zip(seeds, outcomes) where outcome != .passed {
			print("small-random seed \(seed): \(outcome)\n\(GraphFuzzerSmallRandomDraw.draw(seed: seed).spec)")
		}
		print("small-random seeds \(configuration.from)..<\(configuration.from + configuration.count): accepted \(outcomes.count(where: \.isAccepted)), passed \(outcomes.count { $0 == .passed })")
		Self.expectOnlyKnownIssues(Dictionary(uniqueKeysWithValues: zip(seeds, outcomes)))
	}

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome. A fix that clears one fails
	/// `outcome_failsOnlyAsKnownIssues_forTheOracleBatch` where the batch holds it, so the entry goes with the fix.
	static let knownIssues: [UInt64: GraphFuzzerSmallRandomOracle.Outcome] = [
		// `Two`'s mock declares one builder function of the hole twice, in a cycle of instantiators through a type that
		// holds the hole (44364 draws rand seed 357's graph); 2.4.5 compiles both graphs.
		26: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:258:17: error: invalid redeclaration of '__safeDI_engineBuilder_c_make'"),
		138: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:244:17: error: invalid redeclaration of '__safeDI_engineBuilder_b_make'"),
		149: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:259:17: error: invalid redeclaration of '__safeDI_engineBuilder_b_make'"),
		163: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:232:17: error: invalid redeclaration of '__safeDI_engineBuilder_a_make'"),
		191: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:252:17: error: invalid redeclaration of '__safeDI_engineBuilder_b_make'"),
		44_364: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:228:17: error: invalid redeclaration of '__safeDI_engineBuilder_two_make'"),
		// `Two`'s mock passes an argument to a builder function of the hole that takes none, where `A` holds the hole and
		// builds `B`, which builds `A` again; 2.4.5 compiles the graph.
		152_928: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:243:74: error: argument passed to call that takes no arguments"),
		// Node records cannot lay `Two`'s mock out, where 2.4.5 generates it: 13728 draws rand seed 1496's graph (a variant
		// reads a label it takes no parameter of), 44216 rand seed 877's (a statement is not spelled); the refusals of
		// the first 200 seeds are not told apart by step.
		3: notLaidOut(atLine: 49),
		18: notLaidOut(atLine: 47),
		19: notLaidOut(atLine: 31),
		34: notLaidOut(atLine: 53),
		43: notLaidOut(atLine: 44),
		49: notLaidOut(atLine: 40),
		51: notLaidOut(atLine: 49),
		76: notLaidOut(atLine: 40),
		79: notLaidOut(atLine: 33),
		83: notLaidOut(atLine: 44),
		92: notLaidOut(atLine: 27),
		111: notLaidOut(atLine: 49),
		129: notLaidOut(atLine: 49),
		153: notLaidOut(atLine: 44),
		179: notLaidOut(atLine: 29),
		181: notLaidOut(atLine: 45),
		185: notLaidOut(atLine: 53),
		187: notLaidOut(atLine: 46),
		195: notLaidOut(atLine: 29),
		13_728: notLaidOut(atLine: 27),
		44_216: notLaidOut(atLine: 27),
	]

	/// The refusal of `Two`'s mock, declared at `line` of `Graph.swift`, as node records cannot lay it out.
	private static func notLaidOut(atLine line: Int) -> GraphFuzzerSmallRandomOracle.Outcome {
		.rejected(causeLine: "Graph.swift:\(line):1: error: SafeDI cannot yet generate code for `Two`: mock built after records refused (notLaidOut). Please file an issue with this graph.")
	}

	// MARK: Private

	private static let floorSeedCount: UInt64 = 200
	/// 80% of the 200 2.4.5 accepts, every one of them; the tool accepts 181 today.
	private static let acceptedSeedFloor = 160
	private static let oracleBatchSize: UInt64 = 16

	/// The seeds the oracle batch runs beside its first seeds, one for each way the line fails today, with the graph each
	/// draws.
	private static let pinnedSpecs: [(seed: UInt64, spec: String)] = [
		(26, "A: c=I:C, b=I:B\nB: c=I:C, a=I:A\nC: engine=H:Engine, b=I:B, a=I:A\nroot Two: b=I:B, c=I:C"),
		(13_728, "A: b=I:B, two=I:Two\nB: engine=H:Engine\nroot Two: a=I:A, b=I:B, two=I:Two"),
		(44_216, "A: b=I:B, engine=H:Engine\nB: two=I:Two\nroot Two: a=I:A, b=I:B"),
		(44_364, "A: b=I:B, engine=H:Engine\nB: two=I:Two\nroot Two: two=I:Two, b=I:B, a=I:A"),
		(152_928, "A: engine=H:Engine, b=I:B\nB: a=I:A\nroot Two: b=I:B, a=I:A, two=I:Two"),
	]

	/// The seed that draws rand seed 357's graph, whose mock declares one builder function twice.
	private static let redeclaredBuilderSeed: UInt64 = 44_364
	private static let redeclaredBuilderSource = """
	import SafeDI

	public final class Engine {
	    public init() {}
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(b: Instantiator<B>, engine: Engine) {
	        self.b = b
	        self.engine = engine
	    }

	    @Instantiated let b: Instantiator<B>
	    @Instantiated let engine: Engine
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(two: Instantiator<Two>) {
	        self.two = two
	    }

	    @Instantiated let two: Instantiator<Two>
	}

	@Instantiable(generateMock: .public)
	public final class Two: Instantiable {
	    public init(two: Instantiator<Two>, b: Instantiator<B>, a: Instantiator<A>) {
	        self.two = two
	        self.b = b
	        self.a = a
	    }

	    @Instantiated let two: Instantiator<Two>
	    @Instantiated let b: Instantiator<B>
	    @Instantiated let a: Instantiator<A>
	}

	"""

	/// Records an issue for every seed whose outcome is not its known issue, and for every known issue among the seeds
	/// that no longer fails. A known failure is expected only while compiles are checked.
	private static func expectOnlyKnownIssues(_ outcomes: [UInt64: GraphFuzzerSmallRandomOracle.Outcome]) {
		for (seed, outcome) in outcomes.sorted(by: { $0.key < $1.key }) {
			if let knownIssue = knownIssues[seed] {
				#expect(outcome == knownIssue || !compileVerificationIsEnabled, "Seed \(seed) no longer fails as its known issue says; it shows \(outcome)")
			} else {
				#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
			}
		}
	}
}

/// The seeds `SafeDIToolGraphFuzzerSmallRandomDrawTests`' long run draws, read from `SAFEDI_SMALL_RANDOM_FROM` and
/// `SAFEDI_SMALL_RANDOM_COUNT`.
struct SmallRandomLongRun {
	let from: UInt64
	let count: UInt64

	static var current: SmallRandomLongRun? {
		let environment = ProcessInfo.processInfo.environment
		guard let from = environment["SAFEDI_SMALL_RANDOM_FROM"].flatMap(UInt64.init), let count = environment["SAFEDI_SMALL_RANDOM_COUNT"].flatMap(UInt64.init) else { return nil }
		return SmallRandomLongRun(from: from, count: count)
	}
}
