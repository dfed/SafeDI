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

/// How the work of a library's own module grows: the module that declares a library type writes its file and its own code
/// once per type and place, so its work and its `.safedi` follow what it declares, never the ways through it.
struct SafeDIToolLibraryOwnTreeGrowthTests: ~Copyable {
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

	/// Every two layers twice as many ways lead to the places, while each layer declares four screens. So the library's own
	/// work grows by as much for every further layer.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheLayers_whenManyWaysLeadToThePlacesOfTheLibrarysOwnModule() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for layers in [8, 10, 12] {
			try await work.append(countedWork(of: [Self.libraryOfLayers(layers)]))
		}
		let stepsThatGrowFaster = Self.stepsGrowingFasterThanEqualSteps(work)
		// A library’s walk goes down to a type again wherever a label reaches it in a new form, and each layer brings more
		// labels, until the list of places is written once per type (piece 3’s landing 4b). So these steps, and no other, grow
		// with the layers squared.
		// The pass that finds the scopes met on several routes follows each scope the walk made once, so it grows as they do.
		// Each type’s list holds the places of every layer beneath it, which grow with the layers.
		// Too few labels for the forms that are kept: `generate_keepsAsManyFormsForEachFurtherLayer_whenTheLabelsFillABlock` asks for them.
		#expect(stepsThatGrowFaster.filter { $0 != .keepingFormsOfSeamWays } == [.findingSeamWays, .findingScopesOnSeveralRoutes, .comparingFormsOfSeamWays, .listingPlacesInTrees])
		#expect(work.allSatisfy { $0[.findingScopesOnSeveralRoutes, default: 0] <= $0[.findingSeamWays, default: 0] })
		let stepsThatGrowFasterThanTheSquare = GenerationWork.Step.allCases.filter { step in
			let counts = work.map { $0[step, default: 0] }
			return !(counts[2] - counts[1]).isAtMost(2, times: counts[1] - counts[0])
		}
		#expect(stepsThatGrowFasterThanTheSquare == [])
	}

	/// A route copies the forms of 32 labels at once (`SeamSiteWays.FormsByLabel`). So what each layer adds grows until the library
	/// declares 32 labels, and no more from there.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_keepsAsManyFormsForEachFurtherLayer_whenTheLabelsFillABlock() async throws {
		var counts = [Int]()
		for layers in [24, 32, 40] {
			try await counts.append(countedWorkWithoutStoredFile(of: Self.libraryOfLayers(layers))[.keepingFormsOfSeamWays, default: 0])
		}
		#expect(counts[0] > 0)
		#expect((counts[2] - counts[1]).isAtMost(1, times: counts[1] - counts[0]), "\(counts)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesAsMuchForEachFurtherLayer_whenManyWaysLeadToThePlacesOfTheLibrarysOwnModule() async throws {
		var sizes = [LibraryOutputSize]()
		for layers in [8, 10, 12] {
			try await sizes.append(libraryOutputSize(of: Self.libraryOfLayers(layers)))
		}
		let moduleInfoGrowsByAsMuch = (sizes[2].moduleInfoBytes - sizes[1].moduleInfoBytes).isAtMost(1, times: sizes[1].moduleInfoBytes - sizes[0].moduleInfoBytes)
		let codeGrowsByAsMuch = (sizes[2].codeBytes - sizes[1].codeBytes).isAtMost(1, times: sizes[1].codeBytes - sizes[0].codeBytes)
		withKnownIssue("A library’s `.safedi` lists each place with the whole way to it, which gets longer with each layer, until the file names no way (left to the release after 2.4.7).") {
			#expect(moduleInfoGrowsByAsMuch)
		}
		// Until then two further layers add at most half as much again as the two before them, as a square does.
		#expect((2 * (sizes[2].moduleInfoBytes - sizes[1].moduleInfoBytes)).isAtMost(3, times: sizes[1].moduleInfoBytes - sizes[0].moduleInfoBytes))
		#expect(codeGrowsByAsMuch)
	}

	/// Each library type builds the one before it, so a library type built by another is a call there and the chain's work
	/// follows its length. Only the lists of the types beneath each library type are longer the further up it stands.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheChain_whenEachLibraryTypeBuildsTheOneBeforeIt() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for length in [50, 100, 200] {
			try await work.append(countedWork(of: [Self.chainOfLibraryTypes(length)]))
		}
		#expect(work.allSatisfy { $0[.bindingTypeBodies, default: 0] > 0 })
		#expect(Self.stepsGrowingFasterThanTheSize(work, sizes: [50, 100, 200]) == [.listingTypesBeneathLibraryTypes])
	}

	/// Each library type of the chain has a place of its own, which it and those above it pass on. Each type’s places are read
	/// once for the types that fill them, however many types above call it: N(N - 1) / 2 places, as many as the types below
	/// the last list. Reading them again at each level grew with the cube of the chain.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsThePlacesOfEachLibraryTypeOnce_whenEachOfAChainHoldsAPlace() async throws {
		var placesRead = [Int]()
		for length in [8, 16, 32] {
			try await placesRead.append(countedWork(of: [Self.chainOfLibraryTypes(length, eachHoldsAPlace: true)])[.findingFulfillersOfPlaces, default: 0])
		}
		#expect(placesRead == [28, 120, 496])
	}

	/// Every library type of the chain publishes the way through those beneath it to the place at the chain's end. The types
	/// beneath each one are listed anew. Each one also makes the call of the library type it builds, and no other, and a call
	/// goes over each of its levels once to find what it leads to, so both grow with the square of the chain, where 2.4.6 takes
	/// its fourth power for the calls. These are today's counts and should go down.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_listsTypesAndPlacesBeneathEachLibraryType_whenChainOfLibraryTypesEndsInAPlace() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for length in [8, 16, 32] {
			try await work.append(countedWork(of: [Self.chainOfLibraryTypesEndingInAPlace(length)]))
		}
		#expect(work.map { $0[.listingTypesBeneathLibraryTypes, default: 0] } == [93, 249, 753])
		#expect(work.map { $0[.findingPlacesOfCalledLevels, default: 0] } == [200, 784, 3_104])
		// Each library type’s levels are looked through once: N(N + 1) / 2 cases, as many as their signatures list together.
		#expect(work.map { $0[.lookingForFulfillersLevels, default: 0] } == [36, 136, 528])
		// What the chain writes grows with its square too: each library type declares a level for every one beneath it.
		#expect(Self.stepsGrowingFasterThanTheSize(work, sizes: [8, 16, 32]) == [.declaringLevelsOfHoleTypes, .listingTypesBeneathLibraryTypes, .findingPlacesOfCalledLevels, .keepingHiddenValuesOfPlaces, .lookingForFulfillersLevels])
	}

	/// The value the app supplies stands at the bottom of a chain of types beneath one library type, so the library's work
	/// follows the depth.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheDepth_whenThePlaceStandsDeepBeneathTheLibraryType() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for depth in [50, 100, 200] {
			try await work.append(countedWork(of: [Self.placeBeneathChain(libraryTypes: 1, depth: depth)]))
		}
		#expect(work.allSatisfy { $0[.bindingTypeBodies, default: 0] > 0 })
		#expect(Self.stepsGrowingFasterThanTheSize(work, sizes: [50, 100, 200]) == [])
	}

	/// The chain stands beside two types that build each other, so the scopes of the loop are visited on several routes and
	/// those of the chain on one: what the labels above a type of the chain do is never compared.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheDepth_whenThePlaceStandsDeepBesideALoop() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for depth in [50, 100, 200] {
			try await work.append(countedWork(of: [Self.placeBeneathChain(libraryTypes: 1, depth: depth, loop: .beside)]))
		}
		#expect(work.allSatisfy { $0[.comparingFormsOfSeamWays, default: 0] > 0 })
		#expect(work.allSatisfy { $0[.findingScopesOnSeveralRoutes, default: 0] > 0 })
		#expect(Self.stepsGrowingFasterThanTheSize(work, sizes: [50, 100, 200]) == [])
	}

	/// A chain that leads to a loop, or stands beneath a type of one, compares the labels above each of its types, and each
	/// type of this chain declares one: the count grows up to the square of the depth, and no other step does.
	@Test(arguments: [ChainAtALoop.leadingToIt, .beneathIt])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_comparesTheLabelsAboveEachTypeOfTheChain_whenTheChainLeadsToALoopOrStandsBeneathOne(chain: ChainAtALoop) async throws {
		var work = [[GenerationWork.Step: Int]]()
		for depth in [50, 100, 200] {
			try await work.append(countedWork(of: [Self.placeBeneathChain(libraryTypes: 1, depth: depth, loop: chain)]))
		}
		// The pass that marks the chain follows each of its types once, so its count grows with the depth.
		#expect(work.allSatisfy { $0[.findingScopesOnSeveralRoutes, default: 0] > 0 })
		#expect(Self.stepsGrowingFasterThanTheSize(work, sizes: [50, 100, 200]).filter { $0 != .comparingFormsOfSeamWays } == [])
		// These are upper limits, today’s counts, and should go down: item 99 of the 2.4.8 list compares only the labels that
		// differ between two routes, after which the count grows with the depth. A change may lower them and never raise them.
		let limits = chain == .leadingToIt ? [6_572, 23_072, 86_072] : [16_666, 63_266, 246_466]
		#expect(zip(work, limits).allSatisfy { $0[.comparingFormsOfSeamWays, default: 0] > 0 && $0[.comparingFormsOfSeamWays, default: 0] <= $1 })
	}

	/// Library types that stand on the same chain, which holds a place, each add the same work. They settle in groups of 64
	/// (`DependencyTreeGenerator.settledTogether`) on the one task that settles them: the first sizes grow inside one group, the
	/// others are whole groups.
	@Test(arguments: [[16, 32, 64], [64, 128, 256]])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_addsTheSameWorkForEachLibraryType_whenLibraryTypesShareAChainThatHoldsAPlace(counts: [Int]) async throws {
		var work = [[GenerationWork.Step: Int]]()
		for count in counts {
			try await work.append(SeamSignatureObservation.$width.withValue(1) {
				try await countedWork(of: [Self.placeBeneathChain(libraryTypes: count, depth: 20)])
			})
		}
		#expect(work.allSatisfy { $0[.bindingTypeBodies, default: 0] > 0 })
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in
			let steps = work.map { $0[step, default: 0] }
			return !((steps[2] - steps[1]) * (counts[1] - counts[0])).isAtMost(1, times: (steps[1] - steps[0]) * (counts[2] - counts[1]))
		}
		#expect(stepsThatGrowFaster == [])
	}

	/// A library type fills the place of each library type it builds, every fill with the labels of the others and types of
	/// its own. A list of what a fill's level declares is compared with the list it equals, never with the other fills'.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_comparesNoListWithThoseOfOtherFills_whenFillsDeclareTheSameLabelsInOtherTypes() async throws {
		var comparisons = [Int]()
		for count in [10, 20, 40] {
			let work = try await countedWork(of: Self.fillsOfOneSetOfLabels(count: count))
			#expect(work[.bindingTypeBodies, default: 0] > 0)
			comparisons.append(work[.comparingListsOfLibraryLevels, default: 0])
		}
		#expect(comparisons == [0, 0, 0])
	}

	/// A library type fills each place of the library type it builds with a type that holds one place more, all of one
	/// protocol, so the level of that protocol has a case for each filled place, which are put in the places’ order.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToThePlaces_whenOnePlaceStandsInTheFillOfEachPlaceOfACall() async throws {
		var work = [[GenerationWork.Step: Int]]()
		let placeCounts = [20, 40, 80]
		for count in placeCounts {
			try await work.append(countedWork(of: Self.placeInEachFill(placeCount: count)))
		}
		#expect(work.allSatisfy { $0[.bindingTypeBodies, default: 0] > 0 })
		#expect(Self.stepsGrowingFasterThanTheSize(work, sizes: placeCounts) == [.joiningWhatSeamSitesReach, .presentingPassedUpPlaces, .makingDeclarationsPlacesLack, .keepingHiddenValuesOfPlaces, .listingLabelsOutOfReach])
		// `Home` calls each room, on a path that declares all the rooms, and the fill of each room’s place can be handed none of
		// them, places times places, as in 2.4.6.
		// A word for every 64 fills, at each call.
		#expect(work.map { $0[.joiningWhatSeamSitesReach, default: 0] } == [284, 564, 1_608])
		// The levels on the path to each call are counted beside what they declare.
		#expect(work.map { $0[.presentingPassedUpPlaces, default: 0] } == [920, 3_440, 13_280])
		#expect(work.map { $0[.listingLabelsOutOfReach, default: 0] } == [840, 3_280, 12_960])
		#expect(work.map { $0[.keepingHiddenValuesOfPlaces, default: 0] } == [840, 3_280, 12_960])
		#expect(work.map { $0[.makingDeclarationsPlacesLack, default: 0] } == [1_004, 3_604, 13_604])
	}

	/// The library type builds itself again behind a `SendableInstantiator`, and what fills its places builds it once more. The
	/// types between the library type and that builder each add the same work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheTypes_whenFillsBuildLibraryAgainThatBuildsItselfBehindSendableBuilder() async throws {
		var work = [[GenerationWork.Step: Int]]()
		let typeCounts = [12, 24, 48]
		for count in typeCounts {
			try await work.append(countedWork(of: Self.fillsBuildingLibraryAgain(typeCount: count)))
		}
		#expect(work.allSatisfy { $0[.bindingTypeBodies, default: 0] > 0 })
		#expect(Self.stepsGrowingFasterThanTheSize(work, sizes: typeCounts) == [])
	}

	/// Each library type of another module that the library type builds opens a place, which the library's module fills. Each
	/// adds the same work: what a fill binds never makes it read what the other fills bind.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheFills_whenLibraryFillsPlaceOfEachLibraryTypeItBuilds() async throws {
		var work = [[GenerationWork.Step: Int]]()
		let libraryCounts = [8, 16, 32]
		for count in libraryCounts {
			try await work.append(countedWork(of: Self.libraryFillingPlacesOfOtherLibraries(count: count)))
		}
		#expect(work.allSatisfy { $0[.readingFillTrees, default: 0] > 0 })
		// The path to a fill’s call holds each type of the binary tree above it, one more in each doubling.
		#expect(work.map { $0[.findingCallPathLevels] } == [80, 192, 448])
		// So does the list of the places in each type’s tree.
		#expect(work.map { $0[.listingPlacesInTrees] } == [220, 476, 1_020])
		#expect(Self.stepsGrowingFasterThanTheSize(work, sizes: libraryCounts).filter { $0 != .findingCallPathLevels && $0 != .listingPlacesInTrees } == [])
	}

	/// Each `Room` holds a builder of one library type that its function makes again, and one type fills that library type’s
	/// place for all of them. What that type’s level carries is read once for each builder.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksTheTreeForBuildersInProportionToThem_whenOneTypeFillsThePlaceThatEachMakesAgain() async throws {
		var work = [[GenerationWork.Step: Int]]()
		let roomCounts = [8, 16, 32]
		for count in roomCounts {
			try await work.append(countedWork(of: Self.buildersOfOneLibraryType(count: count)))
		}
		#expect(work.allSatisfy { $0[.walkingTreeForBuilders, default: 0] > 0 })
		#expect(!Self.stepsGrowingFasterThanTheSize(work, sizes: roomCounts).contains(.walkingTreeForBuilders))
	}

	/// `Room` holds a builder of each library type, and `Brick`, which fills the place of every one, reads them all. So each
	/// call makes every label again, and what `Brick`’s level carries is worked out by reading each label of each call once,
	/// never by comparing it with the labels read before it: twice the square of `count`, and a share that grows evenly.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachLabelOfEachCallOnce_whenOneTypeFillsThePlacesOfCallsThatMakeManyLabelsAgain() async throws {
		var walked = [Int]()
		for count in [4, 8, 16] {
			try await walked.append(countedWork(of: Self.roomOfBuilders(count: count))[.walkingTreeForBuilders, default: 0])
		}
		#expect(walked == [240, 520, 1_272])
	}

	/// `Room` holds more and more builders of one library type, and each place of that type is filled by a type of its own. What
	/// each of those carries is worked out by reading the labels that each call makes again: work that grows with the filling
	/// types times the square of the labels, since each builder is a label that the calls of all others make again.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLabelsOfEachCallOncePerFillingType_whenTypesAndLabelsMadeAgainGrow() async throws {
		var walked = [Int]()
		for (types, labels) in [(4, 4), (8, 4), (4, 8), (8, 8), (16, 16)] {
			try await walked.append(countedWork(of: Self.roomOfBuildersOfTypeWithPlaces(places: types, builders: labels))[.walkingTreeForBuilders, default: 0])
		}
		#expect(walked == [594, 1_122, 986, 2_634, 14_202])
	}

	/// One type fills the places of many library types whose calls make nothing again. What the type declares is read no more
	/// often for more of those calls: twice the declarations add as much work with eight calls as with four.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsDeclarationsOfOneTypeNoMoreOften_whenItFillsThePlacesOfMoreCalls() async throws {
		var walked = [Int]()
		for (calls, declarations) in [(4, 4), (4, 8), (8, 4), (8, 8)] {
			try await walked.append(countedWork(of: Self.callsByValue(count: calls, places: 4, declarationsOfBrick: declarations))[.walkingTreeForBuilders, default: 0])
		}
		#expect(walked == [618, 722, 1_106, 1_210])
		#expect(walked[1] - walked[0] == walked[3] - walked[2])
	}

	/// A loop of library types, each of which builds the next behind a `SendableInstantiator`, and a type that fills a place
	/// of the first and builds that one again. Each type of the loop adds the same work: a level never holds itself, so none
	/// asks for one level more in each round, and `App` makes no call of a library type beneath the one it calls. Only
	/// the work of `App`’s module counts: in the loop’s own module each library type is a root whose tree goes all around the
	/// loop.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheLoop_whenLibraryTypesOfTheLoopBuildEachOtherBehindSendableBuilders() async throws {
		var work = [[GenerationWork.Step: Int]]()
		// From nine library types on, the labels that later rounds lose are read by number, which adds the same few
		// elements at every size.
		let sizes = [16, 32, 64]
		for size in sizes {
			let modules = Self.loopOfSendableLibraryBuilders(size: size)
			let workOfLoop = try await countedWork(of: Array(modules.prefix(1)))
			try await work.append(countedWork(of: modules).merging(workOfLoop, uniquingKeysWith: -))
		}
		#expect(work.allSatisfy { $0[.bindingTypeBodies, default: 0] > 0 })
		#expect(work.map { $0[.findingPlacesOfCalledLevels, default: 0] } == [228, 420, 804])
		#expect(Self.stepsGrowingFasterThanTheSize(work, sizes: sizes) == [])
	}

	/// Screens that lead back to the library type that opens them through what fills another library's place. What such a loop hands
	/// on is known only once its builders are shaped, so a place is read again to be told of it. The builders are shaped once in each
	/// reading of a library type, and the walk that shapes them grows with the screens.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_shapesBuildersOnceInEachReading_whenLoopLeadsThroughWhatFillsPlaceOfAnotherLibrary() async throws {
		var walked = [Int]()
		for size in [2, 3, 5] {
			let modules = Self.loopOfScreensThroughFrame(size: size)
			try await walked.append(countedWork(of: modules)[.walkingTreeForBuilders, default: 0])
		}
		#expect(walked == [642, 852, 1_272])
	}

	/// The same loop, whose first type builds the second plainly, entered by one fill at the second type and by another at the
	/// first. The first round hands the second no level of the place the caller fills, so `Theater`’s own tree reads it of
	/// another member, and finding that member takes the bodies of `App`’s module the same work for each type of the loop. The
	/// checks that run before any body is made count more than that, and are not this test’s.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLevelInProportionToTheLoop_whenTwoFillsEnterLoopOfLibraryTypesThatIsPlainOnOneWay() async throws {
		var work = [[GenerationWork.Step: Int]]()
		let sizes = [4, 8, 16]
		for size in sizes {
			let modules = Self.loopOfLibraryBuildersEnteredByTwoFills(size: size)
			let workOfLoop = try await countedWork(of: Array(modules.prefix(1)))
			try await work.append(countedWork(of: modules).merging(workOfLoop, uniquingKeysWith: -))
		}
		let stepsOfBodies: [GenerationWork.Step] = [.bindingTypeBodies, .answeringReadsFromAbove, .settlingReadsOfRoot, .orderingRowsOfTypeBodies]
		#expect(work.allSatisfy { counts in stepsOfBodies.allSatisfy { counts[$0, default: 0] > 0 } })
		#expect(Self.stepsGrowingFasterThanTheSize(work, sizes: sizes).filter(stepsOfBodies.contains) == [])
	}

	/// A library type that builds each type of a loop itself, so that every type is met from every other one with other types of the
	/// loop above it: twice as many types make four times as many ways. What the calls beneath a way close the loop on is read
	/// once for each type above another, never again by each way above it, which grew with the cube of the loop.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsWhatLoopHandsOnInProportionToItsWays_whenLibraryEntersTheLoopAtEveryType() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for size in [8, 16, 32] {
			try await work.append(countedWork(of: [Self.loopEnteredAtEveryType(size: size)]))
		}
		#expect(work.map { $0[.findingSeamWays, default: 0] } == [128, 512, 2_048])
		#expect(work.map { $0[.findingSeamReentrySteps, default: 0] } == [274, 2_112, 8_320])
		#expect(work.map { $0[.collectingCycleReentriesFromFacts, default: 0] } == [128, 512, 2_048])
	}

	/// Each type of a loop, which goes through a fill of another library’s place, declares a place beside a builder of the next
	/// type and one of a library type that enters the loop again.
	/// Finding which builds every way to a place goes through, for the order each builds these in, takes the same work for each
	/// further type of the loop. So does the walk that asks which of these places can read a label from above.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsBuildsOnEveryWayToPlacesInWorkThatGrowsWithTheLoop_whenEachTypeOfTheLoopDeclaresAPlace() async throws {
		var work = [[GenerationWork.Step: Int]]()
		let sizes = [2, 4, 8]
		for size in sizes {
			try await work.append(countedWork(of: Self.loopOfPages(size: size)))
		}
		#expect(work.map { $0[.findingBuildsOnEveryWayToPlaces, default: 0] } == [570, 930, 1_650])
		#expect(!Self.stepsGrowingFasterThanTheSize(work, sizes: sizes).contains(.findingBuildsOnEveryWayToPlaces))
	}

	/// The same loop, which the library enters at the type whose place the loop goes through as well. Each type is then built by
	/// two declarations, and ordering its children at both takes the same work for each further type of the loop.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_ordersChildrenInWorkThatGrowsWithTheLoop_whenLibraryEntersLoopAtTwoTypes() async throws {
		var work = [[GenerationWork.Step: Int]]()
		let sizes = [2, 4, 8]
		for size in sizes {
			try await work.append(countedWork(of: Self.loopOfPages(size: size, isEnteredAtScreen: true)))
		}
		#expect(work.map { $0[.orderingSiblings, default: 0] } == [151, 259, 475])
		#expect(!Self.stepsGrowingFasterThanTheSize(work, sizes: sizes).contains(.orderingSiblings))
	}

	/// A loop entered lazily and by value under one label, and once more under another. What leads to a place around such a loop
	/// is looked for in a walk of its own, which takes the same work for each further type of the loop.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_bindsTypeBodiesInWorkThatGrowsWithTheLoop_whenLoopIsEnteredLazilyAndByValue() async throws {
		var work = [[GenerationWork.Step: Int]]()
		let sizes = [4, 8, 16]
		for size in sizes {
			try await work.append(countedWork(of: [Self.loopEnteredLazilyAndByValue(size: size)]))
		}
		#expect(work.map { $0[.bindingTypeBodies, default: 0] } == [121, 205, 373])
		#expect(!Self.stepsGrowingFasterThanTheSize(work, sizes: sizes).contains(.bindingTypeBodies))
	}

	/// The same loop without a fill: no property is built before the places beside it, so nothing is looked for.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_bindsTypeBodiesInWorkThatGrowsWithTheLoop_whenEachTypeOfALoopWithoutFillDeclaresAPlace() async throws {
		var work = [[GenerationWork.Step: Int]]()
		let sizes = [8, 16, 32]
		for size in sizes {
			try await work.append(countedWork(of: [Self.loopOfPagesWithoutFill(size: size)]))
		}
		#expect(work.map { $0[.findingBuildsOnEveryWayToPlaces, default: 0] } == [0, 0, 0])
		#expect(work.allSatisfy { $0[.bindingTypeBodies, default: 0] > 0 })
		#expect(!Self.stepsGrowingFasterThanTheSize(work, sizes: sizes).contains(.bindingTypeBodies))
	}

	/// Library types without a loop that fill another library’s place are looked at once for each declaration and way; public
	/// mocks keep their declared order and are never looked at.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsBuildsOnEveryWayToPlacesInWorkThatGrowsWithTheTypes_whenEachFillsAPlaceWithoutALoop(isMocked: Bool) async throws {
		var work = [[GenerationWork.Step: Int]]()
		let sizes = [4, 8, 16]
		for size in sizes {
			try await work.append(countedWork(of: Self.shelvesThatFillAPlace(count: size, isMocked: isMocked)))
		}
		#expect(work.map { $0[.findingBuildsOnEveryWayToPlaces, default: 0] } == (isMocked ? [0, 0, 0] : [56, 112, 224]))
		#expect(!Self.stepsGrowingFasterThanTheSize(work, sizes: sizes).contains(.findingBuildsOnEveryWayToPlaces))
	}

	/// A root that would capture a library's own lazy value answers its rows a second time (`RootReads`). That visits what each
	/// call hands, so it grows with the library types an app fills, with the calls of one and with the types that read it in a fill.
	@Test(arguments: OwnLazyValueDimension.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_settlesInProportionToTheApp_whenLibraryTypesReceiveTheirOwnLazyValue(growing dimension: OwnLazyValueDimension) async throws {
		var work = [[GenerationWork.Step: Int]]()
		let sizes = [4, 8, 16]
		for size in sizes {
			let modules = Self.librariesThatReceiveTheirOwnLazyValue(
				count: dimension == .libraryTypes ? size : 2,
				callsOfEach: dimension == .calls || dimension == .callsAndReaders ? size : 2,
				readersOfEach: dimension == .readers || dimension == .callsAndReaders ? size : 2,
			)
			try await work.append(countedWork(of: modules))
		}
		#expect(work.allSatisfy { $0[.settlingReadsOfRoot, default: 0] > 0 })
		#expect(Self.stepsGrowingFasterThanTheSize(work, sizes: sizes).filter { $0 == .settlingReadsOfRoot } == [])
	}

	/// A library type that takes a value in a wrapper asks which of the values it takes its code reads. Each screen’s functions
	/// have a row for every screen built before it, so asking visits what is captured and what the library’s own body hands,
	/// and not those rows.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_settlesInProportionToTheScreens_whenLibraryTypeTakesAValueInAWrapper() async throws {
		var work = [[GenerationWork.Step: Int]]()
		let sizes = [8, 16, 32]
		for size in sizes {
			try await work.append(countedWork(of: [Self.screensBesideReaderOfReceivedValue(count: size)]))
		}
		#expect(work.map { $0[.findingLabelsReadOfForwarded, default: 0] } == [10, 18, 34])
	}

	/// Where a library type opens another that receives a builder nothing makes, a root asks what each call on the way hands on
	/// (`RootReads`), and the module asks each called library once which labels its tree declares on the way (`TypeBodies`).
	@Test(arguments: LibraryBeneathLibraryDimension.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_settlesInProportionToTheApp_whenLibrariesBeneathLibrariesReceiveWhatNothingMakes(growing dimension: LibraryBeneathLibraryDimension) async throws {
		var work = [[GenerationWork.Step: Int]]()
		let sizes = [4, 8, 16]
		for size in sizes {
			let modules = Self.librariesBeneathLibraries(
				count: dimension == .libraries ? size : 2,
				librariesBetween: dimension == .librariesBetween ? size : 1,
				callsOfEach: dimension == .calls ? size : 1,
			)
			try await work.append(countedWork(of: modules))
		}
		#expect(Self.stepsGrowingFasterThanTheSize(work, sizes: sizes).filter { $0 == .settlingReadsOfRoot || $0 == .bindingTypeBodies } == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesCodeThatCompiles_whenLibraryTypesReceiveTheirOwnLazyValue() async throws {
		_ = try await executeSafeDIToolMultiModuleTest(modules: Self.librariesThatReceiveTheirOwnLazyValue(count: 2, callsOfEach: 3, readersOfEach: 2), integration: .moduleInfo, compileVerification: .recordingIssues, filesToDelete: &filesToDelete)
	}

	/// The shape whose library module's peak memory piece 3 measures with a public mock (`libraryOfScreensInCycles`), at a size
	/// small enough to compile: the measurement's input is code that compiles.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesCodeThatCompiles_whenTypeThatLeadsToThePlaceOfALibraryHasAPublicMock() async throws {
		_ = try await executeSafeDIToolMultiModuleTest(modules: Self.libraryOfScreensInCycles(layers: 3, publicMock: "Screen1x0"), integration: .moduleInfo, compileVerification: .recordingIssues, filesToDelete: &filesToDelete)
	}

	/// Rooms of a library that open one another each open a library type of another module, and the type that fills the places
	/// beneath those opens the rooms again. With one more room `generate` once took ten times as long and gigabytes of memory.
	@Test(arguments: [(gates: GatesOfRooms.builtBesideTheirLatches, mostSteps: [1_500_000, 5_500_000]), (gates: .openingOneAnother, mostSteps: [900_000, 4_000_000])])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_takesFewSteps_whenTypeThatFillsPlacesOfLibraryGatesOpensTheRoomsAgain(shape: (gates: GatesOfRooms, mostSteps: [Int])) async throws {
		var steps = [Int]()
		for count in [2, 3] {
			let work = try await countedWork(of: Self.roomsOpeningGates(shape.gates, count: count))
			steps.append(work.values.reduce(0, +))
		}
		#expect(zip(steps, shape.mostSteps).filter { $0 > $1 }.map(\.0) == [])
	}

	// MARK: Shapes

	/// `count` library types that receive their own lazy value only if available, which an app holds. The fill of each builds
	/// the library type again behind `callsOfEach` types with a `Sendable` builder of their own, where no call has the value,
	/// and `readersOfEach` types beneath the fill receive it.
	private static func librariesThatReceiveTheirOwnLazyValue(count: Int, callsOfEach: Int, readersOfEach: Int) -> [ModuleFixture] {
		var rooms = [String]()
		var app = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<count).map { "@Instantiated public let room\($0): LazilyInstantiated<Room\($0)>" })]
		for index in 0..<count {
			let room = "@Received(onlyIfAvailable: true) public let room\(index): LazilyInstantiated<Room\(index)>?"
			let isSendable = ", @unchecked Sendable"
			rooms.append("public protocol View\(index): Sendable {}")
			rooms.append(seamFixtureType(named: "Room\(index)", isSeam: true, isFinalClass: true, declarations: [room, "@Instantiated public let view\(index): SendableLazilyInstantiated<any View\(index)>"], conformances: isSendable))
			let doors = (0..<callsOfEach).map { "Door\(index)x\($0)" }
			let readers = (0..<readersOfEach).map { "Reader\(index)x\($0)" }
			app.append(
				seamFixtureType(named: "LocalView\(index)", isFinalClass: true, declarations: (doors + readers).map { "@Instantiated public let \($0.lowercased()): \($0)" }, conformances: ", View\(index)\(isSendable)")
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [View\(index).self])\n"),
			)
			for door in doors {
				app.append(seamFixtureType(named: door, isFinalClass: true, declarations: ["@Instantiated public let next\(index)Builder: SendableInstantiator<Room\(index)>"], conformances: isSendable))
			}
			for reader in readers {
				app.append(seamFixtureType(named: reader, isFinalClass: true, declarations: [room], conformances: isSendable))
			}
		}
		return [
			ModuleFixture(name: "Rooms", packageName: "Shop", swiftFileContent: rooms),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: app.map { "import Rooms\n\n" + $0 }, dependencies: ["Rooms"]),
		]
	}

	/// A library type that builds `count` screens, which all lead to one open place, and a desk behind an `Instantiator`. The
	/// desk receives a leaf that the library’s caller builds.
	private static func screensBesideReaderOfReceivedValue(count: Int) -> ModuleFixture {
		let screens = (0..<count).map { finalClass("Screen\($0)", ["@Instantiated let panel: Panel"]) }
		let home = seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: (0..<count).map { "@Instantiated let screen\($0): Screen\($0)" } + ["@Instantiated let deskBuilder: Instantiator<Desk>"])
		return module([
			placeProtocol("Place"),
			finalClass("Leaf"),
			finalClass("Desk", ["@Received let leaf: Leaf"]),
			finalClass("Panel", ["@Instantiated let place: any Place"]),
			home,
		] + screens)
	}

	/// `count` library types that receive a builder nothing makes, each opened through `librariesBetween` more library types by
	/// `callsOfEach` types of the app. What fills the place of each builds its reader again in a `@Sendable` function.
	private static func librariesBeneathLibraries(count: Int, librariesBetween: Int, callsOfEach: Int) -> [ModuleFixture] {
		let isSendable = ", @unchecked Sendable"
		var kit = [String]()
		var app = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<count).flatMap { index in (0..<callsOfEach).map { "@Instantiated public let street\(index)x\($0): Street\(index)x\($0)" } })]
		for index in 0..<count {
			kit.append("public protocol Visiting\(index): AnyObject, Sendable {}")
			kit.append(seamFixtureType(named: "Pen\(index)", isFinalClass: true, declarations: [], conformances: isSendable))
			kit.append(seamFixtureType(named: "Desk\(index)", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) public let pen\(index)Builder: Instantiator<Pen\(index)>?"], conformances: isSendable))
			kit.append(seamFixtureType(named: "House\(index)x0", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let desk\(index): Desk\(index)", "@Instantiated public let visitor\(index): LazilyInstantiated<any Visiting\(index)>"], conformances: isSendable))
			for between in 1...librariesBetween {
				kit.append(seamFixtureType(named: "House\(index)x\(between)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let house\(index)x\(between - 1)Builder: Instantiator<House\(index)x\(between - 1)>"], conformances: isSendable))
			}
			for call in 0..<callsOfEach {
				app.append(seamFixtureType(named: "Street\(index)x\(call)", isFinalClass: true, declarations: ["@Instantiated public let house\(index)x\(librariesBetween): House\(index)x\(librariesBetween)"], conformances: isSendable))
			}
			app.append(
				seamFixtureType(named: "Visitor\(index)", isFinalClass: true, declarations: ["@Instantiated public let desk\(index): SendableLazilyInstantiated<Desk\(index)>"], conformances: ", Visiting\(index)\(isSendable)")
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any Visiting\(index)).self])\n"),
			)
		}
		return [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: kit),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: app.map { "import Kit\n\n" + $0 }, dependencies: ["Kit"]),
		]
	}

	/// `count` library types of `Core`, each with a place for a `Service` of its own beneath a page that forwards an event, and
	/// a library type of `Session` that reaches them through a binary tree of types and fills each place with a type that
	/// opens a place for the app.
	private static func libraryFillingPlacesOfOtherLibraries(count: Int) -> [ModuleFixture] {
		var core = [String]()
		var session = [seamFixtureType(named: "Outer", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let node0: Node0"])]
		for index in 0..<count {
			core.append("public typealias Event\(index) = () -> Void\npublic protocol Service\(index) {}\npublic protocol Gadget\(index) {}")
			let modelBuilder = "@Instantiated let model\(index)Builder: Instantiator<Model\(index)>"
			core.append(seamFixtureType(named: "Page\(index)", isFinalClass: true, declarations: ["@Forwarded let onEvent\(index): Event\(index)", modelBuilder]))
			core.append(seamFixtureType(named: "Model\(index)", isFinalClass: true, declarations: ["@Instantiated let service\(index): any Service\(index)"]))
			core.append(seamFixtureType(named: "Inner\(index)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let page\(index)Builder: Instantiator<Page\(index)>", modelBuilder]))
			let localService = seamFixtureType(named: "LocalService\(index)", isFinalClass: true, declarations: ["@Instantiated let gadget\(index): any Gadget\(index)"], conformances: ", Service\(index)")
			session.append(localService.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [Service\(index).self])"))
		}
		for node in 0..<2 * count - 1 {
			let childNames = node < count - 1 ? ["Node\(2 * node + 1)", "Node\(2 * node + 2)"] : ["Inner\(node - count + 1)"]
			session.append(seamFixtureType(named: "Node\(node)", isFinalClass: true, declarations: childNames.map { "@Instantiated let \($0.lowercased()): \($0)" }))
		}
		return [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: core),
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: session.map { "import Core\n\n" + $0 }, dependencies: ["Core"]),
		]
	}

	/// `count` types of one library, each with a builder of `Hall`, whose place one type fills that reads the builder.
	private static func buildersOfOneLibraryType(count: Int) -> [ModuleFixture] {
		let brick = finalClass("Brick", ["@Received(onlyIfAvailable: true) let hallBuilder: Instantiator<Hall>?", "@Instantiated let window: any Window"], conformances: ", Wall")
		let rooms = (0..<count).map { finalClass("Room\($0)", ["@Instantiated let hallBuilder: Instantiator<Hall>"]) }
		return [
			ModuleFixture(name: "Halls", packageName: "Shop", swiftFileContent: [placeProtocol("Wall"), seamFixtureType(named: "Hall", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let wall: any Wall"])]),
			ModuleFixture(name: "Houses", packageName: "Shop", swiftFileContent: ([
				placeProtocol("Window"),
				brick.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [Wall.self])"),
				seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: (0..<count).map { "@Instantiated let room\($0): Room\($0)" }),
			] + rooms).map { "import Halls\n\n" + $0 }, dependencies: ["Halls"]),
		]
	}

	/// `count` library types with `places` places each, which `House` holds by value. One type fills all the places, declares
	/// `declarationsOfBrick` values and leaves a place of its own to the app.
	private static func callsByValue(count: Int, places: Int, declarationsOfBrick: Int) -> [ModuleFixture] {
		let walls = (0..<places).map { "Wall\($0)" }
		let brick = finalClass("Brick", (0..<declarationsOfBrick).map { "@Instantiated let clay\($0): Clay\($0)" } + ["@Instantiated let paint: any Paint"], conformances: walls.map { ", \($0)" }.joined())
		return [
			ModuleFixture(name: "Halls", packageName: "Shop", swiftFileContent: walls.map(placeProtocol) + (0..<count).map { seamFixtureType(named: "Hall\($0)", isSeam: true, isFinalClass: true, declarations: walls.map { "@Instantiated let \($0.lowercased()): any \($0)" }) }),
			ModuleFixture(name: "Houses", packageName: "Shop", swiftFileContent: ([
				placeProtocol("Paint"),
				brick.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [\(walls.map { "\($0).self" }.joined(separator: ", "))])"),
				seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: (0..<count).map { "@Instantiated let hall\($0): Hall\($0)" }),
			] + (0..<declarationsOfBrick).map { finalClass("Clay\($0)") }).map { "import Halls\n\n" + $0 }, dependencies: ["Halls"]),
		]
	}

	/// `count` library types with a place each, and a `Room` with a builder of each of them. One type fills all the places,
	/// reads all the builders and leaves a place of its own to the app.
	private static func roomOfBuilders(count: Int) -> [ModuleFixture] {
		let brick = finalClass("Brick", (0..<count).map { "@Received(onlyIfAvailable: true) let hall\($0)Builder: Instantiator<Hall\($0)>?" } + ["@Instantiated let paint: any Paint"], conformances: ", Wall")
		return [
			ModuleFixture(name: "Halls", packageName: "Shop", swiftFileContent: [placeProtocol("Wall"), placeProtocol("Paint")] + (0..<count).map { seamFixtureType(named: "Hall\($0)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let wall: any Wall"]) }),
			ModuleFixture(name: "Houses", packageName: "Shop", swiftFileContent: [
				brick.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [Wall.self])"),
				finalClass("Room", (0..<count).map { "@Instantiated let hall\($0)Builder: Instantiator<Hall\($0)>" }),
				seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let room: Room"]),
			].map { "import Halls\n\n" + $0 }, dependencies: ["Halls"]),
		]
	}

	/// A library type with `places` places, each filled by a type of its own that leaves a place to the app, and a `Room` with
	/// `builders` builders of the library type, of which each filling type reads one.
	private static func roomOfBuildersOfTypeWithPlaces(places: Int, builders: Int) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Halls", packageName: "Shop", swiftFileContent: (0..<places).map { placeProtocol("Wall\($0)") } + [
				seamFixtureType(named: "Hall", isSeam: true, isFinalClass: true, declarations: (0..<places).map { "@Instantiated let wall\($0): any Wall\($0)" }),
			]),
			ModuleFixture(name: "Houses", packageName: "Shop", swiftFileContent: ((0..<places).flatMap { place in
				[
					placeProtocol("Window\(place)"),
					finalClass("Brick\(place)", ["@Received let hall\(place % builders)Builder: Instantiator<Hall>", "@Instantiated let window\(place): any Window\(place)"], conformances: ", Wall\(place)")
						.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [Wall\(place).self])"),
				]
			} + [
				finalClass("Room", (0..<builders).map { "@Instantiated let hall\($0)Builder: Instantiator<Hall>" }),
				seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let room: Room"]),
			]).map { "import Halls\n\n" + $0 }, dependencies: ["Halls"]),
		]
	}

	/// A library type over `count` layers of four screens, each holding a place, and a builder of one screen of the next layer
	/// or, in every second layer, of two.
	private static func libraryOfLayers(_ count: Int) -> ModuleFixture {
		let screens = (0..<count).flatMap { layer in
			(0..<4).map { position in
				let next = layer + 1 < count ? (0..<(layer % 2 + 1)).map { "\(layer + 1)x\((position + $0) % 4)" } : []
				return seamFixtureType(
					named: "Screen\(layer)x\(position)",
					isSeam: layer == 0 && position == 0,
					isFinalClass: true,
					declarations: ["@Instantiated let place: any Place", "@Received let service: Service"] + next.map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" },
				)
			}
		}
		return module([placeProtocol("Place"), finalClass("Service")] + screens)
	}

	/// `length` library types, each building the one before it and two types of its own.
	private static func chainOfLibraryTypes(_ length: Int, eachHoldsAPlace: Bool = false) -> ModuleFixture {
		var types = [String]()
		for index in 0..<length {
			if eachHoldsAPlace {
				types.append(placeProtocol("Place\(index)"))
			}
			types.append(finalClass("Part\(index)x0", ["@Instantiated let part\(index)x1: Part\(index)x1"]))
			types.append(finalClass("Part\(index)x1"))
			let libraryBefore = index > 0 ? ["@Instantiated let library\(index - 1): Library\(index - 1)"] : []
			let place = eachHoldsAPlace ? ["@Instantiated let place\(index): any Place\(index)"] : []
			let declarations = libraryBefore + place + ["@Instantiated let part\(index)x0: Part\(index)x0"]
			types.append(seamFixtureType(named: "Library\(index)", isSeam: true, isFinalClass: true, declarations: declarations))
		}
		return module(types)
	}

	/// `length` library types, each building the one before it. The first holds a place.
	private static func chainOfLibraryTypesEndingInAPlace(_ length: Int) -> ModuleFixture {
		module([placeProtocol("Place")] + (0..<length).map { index in
			seamFixtureType(
				named: "Library\(index)",
				isSeam: true,
				isFinalClass: true,
				declarations: [index == 0 ? "@Instantiated let place: any Place" : "@Instantiated let library\(index - 1): Library\(index - 1)"],
			)
		})
	}

	/// `libraryTypes` library types over one chain of `depth` types, the last of which holds a place the app fills or, with
	/// `loop` leading to it, builds two types that build each other. With another `loop`, the chain stands beside or beneath those.
	private static func placeBeneathChain(libraryTypes: Int, depth: Int, loop: ChainAtALoop? = nil) -> ModuleFixture {
		let place = #"@Instantiated(fulfilledByType: "Filler") let api: any Api"#
		let entersLoop = ["@Instantiated let pingBuilder: Instantiator<Ping>", "@Instantiated let pongBuilder: Instantiator<Pong>"]
		let buildsChain = "@Instantiated let shared0: Shared0"
		let chainEnd = loop == .leadingToIt ? entersLoop : [place]
		let loopTypes = loop == nil ? [] : [
			finalClass("Ping", [loop == .beneathIt ? buildsChain : place, "@Instantiated let pongBuilder: Instantiator<Pong>"]),
			finalClass("Pong", ["@Instantiated let pingBuilder: Instantiator<Ping>"]),
		]
		let chain = (0..<depth).map { index in
			finalClass("Shared\(index)", index + 1 < depth ? ["@Instantiated let shared\(index + 1): Shared\(index + 1)"] : chainEnd)
		}
		let declarations = switch loop {
		case nil, .leadingToIt:
			[buildsChain]
		case .beside:
			[buildsChain] + entersLoop
		case .beneathIt:
			entersLoop
		}
		let libraries = (0..<libraryTypes).map { seamFixtureType(named: "Library\($0)", isSeam: true, isFinalClass: true, declarations: declarations) }
		return module([placeProtocol("Api")] + chain + loopTypes + libraries)
	}

	/// Where a chain stands to two types that build each other.
	enum ChainAtALoop {
		case beside
		case leadingToIt
		case beneathIt
	}

	/// `count` library types of `Feature` with a place each, whose fills in `App` receive one label from them and leave a place
	/// open. All are built by the library type `Shell` of `App`.
	private static func fillsOfOneSetOfLabels(count: Int) -> [ModuleFixture] {
		let screens = 0..<count
		return LibraryApp(
			name: "fills of one set of labels",
			protocols: ["Detail"] + screens.map { "Place\($0)" },
			lowerLibrary: [LibraryAppType("Api", .plain)]
				+ screens.map { LibraryAppType("Screen\($0)", .seam, ["@Instantiated let api: Api", "@Instantiated let place: any Place\($0)"]) },
			library: screens.map { LibraryAppType("Fill\($0)", .fulfilling("Place\($0)"), ["@Received let api: Api", "@Instantiated let detail: any Detail"]) }
				+ [LibraryAppType("Shell", .seam, screens.map { "@Instantiated let screen\($0): Screen\($0)" })],
			app: [
				LibraryAppType("LiveDetail", .fulfilling("Detail")),
				LibraryAppType("Root", .root, ["@Instantiated let shell: Shell"]),
			],
		).modules(reversed: false)
	}

	/// `Home` holds `placeCount` places. `Host` builds it and fills each with a type that holds a place for a `Gadget`, which
	/// the app fills.
	private static func placeInEachFill(placeCount: Int) -> [ModuleFixture] {
		let places = 0..<placeCount
		let app = LibraryApp(
			name: "a place in the fill of each place",
			protocols: ["Gadget"] + places.map { "Place\($0)" },
			lowerLibrary: places.map { LibraryAppType("Room\($0)", .seam, ["@Instantiated let place\($0): any Place\($0)"]) }
				+ [LibraryAppType("Home", .seam, places.map { "@Instantiated let room\($0): Room\($0)" })],
			library: places.map { LibraryAppType("Fill\($0)", .fulfilling("Place\($0)"), ["@Instantiated let gadget: any Gadget"]) }
				+ [LibraryAppType("Host", .seam, ["@Instantiated let home: Home"])],
			app: [
				LibraryAppType("LiveGadget", .fulfilling("Gadget")),
				LibraryAppType("Root", .root, ["@Instantiated let host: Host"]),
			],
		)
		return app.modules(reversed: false)
	}

	/// `typeCount` types: `Studio`, a library type with two places, over a chain of desks whose last one builds it again
	/// `@Sendable` and leaves a place open, and in `App` the library type `Mixer` and the two types that fill the places of
	/// `Studio`, which build it too.
	private static func fillsBuildingLibraryAgain(typeCount: Int) -> [ModuleFixture] {
		let deskCount = typeCount - 4
		let desks = (0..<deskCount).map { index in
			finalClass("Desk\(index)", index + 1 < deskCount ? ["@Instantiated let desk\(index + 1): Desk\(index + 1)"] : ["@Instantiated(onlyIfAvailable: true) let detecting: (any Detecting)?", "@Instantiated let studioBuilder: SendableInstantiator<Studio>"])
		}
		let studio = seamFixtureType(named: "Studio", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let editing: any Editing", "@Instantiated let painting: any Painting", "@Instantiated let desk0Builder: Instantiator<Desk0>"])
		let app = [
			seamFixtureType(named: "Mixer", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let studio: Studio"]),
			LibraryAppType("Editor", .fulfilling("Editing"), ["@Instantiated let studioBuilder: Instantiator<Studio>"]).source(reversed: false, isInOneModule: false, isSendable: false),
			LibraryAppType("Painter", .fulfilling("Painting"), ["@Instantiated let studioBuilder: Instantiator<Studio>"]).source(reversed: false, isInOneModule: false, isSendable: false),
		].map { "import Feature\n\n" + $0 }
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["Editing", "Painting", "Detecting"].map(placeProtocol) + [studio] + desks),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: app, dependencies: ["Feature"]),
		]
	}

	/// `size` library types in a loop, each of which builds the next behind a `SendableInstantiator`; the first has a place
	/// too. In `App`, `Puppet` fills it, builds the first type again and leaves a place open, and the library type `Theater`
	/// enters the loop at the second type.
	private static func loopOfSendableLibraryBuilders(size: Int) -> [ModuleFixture] {
		[
			loopOfStages(size: size, first: ["@Instantiated let stage1Builder: SendableInstantiator<Stage1>", #"@Instantiated(fulfilledByType: "Puppet") let prop: ErasedInstantiator<(), any Prop>"#]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "Theater", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let stage1: LazilyInstantiated<Stage1>"], conformances: ", @unchecked Sendable"),
				finalClass("Puppet", ["@Instantiated let stage0Builder: SendableInstantiator<Stage0>", "@Instantiated(onlyIfAvailable: true) let glow: (any Glow)?"], conformances: ", Prop, @unchecked Sendable"),
			].map { "import Stages\n\n" + $0 }, dependencies: ["Stages"]),
		]
	}

	/// `Tour` and `Menu` open the first of `size` screens, each of which builds the next and `Menu` again. The last one opens a
	/// `Frame`, whose place the first screen fills.
	private static func loopOfScreensThroughFrame(size: Int) -> [ModuleFixture] {
		let conformances = ", @unchecked Sendable"
		let openers = ["Tour", "Menu"].map { name in
			seamFixtureType(named: name, isSeam: true, isFinalClass: true, declarations: ["@Instantiated let screen0Builder: SendableInstantiator<Screen0>"], conformances: conformances)
		}
		let screens = (0..<size).map { index in
			finalClass("Screen\(index)", [
				#"@Instantiated(fulfilledByType: "SaleBanner") let banner: any Banner"#,
				index + 1 < size ? "@Instantiated let screen\(index + 1)Builder: SendableInstantiator<Screen\(index + 1)>" : "@Instantiated let frameBuilder: SendableInstantiator<Frame>",
				"@Instantiated let menuBuilder: SendableInstantiator<Menu>",
			], conformances: (index == 0 ? ", Content" : "") + conformances)
		}
		return [
			ModuleFixture(name: "Frames", packageName: "Shop", swiftFileContent: [
				"public protocol Content: AnyObject {}",
				seamFixtureType(named: "Frame", isSeam: true, isFinalClass: true, declarations: [#"@Instantiated(fulfilledByType: "Screen0") let contentBuilder: SendableErasedInstantiator<(), any Content>"#], conformances: conformances),
			]),
			ModuleFixture(name: "Tours", packageName: "Shop", swiftFileContent: (["public protocol Banner: AnyObject {}"] + openers + screens).map { "import Frames\n\n" + $0 }, dependencies: ["Frames"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				finalClass("SaleBanner", conformances: ", Banner" + conformances),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let tour: Tour"], conformances: conformances),
			].map { "import Tours\n\n" + $0 }, dependencies: ["Frames", "Tours"]),
		]
	}

	/// The loop of `loopOfSendableLibraryBuilders`, but for the first type, which builds the second plainly and has two places.
	/// `Puppet` fills one and enters the loop at the second type, and `Walker` fills the other, enters it at the first and
	/// leaves a place open.
	private static func loopOfLibraryBuildersEnteredByTwoFills(size: Int) -> [ModuleFixture] {
		[
			loopOfStages(size: size, first: ["@Instantiated let stage1Builder: Instantiator<Stage1>", #"@Instantiated(fulfilledByType: "Puppet") let prop: SendableErasedInstantiator<(), any Prop>"#, #"@Instantiated(fulfilledByType: "Walker") let partner: any Prop"#]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "Theater", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let stage0Builder: SendableInstantiator<Stage0>"], conformances: ", @unchecked Sendable"),
				finalClass("Puppet", ["@Instantiated let stage1Builder: Instantiator<Stage1>"], conformances: ", Prop, @unchecked Sendable"),
				finalClass("Walker", ["@Instantiated let stage0Builder: Instantiator<Stage0>", "@Instantiated(onlyIfAvailable: true) let glow: (any Glow)?"], conformances: ", Prop, @unchecked Sendable"),
			].map { "import Stages\n\n" + $0 }, dependencies: ["Stages"]),
		]
	}

	/// A library type, `Shelf`, that enters a loop of `size` pages, each of which declares a place, a builder of the next page and
	/// one of the library type `Door`, which builds the first page again. The last page builds `Screen`, a library type of another
	/// module, instead, whose place the first page fills. `Shelf` builds `Screen` too where `isEnteredAtScreen`.
	private static func loopOfPages(size: Int, isEnteredAtScreen: Bool = false) -> [ModuleFixture] {
		let door = "@Instantiated let page0Builder: SendableInstantiator<Page0>"
		return [
			ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: [
				placeProtocol("Content"),
				seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated(fulfilledByType: \"Page0\") let contentBuilder: SendableErasedInstantiator<(), any Content>"], conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "Lib", packageName: "Shop", swiftFileContent: [
				placeProtocol("Badge"),
				(isEnteredAtScreen ? "import Base\n\n" : "") + seamFixtureType(named: "Shelf", isSeam: true, isFinalClass: true, declarations: [door] + (isEnteredAtScreen ? ["@Instantiated let screenBuilder: SendableInstantiator<Screen>"] : []), conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Door", isSeam: true, isFinalClass: true, declarations: [door], conformances: ", @unchecked Sendable"),
			] + (0..<size).map { index in
				let next = index + 1 < size ? "@Instantiated let page\(index + 1)Builder: SendableInstantiator<Page\(index + 1)>" : "@Instantiated let screenBuilder: SendableInstantiator<Screen>"
				let conformances = index == 0 ? ", Content, @unchecked Sendable" : ", @unchecked Sendable"
				return "import Base\n\n" + finalClass("Page\(index)", ["@Instantiated let badge: any Badge", next, "@Instantiated let doorBuilder: SendableInstantiator<Door>"], conformances: conformances)
			}, dependencies: ["Base"]),
		]
	}

	/// A library type, `House`, that enters a loop of `Door` and `size` rooms lazily, through its `Hall` and as its own
	/// `sideDoor`. Each room holds the door by value and declares a place, and builds the next room; the door builds the first.
	private static func loopEnteredLazilyAndByValue(size: Int) -> ModuleFixture {
		module([
			placeProtocol("Badge"),
			seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let hall: Hall", "@Instantiated let sideDoor: LazilyInstantiated<Door>"]),
			finalClass("Hall", ["@Instantiated let door: LazilyInstantiated<Door>"]),
			finalClass("Door", ["@Instantiated let room0Builder: Instantiator<Room0>"]),
		] + (0..<size).map { index in
			finalClass("Room\(index)", ["@Instantiated let door: Door", "@Instantiated let badge: any Badge"] + (index + 1 < size ? ["@Instantiated let room\(index + 1)Builder: Instantiator<Room\(index + 1)>"] : []))
		})
	}

	/// `House`, a library type that holds a builder of each of `size` rooms, each of which holds one of the next; the last
	/// declares a place.
	private static func loopEnteredAtEveryType(size: Int) -> ModuleFixture {
		func builder(_ index: Int) -> String {
			"@Instantiated let room\(index)Builder: Instantiator<Room\(index)>"
		}
		return module([
			placeProtocol("Window"),
			seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: (0..<size).map(builder)),
		] + (0..<size).map { index in
			finalClass("Room\(index)", [builder((index + 1) % size)] + (index == size - 1 ? ["@Instantiated let window: any Window"] : []))
		})
	}

	/// `loopOfPages` in one module, whose last page builds the first.
	private static func loopOfPagesWithoutFill(size: Int) -> ModuleFixture {
		module([
			placeProtocol("Badge"),
			seamFixtureType(named: "Shelf", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let page0Builder: Instantiator<Page0>"]),
			seamFixtureType(named: "Door", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let page0Builder: Instantiator<Page0>"]),
		] + (0..<size).map { index in
			let next = (index + 1) % size
			return finalClass("Page\(index)", ["@Instantiated let badge: any Badge", "@Instantiated let page\(next)Builder: Instantiator<Page\(next)>", "@Instantiated let doorBuilder: Instantiator<Door>"])
		})
	}

	/// `count` types, each a library type or with a public mock, that build `Screen`, a type of another module of the same kind,
	/// and fill its place with a type that holds one of its own. `Screen`’s initializer isn’t public, so a mock can only call it.
	private static func shelvesThatFillAPlace(count: Int, isMocked: Bool) -> [ModuleFixture] {
		func root(_ name: String, _ declaration: String) -> String {
			seamFixtureType(named: name, isSeam: true, isFinalClass: true, declarations: [declaration])
				.replacingOccurrences(of: "generateDependencyTree: true", with: isMocked ? "generateMock: .public" : "generateDependencyTree: true")
		}
		return [
			ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: [
				placeProtocol("Content"),
				root("Screen", "@Instantiated(fulfilledByType: \"Page\") let contentBuilder: ErasedInstantiator<(), any Content>")
					.replacingOccurrences(of: "public init(", with: "init(")
					.replacingOccurrences(of: "public let", with: "let"),
			]),
			ModuleFixture(name: "Lib", packageName: "Shop", swiftFileContent: [
				placeProtocol("Badge"),
				"import Base\n\n" + finalClass("Page", ["@Instantiated let badge: any Badge"], conformances: ", Content"),
			] + (0..<count).map { index in
				"import Base\n\n" + root("Shelf\(index)", "@Instantiated let screenBuilder: Instantiator<Screen>")
			}, dependencies: ["Base"]),
		]
	}

	/// The module `Stages`: `size` library types in a loop, the first of which declares `first`.
	private static func loopOfStages(size: Int, first: [String]) -> ModuleFixture {
		ModuleFixture(name: "Stages", packageName: "Shop", swiftFileContent: ["public protocol Prop: AnyObject, Sendable {}\n\npublic protocol Glow: Sendable {}"] + (0..<size).map { index in
			let next = (index + 1) % size
			return seamFixtureType(named: "Stage\(index)", isSeam: true, isFinalClass: true, declarations: index == 0 ? first : ["@Instantiated let stage\(next)Builder: SendableInstantiator<Stage\(next)>"], conformances: ", @unchecked Sendable")
		})
	}

	/// `generate-time-check.py`'s shape H-seam-holes-in-cycles, with `generateMock: .public` on `publicMock`: `layers` layers of two
	/// screens, each holding a place of `any Tracker` that `App` fills, receiving `service`, and holding builders of three
	/// screens of the next layer (fewer where it has fewer) and, past the first layer, of the screen at its position in the
	/// layer before; a screen of the last layer holds one of a first-layer screen instead. Every first-layer screen is a
	/// library type. At 6 layers this is the input of the memory piece 3's library module may need with a public mock.
	private static func libraryOfScreensInCycles(layers: Int, publicMock: String) -> [ModuleFixture] {
		let width = 2
		var feature = [placeProtocol("Tracker"), finalClass("Service")]
		for layer in 0..<layers {
			for position in 0..<width {
				var children = layer + 1 < layers ? (0..<3).map { "\(layer + 1)x\((position + $0) % width)" } : []
				if layer > 0 {
					children.append(layer == layers - 1 ? "0x\((position + 1) % width)" : "\(layer - 1)x\(position)")
				}
				var uniqueChildren = [String]()
				for child in children where !uniqueChildren.contains(child) {
					uniqueChildren.append(child)
				}
				let name = "Screen\(layer)x\(position)"
				let source = seamFixtureType(
					named: name,
					isSeam: layer == 0,
					isFinalClass: true,
					declarations: ["@Instantiated let tracker: any Tracker", "@Received let service: Service"] + uniqueChildren.map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" },
				)
				feature.append(name == publicMock ? source.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n") : source)
			}
		}
		let app = [
			"import Feature\n\n" + LibraryAppType("LiveTracker", .fulfilling("Tracker"), ["@Received let service: Service"]).source(reversed: false, isInOneModule: false, isSendable: false),
			"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let service: Service", "@Instantiated let home: Screen0x0"]),
		]
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: app, dependencies: ["Feature"]),
		]
	}

	/// How the library types that the rooms open lead on.
	enum GatesOfRooms {
		/// A gate builds the next one, some behind a library type of a third module, and one type fills each place.
		case builtBesideTheirLatches
		/// Each gate opens the next one, and one type fills all places.
		case openingOneAnother
	}

	private static func roomsOpeningGates(_ gates: GatesOfRooms, count: Int) -> [ModuleFixture] {
		func type(_ name: String, builds built: [String], onlyIfAvailable optional: [String] = [], attribute: String = "", fulfilling fulfilled: [String] = []) -> String {
			let declarations: [String] = built.map { "@Instantiated public let \($0)" } + optional.map { "@Instantiated(onlyIfAvailable: true) public let \($0)" }
			let source = seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: fulfilled.map { ", \($0)" }.joined() + ", @unchecked Sendable")
			let fulfilling: String = fulfilled.isEmpty ? attribute : "fulfillingAdditionalTypes: [\(fulfilled.map { "(any \($0)).self" }.joined(separator: ", "))]"
			return source.replacingOccurrences(of: "@Instantiable\n", with: fulfilling.isEmpty ? "@Instantiable\n" : "@Instantiable(\(fulfilling))\n")
		}
		func libraryType(_ name: String, builds built: [String]) -> String {
			type(name, builds: built, attribute: "generateDependencyTree: true")
		}
		func module(_ name: String, _ types: [String], importing imports: [String] = []) -> ModuleFixture {
			ModuleFixture(name: name, packageName: "Shop", swiftFileContent: types.map { imports.map { "import \($0)\n" }.joined() + "\n" + $0 }, dependencies: imports)
		}
		let placesOfShed = ["post: any Post", "side1: any Side1", "side2: any Side2", "latch: Latch0"]
		let builderOfEachRoom = (0..<count).map { "room\($0): Instantiator<Room\($0)>" }
		var porches = ["Post", "Bolt0", "Side1", "Side2"].map { "public protocol \($0): Sendable {}" }
		var houses = [String]()
		var app = [type("Main", builds: ["house: House"], attribute: "isRoot: true")]
		switch gates {
		case .builtBesideTheirLatches:
			porches += [
				"public protocol Bolt1: Sendable {}",
				libraryType("Latch0", builds: ["bolt: any Bolt0", "latch: Latch1"]),
				libraryType("Latch1", builds: ["bolt: any Bolt1"]),
				libraryType("Nook", builds: placesOfShed),
				libraryType("Shed", builds: ["nook: Nook"]),
			]
			var yards = [String]()
			for index in 0..<count {
				let next = index + 1 < count
				porches.append(libraryType("Gate\(index)", builds: ["shed: Shed"] + (next && index.isMultiple(of: 2) ? ["gate: Gate\(index + 1)"] : [])))
				if index.isMultiple(of: 2) {
					yards.append(libraryType("Landing\(index)", builds: ["gate: Gate\(index)"]))
				}
				var built = ["way\(index): SendableInstantiator<\(index.isMultiple(of: 2) ? "Landing" : "Gate")\(index)>"]
				if next {
					built.append("next: Instantiator<Room\(index + 1)>")
				}
				if index == 0 {
					built.append("inner: SendableInstantiator<Latch0>")
				}
				houses.append("public protocol Window\(index): Sendable {}")
				houses.append(type("Room\(index)", builds: built, onlyIfAvailable: ["window: (any Window\(index))?"]))
				app.append(type("Pane\(index)", builds: ["again: Instantiator<House>"], fulfilling: ["Window\(index)"]))
			}
			houses.append(type("Pole", builds: [builderOfEachRoom[count - 1], "rod: Rod0"], fulfilling: ["Post"]))
			for (index, place) in ["Bolt0", "Bolt1", "Side1", "Side2"].enumerated() {
				houses.append(type("Rod\(index)", builds: [builderOfEachRoom[0]], fulfilling: [place]))
			}
			houses.append(libraryType("House", builds: builderOfEachRoom + ["shedBuilder: Instantiator<Shed>"]))
			return [
				module("Porches", porches),
				module("Yards", yards, importing: ["Porches"]),
				module("Houses", houses, importing: ["Porches", "Yards"]),
				module("App", app, importing: ["Porches", "Yards", "Houses"]),
			]
		case .openingOneAnother:
			porches += [
				libraryType("Latch0", builds: ["bolt: any Bolt0"]),
				libraryType("Shed", builds: placesOfShed),
			]
			houses += ["public protocol Window: Sendable {}", type("Lamp", builds: [])]
			for index in 0..<count {
				let next = index + 1 < count
				porches.append(libraryType("Gate\(index)", builds: ["shed: Shed"] + (next ? ["gateBuilder: Instantiator<Gate\(index + 1)>"] : [])))
				var built = ["way\(index): \(index.isMultiple(of: 2) ? "" : "Sendable")Instantiator<Gate\(index)>"]
				if next {
					built.append("next: Instantiator<Room\(index + 1)>")
				}
				if index == 0 {
					built.append("inner: Instantiator<Latch0>")
				}
				built.append("lamp: Lamp")
				houses.append(type("Room\(index)", builds: built, onlyIfAvailable: ["window: (any Window)?"]))
			}
			houses += [
				type("Lobby", builds: builderOfEachRoom),
				type("Pole", builds: builderOfEachRoom, fulfilling: ["Post", "Bolt0", "Side1", "Side2"]),
				libraryType("House", builds: ["lobby: Instantiator<Lobby>", "gateBuilder: Instantiator<Gate0>"]),
			]
			app.append(seamFixtureType(named: "Pane", isFinalClass: true, declarations: ["@Received public let lamp: Lamp"], conformances: ", Window, @unchecked Sendable")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any Window).self])\n"))
			return [
				module("Porches", porches),
				module("Houses", houses, importing: ["Porches"]),
				module("App", app, importing: ["Porches", "Houses"]),
			]
		}
	}

	private static func placeProtocol(_ name: String) -> String {
		"public protocol \(name): AnyObject {}"
	}

	private static func finalClass(_ name: String, _ declarations: [String] = [], conformances: String = "") -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: conformances)
	}

	private static func module(_ types: [String]) -> ModuleFixture {
		ModuleFixture(name: "Lib", packageName: "Shop", swiftFileContent: types)
	}

	/// The steps whose counts grow by more over the second step of size than over the first, of three equal steps.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private static func stepsGrowingFasterThanEqualSteps(_ work: [[GenerationWork.Step: Int]]) -> [GenerationWork.Step] {
		GenerationWork.Step.allCases.filter { step in
			let counts = work.map { $0[step, default: 0] }
			return !(counts[2] - counts[1]).isAtMost(1, times: counts[1] - counts[0])
		}
	}

	/// The steps whose counts grow by more than the sizes, each twice the one before it: the increase over the second doubling
	/// may be twice that over the first. Increases are compared, not ratios, since a linear count can start with an offset.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private static func stepsGrowingFasterThanTheSize(_ work: [[GenerationWork.Step: Int]], sizes: [Int]) -> [GenerationWork.Step] {
		GenerationWork.Step.allCases.filter { step in
			let counts = work.map { $0[step, default: 0] }
			return !((counts[2] - counts[1]) * (sizes[1] - sizes[0])).isAtMost(1, times: (counts[1] - counts[0]) * (sizes[2] - sizes[1]))
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The work of a run that writes no module info file. The tests compare what such a file holds with what the run computed, which
	/// takes minutes for a library of 32 layers.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func countedWorkWithoutStoredFile(of module: ModuleFixture) async throws -> [GenerationWork.Step: Int] {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolTest(swiftFileContent: module.swiftFileContent, buildSwiftOutputDirectory: true, filesToDelete: &files, skipCompileVerification: true, moduleMembershipArguments: ["--module-name", module.name])
		}
		return work.recorded.reduce(into: [:]) { $0[$1.step] = $1.elementCount }
	}

	/// The elements each counted step of `generate` counts over `modules`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func countedWork(of modules: [ModuleFixture]) async throws -> [GenerationWork.Step: Int] {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		return work.recorded.reduce(into: [:]) { $0[$1.step] = $1.elementCount }
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func libraryOutputSize(of library: ModuleFixture) async throws -> LibraryOutputSize {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [library], integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let module = try #require(output.modules[library.name])
		let moduleInfoPath = try #require(module.moduleInfoOutputPath)
		let moduleInfo = try #require(FileManager.default.contents(atPath: moduleInfoPath))
		return LibraryOutputSize(moduleInfoBytes: moduleInfo.count, codeBytes: module.generatedFiles.values.map(\.utf8.count).reduce(0, +))
	}
}

/// The bytes of a library module's `.safedi` and of its generated code.
private struct LibraryOutputSize {
	let moduleInfoBytes: Int
	let codeBytes: Int
}

extension Int {
	/// Whether the count is at most `factor` times `smaller`, with a tenth more allowed.
	fileprivate func isAtMost(_ factor: Int, times smaller: Int) -> Bool {
		self * 10 <= smaller * factor * 11
	}
}

/// What grows in an app whose library types receive their own lazy value.
enum OwnLazyValueDimension: CaseIterable {
	case libraryTypes
	case calls
	case readers
	case callsAndReaders
}

/// What grows in an app whose library types open others that receive what nothing makes.
enum LibraryBeneathLibraryDimension: CaseIterable {
	case libraries
	case librariesBetween
	case calls
}
