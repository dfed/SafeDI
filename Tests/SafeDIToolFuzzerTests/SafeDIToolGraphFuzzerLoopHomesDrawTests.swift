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

/// The "homes of a loop" draw (`GraphFuzzerLoopHomesDraw`): a root that builds one to three homes of a loop of builders,
/// judged by the oracles that read a graph through itself. A mock root that built a home of a loop of `@Sendable`
/// builders more than once laid the closer that calls the next member's function out before the loop's struct was bound,
/// where the home's first place that reads the struct came after the closer, so the closer passed `nil` for the struct
/// and the mock did not compile (`mock_bindsLoopStructBeforeTheCloserReadingIt_whenRootBuildsTwoHomesOfSendableLoop`).
///
/// The oracle batch runs every oracle of `GraphFuzzerOracle.results(of:)` that reads the graph it is handed, and the
/// laid-out mocks' values against their walks' for chosen seeds. It does not run the base corpus's value oracle, whose
/// comparator compiles the corpus graph its seed draws (`GraphFuzzerValueOraclePlan`'s `storingFixture`), which is
/// another graph than this draw's.
struct SafeDIToolGraphFuzzerLoopHomesDrawTests {
	@Test
	func fixture_isTheSameFixture_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			#expect(GraphFuzzerLoopHomesDraw.fixture(forSeed: seed) == GraphFuzzerLoopHomesDraw.fixture(forSeed: seed), "Seed \(seed)")
		}
	}

	@Test
	func fixture_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopHomesDraw.draw(seed:))
		for homeCount in 1...3 {
			#expect(draws.contains { $0.homeCount == homeCount }, "\(homeCount) homes")
		}
		for loopLength in 2...4 {
			#expect(draws.contains { $0.loopLength == loopLength }, "loop of \(loopLength)")
		}
		for rootMode in GraphFuzzerLoopHomesDraw.RootMode.allCases {
			#expect(draws.contains { $0.rootMode == rootMode }, "\(rootMode)")
		}
		#expect(draws.contains { $0.isSendable })
		#expect(draws.contains { !$0.isSendable })
		// The closer comes before the home's first place that reads the loop's struct, and after it.
		#expect(draws.contains { $0.homeProperties.firstIndex(of: .closer) ?? 0 < $0.homeProperties.firstIndex(of: .reader) ?? 0 })
		#expect(draws.contains { $0.homeProperties.firstIndex(of: .closer) ?? 0 > $0.homeProperties.firstIndex(of: .reader) ?? 0 })
		#expect(draws.contains { $0.homeProperties.contains(.leaf) })
		#expect(draws.contains { !$0.homeProperties.contains(.leaf) })
		#expect(draws.contains { $0.optionalReceiver == .badge })
		#expect(draws.contains { $0.optionalReceiver != .badge })
		for memberIndex in 0..<4 {
			#expect(draws.contains { $0.optionallyReceivedMemberIndex == memberIndex }, "only-if-available receive of member \(memberIndex)")
		}
		#expect(draws.contains { $0.badgeReceiverIndex > 1 })
		#expect(draws.contains { $0.mockedTypeNames.count == $0.loopTypeNames.count + 2 })
		#expect(draws.contains { $0.mockedTypeNames.isEmpty })
		// The shape of the graphs the fix was written for: a mock root that builds two homes of a `@Sendable` loop whose
		// closer comes before the first place that reads its struct.
		#expect(draws.contains { $0.rootMode != .production && $0.homeCount >= 2 && $0.isSendable && $0.closesBeforeFirstRead })
	}

	@Test
	func fixture_spellsTheGraphTheFixWasWrittenFor_whenDrawnWithItsShape() {
		// The fix's graph is a member of the draw's space: App builds two Hubs, Hub -> Panel -> Hub, Panel receives Badge's
		// builder, and Badge receives Panel's only if available.
		let draw = GraphFuzzerLoopHomesDraw.Draw(
			seed: 0,
			homeLabels: ["extra", "hubBuilder"],
			loopLength: 2,
			isSendable: true,
			rootMode: .mock,
			homeProperties: [.leaf, .closer, .reader],
			badgeReceiverIndex: 1,
			optionalReceiver: .badge,
			optionallyReceivedMemberIndex: 1,
			mockedTypeNames: ["Hub", "Panel", "Badge", "Gadget"],
		)
		let source = GraphFuzzerLoopHomesDraw.render(draw).swiftFileContent.joined().replacingOccurrences(of: "S0_", with: "")
		#expect(source == """
		@Instantiable(generateMock: true)
		public final class Hub: Instantiable, Sendable {
			public init(gadgetBuilder: SendableInstantiator<Gadget>, panelBuilder: SendableInstantiator<Panel>, badgeBuilder: SendableInstantiator<Badge>) { self.gadgetBuilder = gadgetBuilder; self.panelBuilder = panelBuilder; self.badgeBuilder = badgeBuilder }
			@Instantiated let gadgetBuilder: SendableInstantiator<Gadget>
			@Instantiated let panelBuilder: SendableInstantiator<Panel>
			@Instantiated let badgeBuilder: SendableInstantiator<Badge>
		}
		@Instantiable(generateMock: true)
		public final class Panel: Instantiable, Sendable {
			public init(hubBuilder: SendableInstantiator<Hub>, badgeBuilder: SendableInstantiator<Badge>) { self.hubBuilder = hubBuilder; self.badgeBuilder = badgeBuilder }
			@Instantiated let hubBuilder: SendableInstantiator<Hub>
			@Received let badgeBuilder: SendableInstantiator<Badge>
		}
		@Instantiable(generateMock: true)
		public final class Badge: Instantiable, Sendable {
			public init(panelBuilder: SendableInstantiator<Panel>?) { self.panelBuilder = panelBuilder }
			@Received(onlyIfAvailable: true) let panelBuilder: SendableInstantiator<Panel>?
		}
		@Instantiable(generateMock: true)
		public final class Gadget: Instantiable, Sendable {
			public init() {  }
		}
		@Instantiable(generateMock: true)
		public final class App: Instantiable, Sendable {
			public init(extra: SendableInstantiator<Hub>, hubBuilder: SendableInstantiator<Hub>) { self.extra = extra; self.hubBuilder = hubBuilder }
			@Instantiated let extra: SendableInstantiator<Hub>
			@Instantiated let hubBuilder: SendableInstantiator<Hub>
		}

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func toolOutcome_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let acceptedSeeds = try await Self.acceptedSeeds(in: Array(0..<Self.floorSeedCount))
		#expect(acceptedSeeds.count >= Self.acceptedSeedFloor, "\(acceptedSeeds.count) accepted")
		// The fix's shape among them, so the floor counts graphs that reach the fixed path.
		let fixedShapeSeeds = acceptedSeeds.filter { seed in
			let draw = GraphFuzzerLoopHomesDraw.draw(seed: seed)
			return draw.rootMode != .production && draw.homeCount >= 2 && draw.isSendable && draw.closesBeforeFirstRead
		}
		#expect(fixedShapeSeeds.count >= Self.acceptedFixedShapeSeedFloor, "\(fixedShapeSeeds.count) accepted of the fix's shape")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func results_failOnlyAsKnownIssues_forTheOracleBatch() async throws {
		// The first seeds the tool accepts, through every oracle that reads the graph it is handed.
		let acceptedSeeds = try await Array(Self.acceptedSeeds(in: Array(0..<Self.oracleBatchCandidateCount)).prefix(Self.oracleBatchSize))
		#expect(acceptedSeeds.count == Self.oracleBatchSize)
		let failures = try await Self.failures(ofSeeds: acceptedSeeds)
		Self.expectOnlyKnownIssues(failures, amongSeeds: acceptedSeeds)
	}

	@Test(arguments: rollSeeds)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_compilesAndBuildsTheWalksValues_whenRootBuildsTwoHomesOfSendableLoopWhoseCloserPrecedesItsFirstRead(seed: UInt64) async throws {
		// With the closer laid out before the struct's binding (the fix in `NodeRecords.placeCloser` reverted), each of these
		// mocks passes `nil` for the struct and does not compile: "'nil' is not compatible with expected argument type
		// '__safeDI_S34_Hub_LoopOverrides'" for seed 34.
		let draw = GraphFuzzerLoopHomesDraw.draw(seed: seed)
		#expect(draw.rootMode != .production && draw.homeCount >= 2 && draw.isSendable && draw.closesBeforeFirstRead)
		let fixture = GraphFuzzerLoopHomesDraw.fixture(forSeed: seed)
		var files = [String: String]()
		for content in fixture.swiftFileContent {
			files[GraphFuzzerLoopHomesDraw.fileName(of: content)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let reports = try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(
			fixtureFiles: files,
			probes: [DifferentialValueProbe("S\(seed)_\(GraphFuzzerLoopHomesDraw.rootTypeName).mock()")],
			filesToDelete: &filesToDelete,
		)
		let rootReports = reports.filter { $0.root.hasSuffix("_\(GraphFuzzerLoopHomesDraw.rootTypeName)") }
		#expect(rootReports.count == 1)
		#expect(rootReports.allSatisfy { $0.isLaidOutFromNodeRecords }, "\(rootReports.map(\.everyRefusal))")
	}

	@Test(.enabled(if: LoopHomesLongRun.current != nil, "Set SAFEDI_LOOP_HOMES_FROM and SAFEDI_LOOP_HOMES_COUNT to run"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func longRun_findsNoUnknownFailures_whenEnabledByEnvironment() async throws {
		let configuration = try #require(LoopHomesLongRun.current)
		let seeds = Array(configuration.from..<(configuration.from + configuration.count))
		let acceptedSeeds = try await Self.acceptedSeeds(in: seeds)
		let failures = try await Self.failures(ofSeeds: acceptedSeeds)
		for seed in acceptedSeeds {
			for failure in failures[seed] ?? [] {
				print("loop-homes failure \(seed) \(failure.kind.rawValue): \(Self.causeLine(of: failure.details))")
			}
		}
		print("loop-homes seeds \(configuration.from)..<\(configuration.from + configuration.count): accepted \(acceptedSeeds.count), refused \(seeds.count - acceptedSeeds.count), failing \(failures.count)")
		Self.expectOnlyKnownIssues(failures, amongSeeds: acceptedSeeds)
	}

	// MARK: Known issues

	/// A failure a seed of the draw shows today: the kind of its first failure, and that failure's cause line
	/// (`causeLine(of:)`).
	struct KnownIssue {
		let kind: GraphFuzzerFailure.Kind
		let causeLine: String
	}

	/// The seeds of the first 120 whose graphs fail today, each with its first failure, which a long run of seeds 0..<120
	/// shows. A fix that clears one fails the test that runs it, so the entry goes with the fix.
	static let knownIssues: [UInt64: KnownIssue] = [
		// A mock root that declares `hubBuilder`, the label `Panel` declares too, before its other home builds the second home
		// through the first one's functions, whose closer calls `Panel`'s `_received` function and passes `nil` for the loop's
		// struct, which is bound after it. 2.4.5 generates code that compiles. The fix in `placeCloser` covers the plain closer
		// only (the `_received` path is left for its own fix).
		33: KnownIssue(kind: .generatedCodeDoesNotCompile, causeLine: "S33_App+SafeDIMock.swift:172:177: error: 'nil' is not compatible with expected argument type '__safeDI_S33_Hub_LoopOverrides'"),
		90: KnownIssue(kind: .generatedCodeDoesNotCompile, causeLine: "S90_App+SafeDIMock.swift:172:177: error: 'nil' is not compatible with expected argument type '__safeDI_S90_Hub_LoopOverrides'"),
		101: KnownIssue(kind: .generatedCodeDoesNotCompile, causeLine: "S101_App+SafeDIMock.swift:172:178: error: 'nil' is not compatible with expected argument type '__safeDI_S101_Hub_LoopOverrides'"),
		// Moving the type names across wrapper names changes which fields a generated mock's configuration has.
		0: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes which configuration fields its generated mock has, in S0_App+SafeDIMock.swift."),
		27: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes which configuration fields its generated mock has, in S27_App+SafeDIMock.swift."),
		34: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes which configuration fields its generated mock has, in S34_App+SafeDIMock.swift."),
		36: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes which configuration fields its generated mock has, in S36_Hub+SafeDIMock.swift."),
		47: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes which configuration fields its generated mock has, in S47_Hub+SafeDIMock.swift."),
		49: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes which configuration fields its generated mock has, in S49_App+SafeDIMock.swift."),
		59: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes which configuration fields its generated mock has, in S59_Hub+SafeDIMock.swift."),
		64: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes which configuration fields its generated mock has, in S64_App+SafeDIMock.swift."),
		86: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes which configuration fields its generated mock has, in S86_App+SafeDIMock.swift."),
		// Moving the type names across wrapper names changes a generated mock's code.
		7: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes its generated mock code, in S7_App+SafeDIMock.swift."),
		8: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes its generated mock code, in S8_Panel+SafeDIMock.swift."),
		20: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes its generated mock code, in S20_App+SafeDIMock.swift."),
		22: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes its generated mock code, in S22_Panel+SafeDIMock.swift."),
		28: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes its generated mock code, in S28_App+SafeDIMock.swift."),
		41: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes its generated mock code, in S41_App+SafeDIMock.swift."),
		63: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes its generated mock code, in S63_Tile+SafeDIMock.swift."),
		74: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes its generated mock code, in S74_Shelf+SafeDIMock.swift."),
		77: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes its generated mock code, in S77_Hub+SafeDIMock.swift."),
		82: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes its generated mock code, in S82_App+SafeDIMock.swift."),
		87: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes its generated mock code, in S87_App+SafeDIMock.swift."),
		88: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes its generated mock code, in S88_App+SafeDIMock.swift."),
		92: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes its generated mock code, in S92_App+SafeDIMock.swift."),
		108: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes its generated mock code, in S108_Hub+SafeDIMock.swift."),
		110: KnownIssue(kind: .renamedGraphDiffers, causeLine: "Moving its type names across wrapper names changes its generated mock code, in S110_App+SafeDIMock.swift."),
	]

	/// Mock roots that build two or three homes of a `@Sendable` loop whose closer comes before the first place that reads
	/// its struct, each of whose generated code does not compile with the fix in `placeCloser` reverted.
	static let rollSeeds: [UInt64] = [23, 34, 78, 115]

	// MARK: Private

	private static let floorSeedCount: UInt64 = 120
	/// Half of the 120 seeds, all of which the tool accepts today.
	private static let acceptedSeedFloor = 60
	/// 19 of the 120 accepted seeds are of the fix's shape today.
	private static let acceptedFixedShapeSeedFloor = 10
	private static let oracleBatchCandidateCount: UInt64 = 40
	private static let oracleBatchSize = 12

	/// The first line of `details`, with every path cut to its file name, so that it names no directory of one run.
	static func causeLine(of details: String) -> String {
		String(details.prefix { $0 != "\n" }).replacingOccurrences(of: #"\S*/([^/\s]+\.swift)"#, with: "$1", options: .regularExpression)
	}

	/// The failures of each seed's graph under the oracles of `GraphFuzzerOracle.results(of:)` that read the graph they are
	/// handed: the two runs, the clean-subtree skip, the integrations, `nil` arguments, the value oracle's fixture, the
	/// wrapper parameters, the entries generated code calls, generated-only initializers' defaults, the partition across
	/// modules, the compile of the generated code, and every renaming.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func failures(ofSeeds seeds: [UInt64]) async throws -> [UInt64: [GraphFuzzerFailure]] {
		let toolRuns = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: Self.concurrency) { seed in
			try await GraphFuzzerOracle.toolRuns(of: GraphFuzzerLoopHomesDraw.fixture(forSeed: seed))
		}
		let compilationFailures: [UInt64: GraphFuzzerFailure] = compileVerificationIsEnabled
			? try await GraphFuzzerOracle.compilationFailures(of: toolRuns.filter { $0.runsDifferFailure == nil })
			: [:]
		var failuresBySeed = [UInt64: [GraphFuzzerFailure]]()
		for runs in toolRuns {
			var failures = [
				runs.runsDifferFailure,
				runs.cleanSubtreeSkipFailure,
				runs.integrationsDisagreeFailure,
				runs.nilArgumentFailure,
				compilationFailures[runs.fixture.seed],
				runs.valueOracleFixtureFailure,
				runs.wrapperParameterFailure,
				runs.generatedCodeCallsEntryMeantForPeopleFailure,
				runs.generatedOnlyInitializerTakesDefaultFailure,
				runs.multiModuleFailures.first,
			].compactMap(\.self)
			failures.append(contentsOf: runs.renamedGraphFailures(refutingOrderOf: [:]))
			if !failures.isEmpty {
				failuresBySeed[runs.fixture.seed] = failures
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

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func acceptedSeeds(in seeds: [UInt64]) async throws -> [UInt64] {
		let outcomes = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: Self.concurrency) { seed in
			try await GraphFuzzerOracle.toolOutcome(of: GraphFuzzerLoopHomesDraw.fixture(forSeed: seed))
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

	private static var concurrency: Int {
		ProcessInfo.processInfo.activeProcessorCount
	}
}

/// The seeds `SafeDIToolGraphFuzzerLoopHomesDrawTests`' long run draws, read from `SAFEDI_LOOP_HOMES_FROM` and
/// `SAFEDI_LOOP_HOMES_COUNT`; `nil` when either is unset, so the long run does nothing.
struct LoopHomesLongRun {
	let from: UInt64
	let count: UInt64

	static var current: LoopHomesLongRun? {
		let environment = ProcessInfo.processInfo.environment
		guard let from = environment["SAFEDI_LOOP_HOMES_FROM"].flatMap(UInt64.init), let count = environment["SAFEDI_LOOP_HOMES_COUNT"].flatMap(UInt64.init) else { return nil }
		return LoopHomesLongRun(from: from, count: count)
	}
}

/// The "homes of a loop" draw: `App`, a mock root, a production root or both, builds one to three homes of a loop of
/// builders through instantiators. The loop is two to four types, `Hub` (the home), `Panel`, `Tile` and `Shelf`, each
/// building the next through an instantiator and the last building `Hub` again. `Hub` builds `Badge` through an
/// instantiator, which one member of the loop past `Hub` receives, and now and then `Gadget`, a leaf; `Badge`, or another
/// member, receives one member's builder only if available. `Hub` declares the closer (its builder of `Panel`), the reader
/// (its builder of `Badge`, which the loop's struct holds) and the leaf in a drawn order, so the closer comes before or
/// after the first place that reads the struct. The builders are all `SendableInstantiator`s of `Sendable` types, or all
/// `Instantiator`s, and each type but `App` is mocked now and then, or all of them are.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. The fixture holds one file
/// per type, each named `S<seed>_<name>`.
enum GraphFuzzerLoopHomesDraw {
	static let randomSeedMask: UInt64 = 0x6C6F_6F70_486F_6D65

	static let rootTypeName = "App"
	static let homeTypeName = "Hub"
	static let badgeTypeName = "Badge"
	static let leafTypeName = "Gadget"
	static let memberTypeNames = ["Hub", "Panel", "Tile", "Shelf"]

	/// Whether `App` is a mock root, a production root, or both.
	enum RootMode: CaseIterable, Equatable {
		case mock
		case production
		case mockAndProduction
	}

	/// A property `Hub` instantiates.
	enum HomeProperty: Equatable {
		/// Its builder of `Panel`, which calls the next member's function.
		case closer
		/// Its builder of `Badge`, which the loop's struct holds.
		case reader
		/// Its builder of `Gadget`.
		case leaf
	}

	/// The type that receives a member's builder only if available.
	enum OptionalReceiver: Equatable {
		case badge
		/// The member of the loop at this index, never `Hub`.
		case member(Int)
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The labels of `App`'s builders of `Hub`, in declaration order.
		let homeLabels: [String]
		let loopLength: Int
		let isSendable: Bool
		let rootMode: RootMode
		/// `Hub`'s instantiated properties past the loop's, in declaration order.
		let homeProperties: [HomeProperty]
		/// The index of the member that receives `badgeBuilder`.
		let badgeReceiverIndex: Int
		let optionalReceiver: OptionalReceiver
		/// The index of the member whose builder `optionalReceiver` receives only if available.
		let optionallyReceivedMemberIndex: Int
		/// The types besides `App` with `generateMock: true`.
		let mockedTypeNames: Set<String>

		var homeCount: Int {
			homeLabels.count
		}

		var loopTypeNames: [String] {
			Array(memberTypeNames.prefix(loopLength))
		}

		/// Whether `Hub`'s closer comes before its first place that reads the loop's struct.
		var closesBeforeFirstRead: Bool {
			(homeProperties.firstIndex(of: .closer) ?? 0) < (homeProperties.firstIndex(of: .reader) ?? 0)
		}
	}

	static func fixture(forSeed seed: UInt64) -> GraphFuzzerFixture {
		render(draw(seed: seed))
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let homeCount = random.integer(in: 1...3)
		let homeLabels = shuffled(Array(["hubBuilder", "extra", "extraHub"].prefix(homeCount)), using: &random)
		let loopLength = random.integer(in: 2...4)
		let isSendable = random.percentChance(75)
		let rootMode = random.element(of: RootMode.allCases)
		var homeProperties: [HomeProperty] = [.closer, .reader]
		if random.percentChance(70) {
			homeProperties.append(.leaf)
		}
		homeProperties = shuffled(homeProperties, using: &random)
		let badgeReceiverIndex = random.integer(in: 1...(loopLength - 1))
		// A member never receives its own builder or the builder it instantiates, so in a loop of two only `Badge` receives one.
		let optionalReceiver: OptionalReceiver = loopLength == 2 || random.percentChance(60) ? .badge : .member(random.integer(in: 1...(loopLength - 1)))
		let excludedIndices: Set<Int> = switch optionalReceiver {
		case .badge:
			[]
		case let .member(index):
			[index, (index + 1) % loopLength]
		}
		let optionallyReceivedMemberIndex = random.element(of: (0..<loopLength).filter { !excludedIndices.contains($0) })
		let typeNames = Array(memberTypeNames.prefix(loopLength)) + [badgeTypeName, leafTypeName]
		var mockedTypeNames = Set<String>()
		if random.percentChance(40) {
			mockedTypeNames = Set(typeNames)
		} else {
			for typeName in typeNames where random.percentChance(50) {
				mockedTypeNames.insert(typeName)
			}
		}
		return Draw(
			seed: seed,
			homeLabels: homeLabels,
			loopLength: loopLength,
			isSendable: isSendable,
			rootMode: rootMode,
			homeProperties: homeProperties,
			badgeReceiverIndex: badgeReceiverIndex,
			optionalReceiver: optionalReceiver,
			optionallyReceivedMemberIndex: optionallyReceivedMemberIndex,
			mockedTypeNames: mockedTypeNames,
		)
	}

	/// `elements` in a drawn order.
	private static func shuffled<Element>(_ elements: [Element], using random: inout GraphFuzzerRandomNumberGenerator) -> [Element] {
		var pool = elements
		for index in pool.indices.dropLast() {
			pool.swapAt(index, random.integer(in: index...(pool.count - 1)))
		}
		return pool
	}

	/// A property of a drawn type: its attribute, label and spelled type.
	private struct Property {
		let attribute: String
		let label: String
		let type: String
	}

	static func render(_ draw: Draw) -> GraphFuzzerFixture {
		let prefix = GraphFuzzerFixture.typeNamePrefix(forSeed: draw.seed)
		func builder(of typeName: String) -> String {
			draw.isSendable ? "SendableInstantiator<\(prefix)\(typeName)>" : "Instantiator<\(prefix)\(typeName)>"
		}
		func label(of typeName: String) -> String {
			typeName.prefix(1).lowercased() + typeName.dropFirst() + "Builder"
		}
		let loopTypeNames = draw.loopTypeNames
		let optionallyReceivedTypeName = loopTypeNames[draw.optionallyReceivedMemberIndex]
		let optionalProperty = Property(attribute: "@Received(onlyIfAvailable: true)", label: label(of: optionallyReceivedTypeName), type: builder(of: optionallyReceivedTypeName) + "?")
		var files = [String]()
		for (index, typeName) in loopTypeNames.enumerated() {
			let nextTypeName = loopTypeNames[(index + 1) % loopTypeNames.count]
			var properties = [Property]()
			if index == 0 {
				for homeProperty in draw.homeProperties {
					let propertyTypeName = switch homeProperty {
					case .closer:
						nextTypeName
					case .reader:
						badgeTypeName
					case .leaf:
						leafTypeName
					}
					properties.append(Property(attribute: "@Instantiated", label: label(of: propertyTypeName), type: builder(of: propertyTypeName)))
				}
			} else {
				properties.append(Property(attribute: "@Instantiated", label: label(of: nextTypeName), type: builder(of: nextTypeName)))
			}
			if index == draw.badgeReceiverIndex {
				properties.append(Property(attribute: "@Received", label: label(of: badgeTypeName), type: builder(of: badgeTypeName)))
			}
			if draw.optionalReceiver == .member(index) {
				properties.append(optionalProperty)
			}
			files.append(declaration(of: typeName, attribute: draw.mockedTypeNames.contains(typeName) ? "@Instantiable(generateMock: true)" : "@Instantiable", properties: properties, in: draw, prefix: prefix))
		}
		files.append(declaration(of: badgeTypeName, attribute: draw.mockedTypeNames.contains(badgeTypeName) ? "@Instantiable(generateMock: true)" : "@Instantiable", properties: draw.optionalReceiver == .badge ? [optionalProperty] : [], in: draw, prefix: prefix))
		if draw.homeProperties.contains(.leaf) {
			files.append(declaration(of: leafTypeName, attribute: draw.mockedTypeNames.contains(leafTypeName) ? "@Instantiable(generateMock: true)" : "@Instantiable", properties: [], in: draw, prefix: prefix))
		}
		let rootAttribute = switch draw.rootMode {
		case .mock:
			"@Instantiable(generateMock: true)"
		case .production:
			"@Instantiable(isRoot: true)"
		case .mockAndProduction:
			"@Instantiable(isRoot: true, generateMock: true)"
		}
		files.append(declaration(of: rootTypeName, attribute: rootAttribute, properties: draw.homeLabels.map { Property(attribute: "@Instantiated", label: $0, type: builder(of: homeTypeName)) }, in: draw, prefix: prefix))
		return GraphFuzzerFixture(seed: draw.seed, swiftFileContent: files)
	}

	private static func declaration(of typeName: String, attribute: String, properties: [Property], in draw: Draw, prefix: String) -> String {
		let parameters = properties.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		let assignments = properties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")
		var lines = [
			attribute,
			"public final class \(prefix)\(typeName): Instantiable\(draw.isSendable ? ", Sendable" : "") {",
			"\tpublic init(\(parameters)) { \(assignments) }",
		]
		for property in properties {
			lines.append("\t\(property.attribute) let \(property.label): \(property.type)")
		}
		lines.append("}")
		return lines.joined(separator: "\n") + "\n"
	}

	/// The name `executeSafeDIToolTest` gives the file of `content`: the type it declares.
	static func fileName(of content: String) -> String {
		let declaration = content.components(separatedBy: "public final class ").dropFirst().first ?? ""
		return String(declaration.prefix { $0 != ":" }) + ".swift"
	}
}
