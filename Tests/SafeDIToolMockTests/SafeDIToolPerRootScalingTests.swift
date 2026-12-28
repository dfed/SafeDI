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
/// generated at four points, R mock roots and T shared declarations, each alone doubled, and at a fifth with the roots
/// doubled again (4R, T). The interaction
/// I = W(2R, 2T) − W(2R, T) − W(R, 2T) + W(R, T) of a step's count is zero for work of the form a·R + b·T + c and d·R·T
/// for work that grows with a product, the per-root duplication the content split removes. Every switch is set as it
/// will ship: mock roots laid out from records, filled calls recorded, mock worlds shared, homes written, and production
/// roots still from the tree (`laysOutRoots` off), so that the gate measures what ships.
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
/// Every step is also at most linear in R: its work per root from 2R to 4R is no more than from R to 2R, with 5% slack, which
/// a step whose work grows with the square of the roots alone breaks while its interaction is zero. A step that breaks it
/// is pinned the same way, with its count at 4R. What no step counts (the uncounted residual) is measured outside the
/// suite, by profile, at the same points.
///
/// A change to a unit needs the maintainer's approval, and is never made in the change whose work the step grades. Fact
/// steps hold no interaction; only a step that writes a root's output is judged beside the output.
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_holdsEveryStepToItsUnit_whenMockRootsCallPublicMockFillingItsHoles() async throws {
		let verdict = try await verdict(of: Self.callingPublicMock)
		// What grows with the roots times the places of the public mock each calls, which the text of each root’s `mock()`
		// does too.
		#expect(verdict.broken == [
			"findingPlacesOfCalledLevels": 12, // each root’s call finds the places its builders lead to
			"joiningWhatSeamSitesReach": 24, // it joins the loops and fills beneath each type it builds into the types that build it
			"listingFieldsOfEveryWay": 45, // it reads what each of those places hands its fill
			"listingPlacesInTrees": 6, // it lists the places beneath what it builds
		])
		#expect(verdict.debt == [:])
		// Each root’s body hands its call a builder for each of the public mock’s places, beside the lines that adds.
		// Each root’s mock writes its own functions around that call, though another root’s are alike. The maintainer allows
		// mocks without loops to repeat code in 2.4.7 as long as they write no more in total than 2.4.6
		// (`generate_writesNoMoreLinesThanLastRelease_whenMockRootsCallPublicMock`); one function for all of them is 2.4.8’s.
		// Whether an override arrives at a function is asked once for each that a mock writes itself.
		#expect(verdict.besideOutput == ["findingFunctionsWithoutOverrides": [27, 36], "settlingReadsOfMock": [9, 36], "writingFunctionLines": [27, 36]])
		#expect(verdict.superlinearInRoots == [:])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_holdsEveryStepToItsUnit_whenMockRootsShareChain() async throws {
		let verdict = try await verdict(of: Self.rootsSharingChain)
		// The module's mocks are named from facts worked out once for all of them, so no root builds a world of its own.
		#expect(verdict.broken == [:])
		#expect(verdict.debt == [:])
		#expect(verdict.besideOutput == [:])
		#expect(verdict.superlinearInRoots == [:])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_holdsEveryStepToItsUnit_whenMockRootsShareChainAndCallPublicMockFillingItsPlaces() async throws {
		let verdict = try await verdict(of: Self.rootsSharingChainAndCallingPublicMock)
		// What grows with the roots times the places of the public mock each calls, which the text of each root’s `mock()`
		// does too.
		#expect(verdict.broken == [
			"findingPlacesOfCalledLevels": 12, // each root’s call finds the places its builders lead to
			"joiningWhatSeamSitesReach": 24, // it joins the loops and fills beneath each type it builds into the types that build it
			"listingFieldsOfEveryWay": 45, // it reads what each of those places hands its fill
			"listingPlacesInTrees": 6, // it lists the places beneath what it builds
		])
		#expect(verdict.debt == [
			"promotingMockRoot": 9, // promotion per mock root
		])
		// Each root’s body hands its call a builder for each of the public mock’s places, beside the lines that adds.
		// Each root’s mock writes its own functions around that call, though another root’s are alike. The maintainer allows
		// mocks without loops to repeat code in 2.4.7 as long as they write no more in total than 2.4.6
		// (`generate_writesNoMoreLinesThanLastRelease_whenMockRootsCallPublicMock`); one function for all of them is 2.4.8’s.
		// Whether an override arrives at a function is asked once for each that a mock writes itself.
		#expect(verdict.besideOutput == ["findingFunctionsWithoutOverrides": [27, 36], "settlingReadsOfMock": [9, 36], "writingFunctionLines": [27, 36]])
		#expect(verdict.superlinearInRoots == [:])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesNoMoreLinesThanLastRelease_whenMockRootsCallPublicMock() async throws {
		// The lines 2.4.6 writes for `App`, without the file’s header, with 3, 6 and 12 roots and places.
		for (shape, linesOfLastRelease) in [(Self.callingPublicMock, [202, 538, 1_642]), (Self.rootsSharingChainAndCallingPublicMock, [312, 804, 2_220])] {
			var lines = [Int]()
			for size in [3, 6, 12] {
				try await lines.append(work(of: shape.modules(size, size)).1)
			}
			#expect(lines[0] > 0)
			#expect(zip(lines, linesOfLastRelease).allSatisfy { $0 <= $1 }, "\(lines)")
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_settlesReadsOfMockOncePerRootAndPlace_whenRootsAndPlacesOfCalledPublicMockDouble() async throws {
		var interactions = [Int]()
		for size in [3, 6] {
			var counts = [Int]()
			for (rootCount, placeCount) in [(size, size), (2 * size, size), (size, 2 * size), (2 * size, 2 * size)] {
				let (work, _) = try await work(of: Self.callingPublicMock.modules(rootCount, placeCount))
				counts.append(work[.settlingReadsOfMock, default: 0])
			}
			interactions.append(counts[3] - counts[1] - counts[2] + counts[0])
		}
		// One step for each place of each root’s call, among the roots and the places that are added.
		#expect(interactions == [3 * 3, 6 * 6])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_settlesReadsOfMockApartFromSharedTypes_whenTypesThatMockRootsShareDouble() async throws {
		var workPerAddedRoot = [Int]()
		for sharedCount in [3, 6, 12] {
			var counts = [Int]()
			for rootCount in [3, 6] {
				let (work, _) = try await work(of: Self.rootsSharingChain.modules(rootCount, sharedCount))
				counts.append(work[.settlingReadsOfMock, default: 0])
			}
			workPerAddedRoot.append(counts[1] - counts[0])
		}
		#expect(workPerAddedRoot[0] > 0)
		#expect(workPerAddedRoot == [Int](repeating: workPerAddedRoot[0], count: 3))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksOutMockParametersInWorkThatGrowsLinearly_whenRootsCallingOneOmittingMockDouble() async throws {
		// The module’s declarations are asked once which roots provide what a call leaves out. None does here, so no root’s
		// own world is judged.
		var counts = [Int]()
		for rootCount in [2, 4, 8] {
			let (work, _) = try await work(of: Self.rootsCallingOmittingMock(rootCount: rootCount, chainLength: 1))
			#expect(work[.judgingPublicMockTierOmissionsFromPlaces] == nil)
			counts.append(work[.workingOutMockParameters, default: 0])
		}
		#expect(counts[1] > counts[0])
		#expect(counts[2] - counts[1] == 2 * (counts[1] - counts[0]))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksOutMockParametersInWorkThatGrowsLinearly_whenLevelsAboveOmittingCallDouble() async throws {
		var counts = [Int]()
		for chainLength in [4, 8, 16] {
			let (work, _) = try await work(of: Self.rootsCallingOmittingMock(rootCount: 1, chainLength: chainLength))
			#expect(work[.judgingPublicMockTierOmissionsFromPlaces] == nil)
			counts.append(work[.workingOutMockParameters, default: 0])
		}
		#expect(counts[1] > counts[0])
		#expect(counts[2] - counts[1] == 2 * (counts[1] - counts[0]))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksOutMockParametersInWorkThatGrowsLinearly_whenOmittingCallsOfOnePublicMockDouble() async throws {
		// The public mock takes no parameter for a value that its calls leave out and nothing provides.
		var counts = [Int]()
		for callCount in [4, 8, 16] {
			let (work, _) = try await work(of: Self.publicMockCallingOmittingMocks(callCount: callCount, rotation: 0))
			#expect(work[.judgingPublicMockTierOmissionsFromPlaces] == nil)
			counts.append(work[.workingOutMockParameters, default: 0])
		}
		#expect(counts[1] > counts[0])
		#expect(counts[2] - counts[1] == 2 * (counts[1] - counts[0]))
	}

	@Test
	mutating func generate_leavesPublicMockTreeUnbuilt_whenItsOnlyCallsOmitParametersOfTheirTiers() async throws {
		let (_, treeSkips) = try await generatedFilesAndTreeSkips(of: Self.publicMockCallingOmittingMocks(callCount: 4, rotation: 0), leavesTreesUnbuilt: true)
		#expect(treeSkips["Outer"] == [MockRootTreeSkipReport.leftUnbuilt])
	}

	@Test
	mutating func generate_generatesWhatTheTreeGeneratesInEveryFileOrder_whenPublicMockLeftUnbuiltMakesTwentyOmittingCalls() async throws {
		// Twenty calls, each of whose tiers omits a parameter of its own label, so the public mock takes twenty
		// parameters on no tier, in its tree's order, whatever order the files declaring the callees are read in.
		var outputs = [[String: [String: String]]]()
		for rotation in 0..<6 {
			let modules = Self.publicMockCallingOmittingMocks(callCount: 20, rotation: rotation)
			let (world, worldSkips) = try await generatedFilesAndTreeSkips(of: modules, leavesTreesUnbuilt: true)
			let (tree, _) = try await generatedFilesAndTreeSkips(of: modules, leavesTreesUnbuilt: false)
			#expect(worldSkips["Outer"] == [MockRootTreeSkipReport.leftUnbuilt])
			#expect(world == tree, "rotation \(rotation)")
			// `Core`'s own file lists its files' mocks in the order the files are read; what `Mid` and `App` generate is the same.
			outputs.append(world.filter { $0.key != "Core" })
		}
		#expect(outputs.allSatisfy { $0 == outputs[0] })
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
		/// Only for a test's oracle or report: generation counts none.
		case testOracle
	}

	/// What the gate asserts of a step's counts at the four points.
	private enum Assertion {
		/// Zero in a shape without seams or production roots, and in every run of generation for a test's oracle.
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

	/// Each step's unit. A change to a unit needs the maintainer's approval.
	private static let units: [GenerationWork.Step: Unit] = [
		.namingEntriesApart: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.namingSeamBuilders: Unit(of: .seam, asserting: .noInteraction),
		.gatheringFillsOfACall: Unit(of: .seam, asserting: .noInteraction),
		.findingRootEnumOfAFamily: Unit(of: .seam, asserting: .noInteraction),
		.findingDispatchersOfAFilledCall: Unit(of: .world, asserting: .noInteraction),
		// The names are found once per module; each root then reads them from the records of its own world, with no walk.
		.findingEscapingTypeNames: Unit(of: .module, asserting: .flatInRoots),
		// Only a run that reads other modules’ files walks them.
		.walkingBackFromPlacesBeneath: Unit(of: .module, asserting: .flatInRoots),
		.readingInnerRoutes: Unit(of: .seam, asserting: .noInteraction),
		.listingLabelsOutOfReach: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.readingLevelsRecords: Unit(of: .seam, asserting: .noInteraction),
		.comparingListsOfLibraryLevels: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.joiningFieldsOfACase: Unit(of: .tree, asserting: .noInteraction),
		.findingCallersOfVariants: Unit(of: .world, asserting: .noInteraction),
		.listingVariantsOfFilledCalls: Unit(of: .world, asserting: .noInteraction),
		.indexingOwnDeclarationsByLabel: Unit(of: .world, asserting: .noInteraction),
		.countingRoutesOfDeclarations: Unit(of: .world, asserting: .noInteraction),
		.findingRoutesOfFilledCalls: Unit(of: .world, asserting: .noInteraction),
		.makingRecordsOfAFilledCall: Unit(of: .world, asserting: .noInteraction),
		.spellingFillFunction: Unit(of: .world, asserting: .noInteraction),
		.spellingFilledCallStatements: Unit(of: .world, asserting: .noInteraction),
		.listingFilledFamiliesOfCalls: Unit(of: .world, asserting: .noInteraction),
		.makingBuildersOfFilledFamilies: Unit(of: .world, asserting: .noInteraction),
		.joiningNamesBoundBySeam: Unit(of: .seam, asserting: .noInteraction),
		.findingMembersOfFillersLevels: Unit(of: .seam, asserting: .noInteraction),
		.findingPlacesAskedForBefore: Unit(of: .seam, asserting: .noInteraction),
		.findingPlacesLeftNil: Unit(of: .tree, asserting: .noInteraction),
		.settlingLoopsOfLibraryTypes: Unit(of: .seam, asserting: .noInteraction),
		.matchingReceiversToParameters: Unit(of: .seam, asserting: .noInteraction),
		.findingLabelsNoParameterCanPass: Unit(of: .seam, asserting: .noInteraction),
		.findingFillsThatReadForwardedValues: Unit(of: .world, asserting: .noInteraction),
		.findingValuesMadeAnew: Unit(of: .seam, asserting: .noInteraction),
		.findingVariantsBuiltInEachRound: Unit(of: .seam, asserting: .noInteraction),
		.spellingAnswersMadeAgain: Unit(of: .seam, asserting: .noInteraction),
		.comparingLevelsAskedFor: Unit(of: .seam, asserting: .noInteraction),
		.namingMembersOfLevels: Unit(of: .seam, asserting: .noInteraction),
		.listingPlacesLeftNil: Unit(of: .seam, asserting: .noInteraction),
		.namingInnerScopes: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.findingCallPathLevels: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.namingValuesBindings: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.declaringLevelsOfHoleTypes: Unit(of: .seam, asserting: .noInteraction),
		.reservingNamesOfACall: Unit(of: .seam, asserting: .noInteraction),
		.layingOutTypeKeyViews: Unit(of: .productionRoot, asserting: .flatInRoots),
		.findingSendableCloserCallSites: Unit(of: .productionRoot, asserting: .flatInRoots),
		.findingRootFunctions: Unit(of: .productionRoot, asserting: .boundedByOutput),
		.askingMemoCandidates: Unit(of: .tree, asserting: .listedDebt),
		.filingMemoEntryReads: Unit(of: .tree, asserting: .listedDebt),
		.checkingReadsAtEveryMember: Unit(of: .productionRoot, asserting: .flatInRoots),
		.settlingValueReadsOfViews: Unit(of: .tree, asserting: .flatInRoots),
		.layingOutRootBodyNested: Unit(of: .productionRoot, asserting: .flatInRoots),
		.findingSendableCaptures: Unit(of: .productionRoot, asserting: .zeroWithoutSeams),
		.findingLazyWrapperPassed: Unit(of: .productionRoot, asserting: .zeroWithoutSeams),
		.joiningCapturesOfCalledFunctions: Unit(of: .productionRoot, asserting: .flatInRoots),
		.findingBodyDeclaringCalledReceivedFunctions: Unit(of: .productionRoot, asserting: .flatInRoots),
		.collectingTypesOfATree: Unit(of: .tree, asserting: .listedDebt),
		.comparingReadableForms: Unit(of: .world, asserting: .noInteraction),
		.findingReceivedValueSupplies: Unit(of: .productionRoot, asserting: .flatInRoots),
		.collectingDeclarationsOfACycle: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.listingDeclarationsOnTheWayToCalls: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.collectingCycleReentriesFromFacts: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.placingHolesOnSeveralPaths: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.placingRoutesToHolesOnSeveralPaths: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.findingCarrierASiblingRequires: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.findingFulfillersOfPlaces: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.findingFillThatStandsForPlace: Unit(of: .seam, asserting: .noInteraction),
		.findingPlaceWays: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.collectingBuilderFunctionNames: Unit(of: .seam, asserting: .noInteraction),
		.findingSeamReceivers: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.findingSeamReentrySteps: Unit(of: .seam, asserting: .noInteraction),
		.findingValuesOfLaterRounds: Unit(of: .seam, asserting: .noInteraction),
		.findingSeamWays: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.findingScopesOnSeveralRoutes: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.joiningWhatSeamSitesReach: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.comparingFormsOfSeamWays: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.hashingFormsOfSeamWays: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.holdingFieldsOfSeamWays: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.listingTypesBeneathLibraryTypes: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.findingPlacesOfCalledLevels: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.presentingPassedUpPlaces: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.gatheringHiddenValuesOfFills: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.makingDeclarationsHiddenFromFills: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.listingFieldsOfEveryWay: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.listingPlacesInTrees: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.keepingHiddenValuesOfPlaces: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.orderingHiddenValuesOfOwnPlaces: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.presentingPassedUpPlacesByTreeWalk: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.buildingMockRootWorld: Unit(of: .worldBuiltWhole, asserting: .listedDebt),
		.readingMockTreeNamesReach: Unit(of: .world, asserting: .noInteraction),
		.closingTwinsInMockTreeNamesReach: Unit(of: .world, asserting: .noInteraction),
		.findingInlinePlaceBuildersOfMockRoot: Unit(of: .world, asserting: .noInteraction),
		.findingLabelsReceivedInCycles: Unit(of: .world, asserting: .noInteraction),
		.spellingEarlyReturns: Unit(of: .world, asserting: .noInteraction),
		.readingMockTreeNamesInGenerationOrder: Unit(of: .world, asserting: .noInteraction),
		.readingMockTreeNamesInDeclarationOrder: Unit(of: .world, asserting: .noInteraction),
		.readingMockTreeNamesHidden: Unit(of: .world, asserting: .noInteraction),
		.searchingMockTreeNamesHiddenOnCycle: Unit(of: .world, asserting: .noInteraction),
		.seedingRootReadArrivals: Unit(of: .world, asserting: .noInteraction),
		.readingMockRootInputs: Unit(of: .world, asserting: .noInteraction),
		.workingOutMockParameters: Unit(of: .world, asserting: .noInteraction),
		.listingRowsOfMockParameters: Unit(of: .world, asserting: .noInteraction),
		// Only `query needs` lists a root's built nodes, one list per queried root; `generate` reads them only for a module that
		// holds a wrong erased instantiator, once for all its mock roots, which SafeDIToolMockErasedInstantiatorInFillTests counts.
		.readingMockRootBuiltNodes: Unit(of: .world, asserting: .noInteraction),
		.scanningMockWorldForErased: Unit(of: .world, asserting: .noInteraction),
		.foldingMockSendableConfigurations: Unit(of: .worldBuiltWhole, asserting: .listedDebt),
		.findingMockSendableCapture: Unit(of: .world, asserting: .noInteraction),
		.findingSendableAutoclosureExtractionNodes: Unit(of: .world, asserting: .noInteraction),
		.findingPublicMockActorExtractionLocals: Unit(of: .world, asserting: .noInteraction),
		.findingPublicMockExtractionLocalsOfAnotherBody: Unit(of: .world, asserting: .noInteraction),
		// Each a tree's own work, no debt: ordering a scope's children once per scope, each child's received properties looked
		// up once in its scope's declarations, and each node of a mock tree's dependencies indexed once and its children
		// checked once. None interacts in any shape here.
		.orderingSiblings: Unit(of: .tree, asserting: .noInteraction),
		.collectingReceivedPropertiesOfChild: Unit(of: .tree, asserting: .noInteraction),
		.checkingForwardedPropertiesOfMockTree: Unit(of: .tree, asserting: .noInteraction),
		.promotingMockRoot: Unit(of: .tree, asserting: .listedDebt),
		// Accepted by the growth fuzzer lane (12-02): the steps of mock root promotion from records. All but the ordering of
		// promoted children fold each record of the map once, however many mock roots reach it.
		.validatingMockRootChildrenRequiringEachOther: Unit(of: .record, asserting: .flatInRoots),
		.foldingPromotedTreesHiddenReceives: Unit(of: .record, asserting: .flatInRoots),
		.orderingPromotedChildren: Unit(of: .world, asserting: .noInteraction),
		.foldingPromotionRecordFacts: Unit(of: .record, asserting: .flatInRoots),
		.foldingMockRootCycleSubtrees: Unit(of: .record, asserting: .flatInRoots),
		.foldingMockRootCycleLabelReach: Unit(of: .record, asserting: .flatInRoots),
		.foldingMockRootCycleErrorReach: Unit(of: .record, asserting: .flatInRoots),
		.walkingMockRootCycleSubtrees: Unit(of: .record, asserting: .flatInRoots),
		.findingRecordsMockRootCycleWalksReach: Unit(of: .record, asserting: .flatInRoots),
		.findingMockRootCycleErrorSites: Unit(of: .record, asserting: .flatInRoots),
		.judgingValuesTiersOmit: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.judgingPublicMockTierOmissionsFromPlaces: Unit(of: .world, asserting: .noInteraction),
		.foldingFillSendability: Unit(of: .world, asserting: .noInteraction),
		.drawingFills: Unit(of: .world, asserting: .noInteraction),
		.walkingTreeForFills: Unit(of: .tree, asserting: .noInteraction),
		.readingFillTrees: Unit(of: .tree, asserting: .noInteraction),
		.findingReadsOfValuesPlacesLeaveOut: Unit(of: .tree, asserting: .noInteraction),
		.mergingFillFindings: Unit(of: .tree, asserting: .noInteraction),
		.findingFunctionsOfCarriedLevels: Unit(of: .tree, asserting: .noInteraction),
		.printingFillFindingsToOrder: Unit(of: .tree, asserting: .noInteraction),
		.printingLostValues: Unit(of: .tree, asserting: .noInteraction),
		.findingDeclarationsHiddenByReenteringCalls: Unit(of: .tree, asserting: .noInteraction),
		.resolvingWhatAPublicMocksModuleSees: Unit(of: .module, asserting: .flatInRoots),
		.findingOwedFacts: Unit(of: .world, asserting: .noInteraction),
		.readingFormsWhereAvailable: Unit(of: .tree, asserting: .listedDebt),
		.readingFormsWhereCallsMerge: Unit(of: .world, asserting: .noInteraction),
		.orderingCycleParameters: Unit(of: .world, asserting: .noInteraction),
		.foldingMockRootPinColumns: Unit(of: .module, asserting: .flatInRoots),
		// Folds each mock root's own world, as release 2.4.6 folds the receives its pins apply to: "Each mock root writes its own
		// tree" under "Listed growth debt". `SafeDIToolMockLibraryTypesGrowthTests` holds what it adds per mock and type.
		.foldingReceivesBeneathOwnLabel: Unit(of: .worldBuiltWhole, asserting: .listedDebt),
		.findingReceivesHandedOnInLoops: Unit(of: .world, asserting: .noInteraction),
		.foldingMockWorldColumns: Unit(of: .module, asserting: .flatInRoots),
		.findingMockRootPins: Unit(of: .world, asserting: .noInteraction),
		.claimingNamesBeneathHomes: Unit(of: .worldBuiltWhole, asserting: .listedDebt),
		.readingHandedMemosOfFilledCall: Unit(of: .world, asserting: .noInteraction),
		.makingPublicMockCallKey: Unit(of: .record, asserting: .flatInRoots),
		.makingFilledCallPlaceRecord: Unit(of: .record, asserting: .flatInRoots),
		.findingMockLoopMembers: Unit(of: .world, asserting: .noInteraction),
		.findingMockLoopLevelsBeneathEveryPlace: Unit(of: .world, asserting: .noInteraction),
		.askingWhetherFileIsOwn: Unit(of: .record, asserting: .flatInRoots),
		.askingWhichLabelsACallAnswersNil: Unit(of: .world, asserting: .noInteraction),
		.foldingRowsGraphForCandidacy: Unit(of: .record, asserting: .flatInRoots),
		.refusingMockWorldCandidatesForWantOfFact: Unit(of: .world, asserting: .noInteraction),
		.readingTopGraphsBeforeNames: Unit(of: .world, asserting: .noInteraction),
		.sharingFillFieldsAsPrefixes: Unit(of: .record, asserting: .flatInRoots),
		.findingPlacesSendableBuildersFill: Unit(of: .world, asserting: .noInteraction),
		.sizingClosableCycles: Unit(of: .world, asserting: .noInteraction),
		.findingLoopsEnteredWithSendableWay: Unit(of: .world, asserting: .noInteraction),
		.givingWorldIDs: Unit(of: .world, asserting: .noInteraction),
		.standingInForTests: Unit(of: .testOracle, asserting: .zeroWithoutSeams),
		.makingMockWorldTopGraphBatches: Unit(of: .module, asserting: .flatInRoots),
		.makingMockWorldTopGraphsBeforeNames: Unit(of: .world, asserting: .noInteraction),
		.readingMockWorldTopGraphsMadeBeforeNames: Unit(of: .world, asserting: .noInteraction),
		.handingOutMockWorldTopGraphs: Unit(of: .world, asserting: .noInteraction),
		.rebuildingTopGraphInputsForTests: Unit(of: .testOracle, asserting: .zeroWithoutSeams),
		.rebuildingTopGraphInputs: Unit(of: .world, asserting: .noInteraction),
		.readingParameterLabelsOfFacts: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.readingOverridesLocalParentChain: Unit(of: .world, asserting: .noInteraction),
		.climbingToSendableNodeHandedItsConfiguration: Unit(of: .world, asserting: .noInteraction),
		.findingAncestorsBuiltInSendableFunction: Unit(of: .world, asserting: .noInteraction),
		.findingCapturedOverridesLocals: Unit(of: .world, asserting: .noInteraction),
		.askingConfigurationFieldArgument: Unit(of: .world, asserting: .noInteraction),
		.collectingImportsOfLaidOutRoots: Unit(of: .world, asserting: .noInteraction),
		.collectingImportsOfHostedRows: Unit(of: .record, asserting: .flatInRoots),
		.buildingTypeFactsGraphs: Unit(of: .world, asserting: .noInteraction),
		.passingOptionalReads: Unit(of: .world, asserting: .noInteraction),
		.walkingMockWorldsForRows: Unit(of: .world, asserting: .noInteraction),
		.namingMockRoots: Unit(of: .world, asserting: .noInteraction),
		.namingMockRootsLeftOutOfRows: Unit(of: .world, asserting: .flatInRoots),
		.buildingMockWorldsSharedGraph: Unit(of: .module, asserting: .flatInRoots),
		.addingRoundToSharedGraph: Unit(of: .record, asserting: .flatInRoots),
		.findingSharedGraphOutcomes: Unit(of: .record, asserting: .flatInRoots),
		.writingMockWorldsRowColumns: Unit(of: .record, asserting: .noInteraction),
		.walkingCycleFunctionBodies: Unit(of: .world, asserting: .noInteraction),
		.mergingLabelsOfLoopBodies: Unit(of: .world, asserting: .noInteraction),
		.readingMentionedDeclarations: Unit(of: .module, asserting: .flatInRoots),
		.findingEntriesOfGroupsJoinedByTwins: Unit(of: .world, asserting: .noInteraction),
		.makingStatesInsideFills: Unit(of: .seam, asserting: .noInteraction),
		.findingSeamRouteChildren: Unit(of: .seam, asserting: .noInteraction),
		.readingPlacesOfEveryHoleType: Unit(of: .seam, asserting: .noInteraction),
		.walkingTreeForBuilders: Unit(of: .seam, asserting: .noInteraction),
		.walkingMockConfigurations: Unit(of: .world, asserting: .noInteraction),
		.layingOutMockWorldsSendableNamesPerPath: Unit(of: .module, asserting: .flatInRoots),
		.layingOutMockRootSendableNamesPerPath: Unit(of: .worldBuiltWhole, asserting: .listedDebt),
		.holdingWorldFacts: Unit(of: .world, asserting: .noInteraction),
		.indexingFormsAnswered: Unit(of: .world, asserting: .noInteraction),
		// Provisional, until the growth fuzzer confirms it: a fold's columns and its space are the IDs one world touches.
		.sizingWorldFoldColumns: Unit(of: .world, asserting: .noInteraction),
		.hashingWorldValues: Unit(of: .world, asserting: .noInteraction),
		.foldingMockWorldsSendableNames: Unit(of: .module, asserting: .flatInRoots),
		.foldingWorldCaptures: Unit(of: .productionRoot, asserting: .flatInRoots),
		.findingFillRouteWrappers: Unit(of: .module, asserting: .flatInRoots),
		.foldingReceivedCycleFacts: Unit(of: .module, asserting: .noInteraction),
		// Once per distinct way the module's mock roots enter a loop, however many of them enter it so.
		.foldingLoopReentries: Unit(of: .module, asserting: .flatInRoots),
		.readingLoopReentries: Unit(of: .world, asserting: .noInteraction),
		.askingMockRootWorld: Unit(of: .world, asserting: .noInteraction),
		.answeringFilledCalls: Unit(of: .world, asserting: .noInteraction),
		.expandingPrelayRows: Unit(of: .record, asserting: .flatInRoots),
		.expandingCleanWorldRows: Unit(of: .world, asserting: .noInteraction),
		.hidingOnlyIfAvailableReceives: Unit(of: .record, asserting: .noInteraction),
		.foldingOnlyIfAvailableCallContexts: Unit(of: .world, asserting: .noInteraction),
		.carryingLabelReadsByNameUp: Unit(of: .world, asserting: .noInteraction),
		.foldingTwoWaysParameters: Unit(of: .record, asserting: .flatInRoots),
		.readingLabelsOfBodiesWrappingMates: Unit(of: .record, asserting: .flatInRoots),
		.handingMatesOfMatesOn: Unit(of: .record, asserting: .boundedByOutput),
		.readingParametersOfMatesTriedFirst: Unit(of: .record, asserting: .flatInRoots),
		.readingParametersReceivedOnlyIfAvailable: Unit(of: .record, asserting: .flatInRoots),
		.foldingTwinsLabelsTakenBetween: Unit(of: .record, asserting: .flatInRoots),
		.foldingLabelsCallsAnswerApart: Unit(of: .record, asserting: .flatInRoots),
		.foldingEdgeBindingParameters: Unit(of: .world, asserting: .noInteraction),
		.joiningCycleLabelsNoCallAnswers: Unit(of: .record, asserting: .flatInRoots),
		.leavingOutFormsPlaceDeclares: Unit(of: .world, asserting: .noInteraction),
		.findingReceivesOfOwnLabel: Unit(of: .record, asserting: .flatInRoots),
		.gatheringFillReferences: Unit(of: .world, asserting: .noInteraction),
		.foldingMockRootWorldAnswers: Unit(of: .record, asserting: .flatInRoots),
		.foldingSharedDeclarationParents: Unit(of: .module, asserting: .flatInRoots),
		.answeringWorldParents: Unit(of: .world, asserting: .noInteraction),
		.makingMockWorldTopGraphs: Unit(of: .world, asserting: .noInteraction),
		.standingInForWorldsNotAdded: Unit(of: .world, asserting: .noInteraction),
		.findingMockWorldsRowArrivals: Unit(of: .record, asserting: .flatInRoots),
		.walkingMockWorldsRows: Unit(of: .world, asserting: .noInteraction),
		.matchingMockWorldsRows: Unit(of: .world, asserting: .noInteraction),
		.matchingReceivesWithParameters: Unit(of: .world, asserting: .noInteraction),
		.askingMockWorldsRowQuestions: Unit(of: .world, asserting: .noInteraction),
		.makingRecordFacts: Unit(of: .record, asserting: .flatInRoots),
		// Confirmed by the growth fuzzer (12-01 22:12Z): the module holds each declaration's rows
		// and edges once, however many worlds reach it, as it makes each record's facts once.
		// Each type's body is bound, its reads are answered, and its rows ordered, once per module. What each production root adds grows with
		// what it writes, since each root writes the functions of the types it builds.
		.bindingTypeBodies: Unit(of: .record, asserting: .flatInRoots),
		.comparingLibraryLevels: Unit(of: .record, asserting: .flatInRoots),
		.findingBuildsOnEveryWayToPlaces: Unit(of: .seam, asserting: .zeroWithoutSeams),
		.answeringReadsFromAbove: Unit(of: .record, asserting: .flatInRoots),
		.findingPlacesBuiltWithActors: Unit(of: .record, asserting: .flatInRoots),
		.orderingRowsOfTypeBodies: Unit(of: .record, asserting: .flatInRoots),
		// Each public mock with places of its own is walked and listed once, for what it writes, and what two build alike is
		// held once.
		.numberingFormsOfPublicMocks: Unit(of: .world, asserting: .noInteraction),
		.listingTreesOfPublicMocks: Unit(of: .world, asserting: .noInteraction),
		.holdingBodiesPublicMocksShare: Unit(of: .record, asserting: .flatInRoots),
		// Whether the module names both kinds of property is read from its types once, whichever root asks first.
		.findingWrappersAndSendableBuilders: Unit(of: .record, asserting: .flatInRoots),
		// Whether a call omits a parameter is read from each record as it comes into the table every root shares.
		// The functions that mocks share, the places of their loops and their configurations are the module's.
		.findingHomesOfMockTypes: Unit(of: .record, asserting: .flatInRoots),
		.findingInlinePlacesOfMockTypes: Unit(of: .record, asserting: .flatInRoots),
		.findingMockValuesAnsweredApart: Unit(of: .record, asserting: .flatInRoots),
		.findingPlacesOfMockTypes: Unit(of: .record, asserting: .flatInRoots),
		// Each mock whose module's loops build a type as two types reads the functions it writes.
		.findingLoopsOfMock: Unit(of: .world, asserting: .boundedByOutput),
		// Each mock follows the calls of the functions it writes.
		.findingFunctionsWithoutOverrides: Unit(of: .world, asserting: .boundedByOutput),
		.findingClosuresOfValues: Unit(of: .world, asserting: .boundedByOutput),
		.recordingConfigurationsOfMockTypes: Unit(of: .record, asserting: .flatInRoots),
		// Each mock reads what its own `mock()` takes.
		.readingForwardedValuesOfOverrides: Unit(of: .world, asserting: .boundedByOutput),
		.settlingReadsOfRoot: Unit(of: .productionRoot, asserting: .listedDebt),
		// Each mock hands its own calls what its own `mock()` takes.
		.settlingReadsOfMock: Unit(of: .world, asserting: .boundedByOutput),
		.writingLoopsOfRoot: Unit(of: .productionRoot, asserting: .listedDebt),
		// Each line a root writes is written once.
		.writingFunctionLines: Unit(of: .productionRoot, asserting: .boundedByOutput),
		.findingCapturesOfRoot: Unit(of: .productionRoot, asserting: .listedDebt),
		// The module declaration IDs no freeze gives (`TypeFactsModuleIDs.DeclarationBuilder`): a world's root and its own
		// slots, so what one world adds, never what another world's root adds.
		.numberingDeclarationsBeyondFreeze: Unit(of: .world, asserting: .noInteraction),
		// The edge rows of clean declarations, held once by the module as its other columns are; a world's own rows are
		// its dirty declarations'.
		.holdingEdgeColumns: Unit(of: .record, asserting: .flatInRoots),
		// A world spells a key only for the declarations its own places reorder.
		.keyingRowsReorderedByPlaces: Unit(of: .world, asserting: .noInteraction),
		// Each property's facts are made once per module, however many worlds give the property an ID.
		.makingModulePropertyFacts: Unit(of: .record, asserting: .flatInRoots),
		.makingRecordFactsMissingFromModule: Unit(of: .world, asserting: .noInteraction),
		// One store per run that no module store serves: per other module whose plans a module computes, per query view, and
		// one for the view that the callers of a module’s public mocks have of it, however many public mocks it holds.
		.makingRecordFactsStoreOfARun: Unit(of: .module, asserting: .flatInRoots),
		.makingFillSendabilityDispatchers: Unit(of: .record, asserting: .flatInRoots),
		.buildingMockWorldTopGraphInTask: Unit(of: .world, asserting: .noInteraction),
		// A world holds read columns only for what is not served from the module: listed as growing until its property facts
		// are the module's too (facts core: properties as module IDs).
		.holdingReadColumns: Unit(of: .record, asserting: .flatInRoots),
	]

	/// A shape: its smaller point, and its modules at any point.
	struct Shape: Sendable {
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
		/// Each step whose work per root grows with the roots, with its count at 4R.
		var superlinearInRoots = [String: Int]()
	}

	/// The work of `shape` at its four points, judged step by step against each step's unit.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func verdict(of shape: Shape) async throws -> Verdict {
		let r = shape.rootCount
		let t = shape.sharedCount
		var points = [[GenerationWork.Step: Int]]()
		var outputLines = [Int]()
		for (rootCount, sharedCount) in [(r, t), (2 * r, t), (r, 2 * t), (2 * r, 2 * t), (4 * r, t)] {
			let (work, lines) = try await work(of: shape.modules(rootCount, sharedCount))
			points.append(work)
			outputLines.append(lines)
		}
		let outputInteraction = outputLines[3] - outputLines[1] - outputLines[2] + outputLines[0]
		let addedRoots = Double(r)
		var verdict = Verdict()
		for step in GenerationWork.Step.allCases {
			let w = points.map { $0[step, default: 0] }
			let interaction = w[3] - w[1] - w[2] + w[0]
			// Per root, from R to 2R and from 2R to 4R.
			if Double(w[4] - w[1]) / (2 * addedRoots) > Double(w[1] - w[0]) / addedRoots * 1.05 + 1 {
				verdict.superlinearInRoots[step.rawValue] = w[4]
			}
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
	/// Every module's generated files, and the outcome of each mock root of each module that the mock worlds' pre-pass
	/// reported (`MockRootTreeSkipReport`), with every root that may be left unbuilt left so where `leavesTreesUnbuilt`,
	/// else built as a tree, under the switches `work(of:)` sets.
	private mutating func generatedFilesAndTreeSkips(of modules: [ModuleFixture], leavesTreesUnbuilt _: Bool) async throws -> ([String: [String: String]], [String: [String]]) {
		let (stream, continuation) = AsyncStream.makeStream(of: MockRootTreeSkipReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		var generatedFiles = [String: [String: String]]()
		try await NodeRecordsObservation.$laysOutRoots.withValue(false) {
			try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
					try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
						try await MockRootTreeSkipObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
							let output = try await executeSafeDIToolMultiModuleTest(
								modules: modules,
								integration: .moduleInfo,
								compileVerification: .skipped,
								filesToDelete: &filesMade,
							)
							for (name, module) in output.modules {
								generatedFiles[name] = module.generatedFiles
							}
						}
					}
				}
			}
		}
		continuation.finish()
		var treeSkips = [String: [String]]()
		for await report in stream {
			treeSkips[report.root, default: []].append(report.outcome)
		}
		return (generatedFiles, treeSkips)
	}

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(of modules: [ModuleFixture]) async throws -> ([GenerationWork.Step: Int], Int) {
		let workTotals = GenerationWorkTotals()
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		var outputLines = 0
		try await NodeRecordsObservation.$laysOutRoots.withValue(false) {
			try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
					try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
						try await GenerationWork.$observer.withValue(workTotals.observer) {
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
		var workByStep = [GenerationWork.Step: Int]()
		for work in workTotals.recorded {
			workByStep[work.step, default: 0] += work.elementCount
		}
		return (workByStep, outputLines)
	}

	/// The shape of the M80 generate-time row (`shape_m` in `Scripts/generate-time-check.py`): module `Base` declares T
	/// protocols; module `Feat` declares `F`, with a public mock, instantiating one of each; module `App` fulfills each and
	/// declares R mocked roots that each instantiate `F`, so that each root's mock calls `F`'s public mock and fills its T
	/// holes.
	static let callingPublicMock = Shape(rootCount: 3, sharedCount: 3) { rootCount, holeCount in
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
	static let rootsSharingChain = Shape(rootCount: 3, sharedCount: 3) { rootCount, chainLength in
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

	/// Two modules: `Feed` declares `Screen`, with a public mock, instantiating one service of each of T protocols; `App`
	/// fulfills each and declares R mocked roots that each instantiate `Screen` and a `Shared0` that builds a chain of T
	/// declarations, `Shared0` to `Shared<T − 1>`, so that each root's mock both holds what the roots share and calls
	/// `Screen`'s public mock, filling its T places.
	static let rootsSharingChainAndCallingPublicMock = Shape(rootCount: 3, sharedCount: 3) { rootCount, sharedCount in
		let screen = """
		\((0..<sharedCount).map { "public protocol Service\($0) {}" }.joined(separator: "\n"))

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    init(\((0..<sharedCount).map { "service\($0): Service\($0)" }.joined(separator: ", "))) {
		\((0..<sharedCount).map { "        self.service\($0) = service\($0)" }.joined(separator: "\n"))
		    }

		\((0..<sharedCount).map { "    @Instantiated let service\($0): Service\($0)" }.joined(separator: "\n"))
		}
		"""
		var app = [String]()
		for root in 0..<rootCount {
			app.append("""
			import Feed

			@Instantiable(generateMock: true)
			public final class Root\(root): Instantiable {
			    public init(screen: Screen, shared0: Shared0) {
			        self.screen = screen
			        self.shared0 = shared0
			    }

			    @Instantiated let screen: Screen
			    @Instantiated let shared0: Shared0
			}
			""")
		}
		for index in 0..<sharedCount {
			let body = index + 1 < sharedCount
				? "    public init(shared\(index + 1): Shared\(index + 1)) {\n        self.shared\(index + 1) = shared\(index + 1)\n    }\n\n    @Instantiated let shared\(index + 1): Shared\(index + 1)"
				: "    public init() {}"
			app.append("""
			@Instantiable
			public final class Shared\(index): Instantiable {
			\(body)
			}
			""")
			app.append("""
			import Feed

			@Instantiable(fulfillingAdditionalTypes: [Service\(index).self])
			public final class DefaultService\(index): Service\(index), Instantiable {
			    public init() {}
			}
			""")
		}
		return [
			ModuleFixture(name: "Feed", packageName: "App", swiftFileContent: [screen]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContent: app, dependencies: ["Feed"]),
		]
	}

	/// Module `Core` declares `Service`, whose `public` mock omits the `filter` its tree's `TokenCache` receives only if
	/// available; module `App` declares R mocked roots, each building its own chain of L types whose last builds `Service`,
	/// so that each root's mock calls `Service`'s public mock, whose tier omits a parameter nothing provides.
	/// Module `Core` declares `callCount` public mocks, each of whose tiers omits a value of its own label that a type it
	/// builds receives only if available, each in a file of its own, whose names put the files in an order turned by
	/// `rotation`; module `Mid` declares `Outer`, with a public mock, instantiating each; module `App` declares a mocked root
	/// instantiating `Outer`, whose mock calls `Outer`'s public mock.
	static func publicMockCallingOmittingMocks(callCount: Int, rotation: Int) -> [ModuleFixture] {
		var core = [String: String]()
		for call in 0..<callCount {
			let position = (call + rotation) % callCount
			let fileName = "F" + String(repeating: "0", count: 2 - String(position).count) + "\(position)_Service\(call).swift"
			core[fileName] = """
			import SafeDI

			@Instantiable
			package struct TokenCache\(call): Instantiable {
			    package init(filter\(call): [\(call + 1) of Int]?) {
			        self.filter\(call) = filter\(call)
			    }

			    @Received(onlyIfAvailable: true) let filter\(call): [\(call + 1) of Int]?
			}

			@Instantiable(generateMock: .public)
			public struct Service\(call): Instantiable {
			    package init(tokenCache\(call): TokenCache\(call)) {
			        self.tokenCache\(call) = tokenCache\(call)
			    }

			    @Instantiated let tokenCache\(call): TokenCache\(call)
			}
			"""
		}
		let services = (0..<callCount).map { (label: "service\($0)", type: "Service\($0)") }
		let outer = """
		import Core
		import SafeDI

		@Instantiable(generateMock: .public)
		public struct Outer: Instantiable {
		    package init(\(services.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(services.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(services.map { "    @Instantiated let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}
		"""
		let app = """
		import Mid
		import SafeDI

		@Instantiable(generateMock: true)
		public struct AppRoot: Instantiable {
		    public init(outer: Outer) {
		        self.outer = outer
		    }

		    @Instantiated let outer: Outer
		}
		"""
		return [
			ModuleFixture(name: "Core", packageName: "pkg", swiftFileContentByFilePath: core),
			ModuleFixture(name: "Mid", packageName: "mid", swiftFileContentByFilePath: ["Outer.swift": outer], dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: ["AppRoot.swift": app], dependencies: ["Core", "Mid"]),
		]
	}

	static func rootsCallingOmittingMock(rootCount: Int, chainLength: Int) -> [ModuleFixture] {
		let core = """
		import SafeDI

		@Instantiable
		package struct TokenCache: Instantiable {
		    package init(filter: [3 of Int]?) {
		        self.filter = filter
		    }

		    @Received(onlyIfAvailable: true) let filter: [3 of Int]?
		}

		@Instantiable(generateMock: .public)
		public struct Service: Instantiable {
		    package init(tokenCache: TokenCache) {
		        self.tokenCache = tokenCache
		    }

		    @Instantiated let tokenCache: TokenCache
		}
		"""
		let app = (0..<rootCount).map { root in
			let links = (0..<chainLength).map { link in
				let next = link + 1 < chainLength ? (label: "link\(link + 1)", type: "Link\(root)x\(link + 1)") : (label: "service", type: "Service")
				return """
				@Instantiable
				public struct Link\(root)x\(link): Instantiable {
				    public init(\(next.label): \(next.type)) {
				        self.\(next.label) = \(next.label)
				    }

				    @Instantiated let \(next.label): \(next.type)
				}
				"""
			}
			return """
			import Core
			import SafeDI

			@Instantiable(generateMock: true)
			public struct Root\(root): Instantiable {
			    public init(link0: Link\(root)x0) {
			        self.link0 = link0
			    }

			    @Instantiated let link0: Link\(root)x0
			}

			""" + links.joined(separator: "\n\n")
		}
		return [
			ModuleFixture(name: "Core", packageName: "pkg", swiftFileContent: [core]),
			ModuleFixture(name: "App", packageName: "app", swiftFileContent: app, dependencies: ["Core"]),
		]
	}
}
