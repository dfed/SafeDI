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
import SafeDICore
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The per-root scaling gate. Each counted step (`GenerationWork.Step`) declares the unit it grows with, and each shape is
/// generated at four points: R mock roots and T shared declarations, each alone doubled. The interaction
/// I = W(2R, 2T) − W(2R, T) − W(R, 2T) + W(R, T) of a step's count is zero for work of the form a·R + b·T + c and d·R·T
/// for work that grows with a product, the per-root duplication the content split removes. Every switch
/// is set as it will ship: mock roots laid out from records, mock worlds shared, homes written, and production roots
/// still from the tree (`laysOutRoots` off), so that the gate measures what ships.
///
/// - A step of a module or a record has no interaction. It is not flat in R here, because each root is a declaration.
/// - A step of a world (one per mock root, over its own level and frontier) has no interaction: its slope in R does not
///   move with T.
/// - A step a seam or a production root does counts nothing in these shapes, which have neither.
/// - A step marked listed debt (a world built whole, or a mock root's own tree) may interact; its interaction is pinned,
///   so that it can only shrink, until the change that removes the debt.
///
/// Each shape's test pins the steps that break their unit's assertion today, with the value that breaks it: a new step
/// that interacts, or an old one that interacts more, fails. A step with no unit fails `generationWorkStep_hasUnit_forEveryStep`.
/// What no step counts (the uncounted residual) is measured outside the suite, by profile, at the same four points.
struct SafeDIToolPerRootScalingTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	func generationWorkStep_hasUnit_forEveryStep() {
		#expect(GenerationWork.Step.allCases.filter { Self.units[$0] == nil }.map(\.rawValue) == [])
	}

	@Test
	mutating func generate_holdsEveryStepToItsUnit_whenMockRootsCallPublicMockFillingItsHoles() async throws {
		let verdict = try await verdict(of: Self.callingPublicMock)
		// What breaks its unit on the head this gate started on: each a per-root step whose work grows with the shared
		// declarations too, to be removed by the content split's steps, never raised.
		#expect(verdict.broken == [
			"answeringFilledCalls": 9,
			"answeringWorldParents": 9,
			"buildingTypeFactsGraphs": 36,
			"drawingFills": 72,
			"findingFillThatStandsForPlace": 9,
			"findingMockSendableCapture": 9,
			"findingOwedFacts": 72,
			"findingRootEnumOfAFamily": 144,
			"foldingFillSendability": 144,
			"gatheringFillsOfACall": 36,
			"hashingWorldValues": 1_512,
			"holdingWorldFacts": 3_996,
			"makingBuildersOfFilledFamilies": 9,
			"makingRecordFacts": 27,
			"reservingNamesOfACall": 18,
			"scanningMockWorldForErased": 9,
		])
		#expect(verdict.debt == [
			"buildingMockRootWorld": 9,
			"promotingMockRoot": 9,
			"readingFormsWhereAvailable": 18,
		])
		// Its levels grow with R·T as the lines App writes do: each root's file writes the fill functions of F's T holes.
		#expect(verdict.besideOutput == ["findingRootFunctions": [63, 72]])
	}

	@Test
	mutating func generate_holdsEveryStepToItsUnit_whenMockRootsShareChain() async throws {
		let verdict = try await verdict(of: Self.rootsSharingChain)
		// What breaks its unit on the head this gate started on: each a per-root step whose work grows with the shared
		// declarations too, to be removed by the content split's steps, never raised.
		#expect(verdict.broken == [
			"askingMockWorldsRowQuestions": 18,
			"findingMockSendableCapture": 9,
			"hashingWorldValues": 9,
			"holdingWorldFacts": 9,
			"matchingMockWorldsRows": 9,
			"writingMockWorldsRowColumns": 18,
		])
		#expect(verdict.debt == [
			"buildingMockRootWorld": 9,
			"promotingMockRoot": 27,
		])
		#expect(verdict.besideOutput == [:])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// What a step's count grows with.
	private enum Measure {
		/// Once per module.
		case module
		/// Once per shared declaration, record or variant of the module.
		case record
		/// Once per mock root, over its own level and frontier.
		case world
		/// Once per mock root, over its whole world: listed debt.
		case worldBuiltWhole
		/// Once per tree's places or generators: a production root, a seam or a mock root's own tree.
		case tree
		/// Once per seam signature or call.
		case seam
		/// A production root only.
		case productionRoot
	}

	/// What the gate asserts of a step's counts at the four points.
	private enum Assertion {
		/// Zero in a shape without seams or production roots.
		case zeroWithoutSeams
		/// The interaction is zero.
		case noInteraction
		/// Once per module or per declaration: doubling the roots adds only the roots' own declarations, so the interaction is
		/// zero.
		case flatInRoots
		/// The interaction may be nonzero; it is pinned.
		case listedDebt
		/// The interaction is judged beside the interaction of the lines the profiled module writes: a step whose work
		/// interacts while the output does not is a defect.
		case boundedByOutput
	}

	private struct Unit {
		init(of measure: Measure, asserting assertion: Assertion) {
			self.measure = measure
			self.assertion = assertion
		}

		let measure: Measure
		let assertion: Assertion
	}

	/// Each step's unit, as the rings lane declared them.
	private static let units: [GenerationWork.Step: Unit] = [
		.namingEntriesApart: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.namingSeamBuilders: Unit(of: .seam, asserting: .noInteraction),
		.gatheringFillsOfACall: Unit(of: .seam, asserting: .noInteraction),
		.findingRootEnumOfAFamily: Unit(of: .seam, asserting: .noInteraction),
		.findingDispatchersOfAFilledCall: Unit(of: .world, asserting: .noInteraction),
		.makingRecordsOfAFilledCall: Unit(of: .world, asserting: .noInteraction),
		.spellingFillFunction: Unit(of: .world, asserting: .noInteraction),
		.spellingFilledCallStatements: Unit(of: .world, asserting: .noInteraction),
		.listingFilledFamiliesOfCalls: Unit(of: .world, asserting: .noInteraction),
		.makingBuildersOfFilledFamilies: Unit(of: .world, asserting: .noInteraction),
		.joiningNamesBoundBySeam: Unit(of: .seam, asserting: .noInteraction),
		.namingInnerScopes: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.namingValuesBindings: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.reservingNamesOfACall: Unit(of: .seam, asserting: .noInteraction),
		.layingOutTypeKeyViews: Unit(of: .productionRoot, asserting: .flatInRoots),
		.findingRootFunctions: Unit(of: .productionRoot, asserting: .boundedByOutput),
		.askingMemoCandidates: Unit(of: .tree, asserting: .listedDebt),
		.filingMemoEntryReads: Unit(of: .tree, asserting: .listedDebt),
		.checkingReadsAtEveryMember: Unit(of: .productionRoot, asserting: .flatInRoots),
		.joiningCapturesOfCalledFunctions: Unit(of: .productionRoot, asserting: .flatInRoots),
		.collectingTypesOfATree: Unit(of: .tree, asserting: .listedDebt),
		.findingReceivedValueSupplies: Unit(of: .productionRoot, asserting: .flatInRoots),
		.collectingDeclarationsOfACycle: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.collectingCycleReentriesFromFacts: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.placingHolesOnSeveralPaths: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.placingRoutesToHolesOnSeveralPaths: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.findingCarrierASiblingRequires: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.findingFillThatStandsForPlace: Unit(of: .seam, asserting: .noInteraction),
		.collectingBuilderFunctionNames: Unit(of: .seam, asserting: .noInteraction),
		.findingSeamReceivers: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.presentingPassedUpPlacesByTreeWalk: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.findingSeamTierOmissions: Unit(of: .tree, asserting: .noInteraction),
		.buildingMockRootWorld: Unit(of: .worldBuiltWhole, asserting: .listedDebt),
		.readingMockTreeNamesReach: Unit(of: .world, asserting: .noInteraction),
		.readingMockTreeNamesInGenerationOrder: Unit(of: .world, asserting: .noInteraction),
		.readingMockTreeNamesInDeclarationOrder: Unit(of: .world, asserting: .noInteraction),
		.readingMockTreeNamesHidden: Unit(of: .world, asserting: .noInteraction),
		.readingMockRootInputs: Unit(of: .world, asserting: .noInteraction),
		.scanningMockWorldForErased: Unit(of: .world, asserting: .noInteraction),
		.foldingMockSendableConfigurations: Unit(of: .worldBuiltWhole, asserting: .listedDebt),
		.findingMockSendableCapture: Unit(of: .world, asserting: .noInteraction),
		.promotingMockRoot: Unit(of: .tree, asserting: .listedDebt),
		.judgingSeamTierOmissionsFromPlaces: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.judgingSeamTierOmissionsByWalkForCycleParameterReachedAlongSeveralRoutes: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.judgingSeamTierOmissionsByWalkForProviderIsCycleParameter: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.judgingSeamTierOmissionsByWalkForProviderInUnreadableFile: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.foldingFillSendability: Unit(of: .world, asserting: .noInteraction),
		.drawingFills: Unit(of: .world, asserting: .noInteraction),
		.walkingTreeForFills: Unit(of: .tree, asserting: .noInteraction),
		.readingFillTrees: Unit(of: .tree, asserting: .noInteraction),
		.findingDeclarationsHiddenByReenteringCalls: Unit(of: .tree, asserting: .noInteraction),
		.resolvingWhatAPublicMocksModuleSees: Unit(of: .module, asserting: .flatInRoots),
		.findingOwedFacts: Unit(of: .world, asserting: .noInteraction),
		.readingFormsWhereAvailable: Unit(of: .tree, asserting: .listedDebt),
		.orderingCycleParameters: Unit(of: .world, asserting: .noInteraction),
		.foldingMockRootPinColumns: Unit(of: .module, asserting: .flatInRoots),
		.foldingMockWorldColumns: Unit(of: .module, asserting: .flatInRoots),
		.findingMockRootPins: Unit(of: .world, asserting: .noInteraction),
		.claimingNamesBeneathHomes: Unit(of: .worldBuiltWhole, asserting: .listedDebt),
		.collectingImportsOfLaidOutRoots: Unit(of: .world, asserting: .noInteraction),
		.collectingImportsOfHostedRows: Unit(of: .record, asserting: .flatInRoots),
		.buildingTypeFactsGraphs: Unit(of: .world, asserting: .noInteraction),
		.walkingMockWorldsForRows: Unit(of: .world, asserting: .noInteraction),
		.namingMockRoots: Unit(of: .world, asserting: .noInteraction),
		.namingMockRootsLeftOutOfRows: Unit(of: .world, asserting: .flatInRoots),
		.buildingMockWorldsSharedGraph: Unit(of: .module, asserting: .flatInRoots),
		.addingRoundToSharedGraph: Unit(of: .record, asserting: .flatInRoots),
		.findingSharedGraphOutcomes: Unit(of: .record, asserting: .flatInRoots),
		.writingMockWorldsRowColumns: Unit(of: .record, asserting: .noInteraction),
		.walkingCycleFunctionBodies: Unit(of: .world, asserting: .noInteraction),
		.holdingWorldFacts: Unit(of: .world, asserting: .noInteraction),
		.hashingWorldValues: Unit(of: .world, asserting: .noInteraction),
		.foldingMockWorldsSendableNames: Unit(of: .module, asserting: .flatInRoots),
		.foldingPlanCaptures: Unit(of: .productionRoot, asserting: .flatInRoots),
		.foldingReceivedCycleFacts: Unit(of: .module, asserting: .noInteraction),
		.askingMockRootWorld: Unit(of: .world, asserting: .noInteraction),
		.answeringFilledCalls: Unit(of: .world, asserting: .noInteraction),
		.expandingPrelayRows: Unit(of: .record, asserting: .flatInRoots),
		.expandingCleanWorldRows: Unit(of: .world, asserting: .noInteraction),
		.hidingOnlyIfAvailableReceives: Unit(of: .record, asserting: .noInteraction),
		.foldingTwoWaysParameters: Unit(of: .record, asserting: .flatInRoots),
		.joiningCycleLabelsNoCallAnswers: Unit(of: .record, asserting: .flatInRoots),
		.foldingMockRootWorldAnswers: Unit(of: .record, asserting: .flatInRoots),
		.foldingSharedDeclarationParents: Unit(of: .module, asserting: .flatInRoots),
		.answeringWorldParents: Unit(of: .world, asserting: .noInteraction),
		.makingMockWorldTopGraphs: Unit(of: .world, asserting: .noInteraction),
		.seedingStandInWorlds: Unit(of: .world, asserting: .noInteraction),
		.standingInForWorldsNotAdded: Unit(of: .world, asserting: .noInteraction),
		.findingMockWorldsRowArrivals: Unit(of: .record, asserting: .flatInRoots),
		.walkingMockWorldsRows: Unit(of: .world, asserting: .noInteraction),
		.matchingMockWorldsRows: Unit(of: .world, asserting: .noInteraction),
		.askingMockWorldsRowQuestions: Unit(of: .world, asserting: .noInteraction),
		.makingRecordFacts: Unit(of: .record, asserting: .flatInRoots),
		.makingRecordFactsMissingFromModule: Unit(of: .world, asserting: .noInteraction),
		.makingFillSendabilityDispatchers: Unit(of: .record, asserting: .flatInRoots),
		.buildingMockWorldTopGraphInTask: Unit(of: .world, asserting: .noInteraction),
	]

	/// A shape: its smaller point, and its modules at any point.
	private struct Shape: Sendable {
		let rootCount: Int
		let sharedCount: Int
		let modules: @Sendable (_ rootCount: Int, _ sharedCount: Int) -> [ModuleFixture]
	}

	private struct Verdict {
		/// Each step that breaks its unit's assertion, with the value that breaks it: the interaction, or for a step that
		/// must count nothing, its count at the largest point.
		var broken = [String: Int]()
		/// Each listed debt's interaction, where it is not zero.
		var debt = [String: Int]()
		/// Each step bounded by the output, with its interaction and the interaction of the lines `App` writes.
		var besideOutput = [String: [Int]]()
	}

	/// The work of `shape` at its four points, judged step by step against each step's unit.
	private mutating func verdict(of shape: Shape) async throws -> Verdict {
		let r = shape.rootCount
		let t = shape.sharedCount
		var points = [[GenerationWork.Step: Int]]()
		var outputLines = [Int]()
		for (rootCount, sharedCount) in [(r, t), (2 * r, t), (r, 2 * t), (2 * r, 2 * t)] {
			let (work, lines) = try await work(of: shape.modules(rootCount, sharedCount))
			points.append(work)
			outputLines.append(lines)
		}
		let outputInteraction = outputLines[3] - outputLines[1] - outputLines[2] + outputLines[0]
		var verdict = Verdict()
		for step in GenerationWork.Step.allCases {
			let w = points.map { $0[step, default: 0] }
			let interaction = w[3] - w[1] - w[2] + w[0]
			guard let unit = Self.units[step] else {
				verdict.broken["\(step.rawValue): no unit"] = w[3]
				continue
			}
			switch unit.assertion {
			case .zeroWithoutSeams:
				if w.contains(where: { $0 != 0 }) {
					verdict.broken[step.rawValue] = w[3]
				}
			case .noInteraction:
				if interaction != 0 {
					verdict.broken[step.rawValue] = interaction
				}
			case .flatInRoots:
				// Each added root is a declaration of the module too, so a step done once per declaration grows with R
				// even where it is the module's: it is held to no interaction, as a world's step is.
				if interaction != 0 {
					verdict.broken[step.rawValue] = interaction
				}
			case .listedDebt:
				if interaction != 0 {
					verdict.debt[step.rawValue] = interaction
				}
			case .boundedByOutput:
				if interaction != 0 {
					verdict.besideOutput[step.rawValue] = [interaction, outputInteraction]
				}
				if interaction != 0, outputInteraction == 0 {
					verdict.broken[step.rawValue] = interaction
				}
			}
		}
		return verdict
	}

	/// The work each step did generating `modules` with the switches set as they ship, and the lines `App` wrote.
	private mutating func work(of modules: [ModuleFixture]) async throws -> ([GenerationWork.Step: Int], Int) {
		let (workStream, workContinuation) = AsyncStream.makeStream(of: GenerationWork.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		var outputLines = 0
		try await NodeRecordsObservation.$laysOutRoots.withValue(false) {
			try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
				try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
					try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
						try await GenerationWork.$observer.withValue(TaskLocalFunction { workContinuation.yield($0) }) {
							let output = try await executeSafeDIToolMultiModuleTest(
								modules: modules,
								integration: .moduleInfo,
								compileVerification: .skipped,
								filesToDelete: &filesMade,
							)
							outputLines = output.modules["App"]?.generatedFiles.values.reduce(0) { $0 + $1.split(separator: "\n", omittingEmptySubsequences: false).count } ?? 0
						}
					}
				}
			}
		}
		workContinuation.finish()
		var workByStep = [GenerationWork.Step: Int]()
		for await work in workStream {
			workByStep[work.step, default: 0] += work.elementCount
		}
		return (workByStep, outputLines)
	}

	/// The shape of the M80 generate-time row (`shape_m` in `Scripts/generate-time-check.py`): module `Base` declares T
	/// protocols; module `Feat` declares `F`, with a public mock, instantiating one of each; module `App` fulfills each and
	/// declares R mocked roots that each instantiate `F`, so that each root's mock calls `F`'s public mock and fills its T
	/// holes.
	private static let callingPublicMock = Shape(rootCount: 3, sharedCount: 3) { rootCount, holeCount in
		let holes = (0..<holeCount).map { (label: "api\($0)", type: "any Api\($0)") }
		let base = (0..<holeCount).map { "public protocol Api\($0): Sendable { func value() -> Int }" }.joined(separator: "\n")
		let feat = """
		import Base

		@Instantiable(generateMock: .public)
		public struct F: Instantiable {
		    init(\(holes.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(holes.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(holes.map { "    @Instantiated let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}
		"""
		var app = [String]()
		for hole in 0..<holeCount {
			app.append("""
			import Base

			@Instantiable(fulfillingAdditionalTypes: [(any Api\(hole)).self])
			public struct Live\(hole): Api\(hole), Instantiable {
			    public init() {}
			    public func value() -> Int { \(hole + 1) }
			}
			""")
		}
		for root in 0..<rootCount {
			app.append("""
			import Feat

			@Instantiable(generateMock: true)
			public struct Root\(root): Instantiable {
			    public init(f: F) { self.f = f }

			    @Instantiated let f: F
			}
			""")
		}
		return [
			ModuleFixture(name: "Base", packageName: "App", swiftFileContent: [base]),
			ModuleFixture(name: "Feat", packageName: "App", swiftFileContent: [feat], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContent: app, dependencies: ["Base", "Feat"]),
		]
	}

	/// One module: R mocked roots `Screen<i>`, each with a leaf of its own and a `Shared` that builds a chain of T
	/// declarations, `Chain0` to `Chain<T − 1>`, which every root's world holds.
	private static let rootsSharingChain = Shape(rootCount: 3, sharedCount: 3) { rootCount, chainLength in
		var files = [String]()
		for root in 0..<rootCount {
			files.append(seamFixtureType(
				named: "Screen\(root)",
				declarations: ["@Instantiated let shared: Shared", "@Instantiated let own\(root): Own\(root)"],
			).replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"))
			files.append(seamFixtureType(named: "Own\(root)", declarations: []))
		}
		files.append(seamFixtureType(named: "Shared", declarations: ["@Instantiated let chain0: Chain0"]))
		for link in 0..<chainLength {
			files.append(seamFixtureType(
				named: "Chain\(link)",
				isFinalClass: true,
				declarations: link + 1 < chainLength ? ["@Instantiated let chain\(link + 1): Chain\(link + 1)"] : [],
			))
		}
		return [ModuleFixture(name: "App", packageName: "App", swiftFileContent: files)]
	}
}
