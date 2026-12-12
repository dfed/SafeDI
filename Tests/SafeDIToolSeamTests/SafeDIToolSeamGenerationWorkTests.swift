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

/// How the work of generating a seam grows with the paths to its places. Each step `GenerationWork` counts once did work
/// that grew with the square of a seam's places, so that a seam reached along thousands of paths took minutes to
/// generate; the work is counted, not timed, so that the check is the same on every machine and every run. Each step
/// counts its work where a scope, fill, builder or name takes what it consults, so a step that builds or scans a
/// collection again for each of them counts that work, whatever the step's own code reports.
struct SafeDIToolSeamGenerationWorkTests: ~Copyable {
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsEachCountedStepNoFasterThanThePathsToThePlaces_whenSeamReachesItsPlacesAlongManyPaths() async throws {
		// Shape E (`SafeDIToolSeamScopeByTypeTests.shapeEModules`) triples the paths to the places with each layer of screens,
		// whether the places are the models' own or in the fills of a seam each model calls. A step whose work grew with the
		// square of the places grew nine times with each layer where its names grow with the paths, as they do when every
		// path reaches screens of its own; where its names grow with the layers instead, it grew only a little faster than
		// the paths.
		// The type key lays out production roots, not seams: `SafeDIToolTypeKeyViewTests` counts its views. The search for
		// root functions runs while code is emitted, where a seam whose signature takes more than one pass starts code it
		// then discards, which records or not as tasks are scheduled; `SafeDIToolTypeKeyViewTests` counts it on production
		// roots, which take one pass, as it does the type key's checks of reads at every member.
		// A lookup in the construction memo asks the candidates its context answers alike, whatever the shape:
		// `SafeDIToolConstructionMemoTests` counts them on a tree with cycles, and the reads it files entries under on a chain.
		// The walk that collects the types a tree builds visits each generator once, and places of a seam's tree with
		// holes share none: `SafeDIToolFulfillerImportTests` counts it on a production root whose places share generators.
		// Finding the carrier a sibling requires grows with the children of one scope, which shape E does not grow: the test
		// below counts it on a seam whose own type builds many children.
		// The walk that finds the values a seam tier omits enters only a subtree that holds a call omitting a parameter or a
		// scope closing a lazy cycle, which shape E has neither of: the test of layers of screens below counts it. The place
		// graph that judges a seam's own tree in its place is drafted only to such calls: the same test counts it, and
		// `SafeDIToolSeamLazyCycleTests` counts a seam's tree that falls back to the walk.
		// Reading a fill's tree and finding what calls inside a fill hide hand each scope a copy of what is above it, so their
		// work grows with the paths times the layers, as 2.4.1's walks of the same trees did; the fill channel of the per-type
		// facts (`TypeFactsGraph`), which judges fills without the tree, removes both walks.
		// Finding the value each receive is handed runs for `query graph` alone: `SafeDIToolQueryGraphTests` counts it on
		// layers of screens that open screens of the next layer.
		// Resolving what a public mock's module sees runs only for a mock beneath another module's public mock built inline:
		// `SafeDIToolCallingMockInlineHoleBuilderTests` counts it on a public mock that holds many places.
		// Finding the facts producers owe each declaration grows with a world's declarations, not with a seam's places:
		// `SafeDIToolTypeFactsStorageTests` counts it on a chain of declarations.
		// Naming the rows beneath homes runs only where a test writes homes: `SafeDIToolMockBuilderHomesTests` counts it on
		// mock roots that each call one home over a chain of rows. Folding the pin columns of the declarations mock roots
		// share, and finding each mock world's pins through them, run only where mock worlds are shared, which no seam shape
		// here turns on: `SafeDIToolMockWorldSharingTests` counts both in
		// `generate_findsPinsInWorkThatDoesNotGrowWithSharedChain_whenMockRootIsAdded`. Writing the mock worlds' rows'
		// columns by variant runs there too: the same suite counts it in
		// `generate_writesRowColumnsGrowingWithTheWorldsNotTheRows_whenEachOfKRootsSharesChainOfKLinks`. Folding the module's
		// `Sendable` configuration names over its mock worlds runs there too: `SafeDIToolMockRootNamesFromFactsTests` counts it
		// in `generate_foldsRingWithChordsAsOneComponent_whenRingGrows`.
		// Ordering a mock root's promoted children on promotion's records path, and folding the facts that path reads once per
		// mock scope map, run for mock roots alone: `SafeDIToolMockRootPromotionRecordsTests` counts both on mock roots over a
		// growing chain.
		// Folding a per-type plan's `@Sendable` captures runs only for a root laid out from its plan, which no seam's tree is:
		// `SafeDIToolPerTypePlanShapesTests` counts it on layers of screens that open the layer above.
		// The steps of the loop over a module's mock roots count what each mock root added to a module costs, which grows
		// with the trees the roots share, not with a seam's paths: `SafeDIToolMockRootLoopWorkTests` counts them.
		// Ordering a cycle function's parameters runs only in a world that holds a cycle, which no shape does, since only such a
		// world has the cycle facts the order takes: `SafeDIToolTypeFactsStorageTests` counts it on a chain inside a lazy
		// cycle, and counts none on a tree without one.
		// Holding a world's facts grows with the world's declarations: `SafeDIToolTypeFactsStorageTests` counts it on a chain.
		// Searching a small cycle exactly for the dependencies a mock root's tree names hide runs only for mock roots whose
		// hidden dependency's bounds differ on a cycle, which no seam shape here draws: `SafeDIToolPerRootScalingTests` judges
		// it on mock roots, per world.
		// Walking the bodies of the functions lazy cycles close on runs only in a world that holds a cycle, as ordering their
		// parameters does: `SafeDIToolSeamHoleCycleParameterFormsTests` counts it on layers of builders inside a cycle.
		// Hashing a world's values grows with the world's declarations: `SafeDIToolTypeFactsStorageTests` counts it on a chain.
		// Joining what called functions capture grows with a type key layout's classes, not with a seam's places:
		// `SafeDIToolNodeRecordsCycleTests` counts it on a chain above a loop member's `_received` function.
		// Folding a per-type plan's `@Sendable` captures runs only for a root laid out from its plan, which no seam's tree is:
		// `SafeDIToolPerTypePlanShapesTests` counts it on layers of screens that open the layer above.
		// Collecting a cycle's declarations from the facts runs only in a world that holds a lazy cycle, which no shape does:
		// the test of layers of screens below counts it beside the tree's.
		// Folding the parameters of a cycle member built two ways, and joining to them the labels a variant takes that no call
		// answers, run only in a production world that holds a lazy cycle, which no shape does: `SafeDIToolNodeRecordsCycleTests`
		// counts each on a root holding a growing number of such cycles.
		// Answering filled calls from the facts runs only for the fill findings a test observes, or for a mock root's calls:
		// `SafeDIToolMockRootTreeSkipTests` counts it.
		// Placing the nodes on routes to a hole reached along several paths runs where a seam's own root is laid out from
		// node records, which no run of `generate` here does: only a test that compares the records with the tree makes them,
		// and it counts none of their work.
		// Presenting passed-up places by the tree's walk is a fallback no shape takes: its count stays zero.
		// Folding what mock roots' worlds cannot answer yes to runs only for mock roots: `SafeDIToolMockWorldAnswersFoldTests`
		// counts it on mock roots that share a chain.
		// The mock worlds' shared graph, its rounds, outcomes and parents, and each world's walk of its rows run only where a
		// module shares mock worlds, which no seam shape does: `SafeDIToolMockWorldsTableTests` and `SafeDIToolMockWorldsRowsTests` count them,
		// and `SafeDIToolMockWorldsLayoutTests` counts the candidacy read from the rows graph.
		// Answering whether a mock root's calls that fill builders need its tree runs only for mock roots:
		// `SafeDIToolMockRootTreeSkipTests` counts it on roots that make one call
		// (`mock_judgesFillsOfOneCallOnceForTheModule_whenManyRootsMakeTheCall`).
		// Making a record's facts missing from the module's store, and building a mock world's top graph in a task, run only
		// in the mock driver's lowering and top-graph tasks: `SafeDIToolMockRootTreeSkipTests` counts the first in
		// `mock_makesRecordFactsOnceForTheModule_whenManyRootsMakeOneCall` and the second in
		// `mock_buildsOnlyTheWorldsAskedForEachInATaskOfItsOwn_whenManyRootsMakeOneCall`.
		// Reading the memos handed a filled call's fills runs only where records of filled calls are made, which no run of
		// `generate` here makes: `SafeDIToolNodeRecordsHandedMemoTests` counts it on a root making a growing number of calls,
		// and `SafeDIToolPerRootScalingTests` judges it on mock roots.
		// Finding the callers of a world's variants, counting the routes to its declarations and finding their first variants run
		// only there too: `SafeDIToolNodeRecordsHandedMemoTests` counts each on a root making a growing number of calls.
		// Spelling a fill's function of a call of another module's public mock runs only for mock roots:
		// `SafeDIToolCallingMockHoleBuilderTests` counts it on twenty roots that make one call
		// (`mock_spellsEachFillFunctionOncePerModule_whenTwentyRootsMakeCallOfOneKey`).
		// Spelling the statements such a call declares before its guard runs only for mock roots too:
		// `SafeDIToolMockRootTreeSkipTests` counts it on twenty roots that make one call
		// (`mock_spellsCallsStatementsOnceForTwentyRootsLeftUnbuilt_whenEachRootMakesTheCall`), which counts the listing of
		// the families such calls fill, and the making of the builders `mock()` takes for them, too.
		// Making the record-facts store of a run no module store serves runs only where a module computes another module's
		// public mock plans, or for `query needs`: `SafeDIToolPublicMockPlanWorldTests` and `SafeDIToolQueryTests` count it.
		// Finding a world's cycle entries runs only where a hole sits beside a call on a cycle, which no seam shape here
		// draws: `SafeDIToolSeamHoleNodeRecordsTests` counts it on a ring whose every member declares such a hole
		// (`generate_findsCycleEntriesOncePerWorld_whenEveryMemberOfARingDeclaresAHoleBesideACall`).
		// Reading an override's local parent chain runs only while a mock is built, which no seam shape counts:
		// `SafeDIToolDeepTreeTests` counts it once per node on a chain of features under a type whose mock is generated
		// (`run_readsEachNodesParentChainOnce_whenTypeWhoseMockIsGeneratedStartsAChainOfFeaturesEachInstantiatingTheNext`),
		// and `SafeDIToolPerRootScalingTests` judges it on mock roots.
		// Climbing a node's parent chain to its `@Sendable` node runs only while a mock is built too: `SafeDIToolDeepTreeTests`
		// counts it once per node on the same chain
		// (`run_climbsEachNodesParentChainToSendableNodeOnce_whenTypeWhoseMockIsGeneratedStartsAChainOfFeaturesEachInstantiatingTheNext`).
		// Finding the fields of a call's places for the capture fold runs only where a world's call fills a place inside a
		// `@Sendable` function, which no seam shape here draws: `SafeDIToolPerRootScalingTests` judges it on mock roots.
		// The tree's walks of a seam's fills and receivers (gathering a call's fills, finding the fill that stands for a place,
		// collecting builder function names, finding seam receivers, walking the tree for fills, reading fill trees, finding
		// declarations hidden by reentering calls and reading forms where available) went with the tree: no seam shape here
		// counts them.
		// Folding the labels a function takes for the twins a call closes on it from runs only where a cycle closes on a twin
		// in a world built two ways, which no seam shape here draws: `SafeDIToolNodeRecordsCycleTests` counts it
		// (`generate_foldsTwinsLabelsTakenBetweenLinearlyInWhatEachFamilyDeclares_whenFamiliesDepthOrLabelsGrow`).
		let seamSteps = Set(GenerationWork.Step.allCases).subtracting([.gatheringFillsOfACall, .findingFillThatStandsForPlace, .collectingBuilderFunctionNames, .findingSeamReceivers, .walkingTreeForFills, .readingFillTrees, .findingDeclarationsHiddenByReenteringCalls, .readingFormsWhereAvailable, .climbingToSendableNodeHandedItsConfiguration, .findingAncestorsBuiltInSendableFunction, .holdingModuleGraphColumns, .holdingModuleReadColumns, .holdingEdgeColumns, .holdingReadColumns, .claimingNamesBeneathHomes, .layingOutTypeKeyViews, .findingRootFunctions, .checkingReadsAtEveryMember, .askingMemoCandidates, .filingMemoEntryReads, .collectingTypesOfATree, .collectingDeclarationsOfACycle, .findingCarrierASiblingRequires, .findingReceivedValueSupplies, .resolvingWhatAPublicMocksModuleSees, .findingOwedFacts, .foldingMockRootPinColumns, .findingMockRootPins, .buildingTypeFactsGraphs, .walkingMockWorldsForRows, .namingMockRoots, .namingMockRootsLeftOutOfRows, .buildingMockWorldsSharedGraph, .addingRoundToSharedGraph, .findingSharedGraphOutcomes, .foldingSharedDeclarationParents, .answeringWorldParents, .makingMockWorldTopGraphs, .standingInForWorldsNotAdded, .findingMockWorldsRowArrivals, .walkingMockWorldsRows, .matchingMockWorldsRows, .askingMockWorldsRowQuestions, .writingMockWorldsRowColumns, .foldingWorldCaptures, .findingFillRouteWrappers, .foldingReceivedCycleFacts, .askingMockRootWorld, .foldingMockWorldColumns, .buildingMockRootWorld, .readingMockTreeNamesReach, .readingMockTreeNamesInGenerationOrder, .readingMockTreeNamesInDeclarationOrder, .readingMockTreeNamesHidden, .searchingMockTreeNamesHiddenOnCycle, .readingMockRootInputs, .scanningMockWorldForErased, .foldingMockSendableConfigurations, .findingMockSendableCapture, .readingOverridesLocalParentChain, .findingCapturedOverridesLocals, .promotingMockRoot, .expandingPrelayRows, .expandingCleanWorldRows, .orderingCycleParameters, .walkingCycleFunctionBodies, .holdingWorldFacts, .sizingWorldFoldColumns, .hashingWorldValues, .sharingFillFieldsAsPrefixes, .givingWorldIDs, .hidingOnlyIfAvailableReceives, .foldingOnlyIfAvailableCallContexts, .carryingLabelReadsByNameUp, .findingRootEnumOfAFamily, .judgingSeamTierOmissionsFromPlaces, .judgingPublicMockTierOmissionsFromPlaces, .findingDispatchersOfAFilledCall, .makingRecordsOfAFilledCall, .readingHandedMemosOfFilledCall, .foldingMockWorldsSendableNames, .foldingMockRootWorldAnswers, .collectingImportsOfLaidOutRoots, .collectingImportsOfHostedRows, .presentingPassedUpPlacesByTreeWalk, .collectingCycleReentriesFromFacts, .placingHolesOnSeveralPaths, .placingRoutesToHolesOnSeveralPaths, .joiningCapturesOfCalledFunctions, .foldingTwoWaysParameters, .foldingTwinsLabelsTakenBetween, .joiningCycleLabelsNoCallAnswers, .answeringFilledCalls, .makingRecordFactsMissingFromModule, .makingRecordFactsStoreOfARun, .buildingMockWorldTopGraphInTask, .makingMockWorldTopGraphBatches, .rebuildingTopGraphInputs, .spellingFillFunction, .spellingFilledCallStatements, .makingFilledCallPlaceRecord, .findingMockLoopMembers, .findingMockLoopLevelsBeneathEveryPlace, .makingPublicMockCallKey, .listingFilledFamiliesOfCalls, .makingBuildersOfFilledFamilies, .foldingRowsGraphForCandidacy, .checkingHandWrittenMocksOfMockTree, .refusingMockWorldCandidatesForWantOfFact, .readingTopGraphsBeforeNames, .askingWhetherFileIsOwn, .askingConfigurationFieldArgument, .standingInForTests, .readingParameterLabelsOfFacts, .makingMockWorldTopGraphsBeforeNames, .handingOutMockWorldTopGraphs, .readingMockWorldTopGraphsMadeBeforeNames, .rebuildingTopGraphInputsForTests, .orderingPromotedChildren, .foldingPromotionRecordFacts, .foldingMockRootCycleSubtrees, .foldingMockRootCycleLabelReach, .validatingMockRootChildrenRequiringEachOther, .foldingPromotedTreesHiddenReceives, .walkingMockRootCycleSubtrees, .foldingMockRootCycleErrorReach, .findingCallersOfVariants, .indexingOwnDeclarationsByLabel, .countingRoutesOfDeclarations, .findingSendableAutoclosureExtractionNodes, .findingRecordsMockRootCycleWalksReach, .findingMockRootCycleErrorSites, .checkingForwardedPropertiesOfMockTree, .readingMockRootBuiltNodes, .findingPublicMockActorExtractionLocals, .closingTwinsInMockTreeNamesReach, .findingInlinePlaceBuildersOfMockRoot, .foldingEdgeBindingParameters, .walkingMockConfigurations, .layingOutMockWorldsSendableNamesPerPath, .layingOutMockRootSendableNamesPerPath])
		var countedSteps = Set<GenerationWork.Step>()
		for shape in Shape.allCases {
			var measures = [Measure]()
			for screenCount in Self.screenCounts {
				let shapeMeasure = try await measure(screenCount: screenCount, shape: shape)
				measures.append(shapeMeasure)
			}
			for (smaller, larger) in zip(measures, measures.dropFirst()) {
				let pathGrowth = Double(larger.pathCount) / Double(smaller.pathCount)
				let layerGrowth = Double(larger.layerCount) / Double(smaller.layerCount)
				for step in GenerationWork.Step.allCases where seamSteps.contains(step) {
					let smallerWork = smaller.workByStep[step, default: 0]
					let largerWork = larger.workByStep[step, default: 0]
					guard smallerWork > 0 else {
						#expect(largerWork == 0, "\(shape) counts no work for \(step.rawValue) along \(smaller.pathCount) paths, and \(largerWork) along \(larger.pathCount)")
						continue
					}
					countedSteps.insert(step)
					let workGrowth = Double(largerWork) / Double(smallerWork)
					let growthOfWhatTheStepVisits = Self.stepsCopyingWhatIsAbove.contains(step) ? pathGrowth * layerGrowth : pathGrowth
					#expect(
						workGrowth <= growthOfWhatTheStepVisits * Self.maximumWorkGrowthPerPathGrowth,
						"\(shape): \(step.rawValue) does \(smallerWork) units of work along \(smaller.pathCount) paths and \(largerWork) along \(larger.pathCount): \(String(format: "%.2f", workGrowth))× the work for \(String(format: "%.2f", pathGrowth))× the paths",
					)
				}
			}
		}
		#expect(seamSteps.subtracting(countedSteps).isEmpty, "No shape counts work for \(seamSteps.subtracting(countedSteps).map(\.rawValue).sorted())")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_makesEachSharedRecordsFactsOncePerRun_whenEverySeamBuildsTheSameFeatureGraph() async throws {
		// Every seam of the module builds the same eight types. Each signature pass that reads its seam from its facts reads
		// the facts of each record its seam reaches: with one store per pass, eight seams made the eight types' facts eight
		// times, and sixteen seams sixteen times. The run makes the facts of the base map's records once, before its
		// components fan out, so that a pass makes only those of the records it freezes anew: its seam's root, one per seam.
		var made = [[GenerationWork.Step: Int]]()
		for seamCount in [8, 16] {
			var fixture = [String]()
			for shared in 0..<8 {
				fixture.append(seamFixtureType(named: "Shared\(shared)", declarations: shared < 7 ? ["@Instantiated let shared\(shared + 1): Shared\(shared + 1)"] : []))
			}
			for seam in 0..<seamCount {
				fixture.append(seamFixtureType(named: "Screen\(seam)", isSeam: true, declarations: ["@Instantiated let shared0: Shared0"]))
			}
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) { [fixture] in
				_ = try await executeSafeDIToolTest(
					swiftFileContent: [fixture.joined(separator: "\n\n")],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: seamCount != 8,
					moduleMembershipArguments: ["--module-name", "Feature"],
					generatesAsRunNoTestObserves: true,
				)
			}
			var workByStep = [GenerationWork.Step: Int]()
			for work in workTotals.recorded where work.step == .makingRecordFacts || work.step == .makingRecordFactsMissingFromModule {
				workByStep[work.step, default: 0] += work.elementCount
			}
			made.append(workByStep)
		}
		#expect(made == [
			[.makingRecordFacts: 8, .makingRecordFactsMissingFromModule: 8],
			[.makingRecordFacts: 8, .makingRecordFactsMissingFromModule: 16],
		])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_asksEachSeamsRecordsInWorkLinearInSeams_whenEverySeamHoldsHoleBesideCallOfNextSeam() async throws {
		// Seams `Home0` to `Home{count - 1}` each hold a hole site beside a call of the next seam, and `App`'s `Fill{index}`
		// fills each place. No test observes node records here, as in a build, and every seam's own root asks its records,
		// from its facts: the facts its records are made of add the same work per seam, 3, and 1 is made once per run, so
		// that work grows with the seams and no faster.
		var work = [Int]()
		for count in [8, 16, 32] {
			var feature = [String]()
			var app = [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home0: Home0"])]
			for index in 0..<count {
				feature.append("public protocol Held\(index) {}")
				let next = index + 1 < count ? ["@Instantiated let home\(index + 1): Home\(index + 1)"] : []
				feature.append(seamFixtureType(named: "Home\(index)", isSeam: true, declarations: ["@Instantiated let held\(index): any Held\(index)"] + next))
				app.append(SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Fill\(index)", fulfilling: "Held\(index)", declarations: []))
			}
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(
					modules: SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app),
					integration: .moduleInfo,
					compileVerification: count == 8 ? .recordingIssues : .skipped,
					filesToDelete: &filesToDelete,
				)
			}
			var total = 0
			for generationWork in workTotals.recorded where generationWork.step == .makingRecordFacts {
				total += generationWork.elementCount
			}
			work.append(total)
		}
		#expect(work == [25, 49, 97])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reachesEachSeamComponentsTypesInWorkLinearInDepth_whenEverySeamInstantiatesTheNext() async throws {
		// Seams `Seam0` to `Seam{depth - 1}` of one module each receive `Service` and instantiate the next, under a root that
		// builds `Service` and `Seam0`. Each seam is a component of its own, whose reach is walked once to place it in a level
		// and once as it is settled. A reach through every seam beneath walked the whole chain below each seam, work that grew
		// with the square of the depth, 72, 272 and 1,056 at depths 8, 16 and 32; stopping at the seam each one calls walks
		// its own tree alone: the seam and the next seam (`Service` is received), twice, but for the last seam, which calls
		// none.
		var work = [Int]()
		for depth in [8, 16, 32] {
			var files = [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let service: Service", "@Instantiated let seam0: Seam0"]),
				seamFixtureType(named: "Service", declarations: []),
			]
			for index in 0..<depth {
				let next = index + 1 < depth ? ["@Instantiated let seam\(index + 1): Seam\(index + 1)"] : []
				files.append(seamFixtureType(named: "Seam\(index)", isSeam: true, declarations: ["@Received let service: Service"] + next))
			}
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: files,
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: depth != 8,
				)
			}
			continuation.finish()
			var count = 0
			for await generationWork in stream where generationWork.step == .reachingTypesOfSeamComponent {
				count += generationWork.elementCount
			}
			work.append(count)
		}
		#expect(work == [30, 62, 126])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsFillsBeneathCalledSeamsInWorkLinearInDepth_whenEverySeamCallsAnotherModulesSeamWhosePlaceFillBuildsSeam() async throws {
		// `App`'s seams `Home0` to `Home{depth - 1}` each call `Feature`'s seam `Hole` and the next, and `App`'s `Fill` fills
		// `Hole`'s place `held` with a tree that calls `App`'s seam `Leaf`. Every home reaches `Fill` only beneath `Hole`, so
		// each asks whether it does: the walk answers at `Hole`, or at the next home, answered before, and so visits two nodes
		// per home. Each home's reach also takes `Fill`'s tree, and `Leaf` is placed in a level before every home.
		var work = [[Int]]()
		for depth in [4, 8, 16] {
			let feature = [
				"public protocol Held {}",
				seamFixtureType(named: "Hole", isSeam: true, declarations: ["@Instantiated let held: any Held"]),
			]
			var app = [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home0: Home0"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Fill", fulfilling: "Held", declarations: ["@Instantiated let leaf: Leaf"]),
				seamFixtureType(named: "Leaf", isSeam: true, declarations: ["@Instantiated let part: Part"]),
				seamFixtureType(named: "Part", declarations: []),
			]
			for index in 0..<depth {
				let next = index + 1 < depth ? ["@Instantiated let home\(index + 1): Home\(index + 1)"] : []
				app.append(seamFixtureType(named: "Home\(index)", isSeam: true, declarations: ["@Instantiated let hole: Hole"] + next))
			}
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				_ = try await executeSafeDIToolMultiModuleTest(
					modules: SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app),
					integration: .moduleInfo,
					compileVerification: depth == 4 ? .recordingIssues : .skipped,
					filesToDelete: &filesToDelete,
				)
			}
			continuation.finish()
			var reached = 0
			var visited = 0
			for await generationWork in stream {
				switch generationWork.step {
				case .reachingTypesOfSeamComponent:
					reached += generationWork.elementCount
				case .findingFillsBeneathCalledSeams:
					visited += generationWork.elementCount
				default:
					break
				}
			}
			work.append([reached, visited])
		}
		#expect(work == [[38, 8], [70, 16], [134, 32]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsFillOfCalledSeamInOwnComponent_whenSeamBuildsTheFillingTypeItself() async throws {
		// `App`'s seam `Home` calls `Feature`'s seam `Hole`, whose place `held` `App`'s `Fill` fills, and builds a `Fill` of
		// its own: its own trees reach `Fill`, so the walk answers at `Home`'s component and visits no seam beneath it.
		let feature = [
			"public protocol Held {}",
			seamFixtureType(named: "Hole", isSeam: true, declarations: ["@Instantiated let held: any Held"]),
		]
		let app = [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home: Home"]),
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Fill", fulfilling: "Held", declarations: []),
			seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let fill: Fill", "@Instantiated let hole: Hole"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app),
				integration: .moduleInfo,
				compileVerification: .recordingIssues,
				filesToDelete: &filesToDelete,
			)
		}
		continuation.finish()
		var visited = [Int]()
		for await generationWork in stream where generationWork.step == .findingFillsBeneathCalledSeams {
			visited.append(generationWork.elementCount)
		}
		#expect(visited == [1])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_settlesSeam_whenTypeFillingPlaceOfAnotherModulesSeamItCallsBuildsItAgain() async throws {
		// `App`'s seam `Home` calls `Feature`'s seam `Hole`, whose place `held` `App`'s `Fill` fills with a tree that builds
		// `Home` again through an instantiator: the seams beneath `Hole` lead back into `Home`'s own component, which is placed
		// in a level after none of its own.
		let feature = [
			"public protocol Held {}",
			seamFixtureType(named: "Hole", isSeam: true, declarations: ["@Instantiated let held: any Held"]),
		]
		let app = [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home: Home"]),
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Fill", fulfilling: "Held", declarations: ["@Instantiated let homeBuilder: Instantiator<Home>"]),
			seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let hole: Hole"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app),
			integration: .moduleInfo,
			compileVerification: .recordingIssues,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Home {
		    /// Code you write and code SafeDI generates can both call this initializer.
		    public init() {
		        @inline(never) func __safeDI_heldBuilder_Hole_held() -> any Held {
		            @inline(never) func __safeDI_held() -> Fill {
		                @inline(never) func __safeDI_homeBuilder() -> Home {
		                    _ = Home.__safeDI_Home_CBF29CE484222325.self
		                    return Home()
		                }
		                let homeBuilder = Instantiator<Home>(__safeDI_homeBuilder)
		                return Fill(homeBuilder: homeBuilder)
		            }
		            let held: any Held = __safeDI_held()
		            return held
		        }
		        @inline(never) func __safeDI_heldBuilder_Hole() -> Hole.__safeDI_HeldCarrier<any Held> {
		            .init(held: { __safeDI_heldBuilder_Hole_held() })
		        }
		        @inline(never) func __safeDI_hole() -> Hole {
		            _ = Hole.__safeDI_Hole_DAB8659B2A2B8195.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Hole(__safeDI_heldBuilder: __safeDI_heldBuilder_Hole())
		        }
		        let hole: Hole = __safeDI_hole()
		        self.init(hole: hole)
		    }
		}

		extension Home {
		    public enum __safeDI_Home_CBF29CE484222325 {}
		}

		extension Root {
		    public init() {
		        func __safeDI_home() -> Home {
		            _ = Home.__safeDI_Home_CBF29CE484222325.self
		            return Home()
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsRootFunctionsInWorkLinearInDepth_whenFillsNestDeep() async throws {
		// Seams `Home0` to `Home{depth - 1}` each hold a place `App`'s `Fill{index}` fills, and each fill but the last calls
		// the next seam, so the call to each seam is nested in every fill before it. Each call's place lists the root
		// functions its plan reaches, and that search read the plan of every call nested in it, so it read the calls nested
		// k deep k times: work that grew with the square of the depth, 1,279, 4,691 and 17,851 at depths 8, 16 and 32.
		var work = [Int]()
		for depth in [8, 16, 32] {
			var feature = [String]()
			var app = [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home0: Home0"])]
			for index in 0..<depth {
				feature.append("public protocol Held\(index) {}")
				feature.append(seamFixtureType(named: "Home\(index)", isSeam: true, declarations: ["@Instantiated let held\(index): any Held\(index)"]))
				let declarations = index + 1 < depth ? ["@Instantiated let home\(index + 1): Home\(index + 1)"] : []
				app.append(SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Fill\(index)", fulfilling: "Held\(index)", declarations: declarations))
			}
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(
					modules: SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app),
					integration: .moduleInfo,
					compileVerification: depth == 8 ? .recordingIssues : .skipped,
					filesToDelete: &filesToDelete,
				)
			}
			var count = 0
			for generationWork in workTotals.recorded where generationWork.step == .findingRootFunctions {
				count += generationWork.elementCount
			}
			work.append(count)
		}
		// A call's place lists the root functions of the calls nested in it, which a call holding it takes as listed: each
		// level adds what its own call and fill hold, and the root's hoisting reads every level once. The last fill builds one
		// constant in line, which is spelled without a layout and read for none (`TypeKeyBody.statementBuiltInLineReadingNothing(_:)`).
		#expect(work == [436, 924, 1_900])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsRootFunctionsInWorkLinearInDepth_whenRecordsLayOutFillsThatNestDeep() async throws {
		// The shape above, laid out from node records. A filled call's record lists the root functions its statements hold,
		// and the record of a fill the root declares lists those of its code, so a fill around the call reads the lists, not
		// the calls nested in it again: each level adds the same work.
		var work = [Int]()
		for depth in [32, 64, 128] {
			var feature = [String]()
			var app = [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home0: Home0"])]
			for index in 0..<depth {
				feature.append("public protocol Held\(index) {}")
				feature.append(seamFixtureType(named: "Home\(index)", isSeam: true, declarations: ["@Instantiated let held\(index): any Held\(index)"]))
				let declarations = index + 1 < depth ? ["@Instantiated let home\(index + 1): Home\(index + 1)"] : []
				app.append(SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Fill\(index)", fulfilling: "Held\(index)", declarations: declarations))
			}
			let workTotals = GenerationWorkTotals()
			let (reports, reportsContinuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
			try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
					try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { reportsContinuation.yield($0) }) {
						try await GenerationWork.$observer.withValue(workTotals.observer) {
							_ = try await executeSafeDIToolMultiModuleTest(
								modules: SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app),
								integration: .moduleInfo,
								compileVerification: .skipped,
								filesToDelete: &filesToDelete,
							)
						}
					}
				}
			}
			reportsContinuation.finish()
			var count = 0
			for generationWork in workTotals.recorded where generationWork.step == .findingRootFunctions {
				count += generationWork.elementCount
			}
			work.append(count)
			var rootReports = [NodeRecordsReport]()
			for await report in reports where report.root == "Root" {
				rootReports.append(report)
			}
			#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		}
		// As above, the last fill's one constant built in line is read for none.
		#expect(work == [1_900, 3_852, 7_756])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A shape measured: shape E, its places in the fills of an inner seam, both with every path's screens its own, and shape
	/// E built by the fill of another module's seam.
	private enum Shape: String, CaseIterable, CustomStringConvertible {
		case shapeE = "Shape E"
		case placesInFillsOfInnerSeam = "Shape E with its places in the fills of an inner seam"
		case placesInFillsOfInnerSeamAlongPathsOfTheirOwn = "Shape E with its places in the fills of an inner seam, every path opening screens of its own"
		case builtByFill = "Shape E built by the fill of a seam's hole, its places in the fills of an inner seam"

		var description: String {
			rawValue
		}

		var modulesHavePlacesInFillsOfInnerSeam: Bool {
			switch self {
			case .shapeE:
				false
			case .placesInFillsOfInnerSeam,
			     .placesInFillsOfInnerSeamAlongPathsOfTheirOwn,
			     .builtByFill:
				true
			}
		}

		var opensScreensOfItsOwn: Bool {
			switch self {
			case .shapeE,
			     .placesInFillsOfInnerSeam,
			     .builtByFill:
				false
			case .placesInFillsOfInnerSeamAlongPathsOfTheirOwn:
				true
			}
		}

		/// The modules of the shape with `screenCount` screens.
		func modules(screenCount: Int) -> [ModuleFixture] {
			switch self {
			case .shapeE,
			     .placesInFillsOfInnerSeam,
			     .placesInFillsOfInnerSeamAlongPathsOfTheirOwn:
				SafeDIToolSeamScopeByTypeTests.shapeEModules(screenCount: screenCount, placesInFillsOfInnerSeam: modulesHavePlacesInFillsOfInnerSeam, opensScreensOfItsOwn: opensScreensOfItsOwn)
			case .builtByFill:
				SafeDIToolSeamGenerationWorkTests.layeredFeatureInFillModules(screenCount: screenCount)
			}
		}
	}

	/// The work of every counted step for a shape with `screenCount / 4` layers, and the paths to its places.
	private struct Measure {
		let pathCount: Int
		let layerCount: Int
		let workByStep: [GenerationWork.Step: Int]
	}

	/// The screens of each shape measured: three, four and five layers of four, whose last layers' screens are reached
	/// along 36, 108 and 324 paths.
	private static let screenCounts = [12, 16, 20]

	/// How much faster than the paths to the places a step's work may grow from one shape to the next. A step whose work
	/// grows with the places grows as fast as the paths, or slower where part of its work is the same for every shape; a
	/// step whose work grows with the square of the places grows three times as fast.
	private static let maximumWorkGrowthPerPathGrowth = 1.1

	/// The steps whose walks hand each scope a copy of what is above it, so that their work grows with the paths times the
	/// layers: 2.4.1's walks of the same trees, which the fill channel of the per-type facts removes.
	private static let stepsCopyingWhatIsAbove: Set<GenerationWork.Step> = [.readingFillTrees, .findingDeclarationsHiddenByReenteringCalls]

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func measure(screenCount: Int, shape: Shape) async throws -> Measure {
		let workTotals = GenerationWorkTotals()
		try await GenerationWork.$observer.withValue(workTotals.observer) {
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: shape.modules(screenCount: screenCount),
				integration: .moduleInfo,
				// The smallest shape is compiled, so that the work the check measures is that of code that compiles.
				compileVerification: screenCount == Self.screenCounts.first ? .recordingIssues : .skipped,
				filesToDelete: &filesToDelete,
			)
		}
		var workByStep = [GenerationWork.Step: Int]()
		for work in workTotals.recorded {
			workByStep[work.step, default: 0] += work.elementCount
		}
		// Each screen of a layer but the last opens three of the next layer's screens, and the first layer's four are `Home`'s,
		// whether the screens are shared or every path's own.
		let pathCount = 4 * Int(pow(3, Double(screenCount / 4 - 1)))
		return Measure(pathCount: pathCount, layerCount: screenCount / 4, workByStep: workByStep)
	}

	/// Shape E's layered screens built by `LiveEntry`, which `App` fills the hole `entry: any Entry` of seam `Shell`, in module
	/// `Inner`, with: the screens a fill's tree, every screen and model receiving `service` from `Root`'s scope above the call,
	/// and each model of the last layer calling seam `ApiHolder`, of `Inner` too, whose hole `client: any Client` `App`
	/// fills with `LiveClient`, a fill nested in `LiveEntry`'s. The fill's tree is built inline, so each path to the last
	/// layer is a scope of its own, and each walk that judges the fills visits every one.
	static func layeredFeatureInFillModules(screenCount: Int) -> [ModuleFixture] {
		let layerCount = screenCount / 4
		var app = [
			seamFixtureType(named: "Service", declarations: []),
			"public protocol Api {}",
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received let id: Int", "@Received let service: Service"]),
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveClient", fulfilling: "Client", declarations: ["@Received let id: Int", "@Received let service: Service", "@Instantiated let api: any Api"]),
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveEntry", fulfilling: "Entry", declarations: (0..<4).map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" }),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let service: Service", "@Instantiated let shell: Shell"]),
		]
		for index in 0..<screenCount {
			let layer = index / 4
			let opened = layer < layerCount - 1 ? (0..<4).filter { $0 != index % 4 }.map { (layer + 1) * 4 + $0 } : []
			app.append(seamFixtureType(
				named: "Screen\(index)",
				declarations: ["@Forwarded let id: Int", "@Received let service: Service", "@Instantiated let model\(index): Model\(index)"] + opened.map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" },
			))
			app.append(seamFixtureType(
				named: "Model\(index)",
				declarations: ["@Received let id: Int", "@Received let service: Service"] + (opened.isEmpty ? ["@Instantiated let apiHolder: ApiHolder"] : []),
			))
		}
		return [
			ModuleFixture(name: "Inner", packageName: "Shop", swiftFileContent: [
				"public protocol Entry {}",
				"public protocol Client {}",
				seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated let entry: any Entry"]),
				seamFixtureType(named: "ApiHolder", isSeam: true, declarations: ["@Instantiated let client: any Client"]),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Inner\n\n" + $0 }, dependencies: ["Inner"]),
		]
	}
}
