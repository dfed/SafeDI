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
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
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
		let seamSteps = Set(GenerationWork.Step.allCases).subtracting([.climbingToSendableNodeHandedItsConfiguration, .findingAncestorsBuiltInSendableFunction, .holdingModuleGraphColumns, .holdingModuleReadColumns, .holdingEdgeColumns, .holdingReadColumns, .claimingNamesBeneathHomes, .layingOutTypeKeyViews, .findingRootFunctions, .checkingReadsAtEveryMember, .askingMemoCandidates, .filingMemoEntryReads, .collectingTypesOfATree, .collectingDeclarationsOfACycle, .findingCarrierASiblingRequires, .findingReceivedValueSupplies, .resolvingWhatAPublicMocksModuleSees, .findingOwedFacts, .foldingMockRootPinColumns, .findingMockRootPins, .buildingTypeFactsGraphs, .walkingMockWorldsForRows, .namingMockRoots, .namingMockRootsLeftOutOfRows, .buildingMockWorldsSharedGraph, .addingRoundToSharedGraph, .findingSharedGraphOutcomes, .foldingSharedDeclarationParents, .answeringWorldParents, .makingMockWorldTopGraphs, .standingInForWorldsNotAdded, .findingMockWorldsRowArrivals, .walkingMockWorldsRows, .matchingMockWorldsRows, .askingMockWorldsRowQuestions, .writingMockWorldsRowColumns, .foldingWorldCaptures, .findingFillRouteWrappers, .foldingReceivedCycleFacts, .askingMockRootWorld, .foldingMockWorldColumns, .buildingMockRootWorld, .readingMockTreeNamesReach, .readingMockTreeNamesInGenerationOrder, .readingMockTreeNamesInDeclarationOrder, .readingMockTreeNamesHidden, .readingMockRootInputs, .scanningMockWorldForErased, .foldingMockSendableConfigurations, .findingMockSendableCapture, .readingOverridesLocalParentChain, .promotingMockRoot, .expandingPrelayRows, .expandingCleanWorldRows, .orderingCycleParameters, .walkingCycleFunctionBodies, .holdingWorldFacts, .sizingWorldFoldColumns, .hashingWorldValues, .sharingFillFieldsAsPrefixes, .givingWorldIDs, .hidingOnlyIfAvailableReceives, .carryingLabelReadsByNameUp, .findingRootEnumOfAFamily, .judgingSeamTierOmissionsFromPlaces, .judgingPublicMockTierOmissionsFromPlaces, .findingDispatchersOfAFilledCall, .makingRecordsOfAFilledCall, .readingHandedMemosOfFilledCall, .foldingMockWorldsSendableNames, .foldingMockRootWorldAnswers, .collectingImportsOfLaidOutRoots, .collectingImportsOfHostedRows, .presentingPassedUpPlacesByTreeWalk, .collectingCycleReentriesFromFacts, .placingHolesOnSeveralPaths, .placingRoutesToHolesOnSeveralPaths, .joiningCapturesOfCalledFunctions, .foldingTwoWaysParameters, .joiningCycleLabelsNoCallAnswers, .answeringFilledCalls, .makingRecordFactsMissingFromModule, .makingRecordFactsStoreOfARun, .buildingMockWorldTopGraphInTask, .makingMockWorldTopGraphBatches, .rebuildingTopGraphInputs, .spellingFillFunction, .spellingFilledCallStatements, .makingFilledCallPlaceRecord, .findingBuildersCallPassesUp, .findingMockLoopMembers, .makingPublicMockCallKey, .listingFilledFamiliesOfCalls, .makingBuildersOfFilledFamilies, .foldingRowsGraphForCandidacy, .refusingMockWorldCandidatesForWantOfFact, .readingTopGraphsBeforeNames, .askingWhetherFileIsOwn, .askingConfigurationFieldArgument, .standingInForTests, .readingParameterLabelsOfFacts, .makingMockWorldTopGraphsBeforeNames, .handingOutMockWorldTopGraphs, .readingMockWorldTopGraphsMadeBeforeNames, .rebuildingTopGraphInputsForTests, .orderingPromotedChildren, .foldingPromotionRecordFacts, .foldingMockRootCycleSubtrees, .foldingMockRootCycleLabelReach, .validatingMockRootChildrenRequiringEachOther, .foldingPromotedTreesHiddenReceives, .walkingMockRootCycleSubtrees, .foldingMockRootCycleErrorReach, .findingCallersOfVariants, .indexingOwnDeclarationsByLabel, .countingRoutesOfDeclarations, .findingSendableAutoclosureExtractionNodes, .findingRecordsMockRootCycleWalksReach, .findingMockRootCycleErrorSites, .checkingForwardedPropertiesOfMockTree, .readingMockRootBuiltNodes, .findingPublicMockActorExtractionLocals, .closingTwinsInMockTreeNamesReach, .findingInlinePlaceBuildersOfMockRoot, .foldingEdgeBindingParameters, .walkingMockConfigurations, .layingOutMockWorldsSendableNamesPerPath, .layingOutMockRootSendableNamesPerPath])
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
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesNoRecordsOfFilledCalls_whenRunNoTestObservesLaysOutRootFillingHoleOfEverySeam() async throws {
		// The root in `App` fills the hole of each of eight seams of `Feature`. A run no test observes builds its tree
		// without first making the records of each filled call, each of which read its caller's sources and sibling order
		// anew: twelve hundred such calls cost the root a quarter more instructions than its tree alone.
		var feature = ["public protocol Api {}"]
		for seam in 0..<8 {
			feature.append(seamFixtureType(named: "Leaf\(seam)", declarations: []))
			feature.append(seamFixtureType(named: "Seam\(seam)", isSeam: true, declarations: ["@Instantiated let leaf: Leaf\(seam)", "@Instantiated let api: any Api"]))
		}
		let featureOutput = try await executeSafeDIToolMultiModuleTest(
			modules: [ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [feature.joined(separator: "\n\n")], dependencies: [])],
			integration: .moduleInfo,
			compileVerification: .skipped,
			filesToDelete: &filesToDelete,
		)
		let featureModuleInfoPath = try #require(featureOutput.modules["Feature"]?.moduleInfoOutputPath)
		let app = [
			"import Feature",
			"@Instantiable(fulfillingAdditionalTypes: [Api.self])\npublic struct DefaultApi: Api, Instantiable {\n    public init() {}\n}",
			seamFixtureType(named: "Root", isRoot: true, declarations: (0..<8).map { "@Instantiated let seam\($0): Seam\($0)" }),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		// Production records of filled calls are set off here, as 2.4.6 ships them, so that the test proves that off makes none
		// on the 2.4.7 line too, where they default on.
		try await NodeRecordsObservation.$recordsFilledCalls.withValue(false) { [app] in
			try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [app] in
				_ = try await executeSafeDIToolTest(
					swiftFileContent: app,
					dependentModuleInfoPaths: [featureModuleInfoPath],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
					moduleMembershipArguments: ["--module-name", "App"],
					generatesAsRunNoTestObserves: true,
				)
			}
		}
		continuation.finish()
		var recordedCalls = 0
		for await work in stream where work.step == .makingRecordsOfAFilledCall {
			recordedCalls += work.elementCount
		}
		#expect(recordedCalls == 0)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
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
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [fixture] in
				_ = try await executeSafeDIToolTest(
					swiftFileContent: [fixture.joined(separator: "\n\n")],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: seamCount != 8,
					moduleMembershipArguments: ["--module-name", "Feature"],
					generatesAsRunNoTestObserves: true,
				)
			}
			continuation.finish()
			var workByStep = [GenerationWork.Step: Int]()
			for await work in stream where work.step == .makingRecordFacts || work.step == .makingRecordFactsMissingFromModule {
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
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_looksUpEachPropertyASiblingRequiresOnce_whenSeamsOwnTypeBuildsManyChildrenThatEachHoldAPlace() async throws {
		// A seam whose own type builds n children, each holding a place and receiving one value. Each child after the one
		// that leads to a site is asked, in each of the two passes over the sites, for the first carrier among its
		// siblings that it requires: scanned for, the n carriers were compared for each of them at each site, 48
		// comparisons at four children and 448 at eight; looked up, the one property each requires is, 12 lookups and 56.
		var lookups = [Int]()
		for childCount in [4, 8] {
			var fixture = [
				"public protocol Gizmo {}",
				seamFixtureType(named: "Service", declarations: []),
				seamFixtureType(named: "Entry", isSeam: true, declarations: (0..<childCount).map { "@Instantiated let child\($0): Child\($0)" }),
			]
			for child in 0..<childCount {
				fixture.append(seamFixtureType(named: "Child\(child)", declarations: ["@Received let service: Service", "@Instantiated let gizmo: any Gizmo"]))
			}
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [fixture] in
				_ = try await executeSafeDIToolMultiModuleTest(
					modules: [ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [fixture.joined(separator: "\n\n")], dependencies: [])],
					integration: .moduleInfo,
					compileVerification: childCount == 4 ? .recordingIssues : .skipped,
					filesToDelete: &filesToDelete,
				)
			}
			continuation.finish()
			var count = 0
			for await work in stream where work.step == .findingCarrierASiblingRequires {
				count += work.elementCount
			}
			lookups.append(count)
		}
		#expect(lookups == [12, 56])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_asksEachSeamsRecordsInWorkLinearInSeams_whenEverySeamHoldsHoleBesideCallOfNextSeam() async throws {
		// Seams `Home0` to `Home{count - 1}` each hold a hole site beside a call of the next seam, and `App`'s `Fill{index}`
		// fills each place. No test observes node records here, as in a build, and every seam's own root asks its records,
		// whether its signature's pass read its facts or its tree: the facts its records are made of add the same work per
		// seam, 7, the base map's facts being made once per run, so that work grows with the seams and no faster.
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
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				_ = try await executeSafeDIToolMultiModuleTest(
					modules: SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app),
					integration: .moduleInfo,
					compileVerification: count == 8 ? .recordingIssues : .skipped,
					filesToDelete: &filesToDelete,
				)
			}
			continuation.finish()
			var total = 0
			for await generationWork in stream where generationWork.step == .makingRecordFacts {
				total += generationWork.elementCount
			}
			work.append(total)
		}
		#expect(work == [56, 112, 224])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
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
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				_ = try await executeSafeDIToolMultiModuleTest(
					modules: SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app),
					integration: .moduleInfo,
					compileVerification: depth == 8 ? .recordingIssues : .skipped,
					filesToDelete: &filesToDelete,
				)
			}
			continuation.finish()
			var count = 0
			for await generationWork in stream where generationWork.step == .findingRootFunctions {
				count += generationWork.elementCount
			}
			work.append(count)
		}
		// A call's place lists the root functions of the calls nested in it, which a call holding it takes as listed: each
		// level adds what its own call and fill hold, and the root's hoisting reads every level once.
		#expect(work == [438, 926, 1_902])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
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
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			let (reports, reportsContinuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
			try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
					try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { reportsContinuation.yield($0) }) {
						try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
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
			continuation.finish()
			reportsContinuation.finish()
			var count = 0
			for await generationWork in stream where generationWork.step == .findingRootFunctions {
				count += generationWork.elementCount
			}
			work.append(count)
			var rootReports = [NodeRecordsReport]()
			for await report in reports where report.root == "Root" {
				rootReports.append(report)
			}
			#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		}
		#expect(work == [1_902, 3_854, 7_758])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_looksUpStandingFillOncePerCaseInEachPass_whenCallsCasesGrowWithThreePlacesEach() async throws {
		// `Home` builds n holders of a place of `Api`, a case each, beneath three parents each. The call holds one place
		// per case, so no fill stands for another place, and the walk for captured wrappers, which `Root`'s `Instantiator`
		// and `SendableInstantiator` send to the call, takes none. Each of the three passes over the call looks a standing
		// fill up once for each of its n places: 3n units in all, where a call holding every place spent 14n.
		var work = [Int]()
		for holderCount in [8, 16] {
			var feature = ["public protocol Api {}"]
			var homeDeclarations = [String]()
			for holder in 0..<holderCount {
				feature.append(seamFixtureType(named: "Holder\(holder)", declarations: ["@Instantiated let api: any Api"]))
				for parent in ["First", "Second", "Third"] {
					feature.append(seamFixtureType(named: "\(parent)\(holder)", declarations: ["@Instantiated let holder: Holder\(holder)"]))
					homeDeclarations.append("@Instantiated let \(parent.lowercased())\(holder): \(parent)\(holder)")
				}
			}
			feature.append(seamFixtureType(named: "Home", isSeam: true, declarations: homeDeclarations))
			let modules = SafeDIToolSeamBuilderParameterTests.modules(
				feature: feature,
				app: [
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: []),
					seamFixtureType(named: "Row", declarations: []),
					seamFixtureType(named: "Worker", declarations: []).replacingOccurrences(of: ": Instantiable", with: ": Instantiable, Sendable"),
					seamFixtureType(named: "Root", isRoot: true, declarations: [
						"@Instantiated let rowBuilder: Instantiator<Row>",
						"@Instantiated let workerBuilder: SendableInstantiator<Worker>",
						"@Instantiated let home: Home",
					]),
				],
			)
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			// The tree's passes are the subject, which a root laid out from records of filled calls does not run.
			try await NodeRecordsChecks.$pinnedRecordsFilledCalls.withValue(false) {
				try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					_ = try await executeSafeDIToolMultiModuleTest(
						modules: modules,
						integration: .moduleInfo,
						compileVerification: holderCount == 8 ? .recordingIssues : .skipped,
						filesToDelete: &filesToDelete,
					)
				}
			}
			continuation.finish()
			var count = 0
			for await generationWork in stream where generationWork.step == .findingFillThatStandsForPlace {
				count += generationWork.elementCount
			}
			work.append(count)
		}
		#expect(work == [24, 48])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_walksEachSeamsTreeOncePerGeneratorAndContext_whenScreensOpenScreensOfTheNextLayer() async throws {
		// Layers of four screens, each holding instantiators of three screens of the next layer, every screen of the first
		// layer a seam and every screen receiving `service`: places share generators (see `ConstructionMemo`), so the last
		// layer is reached from each seam along 3^(layers - 1) paths. The walk that collects the names of a seam's builder
		// functions visits each generator once, and the walk that finds a seam's receivers each generator once for each
		// context it is reached in, as far as its subtree reads it: here one. No call omits a parameter and no cycle closes,
		// so the walk that finds the values a tier omits enters nothing. Each of the last two walks visited every path: at
		// four and six layers, 160 and 1,456 visits each.
		let visits = try await visitsInLayersOfScreens()
		#expect(visits == [
			[.collectingBuilderFunctionNames: 96, .findingSeamReceivers: 100, .judgingSeamTierOmissionsFromPlaces: 0],
			[.collectingBuilderFunctionNames: 160, .findingSeamReceivers: 196, .judgingSeamTierOmissionsFromPlaces: 0],
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_walksNoPathOfSeamsTreeForOmissions_whenNoCallOmitsParameterAndLastLayerClosesLazyCycles() async throws {
		// The layers of screens above, each screen of the last layer holding an instantiator of itself: a lazy cycle closes
		// at the end of every path. A scope that closes a lazy cycle only records calls, which judge what a call omitting a
		// parameter reads, and no call omits one, so the walk that finds the values a tier omits enters nothing. It entered
		// every path to a cycle's closer: at four and six layers, 160 and 1,456 visits.
		let visits = try await visitsInLayersOfScreens(screenDeclarations: { layer, position, layerCount in
			layer + 1 == layerCount ? ["@Instantiated let screen\(layer)x\(position)Builder: Instantiator<Screen\(layer)x\(position)>"] : []
		})
		#expect(visits == [
			[.collectingBuilderFunctionNames: 128, .findingSeamReceivers: 116, .judgingSeamTierOmissionsFromPlaces: 0],
			[.collectingBuilderFunctionNames: 192, .findingSeamReceivers: 212, .judgingSeamTierOmissionsFromPlaces: 0],
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_walksEachSeamsTreeOncePerGeneratorAndContext_whenEveryScreenDeclaresViewModelItsViewReceives() async throws {
		// The layers of screens above, each screen declaring a view model of its own type under one label, and a view that
		// receives it. Every path declares the label again at each screen, with the type of the screens it went through, so
		// a frame that kept every declaration above a screen whose subtree reads the label was another on every path. A
		// screen's own view model is nearer its subtree than any above it, so the walk that finds a seam's receivers keys
		// no screen by those above, and visits each generator once per context. It visited every path: at four and six
		// layers, 480 and 4,368 visits.
		let visits = try await visitsInLayersOfScreens(
			screenDeclarations: { layer, position, _ in
				["@Instantiated let viewModel: Screen\(layer)x\(position)ViewModel", "@Instantiated let view: Screen\(layer)x\(position)View"]
			},
			screenTypes: { layer, position in
				[
					seamFixtureType(named: "Screen\(layer)x\(position)ViewModel", declarations: []),
					seamFixtureType(named: "Screen\(layer)x\(position)View", declarations: ["@Received let viewModel: Screen\(layer)x\(position)ViewModel"]),
				]
			},
		)
		#expect(visits == [
			[.collectingBuilderFunctionNames: 288, .findingSeamReceivers: 196, .judgingSeamTierOmissionsFromPlaces: 0],
			[.collectingBuilderFunctionNames: 480, .findingSeamReceivers: 356, .judgingSeamTierOmissionsFromPlaces: 0],
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_judgesEachSeamsOwnTreeOnLevelsBeforeItsCalls_whenFirstLayerCallsTierThatOmitsParameter() async throws {
		// The layers of screens above, each screen of the first layer also calling `Library`'s `Panel`, whose `public` tier
		// omits the `token` its `Badge` receives only if available, since `Token` is internal. Each screen of the first layer
		// is a seam, whose own tree is judged on its place graph drafted to the calls that omit a parameter
		// (`SeamTierOmissionsFromPlaces`): one level, the screen's root before the call, read for one label, and none of the
		// layers beneath, which hold no such call. The walk of the tree enters nothing: the same work at four and six layers.
		// Node records lay out a seam's own root that calls a seam where they accept its world, and their reads judge the
		// omission with no tree (`DeclarationsAnsweringReads`); a world they refuse keeps its tree, which is judged as this
		// test judges every screen, with node records' layout of seam worlds off.
		let visits = try await NodeRecordsObservation.$laysOutSeamWorldRoots.withValue(false) { try await visitsInLayersOfScreens(
			screenDeclarations: { layer, _, _ in layer == 0 ? ["@Instantiated let panel: Panel"] : [] },
			libraryModule: ModuleFixture(
				name: "Library",
				packageName: "App",
				swiftFileContent: [
					seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let badge: Badge"]),
					"""
					@Instantiable
					public struct Badge: Instantiable {
					    init(token: Token?) {
					        self.token = token
					    }

					    @Received(onlyIfAvailable: true) let token: Token?
					}
					""",
					"""
					@Instantiable
					struct Token: Instantiable {
					    init() {}
					}
					""",
				],
				dependencies: [],
			),
		) }
		#expect(visits == [
			[.collectingBuilderFunctionNames: 216, .findingSeamReceivers: 212, .judgingSeamTierOmissionsFromPlaces: 4],
			[.collectingBuilderFunctionNames: 344, .findingSeamReceivers: 404, .judgingSeamTierOmissionsFromPlaces: 4],
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsEachScopeOfACycleOnce_whenLayersOfScreensBetweenPlaceAndItsCycleClosingScopesShareSubtrees() async throws {
		// `Entry` builds `W`, which holds a place and builds three screens; each screen builds every screen of the next
		// layer, and each screen of the last layer builds `W` again. The paths from `W` to a `W` built again triple with
		// each layer, 9 through two layers and 81 through four, while the scopes between them grow by three.
		var generatorsRead = [Int]()
		for layerCount in [2, 4] {
			var fixture = [
				"public protocol Gizmo {}",
				seamFixtureType(named: "Entry", isSeam: true, declarations: ["@Instantiated let wBuilder: Instantiator<W>"]),
				seamFixtureType(named: "W", declarations: ["@Instantiated let gizmo: any Gizmo"] + (0..<3).map { "@Instantiated let screen0x\($0)Builder: Instantiator<Screen0x\($0)>" }),
			]
			for layer in 0..<layerCount {
				for screen in 0..<3 {
					fixture.append(seamFixtureType(
						named: "Screen\(layer)x\(screen)",
						declarations: layer == layerCount - 1
							? ["@Instantiated let wBuilder: Instantiator<W>"]
							: (0..<3).map { "@Instantiated let screen\(layer + 1)x\($0)Builder: Instantiator<Screen\(layer + 1)x\($0)>" },
					))
				}
			}
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [fixture] in
				_ = try await executeSafeDIToolMultiModuleTest(
					modules: [ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [fixture.joined(separator: "\n\n")], dependencies: [])],
					integration: .moduleInfo,
					compileVerification: layerCount == 2 ? .recordingIssues : .skipped,
					filesToDelete: &filesToDelete,
				)
			}
			continuation.finish()
			var count = 0
			for await work in stream where work.step == .collectingDeclarationsOfACycle {
				count += work.elementCount
			}
			generatorsRead.append(count)
		}
		// The signature is computed three times. Walked along every path, each time read the 12 and the 120 scopes on the
		// paths, 36 and 360 in all; read once per generator, the 6 and the 44 generators the construction memo makes of them.
		#expect(generatorsRead == [18, 132])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsEachNestedCycleOnce_whenCyclesNestInsideEveryCycleAroundAPlace() async throws {
		// `Entry` builds a chain of screens, each building the next, and each screen after the first building the one before
		// it again, which closes a cycle on that screen: every cycle nests inside the cycles of the screens above it. The last
		// screen holds a place, so a builder of each screen on the chain is passed what the screens between declare.
		var generatorsRead = [Int]()
		for screenCount in [4, 8] {
			var fixture = ["public protocol Gizmo {}"]
			fixture.append(seamFixtureType(named: "Entry", isSeam: true, declarations: ["@Instantiated let next0Builder: Instantiator<Screen0>"]))
			for screen in 0..<screenCount {
				var declarations = [String]()
				if screen > 0 {
					declarations.append("@Instantiated let back\(screen)Builder: Instantiator<Screen\(screen - 1)>")
				}
				declarations.append(screen + 1 < screenCount ? "@Instantiated let next\(screen + 1)Builder: Instantiator<Screen\(screen + 1)>" : "@Instantiated let gizmo: any Gizmo")
				fixture.append(seamFixtureType(named: "Screen\(screen)", declarations: declarations))
			}
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [fixture] in
				_ = try await executeSafeDIToolMultiModuleTest(
					modules: [ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [fixture.joined(separator: "\n\n")], dependencies: [])],
					integration: .moduleInfo,
					compileVerification: screenCount == 4 ? .recordingIssues : .skipped,
					filesToDelete: &filesToDelete,
				)
			}
			continuation.finish()
			var count = 0
			for await work in stream where work.step == .collectingDeclarationsOfACycle {
				count += work.elementCount
			}
			generatorsRead.append(count)
		}
		// Each nested cycle's walk is kept for every cycle around it. Walked again for each enclosing cycle, the reads were 51
		// and 770, and 10,740 and 153,512 at 16 and 32 screens, growing with the fourth power of the screens; kept, 45 and 415,
		// then 3,187 and 24,027, one power less.
		#expect(generatorsRead == [45, 415])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The visits each walk of a seam's tree `GenerationWork` counts makes as module `Feature` is generated, at four and at
	/// six layers of four screens, each screen holding instantiators of three screens of the next layer, every screen of
	/// the first layer a seam and every screen receiving `service`. A screen also declares `screenDeclarations` of its
	/// layer, position and the layer count, beside `screenTypes` of its layer and position, and `Feature` depends on
	/// `libraryModule`, where one is given, and imports it.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func visitsInLayersOfScreens(
		screenDeclarations: (_ layer: Int, _ position: Int, _ layerCount: Int) -> [String] = { _, _, _ in [] },
		screenTypes: (_ layer: Int, _ position: Int) -> [String] = { _, _ in [] },
		libraryModule: ModuleFixture? = nil,
	) async throws -> [[GenerationWork.Step: Int]] {
		var visitsByLayerCount = [[GenerationWork.Step: Int]]()
		for layerCount in [4, 6] {
			var fixture = [seamFixtureType(named: "Service", declarations: [])]
			for layer in 0..<layerCount {
				for position in 0..<4 {
					var declarations = ["@Received let service: Service"]
					if layer + 1 < layerCount {
						declarations += (0..<3).map { offset in "@Instantiated let screen\(layer + 1)x\((position + offset) % 4)Builder: Instantiator<Screen\(layer + 1)x\((position + offset) % 4)>" }
					}
					declarations += screenDeclarations(layer, position, layerCount)
					fixture.append(seamFixtureType(named: "Screen\(layer)x\(position)", isSeam: layer == 0, declarations: declarations))
					fixture += screenTypes(layer, position)
				}
			}
			let feature = ModuleFixture(
				name: "Feature",
				packageName: "App",
				swiftFileContent: [(libraryModule.map { "import \($0.name)\n\n" } ?? "") + fixture.joined(separator: "\n\n")],
				dependencies: libraryModule.map { [$0.name] } ?? [],
			)
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			// No screen's tree holds a place, so each seam's signature would be read from its facts, building no tree: these
			// tests measure the walks of the trees that seams holding places still build.
			try await SeamSignatureObservation.$readsEverySignatureFromItsTree.withValue(true) {
				try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					_ = try await executeSafeDIToolMultiModuleTest(
						modules: (libraryModule.map { [$0] } ?? []) + [feature],
						integration: .moduleInfo,
						compileVerification: layerCount == 4 ? .recordingIssues : .skipped,
						filesToDelete: &filesToDelete,
					)
				}
			}
			continuation.finish()
			let countedSteps: [GenerationWork.Step] = [.collectingBuilderFunctionNames, .findingSeamReceivers, .judgingSeamTierOmissionsFromPlaces]
			var visits = Dictionary(uniqueKeysWithValues: countedSteps.map { ($0, 0) })
			for await work in stream where countedSteps.contains(work.step) {
				visits[work.step, default: 0] += work.elementCount
			}
			visitsByLayerCount.append(visits)
		}
		return visitsByLayerCount
	}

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

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func measure(screenCount: Int, shape: Shape) async throws -> Measure {
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: shape.modules(screenCount: screenCount),
				integration: .moduleInfo,
				// The smallest shape is compiled, so that the work the check measures is that of code that compiles.
				compileVerification: screenCount == Self.screenCounts.first ? .recordingIssues : .skipped,
				filesToDelete: &filesToDelete,
				// The per-site walk the place graph is compared with grows with the paths, which the largest shape triples
				// again: comparing it there was most of this test's time, and the two smaller shapes compare the same graph.
				placeGraphComparison: screenCount == Self.screenCounts.last ? .none : .lastSettlingPass,
			)
		}
		continuation.finish()
		var workByStep = [GenerationWork.Step: Int]()
		for await work in stream {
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
