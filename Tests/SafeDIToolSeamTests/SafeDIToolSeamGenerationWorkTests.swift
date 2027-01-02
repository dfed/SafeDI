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
		// The steps left out below don't count here, or don't follow the paths: each runs only for mocks, for production roots, or
		// where a loop, a `@Sendable` function, a rename or a library in another library's tree stands, none of which these
		// shapes draw, or it grows with a world's declarations. `SafeDIToolPerRootScalingTests` judges every step on mock roots,
		// and the tests that name a step count it on the shape that runs it.
		// Finding the values that calls take along runs only where a place misses a label for a `@Sendable` function, which no
		// seam shape here opens: `SafeDIToolLibraryValueTakenIntoFillTests` counts it as the houses and as the locks grow.
		// Finding the places lost inside a public mock's fills is a public mock's: `SafeDIToolPublicMockPlaceHeldAsValueTests`
		// counts it.
		// Sharing the marks of a function's variants runs only where a tree opens a `@Sendable` function:
		// `SafeDIToolLibraryFillInSendableLoopTests` counts it.
		// Settling the labels of levels runs only where a level of a library’s loop leaves out a value:
		// `SafeDIToolLibraryValueLeftOutOfLevelTests` counts it.
		// Collecting what a library’s types declare runs only where a closing call makes a plain function `@Sendable`:
		// `SafeDIToolLibraryValuesTakenTests` counts it.
		// Marking names that a module hides runs only where the module declares a type of the name another module’s type has:
		// `SafeDIToolLibraryTypeNamedLikeAppTypeTests` counts it.
		// Reading a module that the list lacks runs only where a place behind such a module would stay empty:
		// `SafeDIToolModulesNotListedTests` counts it.
		let seamSteps = Set(GenerationWork.Step.allCases).subtracting([
			.askingConfigurationFieldArgument,
			.askingMockRootWorld,
			.askingWhetherFileIsOwn,
			.buildingMockRootWorld,
			.buildingTypeFactsGraphs,
			.checkingForwardedPropertiesOfMockTree,
			.collectingCycleReentriesFromFacts,
			.collectingDeclarationsOfACycle,
			.collectingValuesDeclaredInLibrary,
			.comparingListsOfLibraryLevels,
			.findingCallersOfVariants,
			.findingDeclarationsHiddenByReenteringCalls,
			.findingEntriesOfGroupsJoinedByTwins,
			.findingEscapingTypeNames,
			.findingFillsThatReadForwardedValues,
			.findingPlacesBuiltWithActors,
			.findingCopiesForActors,
			.findingHomesOfMockTypes,
			.findingInlinePlacesOfMockTypes,
			.findingLabelsReceivedInCycles,
			.findingPlacesLostInFills,
			.findingValuesTakenIntoFills,
			.orderingLevelsOfLazyValues,
			.findingCapturesOfRoot,
			.findingFunctionsOfCarriedLevels,
			.findingLoopsEnteredWithSendableWay,
			.findingFunctionsWithoutOverrides,
			.findingLoopsOfMock,
			.findingBuildsOnEveryWayToPlaces,
			.findingPlacesSendableBuildersFill,
			.hashingFormsOfSeamWays,
			.findingClosuresOfValues,
			.findingMembersOfFillersLevels,
			.findingMockRootCycleErrorSites,
			.findingOwedFacts,
			.findingMockValuesAnsweredApart,
			.findingPlacesAskedForBefore,
			.findingPlacesLeftNil,
			.findingPlacesOfMockTypes,
			.findingPlaceWays,
			.findingPublicMocksCalled,
			.findingReceivedValueSupplies,
			.findingReceivesHandedOnInLoops,
			.findingRecordsMockRootCycleWalksReach,
			.findingRootEnumOfAFamily,
			.findingSeamReentrySteps,
			.findingSeamWays,
			.findingTypesWithLevel,
			.comparingDeclarationsOfPresentingCalls,
			.comparingLevelsAskedFor,
			.makingLevelsHoldingOthers,
			.findingValuesKeptUnread,
			.findingValuesMadeAnew,
			.findingVariantsBuiltInEachRound,
			.findingInstancesBesideChains,
			.findingValuesOfLaterRounds,
			.foldingMockRootCycleErrorReach,
			.foldingMockRootCycleLabelReach,
			.foldingMockRootCycleSubtrees,
			.foldingMockWorldsSendableNames,
			.foldingPromotedTreesHiddenReceives,
			.foldingPromotionRecordFacts,
			.foldingReceivedCycleFacts,
			.foldingReceivesBeneathOwnLabel,
			.gatheringHiddenValuesOfFills,
			.generatingAgainWithoutStoredBlocks,
			.givingWorldIDs,
			.hashingWorldValues,
			.hidingOnlyIfAvailableReceives,
			.holdingBodiesPublicMocksShare,
			.holdingEdgeColumns,
			.holdingReadColumns,
			.holdingWorldFacts,
			.indexingFormsAnswered,
			.keyingRowsReorderedByPlaces,
			.judgingPublicMockTierOmissionsFromPlaces,
			.judgingValuesTiersOmit,
			.layingOutMockWorldsSendableNamesPerPath,
			.listingDeclarationsOnTheWayToCalls,
			.listingFilledFamiliesOfCalls,
			.keepingHiddenValuesOfPlaces,
			.listingFieldsOfEveryWay,
			.listingLibraryTypesAModuleSees,
			.listingPlacesInTrees,
			.listingPlacesLeftNil,
			.listingPropertiesOfScopes,
			.listingTreesOfPublicMocks,
			.makingBuildersOfFilledFamilies,
			.makingDeclarationsHiddenFromFills,
			.makingRecordFactsMissingFromModule,
			.makingRecordFactsStoreOfARun,
			.markingHiddenNames,
			.mergingFillFindings,
			.numberingFormsOfPublicMocks,
			.orderingCycleParameters,
			.orderingHiddenValuesOfOwnPlaces,
			.orderingPromotedChildren,
			.readingLevelsRecords,
			.presentingPassedUpPlaces,
			.printingFillFindingsToOrder,
			.printingLostValues,
			.promotingMockRoot,
			.readingFillTrees,
			.passingOptionalReads,
			.readingMockRootBuiltNodes,
			.readingModuleNotListed,
			.readingForwardedValuesOfOverrides,
			.readingParameterLabelsOfFacts,
			.recordingConfigurationsOfMockTypes,
			.resolvingWhatAPublicMocksModuleSees,
			.seedingRootReadArrivals,
			.settlingReadsOfMock,
			.settlingLabelsOfLevels,
			.settlingLoopsOfLibraryTypes,
			.readingTypesOfLoopsOfLibraryTypes,
			.matchingReceiversToParameters,
			.findingMemosHandedToFills,
			.listingLabelsOfPresentedWays,
			.findingLabelsNoParameterCanPass,
			.sharingFillFieldsAsPrefixes,
			.sharingMarksOfOneFunction,
			.sizingClosableCycles,
			.sizingWorldFoldColumns,
			.spellingAnswersMadeAgain,
			.validatingMockRootChildrenRequiringEachOther,
			.walkingCycleFunctionBodies,
			.findingTypesOfLoopThatFunctionMeets,
			.mergingLabelsOfLoopBodies,
			.readingMentionedDeclarations,
			.walkingMockRootCycleSubtrees,
			.workingOutMockParameters,
			.listingRowsOfMockParameters,
			.writingLoopsOfRoot,
			.walkingBackFromPlacesBeneath,
			.walkingToPlacesThatSeamsFill,
		])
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
		// components fan out, so that a pass makes only those of the records it freezes anew: its seam's root, one per seam. The bodies of the
		// module's types read the records once more: each shared type's and each seam's.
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
				)
			}
			var workByStep = [GenerationWork.Step: Int]()
			for work in workTotals.recorded where work.step == .makingRecordFacts || work.step == .makingRecordFactsMissingFromModule {
				workByStep[work.step, default: 0] += work.elementCount
			}
			made.append(workByStep)
		}
		#expect(made == [
			[.makingRecordFacts: 24, .makingRecordFactsMissingFromModule: 8],
			[.makingRecordFacts: 32, .makingRecordFactsMissingFromModule: 16],
		])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_asksEachSeamsRecordsInWorkLinearInSeams_whenEverySeamHoldsHoleBesideCallOfNextSeam() async throws {
		// Seams `Home0` to `Home{count - 1}` each hold a hole site beside a call of the next seam, and `App`'s `Fill{index}`
		// fills each place. No test observes node records here, as in a build, and every seam's own root asks its records,
		// from its facts: the facts its records are made of add the same work per seam, 3, and the root reads one, so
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

	@Test(arguments: [true, false])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_readsEachPlaceOfSeamOnce_whenSeamHoldsAsManyPlacesAsItReceivesTypealiasesOfClosures(declaresNamesEscaping: Bool) async throws {
		// `Host` calls `Home`, a seam whose `Reader` receives N closures and that holds N places, which `App` fills. Reading the
		// values again for each place made it grow with N².
		var steps = [Int]()
		for count in [4, 8, 16, 32] {
			let alias = declaresNamesEscaping ? "() -> Void" : "Int"
			func declaringEvents(_ type: String) -> String {
				declaresNamesEscaping ? Self.declaringEventsEscaping(type) : type
			}
			let feature = (0..<count).flatMap { ["public typealias Event\($0) = \(alias)", "public protocol Held\($0): Sendable {}"] } + [
				declaringEvents(seamFixtureType(named: "Reader", declarations: (0..<count).map { "@Received let onEvent\($0): Event\($0)" })),
				seamFixtureType(
					named: "Home",
					isSeam: true,
					declarations: ["@Instantiated let reader: Reader"] + (0..<count).map { "@Instantiated(fulfilledByType: \"Fill\($0)\") let held\($0)Builder: SendableErasedInstantiator<(), any Held\($0)>" },
				),
			]
			let app = (0..<count).map { SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Fill\($0)", fulfilling: "Held\($0)", declarations: []) } + [
				declaringEvents(seamFixtureType(named: "Host", declarations: (0..<count).map { "@Forwarded let onEvent\($0): Event\($0)" } + ["@Instantiated let home: Home"])),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let hostBuilder: Instantiator<Host>"]),
			]
			try await steps.append(Self.work(ofModules: SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app), under: .moduleInfo))
		}
		#expect(steps == (declaresNamesEscaping ? [30, 58, 114, 226] : [0, 0, 0, 0]))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_readsLevelsOfInnerSeamOnce_whenItsLevelsAndPlacesReadingThemGrow() async throws {
		// `Outer` calls `Inner`, whose `Model` stands beneath N pages and beside them: only the first route holds `onRefresh`.
		// `Outer`'s fill of `Model`'s place has N places, each filled by a type that reads `onRefresh`. Reading `Inner`'s levels
		// again for each place made it grow by a factor. What is left of N², N(N - 1) / 2, is the size of the stored places: each
		// holds the places its type builds before it, and each is read once (`Documentation/Design/growth-debt.md`).
		var steps = [Int]()
		for count in [4, 8, 16, 32] {
			try await steps.append(Self.work(in: .readingInnerRoutes, ofModules: Self.placesReadingInnerRoutes(count: count), under: .moduleInfo))
		}
		#expect(steps == [49, 87, 211, 651])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_spellsEachBuilderMadeAgainOncePerRead_whenOneFillOfManyLibraryTypesReadsTheirBuilders() async throws {
		// `Session` makes a builder for each of N library types, and the one type that fills a place of each reads all N, so the
		// loops of N calls make the N builders again. Spelling them at every call and read made it grow with N³.
		var steps = [Int]()
		for count in [4, 8, 16, 32] {
			try await steps.append(Self.work(in: .spellingAnswersMadeAgain, ofModules: Self.fillReadingBuildersOfItsCallers(count: count), under: .moduleInfo))
		}
		#expect(steps == [12, 24, 48, 96])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_readsInnerRoutesNoFasterThanLevelsAndLabelsPair_whenEachLevelHoldsALabelOfItsOwn() async throws {
		// The seams of the test above, where each of the N pages holds a label of its own, which one of the N places reads: the
		// k pages above a label's each lead to it, so N² / 2 pairs of a level and a label are read, each a fixed number of
		// times (4N² + 15N + 12 steps, and N(N - 1) / 2 for the places each place holds, as above).
		var steps = [Int]()
		for count in [4, 8, 16, 32] {
			try await steps.append(Self.work(in: .readingInnerRoutes, ofModules: Self.placesReadingInnerRoutes(count: count, eachPageHoldsLabel: true), under: .moduleInfo))
		}
		#expect(steps == [142, 416, 1_396, 5_084])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_readsLevelsOfEachInnerSeamForItsOwnLabelsAlone_whenInnerSeamsWithALabelEachGrow() async throws {
		// `Outer` calls N seams from the leaves of a tree of types. Each has a page that holds a label of its own on one of two
		// routes to its place, which only the fill of that place reads. Asking every seam's levels for every label made it
		// grow with N².
		var steps = [Int]()
		for count in [4, 8, 16, 32] {
			try await steps.append(Self.work(in: .readingInnerRoutes, ofModules: Self.innerSeamsWithALabelEach(count: count), under: .moduleInfo))
		}
		#expect(steps == [128, 260, 528, 1_072])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_readsWhatFillsAroundCallHideOnce_whenHiddenLabelsAndPlacesCallPassesUpGrow() async throws {
		// `Outer`'s fill of `Inner`'s second place calls `Deep`, which passes up N places. The fill of `Inner`'s first place
		// declares N labels and builds `Inner` again, so each of `Deep`'s places is told of N labels it cannot read. Reading
		// them again for each place made it grow with N². Each place also reads what the path to the call declares, which is
		// the same few properties whatever N is.
		var steps = [Int]()
		for count in [4, 8, 16, 32] {
			try await steps.append(Self.work(in: .presentingPassedUpPlaces, ofModules: Self.fillsBesideReenteringFill(hiddenLabelCount: count, placeCount: count, places: .ofLibraryTypeCalledByPages(count: 0)), under: .moduleInfo))
		}
		#expect(steps == [100, 188, 364, 716])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_readsWhatPlaceHoldsOnce_whenCallsOfItsLibraryAndHiddenLabelsGrow() async throws {
		// `Frame` builds N screens, each of which builds `Outer`, whose one place is told of N labels it cannot read. Reading
		// them again for each screen made it grow with N². The path to each of the N calls starts at `Frame`, which declares the
		// N screens. A place reads what `Frame` declares once for all paths, so that adds N and not N² (26N + 30 steps).
		var steps = [Int]()
		for count in [4, 8, 16, 32] {
			let screens = (0..<count).map { seamFixtureType(named: "Screen\($0)", declarations: ["@Instantiated public let outer: Outer"]) }
			let frame = seamFixtureType(named: "Frame", isSeam: true, declarations: (0..<count).map { "@Instantiated public let screen\($0): Screen\($0)" })
			var modules = Self.fillsBesideReenteringFill(hiddenLabelCount: count, placeCount: 1, places: .ofLibraryTypeCalledByPages(count: 0))
			modules.insert(ModuleFixture(name: "Shell", packageName: "Shop", swiftFileContent: (screens + [frame]).map { "import SafeDI\nimport Session\n\n\($0)" }, dependencies: ["Core", "Session"]), at: 2)
			let appFiles = modules[3].swiftFileContent.map { "import Shell\n" + $0.replacingOccurrences(of: "outer: Outer", with: "frame: Frame") }
			modules[3] = ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: appFiles, dependencies: ["Core", "Session", "Shell"])
			try await steps.append(Self.work(in: .presentingPassedUpPlaces, ofModules: modules, under: .moduleInfo))
		}
		#expect(steps == [134, 238, 446, 862])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_gathersWhatFillsHideOncePerOwnPlace_whenHiddenLabelsAndPlacesOfFillGrow() async throws {
		// `Outer`’s fill of `Inner`’s second place has N places of `Outer`’s own, and each is told of the N labels the fill of
		// the first place declares. All places of the fill’s type share one list of them.
		var steps = [Int]()
		for count in [4, 8, 16, 32] {
			try await steps.append(Self.work(in: .presentingPassedUpPlaces, ofModules: Self.fillsBesideReenteringFill(hiddenLabelCount: count, placeCount: count, places: .ofFillItself), under: .moduleInfo))
		}
		#expect(steps == [10, 18, 34, 66])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_ordersWhatFillsHideInProportionToThePlaces_whenHiddenLabelsAndPlacesOfFillDouble() async throws {
		// The N places of `Outer`’s fill share one sorted list of the N labels hidden from them; a list for each place would
		// make it grow with N². Each label reads the call’s builder and is built
		// after it, so the call can’t hand it on, and it is hidden.
		// One place takes two more looks at every size, for the values of levels that no round of a loop opened.
		var ordered = [Int]()
		for count in [4, 8, 16, 32] {
			try await ordered.append(Self.work(in: .orderingHiddenValuesOfOwnPlaces, ofModules: Self.fillsBesideReenteringFill(hiddenLabelCount: count, areLabelsBuiltAfterCall: true, placeCount: count, places: .ofFillItself), under: .moduleInfo))
		}
		#expect(ordered == [10, 18, 34, 66])
	}

	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_keepsEachHiddenValueOncePerPlace_whenCallsPresentingSamePlacesGrow(areCallsInsideFill: Bool) async throws {
		// N pages each call `Deep`, which passes up the same four places, so each place is presented N times, by a
		// call whose path holds all N pages. A place keeps each value it cannot read once. Keeping the list of each call made
		// what the places keep until the last call is presented grow with N².
		var kept = [Int]()
		for count in [4, 8, 16, 32] {
			let modules = areCallsInsideFill ? Self.fillsBesideReenteringFill(hiddenLabelCount: 4, placeCount: 4, places: .ofLibraryTypeCalledByPages(count: count)) : Self.pagesCallingLibraryType(pageCount: count, placeCount: 4)
			try await kept.append(Self.work(in: .keepingHiddenValuesOfPlaces, ofModules: modules, under: .moduleInfo))
		}
		if areCallsInsideFill {
			#expect(kept == [124, 188, 316, 572])
		} else {
			#expect(kept == [92, 156, 284, 540])
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_gathersWhatFillsHideOncePerPath_whenFillsThatEachBuildTheLibraryTypeAgainDouble() async throws {
		// `Hub` builds N places, and `Session` fills each with a type that builds `Vault`, a library type that builds `Hub`,
		// again. `Writer`, a library type of `Session`'s, builds `Hub` too, so each fill stands inside each of the N others: some
		// N⁴ routes lead to a call that enters a fill again, through N paths. What fills each of the N places is told of what the
		// N paths declare and what the calls on them hand on, and of what the types on the way to each of the N² places
		// that these calls fill are forwarded (7N² + 13N in all). A copy for each route made it grow with N⁴, in memory too.
		var gathered = [Int]()
		var kept = [Int]()
		for count in [4, 8, 16] {
			let work = try await Self.workByStep(ofModules: Self.fillsBuildingTheLibraryTypeAgain(count: count), under: .moduleInfo)
			gathered.append(work[.gatheringHiddenValuesOfFills, default: 0])
			kept.append(work[.keepingHiddenValuesOfPlaces, default: 0])
		}
		#expect(gathered == [164, 552, 2_000])
		#expect(kept == [36, 68, 132])
	}

	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_foldsRoutesOfEachTypeOnceItsCallersAre_whenLayersThatEachOpenTheNextSeveralTimesDouble(leadsLastLayerBack: Bool) async throws {
		// Each of N layers opens the next three times. Each further builder adds itself to what is above the layers beneath, which
		// were all folded again for it: 48,015 types instead of 255 at 64 layers, each with a set of the layers above. A loop
		// keeps those sets, a bit for each of its 3 N builders, so each of a call's four sets takes 1, 2 and 3 words here.
		var folded = [Int]()
		for count in [16, 32, 64] {
			try await folded.append(Self.work(in: .foldingRoutesOfSeamTrees, ofModules: Self.layersOpeningTheNextSeveralTimes(layerCount: count, leadsLastLayerBack: leadsLastLayerBack), under: .moduleInfo))
		}
		#expect(folded == (leadsLastLayerBack ? [1_340, 5_004, 14_716] : [262, 550, 1_126]))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_listsWhatALoopDeclaresOncePerScope_whenCallsInsideItGrow() async throws {
		// The innermost of four screens, each opened again by the next, makes N calls of `Deep`, whose place `App` fills. Each of
		// the N calls is told what is declared between it and the screens above that open again, which is the N calls themselves
		// and a few builders. The calls share one list for each screen; a list of its own for each call made it grow with N².
		var listed = [Int]()
		for count in [4, 8, 16, 32] {
			try await listed.append(Self.work(in: .collectingDeclarationsOfACycle, ofModules: Self.screensOpenedAgain(screenCount: 4, callCount: count), under: .moduleInfo))
		}
		#expect(listed == [30, 54, 102, 198])
	}

	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_listsWhatTheWayToATypesCallsDeclaresOnce_whenItsCallsGrow(doBuildersStandBetweenCalls: Bool) async throws {
		// The innermost of four screens makes N calls of `Deep`, and each needs what the types on its way declare: the N calls and
		// a few builders. The calls share that list. A list for each call made it grow with N². With a builder after each call,
		// whose type calls `Deep` too, the calls the walk meets one after another never have the same way.
		var listed = [Int]()
		for count in [4, 8, 16, 32] {
			try await listed.append(Self.work(in: .listingDeclarationsOnTheWayToCalls, ofModules: Self.screensOpenedAgain(screenCount: 4, callCount: count, builtByOneTypeBetweenCalls: doBuildersStandBetweenCalls), under: .moduleInfo))
		}
		#expect(listed == (doBuildersStandBetweenCalls ? [38, 62, 110, 206] : [22, 30, 46, 78]))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_findsEachValueOnPathToPublicMockCallByItsLabel_whenValuesCalledMockReceivesGrow() async throws {
		// `Outer`'s public mock binds N values and calls `Inner`'s, which receives them and passes up a place built inside a
		// `@Sendable` function. Each value the place cannot read is the one `Outer` binds, found by its label: one look-up for
		// each, and one to find which declaration of each property is the nearest. Reading all N for each of them made it grow with N².
		var steps = [Int]()
		for count in [4, 8, 16, 32] {
			try await steps.append(Self.work(in: .presentingPassedUpPlaces, ofModules: Self.publicMockCallReceivingValues(count: count), under: .moduleInfo))
		}
		#expect(steps == [26, 46, 86, 166])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_readsForwardedValuesOfEachCallOnce_whenCallsForwardingAValueGrow() async throws {
		// `Outer` opens N library types, each forwarded a value of its own and holding a place that `App` fills with a type that
		// reads the value. For each place `Outer` lists the one value its call forwards.
		var listed = [Int]()
		for count in [8, 16, 32] {
			let steps = try await Self.workByStep(ofModules: Self.pagesForwardingAValue(count: count), under: .moduleInfo)
			listed.append(steps[.listingDeclarationsOnTheWayToCalls, default: 0])
		}
		#expect(listed == [32, 64, 128])
	}

	@Test(arguments: [true, false])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_readsEachSeamOfModulesBelowOnce_whenModulesGrowWithASeamEach(declaresNamesEscaping: Bool) async throws {
		// N modules, none of which sees another, each declare a seam that receives a closure, and `App` calls every seam. The
		// plugin stores no signatures, so `App`'s run computes each module's. Reading every seam found so far for each module
		// made it grow with N².
		var steps = [Int]()
		for count in [2, 4, 8, 16] {
			let alias = declaresNamesEscaping ? "() -> Void" : "Int"
			func declaringEvents(_ type: String) -> String {
				declaresNamesEscaping ? Self.declaringEventsEscaping(type) : type
			}
			let features = (0..<count).map { index in
				ModuleFixture(name: "Feature\(index)", packageName: "Shop", swiftFileContent: [
					"public typealias Event\(index) = \(alias)\npublic protocol Held\(index): Sendable {}",
					declaringEvents(seamFixtureType(named: "Home\(index)", isSeam: true, declarations: ["@Received let onEvent\(index): Event\(index)", "@Instantiated let held\(index): any Held\(index)"])),
				].map { "import SafeDI\n\n\($0)" })
			}
			let imports = "import SafeDI\n" + (0..<count).map { "import Feature\($0)\n" }.joined()
			let app = ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ([
				declaringEvents(seamFixtureType(named: "Host", declarations: (0..<count).map { "@Forwarded let onEvent\($0): Event\($0)" } + (0..<count).map { "@Instantiated let home\($0): Home\($0)" })),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let hostBuilder: Instantiator<Host>"]),
			] + (0..<count).map {
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Fill\($0)", fulfilling: "Held\($0)", declarations: [])
			}).map { "\(imports)\n\($0)" }, dependencies: features.map(\.name))
			try await steps.append(Self.work(ofModules: features + [app], under: .swiftPackagePlugin))
		}
		#expect(steps == (declaresNamesEscaping ? [18, 36, 72, 144] : [0, 0, 0, 0]))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_findsHomesAndPlacesFlatPerSeam_whenSeamsWhoseHoleFillReadsLazyCycleLabelDouble() async throws {
		// Two, four and then eight copies in one module of a seam whose hole's fill reads a lazy cycle's label
		// (`SafeDIToolSeamLazyCycleTests`' `FeatureSeam`). Each seam's own mock is written from the bodies of its types, which
		// finds where each type is built and what fills each place once per seam. The mock of a seam alone in its
		// module has no function another mock could share, so no home is looked for there. Its calls are looked at twice: once for
		// the places and once for what the module’s shared functions are asked. Those of each type that a call from outside a
		// loop enters are looked at once more, six for each seam. The six declarations of each seam are looked
		// at once for its homes.
		var countsBySeams = [[Int]]()
		for seamCount in [2, 4, 8] {
			let workLog = GenerationWorkLog(of: [.findingHomesOfMockTypes, .findingPlacesOfMockTypes])
			_ = try await GenerationWork.$observer.withValue(workLog.observer) {
				try await executeSafeDIToolTest(
					swiftFileContent: (0..<seamCount).map(Self.seamWhoseHoleFillReadsLazyCycleLabel(index:)),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
					moduleMembershipArguments: ["--module-name", "Feature"],
				)
			}
			countsBySeams.append([GenerationWork.Step.findingHomesOfMockTypes, .findingPlacesOfMockTypes].map { step in
				workLog.recorded.reduce(0) { $1.step == step ? $0 + $1.elementCount : $0 }
			})
		}
		#expect(countsBySeams == [[12, 56], [24, 112], [48, 224]])
	}

	// MARK: Private

	/// How much work `generate`'s runs over `modules` did in `step`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private static func work(in step: GenerationWork.Step = .findingEscapingTypeNames, ofModules modules: [ModuleFixture], under integration: MultiModuleIntegration) async throws -> Int {
		try await workByStep(ofModules: modules, under: integration)[step, default: 0]
	}

	/// How much work `generate`'s runs over `modules` did in each step.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private static func workByStep(ofModules modules: [ModuleFixture], under integration: MultiModuleIntegration) async throws -> [GenerationWork.Step: Int] {
		let workTotals = GenerationWorkTotals()
		_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
			var filesMade = [URL]()
			defer {
				for file in filesMade {
					try? FileManager.default.removeItem(at: file)
				}
			}
			return try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, compileVerification: .skipped, filesToDelete: &filesMade)
		}
		return workTotals.recorded.reduce(into: [:]) { $0[$1.step, default: 0] += $1.elementCount }
	}

	/// A seam `Outer` whose fill of a place of the seam it calls, `Inner`, holds `count` places that `App` fills, each with a type
	/// that reads `onRefresh`, which the first of `count` pages holds above one route to `Inner`'s place and none above the
	/// other. Where `eachPageHoldsLabel`, each page holds a label of its own, and each place's type reads another of them.
	private static func placesReadingInnerRoutes(count: Int, eachPageHoldsLabel: Bool = false) -> [ModuleFixture] {
		let labels = eachPageHoldsLabel ? (0..<count).map { "onRefresh\($0)" } : ["onRefresh"]
		let pages = (0..<count).map { page in
			let next = page == count - 1 ? "modelBuilder: Instantiator<Model>" : "page\(page + 1)Builder: Instantiator<Page\(page + 1)>"
			let held = page < labels.count ? ["@Forwarded public let \(labels[page]): Refresh"] : []
			return seamFixtureType(named: "Page\(page)", declarations: held + ["@Instantiated public let \(next)"])
		}
		let gadgets = (0..<count).map { "public protocol Gadget\($0) {}" }
		let core = ["public final class Refresh: Sendable {}", "public protocol Service {}"] + gadgets + pages + [
			seamFixtureType(named: "Model", declarations: ["@Instantiated public let service: any Service"]),
			seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let page0Builder: Instantiator<Page0>", "@Instantiated public let modelBuilder: Instantiator<Model>"]),
		]
		let session = [
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalService", fulfilling: "Service", declarations: (0..<count).map { "@Instantiated public let gadget\($0): any Gadget\($0)" }),
			seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"]),
		]
		let localGadgets = (0..<count).map { SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalGadget\($0)", fulfilling: "Gadget\($0)", declarations: ["@Received public let \(labels[$0 % labels.count]): Refresh"]) }
		let app = localGadgets + [
			seamFixtureType(named: "Feed", declarations: labels.map { "@Forwarded public let \($0): Refresh" } + ["@Instantiated public let outer: Outer"]),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let feedBuilder: Instantiator<Feed>"]),
		]
		return [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: core.map { "import SafeDI\n\n\($0)" }),
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: session.map { "import Core\nimport SafeDI\n\n\($0)" }, dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: app.map { "import Core\nimport SafeDI\nimport Session\n\n\($0)" }, dependencies: ["Core", "Session"]),
		]
	}

	/// A library type `House` whose `Session` builds `count` library types, each with a place that `Model` fills, which receives
	/// the builders of them all.
	private static func fillReadingBuildersOfItsCallers(count: Int) -> [ModuleFixture] {
		let core = ["public protocol Service {}"] + (0..<count).map {
			seamFixtureType(named: "Page\($0)", isSeam: true, declarations: ["@Instantiated public let service: any Service"])
		}
		let session = [
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Model", fulfilling: "Service", declarations: (0..<count).map { "@Received(onlyIfAvailable: true) public let page\($0)Builder: Instantiator<Page\($0)>?" }),
			seamFixtureType(named: "Session", declarations: (0..<count).map { "@Instantiated public let page\($0)Builder: Instantiator<Page\($0)>" }),
			seamFixtureType(named: "House", isSeam: true, declarations: ["@Instantiated public let session: Session"]),
		]
		return [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: core.map { "import SafeDI\n\n\($0)" }),
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: session.map { "import Core\nimport SafeDI\n\n\($0)" }, dependencies: ["Core"]),
		]
	}

	/// The places beneath the fill of `Inner`’s second place in `fillsBesideReenteringFill(hiddenLabelCount:placeCount:places:)`.
	private enum PlacesInsideFill {
		/// The fill declares them, so they are `Outer`’s own.
		case ofFillItself
		/// `Deep` declares them, which `count` pages beside one another in the fill each call. No page, and the fill calls it.
		case ofLibraryTypeCalledByPages(count: Int)
	}

	/// A seam `Outer` that calls `Inner`, whose first place it fills with a type that declares `hiddenLabelCount` labels and
	/// builds `Inner` again, before them where `areLabelsBuiltAfterCall`, and whose second it fills with a type beneath which
	/// `placeCount` places stand that `App` fills.
	private static func fillsBesideReenteringFill(hiddenLabelCount: Int, areLabelsBuiltAfterCall: Bool = false, placeCount: Int, places: PlacesInsideFill) -> [ModuleFixture] {
		let gadgets = (0..<placeCount).map { "@Instantiated public let gadget\($0): any Gadget\($0)" }
		let labels = (0..<hiddenLabelCount).map { "@Instantiated public let label\($0): Label" }
		let call = ["@Instantiated public let innerBuilder: Instantiator<Inner>"]
		let (secondDeclarations, pages) = switch places {
		case .ofFillItself:
			(gadgets, [String]())
		case let .ofLibraryTypeCalledByPages(count):
			if count == 0 {
				(["@Instantiated public let deep: Deep"], [])
			} else {
				((0..<count).map { "@Instantiated public let page\($0): Page\($0)" }, (0..<count).map { seamFixtureType(named: "Page\($0)", declarations: ["@Instantiated public let deep: Deep"]) })
			}
		}
		let core = ["public protocol First {}", "public protocol Second {}"] + (0..<placeCount).map { "public protocol Gadget\($0) {}" } + [
			seamFixtureType(named: "Inner", isSeam: true, declarations: [
				#"@Instantiated(fulfilledByType: "LocalFirst") public let firstBuilder: ErasedInstantiator<(), any First>"#,
				"@Instantiated public let second: any Second",
			]),
			seamFixtureType(named: "Deep", isSeam: true, declarations: gadgets),
		]
		let session = pages + [
			seamFixtureType(named: "Label", declarations: areLabelsBuiltAfterCall ? ["@Received public let innerBuilder: Instantiator<Inner>"] : []),
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalFirst", fulfilling: "First", declarations: areLabelsBuiltAfterCall ? call + labels : labels + call),
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalSecond", fulfilling: "Second", declarations: secondDeclarations),
			seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"]),
		]
		return modulesFillingPlacesOfOuter(core: core, session: session, placeCount: placeCount)
	}

	/// A type `Hub` with `count` places, built by the library types `Vault`, of its own module, and `Writer`, of the module that
	/// fills each place with a type that declares a label and builds `Vault` again. `Hub`'s last place stays open.
	private static func fillsBuildingTheLibraryTypeAgain(count: Int) -> [ModuleFixture] {
		let core = ["public protocol Gadget {}"] + (0..<count).map { "public protocol Place\($0) {}" } + [
			seamFixtureType(named: "Label", declarations: []),
			seamFixtureType(named: "Hub", declarations: (0..<count).map { "@Instantiated(fulfilledByType: \"Fill\($0)\") public let place\($0)Builder: ErasedInstantiator<(), any Place\($0)>" } + ["@Instantiated public let gadget: any Gadget"]),
			seamFixtureType(named: "Vault", isSeam: true, declarations: ["@Instantiated public let hubBuilder: Instantiator<Hub>"]),
		]
		let session = (0..<count).map {
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Fill\($0)", fulfilling: "Place\($0)", declarations: ["@Instantiated public let label\($0): Label", "@Instantiated public let vault\($0)Builder: Instantiator<Vault>"])
		} + [
			seamFixtureType(named: "Writer", isSeam: true, declarations: ["@Instantiated public let hubBuilder: Instantiator<Hub>"]),
		]
		return [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: core.map { "import SafeDI\n\n\($0)" }),
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: session.map { "import Core\nimport SafeDI\n\n\($0)" }, dependencies: ["Core"]),
		]
	}

	/// A seam `Outer` that builds `pageCount` pages, each of which calls `Deep`, whose `placeCount` places `App` fills.
	private static func pagesCallingLibraryType(pageCount: Int, placeCount: Int) -> [ModuleFixture] {
		let core = (0..<placeCount).map { "public protocol Gadget\($0) {}" } + [
			seamFixtureType(named: "Deep", isSeam: true, declarations: (0..<placeCount).map { "@Instantiated public let gadget\($0): any Gadget\($0)" }),
		]
		let session = (0..<pageCount).map { seamFixtureType(named: "Page\($0)", declarations: ["@Instantiated public let deep: Deep"]) } + [
			seamFixtureType(named: "Outer", isSeam: true, declarations: (0..<pageCount).map { "@Instantiated public let page\($0): Page\($0)" }),
		]
		return modulesFillingPlacesOfOuter(core: core, session: session, placeCount: placeCount)
	}

	/// A seam `Office` with a place beside a builder of the first of `layerCount` layers, each of which holds three builders of the
	/// next. The last one holds a builder of the first where `leadsLastLayerBack`.
	private static func layersOpeningTheNextSeveralTimes(layerCount: Int, leadsLastLayerBack: Bool) -> [ModuleFixture] {
		let layers = (0..<layerCount).map { layer in
			seamFixtureType(named: "Layer\(layer)", declarations: layer < layerCount - 1
				? ["first", "second", "third"].map { "@Instantiated let \($0)Builder: Instantiator<Layer\(layer + 1)>" }
				: leadsLastLayerBack ? ["@Instantiated let layer0Builder: Instantiator<Layer0>"] : [])
		}
		return [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["public protocol Api {}"] + layers + [
			seamFixtureType(named: "Office", isSeam: true, declarations: ["@Instantiated let api: any Api", "@Instantiated let layer0Builder: Instantiator<Layer0>"]),
		])]
	}

	/// A seam `Outer` that opens the first of `screenCount` screens, each of which opens the next and the one before again. The last
	/// one builds `callCount` types `Deep`, whose place `App` fills, and after each, where `builtByOneTypeBetweenCalls`, a builder
	/// of a type `Cell` that builds a `Deep` too.
	private static func screensOpenedAgain(screenCount: Int, callCount: Int, builtByOneTypeBetweenCalls: Bool = false) -> [ModuleFixture] {
		let screens = (0..<screenCount).map { index in
			let opened = [index - 1, index + 1].filter { (0..<screenCount).contains($0) }
			return seamFixtureType(named: "Screen\(index)", declarations: opened.map { "@Instantiated public let screen\($0)Builder: Instantiator<Screen\($0)>" }
				+ (index == screenCount - 1 ? (0..<callCount).flatMap { ["@Instantiated public let deep\($0): Deep"] + (builtByOneTypeBetweenCalls ? ["@Instantiated public let cell\($0)Builder: Instantiator<Cell>"] : []) } : []))
		} + (builtByOneTypeBetweenCalls ? [seamFixtureType(named: "Cell", declarations: ["@Instantiated public let deep: Deep"])] : [])
		return modulesFillingPlacesOfOuter(
			core: ["public protocol Gadget0 {}", seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let gadget0: any Gadget0"])],
			session: screens + [seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let screen0Builder: Instantiator<Screen0>"])],
			placeCount: 1,
		)
	}

	/// The modules `Core`, with `count` seams that are each forwarded a value and leave a place open, `Session`, whose seam
	/// `Outer` opens each of them, and `App`, which fills each place with a type that reads the value.
	private static func pagesForwardingAValue(count: Int) -> [ModuleFixture] {
		let pages = (0..<count).flatMap { index in
			[
				"public final class Token\(index): Sendable {}",
				"public protocol Gadget\(index) {}",
				seamFixtureType(named: "Page\(index)", isSeam: true, declarations: ["@Forwarded public let token\(index): Token\(index)", "@Instantiated public let gadget\(index): any Gadget\(index)"]),
			]
		}
		let outer = seamFixtureType(named: "Outer", isSeam: true, declarations: (0..<count).map { "@Instantiated public let page\($0)Builder: Instantiator<Page\($0)>" })
		let app = (0..<count).map { SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalGadget\($0)", fulfilling: "Gadget\($0)", declarations: ["@Received public let token\($0): Token\($0)"]) } + [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"]),
		]
		return [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: pages.map { "import SafeDI\n\n\($0)" }),
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: ["import Core\nimport SafeDI\n\n\(outer)"], dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: app.map { "import Core\nimport SafeDI\nimport Session\n\n\($0)" }, dependencies: ["Core", "Session"]),
		]
	}

	/// The modules `Core`, `Session`, which declares a seam `Outer`, and `App`, whose root builds `Outer` and fills the places
	/// of `placeCount` protocols `Gadget0` and on.
	private static func modulesFillingPlacesOfOuter(core: [String], session: [String], placeCount: Int) -> [ModuleFixture] {
		let app = (0..<placeCount).map { SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalGadget\($0)", fulfilling: "Gadget\($0)", declarations: []) } + [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"]),
		]
		return [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: core.map { "import SafeDI\n\n\($0)" }),
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: session.map { "import Core\nimport SafeDI\n\n\($0)" }, dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: app.map { "import Core\nimport SafeDI\nimport Session\n\n\($0)" }, dependencies: ["Core", "Session"]),
		]
	}

	/// A type `Outer` whose public mock builds `count` values and calls the public mock of `Core`'s `Inner`, which receives them
	/// and leaves a place open that it builds inside a `@Sendable` function. `Inner`'s initializer is internal, so `Session`
	/// builds it by its public mock alone. `App`'s mock calls `Outer`'s and fills the place.
	private static func publicMockCallReceivingValues(count: Int) -> [ModuleFixture] {
		func declaringPublicMock(_ type: String) -> String {
			type.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
		}
		let values = (0..<count).map { "@Instantiable\npublic struct Value\($0): Instantiable, Sendable {\n    public init() {}\n}" }
		let core = ["public protocol Gadget: Sendable {}"] + values + [
			seamFixtureType(named: "Page", declarations: ["@Instantiated public let gadget: any Gadget"]),
			declaringPublicMock(seamFixtureType(named: "Inner", declarations: (0..<count).map { "@Received public let value\($0): Value\($0)" } + ["@Instantiated public let pageBuilder: SendableInstantiator<Page>"])).replacingOccurrences(of: "public init(", with: "init("),
		]
		let session = [
			declaringPublicMock(seamFixtureType(named: "Outer", declarations: (0..<count).map { "@Instantiated public let value\($0): Value\($0)" } + ["@Instantiated public let inner: Inner"])),
		]
		let app = [
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalGadget", fulfilling: "Gadget", declarations: []),
			seamFixtureType(named: "Screen", declarations: ["@Instantiated public let outer: Outer"]).replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
		]
		return [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: core.map { "import SafeDI\n\n\($0)" }),
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: session.map { "import Core\nimport SafeDI\n\n\($0)" }, dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: app.map { "import Core\nimport SafeDI\nimport Session\n\n\($0)" }, dependencies: ["Core", "Session"]),
		]
	}

	/// A seam `Outer` over a tree of types whose leaves each build one of `count` seams of `Core`, `Inner0` and on. Each of them
	/// has one place, beneath a page that holds a label of the seam's own and beside that page, whose fill builds a type of
	/// `App` that reads the label.
	private static func innerSeamsWithALabelEach(count: Int) -> [ModuleFixture] {
		let core = (0..<count).flatMap { seam in
			[
				"public final class Event\(seam): Sendable {}",
				"public protocol Service\(seam) {}",
				"public protocol Gadget\(seam) {}",
				seamFixtureType(named: "Page\(seam)", declarations: ["@Forwarded public let onEvent\(seam): Event\(seam)", "@Instantiated public let model\(seam)Builder: Instantiator<Model\(seam)>"]),
				seamFixtureType(named: "Model\(seam)", declarations: ["@Instantiated public let service\(seam): any Service\(seam)"]),
				seamFixtureType(named: "Inner\(seam)", isSeam: true, declarations: ["@Instantiated public let page\(seam)Builder: Instantiator<Page\(seam)>", "@Instantiated public let model\(seam)Builder: Instantiator<Model\(seam)>"]),
			]
		}
		let nodes = (0..<2 * count - 1).map { node in
			let children = node >= count - 1 ? ["inner\(node - count + 1): Inner\(node - count + 1)"] : ["node\(2 * node + 1): Node\(2 * node + 1)", "node\(2 * node + 2): Node\(2 * node + 2)"]
			return seamFixtureType(named: "Node\(node)", declarations: children.map { "@Instantiated public let \($0)" })
		}
		let localServices = (0..<count).map { SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalService\($0)", fulfilling: "Service\($0)", declarations: ["@Instantiated public let gadget\($0): any Gadget\($0)"]) }
		let session = localServices + nodes + [seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let node0: Node0"])]
		let localGadgets = (0..<count).map { SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalGadget\($0)", fulfilling: "Gadget\($0)", declarations: ["@Received public let onEvent\($0): Event\($0)"]) }
		let app = localGadgets + [
			seamFixtureType(named: "Feed", declarations: (0..<count).map { "@Forwarded public let onEvent\($0): Event\($0)" } + ["@Instantiated public let outer: Outer"]),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let feedBuilder: Instantiator<Feed>"]),
		]
		return [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: core.map { "import SafeDI\n\n\($0)" }),
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: session.map { "import Core\nimport SafeDI\n\n\($0)" }, dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: app.map { "import Core\nimport SafeDI\nimport Session\n\n\($0)" }, dependencies: ["Core", "Session"]),
		]
	}

	/// `type` with each closure its initializer takes declared `@escaping`: `seamFixtureType` sees no typealias.
	private static func declaringEventsEscaping(_ type: String) -> String {
		type.split(separator: "\n", omittingEmptySubsequences: false).map { line in
			line.contains("init(") ? line.replacingOccurrences(of: ": Event", with: ": @escaping Event") : String(line)
		}.joined(separator: "\n")
	}

	/// A seam whose module fulfills no `Network`, so `Home`'s `network` is a hole whose fill reads the lazy cycle label
	/// `badge`, each type’s name starting with `S` and `index`.
	private static func seamWhoseHoleFillReadsLazyCycleLabel(index: Int) -> String {
		let prefix = "S\(index)"
		return """
		public protocol \(prefix)Network: Sendable {}
		@Instantiable
		public final class \(prefix)Badge: Instantiable, Sendable {
		    public init() {}
		}
		@Instantiable
		public final class \(prefix)BadgeReader: Instantiable, Sendable {
		    public init(badge: \(prefix)Badge?) { self.badge = badge }
		    @Received(onlyIfAvailable: true) let badge: \(prefix)Badge?
		}
		@Instantiable
		public final class \(prefix)Home: Instantiable, Sendable {
		    public init(network: any \(prefix)Network, feedBuilder: SendableInstantiator<\(prefix)Feed>) { self.network = network; self.feedBuilder = feedBuilder }
		    @Instantiated let network: any \(prefix)Network
		    @Instantiated let feedBuilder: SendableInstantiator<\(prefix)Feed>
		}
		@Instantiable
		public final class \(prefix)Feed: Instantiable, Sendable {
		    public init(badgeReader: \(prefix)BadgeReader, sheetBuilder: SendableInstantiator<\(prefix)Sheet>, home: SendableLazilyInstantiated<\(prefix)Home>) { self.badgeReader = badgeReader; self.sheetBuilder = sheetBuilder; self.home = home }
		    @Instantiated let badgeReader: \(prefix)BadgeReader
		    @Instantiated let sheetBuilder: SendableInstantiator<\(prefix)Sheet>
		    @Instantiated let home: SendableLazilyInstantiated<\(prefix)Home>
		}
		@Instantiable
		public final class \(prefix)Sheet: Instantiable, Sendable {
		    public init(badge: SendableLazilyInstantiated<\(prefix)Badge>, feedBuilder: SendableInstantiator<\(prefix)Feed>) { self.badge = badge; self.feedBuilder = feedBuilder }
		    @Instantiated let badge: SendableLazilyInstantiated<\(prefix)Badge>
		    @Instantiated let feedBuilder: SendableInstantiator<\(prefix)Feed>
		}
		@Instantiable(generateDependencyTree: true, generateMock: true)
		public final class \(prefix)FeatureSeam: Instantiable, Sendable {
		    public init(badge: SendableLazilyInstantiated<\(prefix)Badge>, home: SendableLazilyInstantiated<\(prefix)Home>) { self.badge = badge; self.home = home }
		    @Instantiated let badge: SendableLazilyInstantiated<\(prefix)Badge>
		    @Instantiated let home: SendableLazilyInstantiated<\(prefix)Home>
		}
		"""
	}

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
	/// layers: 2.4.1's walks of the same trees, which the fill channel of the per-type facts removes, and the walk that finds
	/// the ways to a seam's places, whose every visit holds the form of each label declared above it, and the hole a reader
	/// makes of a place for each way, which holds the values declared above the place.
	private static let stepsCopyingWhatIsAbove: Set<GenerationWork.Step> = [.readingFillTrees, .findingDeclarationsHiddenByReenteringCalls, .comparingFormsOfSeamWays, .holdingFieldsOfSeamWays]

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
