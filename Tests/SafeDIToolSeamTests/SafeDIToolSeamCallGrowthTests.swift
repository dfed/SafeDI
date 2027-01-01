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
import SwiftParser
import SwiftSyntax
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// How the code an app generates for its calls of library types grows. The ways through levels of libraries multiply, so an
/// app whose code follows the ways grows with the places to the power of the levels; the declarations grow with the levels
/// alone. The names an app's code writes are counted, not its lines, since a call with twice the arguments is still a line.
struct SafeDIToolSeamCallGrowthTests: ~Copyable {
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

	/// Every level adds a value that every fill reads, so twice the levels may write four times the names, the levels times
	/// what each reads. The functions grow with the levels an app fills for each other.
	@Test(arguments: LibraryLevels.allCases, [LevelsAndPlaces([2, 4, 8], places: 2), LevelsAndPlaces([3, 6], places: 3), LevelsAndPlaces([2, 4], places: 4)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_growsWithLevelsNotWithWaysThroughThem_whenLibrariesStandOverLibraries(levels: LibraryLevels, sizes: LevelsAndPlaces) async throws {
		var counts = [AppCodeCount]()
		for count in sizes.levels {
			try await counts.append(appCodeCount(of: levels.modules(levels: count, places: sizes.places)))
		}
		for (index, (smaller, larger)) in zip(counts, counts.dropFirst()).enumerated() {
			#expect(larger.names.isAtMost(4, times: smaller.names))
			let filledLevels = sizes.levels.map(levels.filledLevels(of:))
			#expect(larger.functions * filledLevels[index] * 10 <= smaller.functions * filledLevels[index + 1] * 11)
		}
	}

	/// A library reaches one place through every type that builds the place's owner, and the app fills it once: the fill's
	/// tree is read once, so what each more way to the place adds is the same however many types the fill holds.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsFillOnce_whenLibraryReachesItsPlaceManyWays() async throws {
		var addedByPlaces = [Int]()
		for typesInFill in [5, 50] {
			var work = [Int]()
			for places in [1, 10, 100] {
				try await work.append(countedWork(of: Self.screenWhoseTypesShareAPlace(places: places, typesInFill: typesInFill))[.readingFillTrees, default: 0])
			}
			#expect(work[0] > typesInFill)
			addedByPlaces.append(work[2] - work[0])
		}
		#expect(addedByPlaces[0] == addedByPlaces[1])
	}

	/// An app run as the SwiftPM plugin runs it works out the initializer of `Kit`’s library type `Shelf` from `Kit`’s files. The
	/// roots of `Kit` decide it too, so the types beneath them are listed: as many for each of 8, 16 and 32 roots, over the runs of
	/// both modules.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_listsAsManyTypesForEachRootBesideLibraryType_whenAppWorksOutItsInitializer() async throws {
		var work = [Int]()
		for rootCount in [8, 16, 32] {
			try await work.append(countedWork(of: Self.rootsBesideLibraryType(rootCount), integration: .swiftPackagePlugin)[.listingTypesBeneathLibraryTypes, default: 0])
		}
		let growth: [Int] = [work[1] - work[0], work[2] - work[1]]
		#expect(growth == [80, 160])
	}

	/// The keys of the fills around a declaration are met once for each fill of a call, not once for each of its places, so
	/// twice the ways to one place, or twice the places whose fills build one type, are twice the work.
	@Test(arguments: PlacesOfOneCall.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsFillsInProportionToTheirPlaces_whenOneCallHasManyPlaces(shape: PlacesOfOneCall) async throws {
		var work = [Int]()
		for places in [50, 100, 200] {
			try await work.append(countedWork(of: shape.modules(places: places))[.readingFillTrees, default: 0])
		}
		#expect(work[0] > 0)
		#expect((work[2] - work[1]).isAtMost(2, times: work[1] - work[0]))
	}

	/// A library that fills many places of one call meets, for each place its fills hold, only the fills on the way to that
	/// place, never all of the call's again, so twice the filled places are twice the work.
	@Test(arguments: PlacesFilledByLibrary.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsFillsAroundPlacesInProportionToThem_whenLibraryFillsManyPlacesOfOneCall(shape: PlacesFilledByLibrary) async throws {
		var work = [Int]()
		for places in [50, 100, 200] {
			try await work.append(countedWork(of: shape.modules(places: places))[.findingFillsAroundPlaces, default: 0])
		}
		#expect(work[0] > 0)
		#expect((work[2] - work[1]).isAtMost(2, times: work[1] - work[0]))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_growsNoFasterThanTheLevels_whenOnlyLevelsAreAdded() async throws {
		var counts = [AppCodeCount]()
		for levels in [2, 4, 8] {
			try await counts.append(appCodeCount(of: LibraryLevels.librariesThatCallOneAnother.modules(levels: levels, places: 2, values: 4)))
		}
		for (smaller, larger) in zip(counts, counts.dropFirst()) {
			#expect(larger.names.isAtMost(2, times: smaller.names))
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_growsNoFasterThanTheValues_whenOnlyValuesFillsReadAreAdded() async throws {
		var counts = [AppCodeCount]()
		for values in [10, 20, 40] {
			try await counts.append(appCodeCount(of: LibraryLevels.librariesThatCallOneAnother.modules(levels: 3, places: 2, values: values)))
		}
		for (smaller, larger) in zip(counts, counts.dropFirst()) {
			#expect(larger.names.isAtMost(2, times: smaller.names))
			#expect(larger.functions == smaller.functions)
		}
	}

	/// `Screen` hands each of its places every value it declares, and each fill reads them all, so twice the values may write
	/// twice the names, twice the places twice, and twice of both four times.
	@Test(arguments: HandedValues.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_growsWithPlacesTimesWhatEachIsHanded_whenLibraryHandsItsValuesAtItsPlaces(handed: HandedValues) async throws {
		var counts = [AppCodeCount]()
		for size in [10, 20, 40] {
			try await counts.append(appCodeCount(of: Self.libraryHandingValues(values: handed.growsValues ? size : 10, places: handed.growsPlaces ? size : 10)))
		}
		let expectations = {
			for (smaller, larger) in zip(counts, counts.dropFirst()) {
				#expect(larger.names.isAtMost(handed == .moreOfBoth ? 4 : 2, times: smaller.names))
			}
		}
		if handed.growsPlaces {
			withKnownIssue("Each value a fill reads is spelled through one `previous` for each place before the fill’s, so the names grow with the square of the places, until each level of a library has a function that hands on its values.", expectations)
		} else {
			expectations()
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_growsNoFasterThanTheCalls_whenOneTypeCallsManyLibraryTypes() async throws {
		var counts = [AppCodeCount]()
		for calls in [10, 20, 40] {
			try await counts.append(appCodeCount(of: Self.typeWithCalls(calls)))
		}
		for (smaller, larger) in zip(counts, counts.dropFirst()) {
			#expect(larger.names.isAtMost(2, times: smaller.names))
			#expect(larger.functions.isAtMost(2, times: smaller.functions))
		}
	}

	/// Each page of `Garage` builds `Car` of another library, so each way to the place `Car`’s fill leaves open passes
	/// other pages’ builders: the comparisons grow with the square of the calls.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_comparesValuesInProportionToTheSquareOfTheCalls_whenManyTypesCallOneLibraryTypeWithAnOpenPlace() async throws {
		var work = [Int]()
		for calls in [10, 20, 40] {
			try await work.append(countedWork(of: Self.libraryCallingAnotherFromManyTypes(calls))[.comparingFormsOfSeamWays, default: 0])
		}
		// These are upper limits, today’s counts, and should go down once only the labels that differ between two routes are
		// compared (item 99 of the 2.4.8 list). A change may lower them and never raise them. The pass the tool skips counts
		// here too, since a test runs it to confirm the first.
		#expect(work == [1_950, 7_110, 27_030])
	}

	/// Each type of a chain beneath a fill declares a value and opens the library again, so what those calls hide from the fill
	/// grows with the square of the chain. The place at the chain’s end stands beneath every value, so it reads none of it. A
	/// place beside the chain reads it all.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_makesNoHiddenDeclaration_whenPlaceStandsBeneathEveryTypeThatOpensTheLibraryAgain() async throws {
		var work = [Int]()
		var workBesideChain = [Int]()
		for types in [5, 10, 20] {
			try await work.append(countedWork(of: Self.libraryOpenedAgainBeneathItsFill(types: types, placeStandsBesideChain: false))[.makingDeclarationsHiddenFromFills, default: 0])
			try await workBesideChain.append(countedWork(of: Self.libraryOpenedAgainBeneathItsFill(types: types, placeStandsBesideChain: true))[.makingDeclarationsHiddenFromFills, default: 0])
		}
		#expect(work == [0, 0, 0])
		// The place lists each label three times: as what the calls hide, as what they don’t hand on, and as what they could if they
		// opened a level of their own. The last came with places that a second way hands a value, and made it 264 from 176 at 5 types.
		#expect(workBesideChain == [264, 984, 3_774])
	}

	/// Each room of `House` holds a place and opens `Door`, whose fill builds every room again, so each room stands on a way
	/// through each other. The trees of one room on all those ways hold the same places, so they share a list, which is
	/// joined from the lists beneath with no walk through a tree: N rooms cost as much as their N² ways.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_listsPlacesInProportionToTheWays_whenManyTypesOpenALibraryTypeWhoseFillBuildsThemAll() async throws {
		var work = [Int]()
		for rooms in [4, 8, 16] {
			try await work.append(countedWork(of: Self.libraryWhoseTypesEachOpenALibraryType(rooms))[.listingPlacesInTrees, default: 0])
		}
		#expect(work == [435, 1_511, 5_583])
	}

	/// `Room` builds N library types, and what fills the place beneath each builds `Room` again, so each call enters the fill of
	/// every other: about 2N³ ways lead to the calls. Most differ in the fills on them alone, of which a call tells no more than
	/// the ones it enters again, so what is compared and read for each way doesn't grow with N.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_comparesAsMuchForEachWay_howeverManyLibraryTypesFillsLeadBackToTheirCaller() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for gates in [4, 8, 16] {
			try await work.append(countedWork(of: Self.libraryTypesWhoseFillLeadsBackToTheirCaller(gates)))
		}
		#expect(work.map { $0[.findingSeamWays, default: 0] } == [290, 1_602, 10_370])
		// 16 labels a way at each size. With the fills on each way told apart, it was 23, 31 and 47.
		#expect(work.map { $0[.comparingFormsOfSeamWays, default: 0] } == [4_572, 25_656, 164_976])
		// 9, 9 and 10 levels and labels a way. With the levels of each way listed anew, it was 23, 30 and 35.
		#expect(work.map { $0[.findingValuesOfLaterRounds, default: 0] } == [2_484, 15_034, 100_326])
	}

	/// `House` opens N rooms, each room opens a library's gate of its own, and what fills the gate opens all the rooms again. So N ways
	/// lead to the window of each room beneath each gate, about N³ in all, and about 2N values reach each. A way tells of the few
	/// that it brings otherwise than an earlier way, so what is read for each way doesn't grow with N.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsAsMuchForEachWay_howeverManyRoomsTheFillOfEachRoomsGateOpensAgain() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for rooms in [3, 6, 12] {
			try await work.append(countedWork(of: Self.houseOfRoomsWhoseGatesLeadBackToThemAll(rooms)))
		}
		#expect(work.map { $0[.findingSeamWays, default: 0] } == [228, 1_410, 9_876])
		#expect(work.map { $0[.readingValuesOnSeamWays, default: 0] } == [2_330, 17_386, 136_054])
	}

	/// N shelves in a row each hold a place whose fill opens the first of them again, so N² ways lead to the place of `Room`, and
	/// each tells of the 2N lamps on the shelves. Nearly all of them tell a lamp with the declarations of an earlier way, which
	/// needs no hash of what these hold.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_hashesFewFormsOfAValue_whenManyWaysTellItWithTheDeclarationsOfAnEarlierWay() async throws {
		var work = [Int]()
		for shelves in [4, 8, 16] {
			try await work.append(countedWork(of: Self.libraryOfShelvesWhoseFillsLeadBackToTheRoom(shelves))[.hashingFormsOfSeamWays, default: 0])
		}
		// Hashed whenever a way tells a lamp, it was 352, 10,162 and 100,924. With few shelves the ways now differ in nothing that asks
		// for a hash. From 16 shelves on it grows with the square of them: with 32 it’s 43,901.
		#expect(work == [0, 451, 9_757])
	}

	/// N screens each hold four services of the hub that opens them and a library's bar whose place the hub fills again. A route
	/// for each pair of screens leads to a screen, on each of which the labels of all the hub's services have a form. Nearly all of
	/// these routes keep the lists that earlier ones made.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_keepsFormsOfEachLabelOnce_whenManyScreensLeadBackToTheHubThatOpensThem() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for screens in [8, 16, 32] {
			try await work.append(countedWork(of: Self.hubOfScreensThatLeadBack(screens)))
		}
		#expect(work.map { $0[.keepingFormsOfSeamWays, default: 0] } == [1_944, 5_416, 14_920])
		#expect(work.map { $0[.findingSeamWays, default: 0] } == [338, 1_186, 4_418])
	}

	/// `Panel` hands on a level of each library type it opens as a function of what that type is forwarded, so twice the types,
	/// or twice the values each is forwarded, may write twice the names and be twice the work.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsNoFasterThanTheForwardedValues_whenLibraryTypeOpensLibraryTypesThatForward(growsValues: Bool) async throws {
		var counts = [AppCodeCount]()
		var work = [Int]()
		for size in [10, 20, 40] {
			let modules = Self.libraryOpeningLibraryTypes(growsValues ? 10 : size, forwarding: growsValues ? size : 10)
			let libraryWork = try await countedWork(of: Array(modules.dropLast()))
			try await counts.append(appCodeCount(of: modules))
			try await work.append(countedWork(of: modules).merging(libraryWork) { $0 - $1 }[.declaringLevelsOfHoleTypes, default: 0])
		}
		for (smaller, larger) in zip(counts, counts.dropFirst()) {
			#expect(larger.names.isAtMost(2, times: smaller.names))
		}
		#expect(work[0] >= 100)
		#expect((work[2] - work[1]).isAtMost(2, times: work[1] - work[0]))
	}

	/// `Panel` opens library types that are each forwarded values and each leave places open. Twice the types, the values or
	/// the places may write twice the names and be twice the work, but what twice the values add doesn’t grow with the
	/// places: each doubled by itself, their product would look like either.
	@Test(arguments: SeamTypeDoubled.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_addsAsMuchForMoreForwardedValues_whateverThePlacesOfTheTypesPanelOpens(doubled: SeamTypeDoubled) async throws {
		var names = [Int]()
		var work = [Int]()
		for (isDoubled, placesPerType) in [(false, 10), (true, 10), (false, 20), (true, 20)] {
			let modules = Self.libraryOpeningLibraryTypes(
				isDoubled && doubled == .types ? 8 : 4,
				forwarding: isDoubled && doubled == .values ? 24 : 12,
				placesPerType: isDoubled && doubled == .places ? placesPerType * 2 : placesPerType,
			)
			try await names.append(generatedNames(of: modules))
			try await work.append(countedWork(of: modules)[.declaringLevelsOfHoleTypes, default: 0])
		}
		#expect(work[0] > 0)
		for counts in [names, work] {
			#expect(counts[1].isAtMost(2, times: counts[0]))
			#expect(counts[3].isAtMost(2, times: counts[2]))
		}
		switch doubled {
		case .values:
			for counts in [names, work] {
				#expect((counts[3] - counts[2]).isAtMost(1, times: counts[1] - counts[0]))
			}
		case .types, .places:
			break
		}
	}

	/// `Street` fills each place of `House` with a type that leads to a place of its own library, of one of several types. Twice
	/// the places it fills may be twice the work, but not for each type of the places it leaves open: each doubled by itself, their
	/// product would look like either.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksAsMuchForMoreFilledPlaces_whateverTheTypesOfThePlacesTheirFillsLeaveOpen() async throws {
		var work = [Int]()
		for (openTypes, filledPlaces) in [(4, 16), (4, 32), (8, 16), (8, 32), (16, 32), (16, 64)] {
			let modules = Self.libraryFillingPlacesOfAnother(filledPlaces, withTypesThatLeadToPlacesOf: openTypes)
			let calledLibraryWork = try await countedWork(of: Array(modules.prefix(1)))
			try await work.append(countedWork(of: modules).merging(calledLibraryWork) { $0 - $1 }[.declaringLevelsOfHoleTypes, default: 0])
		}
		#expect(work == [332, 652, 352, 672, 712, 1_352])
		#expect((work[3] - work[2]).isAtMost(1, times: work[1] - work[0]))
	}

	/// A function that forms a level of a library another library calls reads nothing of a root, so roots share it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_addsAsManyFunctionsForAnotherRoot_whateverTheLevelsBeneathIt() async throws {
		var functionsAnotherRootAdds = [Int]()
		for levels in [2, 4] {
			let oneRoot = try await appCodeCount(of: LibraryLevels.librariesThatCallOneAnother.modules(levels: levels, places: 2))
			let twoRoots = try await appCodeCount(of: LibraryLevels.librariesThatCallOneAnother.modules(levels: levels, places: 2, roots: ["Root0", "Root1"]))
			functionsAnotherRootAdds.append(twoRoots.functions - oneRoot.functions)
		}
		#expect(functionsAnotherRootAdds[0] == functionsAnotherRootAdds[1])
	}

	/// The SwiftPM and Xcode plugins plan one file for each root, and `Entry`'s stands before every other.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesSharedFunctionsInFirstFileWhoseRootNeedsThem_whenSeveralRootsHaveFiles() async throws {
		let functions = try await sharedFunctionsByFile(roots: ["Root0", "Root1"], rootsWithoutLibrary: ["Entry"])
		#expect(functions.keys.sorted() == ["Root0+SafeDI.swift"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheSameSharedFunctionsInNextRootsFile_whenFirstRootThatNeedsThemIsRemoved() async throws {
		let withBothRoots = try await sharedFunctionsByFile(roots: ["Root0", "Root1"])
		let withSecondRoot = try await sharedFunctionsByFile(roots: ["Root1"])
		let functions = withBothRoots["Root0+SafeDI.swift"]
		#expect(functions != nil)
		#expect(withSecondRoot["Root1+SafeDI.swift"] == functions)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesNoSharedFunction_whenNoRootCallsTheLibraries() async throws {
		let functions = try await sharedFunctionsByFile(roots: [], rootsWithoutLibrary: ["Entry"])
		#expect(functions == [:])
	}

	@Test(arguments: LibraryLevels.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesNoParameterItsFunctionDoesNotRead_whenLibrariesStandOverLibraries(levels: LibraryLevels) async throws {
		// Compiled, so that the smallest shape of each kind the other tests count is code that compiles.
		let count = try await appCodeCount(of: levels.modules(levels: 3, places: 2), compileVerification: .recordingIssues)
		#expect(count.unreadParameters == [])
	}

	/// The tests that count work and names don't compile what they generate, so this compiles a small app of each shape.
	@Test(arguments: [treeOfLibraries(levels: 2, places: 2), libraryOfLayers(6), libraryHandingValues(values: 10, places: 3)] + (SharedCalls.allCases.map { $0.modules(calls: 3, roots: 2) }))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeThatCompiles_whenAppIsOfAShapeWhoseGrowthIsCounted(modules: [ModuleFixture]) async throws {
		let count = try await appCodeCount(of: modules, compileVerification: .recordingIssues)
		#expect(count.names > 0)
	}

	/// The initializer `Panel` offers another package leaves `token` out, whose type is internal. Whether a type above the
	/// call holds a `token` is asked once for the module: every root’s chain to `Panel` is the same one.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForAnOmittedValueOnceForTheModule_whenMoreRootsAndLongerChainsLeadToTheLibrary() async throws {
		var work = [Int]()
		for count in [8, 16, 32] {
			try await work.append(countedWork(of: Self.rootsOverAChainToLibraryThatOmitsAValue(count))[.judgingValuesTiersOmit, default: 0])
		}
		// Six for each step of the chain and its root: each call is read once to find what the roots build, and once above the
		// library type.
		#expect(work == [48, 96, 192])
	}

	/// The package that calls `Service` can’t name the type of its `theme`, which only what fills another place of the library
	/// declares: no root’s tree holds it, so the app is accepted, and no root’s tree is gone through by itself.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForAnOmittedValueOnceForTheModule_whenOnlyWhatFillsAPlaceHoldsIt() async throws {
		var work = [Int]()
		for count in [8, 16, 32] {
			try await work.append(countedWork(of: Self.rootsOverAChainToPlaceWhoseFillHoldsAnOmittedValue(count))[.judgingValuesTiersOmit, default: 0])
		}
		// One for each call the roots and the chain make.
		#expect(work == [16, 32, 64])
	}

	/// `Holder` is forwarded the `theme` that each library type at the end of its chain can’t be handed from another package, so
	/// every root is refused once for each. Where `Holder`’s files can’t be read, the error stands where a root refers to it.
	/// The roots open `Holder` themselves, at one more step of a chain each, or through callers whose files are `Holder`’s.
	@Test(arguments: [true, false])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForAnOmittedValueInProportionToTheChainAndToWhatItReports_whenTheAppIsRefused(providerIsReadable: Bool) async throws {
		func work(roots: Int = 2, steps: Int = 2, calls: Int = 2, above: TypesAboveHolder = .roots) async throws -> Int {
			let modules = Self.rootsOverAChainThatHoldsAValueLibrariesOmit(roots: roots, steps: steps, calls: calls, above: above, providerIsReadable: providerIsReadable)
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let error = await #expect(throws: (any Error).self) {
				try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
				}
			}
			#expect("\(String(describing: error))".components(separatedBy: "provides `theme: [3 of Int]`").count - 1 == (providerIsReadable || above == .chainWithRootAtEachStep ? calls : roots * calls))
			return work.recorded.filter { $0.step == .judgingValuesTiersOmit }.reduce(0) { $0 + $1.elementCount }
		}
		var moreRoots = [Int](), longerChains = [Int](), moreCalls = [Int](), moreRootsOfOneChain = [Int](), moreCallers = [Int]()
		for count in [8, 16, 32] {
			try await moreRoots.append(work(roots: count))
			try await longerChains.append(work(steps: count))
			try await moreCalls.append(work(calls: count))
			try await moreRootsOfOneChain.append(work(roots: count, above: .chainWithRootAtEachStep))
			try await moreCallers.append(work(roots: count, above: .callersInModuleOfHolder))
		}
		#expect(moreRoots == (providerIsReadable ? [96, 120, 168] : [342, 558, 990]))
		#expect(longerChains == (providerIsReadable ? [168, 288, 528] : [360, 600, 1_080]))
		#expect(moreCalls == (providerIsReadable ? [204, 372, 708] : [432, 768, 1_440]))
		#expect(moreRootsOfOneChain == (providerIsReadable ? [120, 168, 264] : [198, 246, 342]))
		#expect(moreCallers == (providerIsReadable ? [120, 168, 264] : [462, 798, 1_470]))
	}

	/// One file of a provider of `theme` can’t be read, and as many types that call the library as types above them double: roots
	/// above that provider, which builds each of the types that call, or other providers above a type that builds them all. Every
	/// call shares one list of errors.
	@Test(arguments: [true, false])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForAnOmittedValueInProportionToTypesAndErrors_whenCallersAndTypesAboveThemDoubleTogether(othersAreRoots: Bool) async throws {
		var steps = [Int]()
		for count in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let error = await #expect(throws: (any Error).self) {
				try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: Self.typesThatCallALibraryBeneathProviders(count, othersAreRoots: othersAreRoots), integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
				}
			}
			#expect("\(String(describing: error))".components(separatedBy: "provides `theme: [3 of Int]`").count - 1 == (othersAreRoots ? count : count + 1))
			steps.append(work.recorded.filter { $0.step == .judgingValuesTiersOmit }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(steps == (othersAreRoots ? [591, 1_167, 2_319] : [567, 1_071, 2_079]))
	}

	/// The app's work reads the library types its calls reach, never the whole library, but for two questions the run asks
	/// once for all its roots: of every file it knows, whether the file is its own (`askingWhetherFileIsOwn`), and of every
	/// type it knows, whether one names a wrapper that is not `Sendable` or a `Sendable` builder
	/// (`findingWrappersAndSendableBuilders`).
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_countsTheSameWorkForTheApp_whenLibraryHoldsMoreTypesNoCallReaches() async throws {
		var appWork = [[GenerationWork.Step: Int]]()
		for unrelated in [100, 200, 400] {
			let modules = Self.libraryWithUnrelatedTypes(unrelated)
			let libraryWork = try await countedWork(of: Array(modules.dropLast()))
			try await appWork.append(countedWork(of: modules).merging(libraryWork) { $0 - $1 })
		}
		let stepsThatReadTheModuleOnce: Set<GenerationWork.Step> = [.askingWhetherFileIsOwn, .findingWrappersAndSendableBuilders]
		let stepsThatGrow = GenerationWork.Step.allCases.filter { step in !stepsThatReadTheModuleOnce.contains(step) && Set(appWork.map { $0[step, default: 0] }).count > 1 }
		#expect(stepsThatGrow == [])
	}

	/// One value the app's type may not name, which every one of the library's `places` builders would be handed: one error that
	/// names all places, so merging its findings reads each place once per look for errors, not again for every place after it. The
	/// driver looks twice where an error stays.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_mergesFindingsInProportionToTheirPlaces_whenOneErrorNamesManyPlaces() async throws {
		var placesRead = [Int]()
		for places in [10, 20, 40] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			await #expect(throws: (any Error).self) {
				try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: Self.libraryHandingInternalValueToEachPlace(places), integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
				}
			}
			placesRead.append(work.recorded.filter { $0.step == .mergingFillFindings }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(placesRead == [60, 120, 240])
	}

	/// The error for a value that a library built again doesn’t hand on has a clause for each declaration and call, which
	/// names every place that leads there. A clause is looked up once for each of its places each time the finding is
	/// printed, and a finding is printed a fixed number of times, however long it is.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksClausesUpInProportionToTheErrorsLength_whenItListsManyCallsBeneathManyDeclarations() async throws {
		var lookupsPerPlaceOfAClause = [Double]()
		for (types, calls, places) in [(2, 1, 2), (4, 1, 2), (8, 1, 2), (2, 2, 2), (2, 4, 2), (2, 1, 4), (2, 1, 8)] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			await #expect(throws: (any Error).self) {
				try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: Self.libraryBuiltAgainBeneathDeclarations(types: types, calls: calls, places: places), integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
				}
			}
			let lookups = work.recorded.filter { $0.step == .printingLostValues }.reduce(0) { $0 + $1.elementCount }
			lookupsPerPlaceOfAClause.append(Double(lookups) / Double(types * calls * places))
		}
		let printings = try #require(lookupsPerPlaceOfAClause.first)
		#expect(printings > 0)
		#expect(lookupsPerPlaceOfAClause == Array(repeating: printings, count: lookupsPerPlaceOfAClause.count))
	}

	/// `Hall` holds a library type whose fills each hold a library type of their own, and the last fills build `Hall` again.
	/// Every type is declared for one place, so the work may grow as the declarations do. A call reads its fills’ trees, the
	/// calls inside them included, so `readingFillTrees` may grow as the declarations times the levels.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheDeclarationsAndReadsFillTreesByTheLevelsToo_whenLastFillsOfATreeOfLibrariesOpenTheFirstAgain() async throws {
		var appWork = [[GenerationWork.Step: Int]]()
		var declarationCounts = [Int]()
		for levels in [1, 2, 3, 4] {
			let modules = Self.treeOfLibraries(levels: levels, places: 2)
			let libraryWork = try await countedWork(of: Array(modules.dropLast()))
			try await appWork.append(countedWork(of: modules).merging(libraryWork) { $0 - $1 })
			declarationCounts.append(modules.map(\.swiftFileContent.count).reduce(0, +))
		}
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in
			let counts = appWork.map { $0[step, default: 0] }
			return (1..<3).contains { index in
				let levelsRead = step == .readingFillTrees ? (from: index + 1, to: index + 2) : (from: 1, to: 1)
				let declared = (from: declarationCounts[index] - declarationCounts[index - 1], to: declarationCounts[index + 1] - declarationCounts[index])
				return (counts[index + 1] - counts[index]) * declared.from * levelsRead.from * 10 > (counts[index] - counts[index - 1]) * declared.to * levelsRead.to * 11
			}
		}
		#expect(Self.stepsOfLibraryCalls.filter { appWork[0][$0, default: 0] <= 0 } == [])
		#expect(stepsThatGrowFaster == [])
		#expect(appWork.map { $0[.readingFillTrees] } == [53, 149, 369, 865])
	}

	/// Every call of the module is judged in one walk of what all roots reach, so what a root more adds is the same however
	/// many library calls the roots share, one beside another or one inside another.
	@Test(arguments: SharedCalls.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsSharedFillsOnce_whenMoreRootsAndMoreLibraryCallsAreAdded(shape: SharedCalls) async throws {
		var addedByRoots = [Int]()
		for calls in [4, 8] {
			var work = [Int]()
			for roots in [2, 9, 16] {
				try await work.append(countedWork(of: shape.modules(calls: calls, roots: roots))[.readingFillTrees, default: 0])
			}
			#expect(work[0] > calls)
			#expect(work[2] - work[1] == work[1] - work[0])
			addedByRoots.append(work[1] - work[0])
		}
		#expect(addedByRoots[0] == addedByRoots[1])
	}

	/// Each library type opens the next in its one fill. Counted is each declaration read in the fills of a call. A call's fills
	/// hold every call nested in them, and each nested call is judged for itself, so a declaration is read once for each call
	/// around it, and the count grows with the square of the nesting. A nested call that reads the judgment of the call around
	/// it removes this.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsFillTreesInHeldWork_whenLibraryCallsAreNestedDeeper() async throws {
		var work = [Int]()
		for calls in [4, 8, 16] {
			try await work.append(countedWork(of: SharedCalls.oneInsideAnother.modules(calls: calls, roots: 1))[.readingFillTrees, default: 0])
		}
		#expect(work == [102, 244, 672])
	}

	/// Twice as many ways lead to the places of a library for every two layers more. What the app writes follows the types that
	/// hold the places, so it grows by as much for every two layers.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesAsMuchForEachFurtherLayer_whenManyWaysLeadToTheLibrarysPlaces() async throws {
		var counts = [AppCodeCount]()
		for layers in [6, 8, 10, 12] {
			try await counts.append(appCodeCount(of: Self.libraryOfLayers(layers)))
		}
		// The ways reach all four screens of a layer only from the sixth layer on, so the first step is not compared.
		#expect(counts[3].names - counts[2].names == counts[2].names - counts[1].names)
		#expect(counts[3].functions - counts[2].functions == counts[2].functions - counts[1].functions)
	}

	/// What a library declares above a place follows the place's type, not the ways there, so the app's work grows with the
	/// layers.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheLayers_whenManyWaysLeadToTheLibrarysPlaces() async throws {
		var appWork = [[GenerationWork.Step: Int]]()
		for layers in [6, 8, 10, 12] {
			let modules = Self.libraryOfLayers(layers)
			let libraryWork = try await countedWork(of: Array(modules.dropLast()))
			try await appWork.append(countedWork(of: modules).merging(libraryWork) { $0 - $1 })
		}
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in
			let counts = appWork.map { $0[step, default: 0] }
			return !(counts[3] - counts[2]).isAtMost(1, times: counts[2] - counts[1])
		}
		#expect(Self.stepsOfLibraryCalls.filter { appWork[0][$0, default: 0] <= 0 } == [])
		// A library’s `.safedi` file lists with each place what every type above it declares, in each form a way brings, and the
		// app reads all of it, which gets longer with each layer, until the file names no way (left to the release after 2.4.7). So these
		// steps, and no other, grow with the layers squared.
		#expect(stepsThatGrowFaster == [.findingSeamWays, .holdingFieldsOfSeamWays, .listingFieldsOfEveryWay, .readingFillTrees, .joiningFieldsOfACase, .bindingTypeBodies])
		let stepsThatGrowFasterThanTheSquare = GenerationWork.Step.allCases.filter { step in
			let counts = appWork.map { $0[step, default: 0] }
			return !(counts[3] - counts[2]).isAtMost(2, times: counts[2] - counts[1])
		}
		#expect(stepsThatGrowFasterThanTheSquare == [])
		var valuesHeld = [Int]()
		for layers in [14, 18, 22] {
			let modules = Self.libraryOfLayers(layers)
			let libraryWork = try await countedWork(of: Array(modules.dropLast()))
			try await valuesHeld.append(countedWork(of: modules)[.holdingFieldsOfSeamWays, default: 0] - libraryWork[.holdingFieldsOfSeamWays, default: 0])
		}
		#expect(valuesHeld == [330, 722, 1_242])
	}

	/// The app may work for each way to a library's places, but never for a way once more for another: four times the ways are
	/// at most four times the work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheWays_whenManyWaysLeadToTheLibrarysPlaces() async throws {
		var appWork = [[GenerationWork.Step: Int]]()
		var ways = [Int]()
		for layers in [6, 8, 10, 12] {
			let modules = Self.libraryOfLayers(layers)
			let libraryWork = try await countedWork(of: Array(modules.dropLast()))
			try await appWork.append(countedWork(of: modules).merging(libraryWork) { $0 - $1 })
			// One way leads to the first layer, and every second layer opens two screens for each way to it.
			ways.append((0..<layers).map { 1 << ($0 / 2) }.reduce(0, +))
		}
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in
			let counts = appWork.map { $0[step, default: 0] }
			return (1..<3).contains { index in
				let counted = (from: counts[index] - counts[index - 1], to: counts[index + 1] - counts[index])
				let led = (from: ways[index] - ways[index - 1], to: ways[index + 1] - ways[index])
				return counted.to * led.from * 10 > counted.from * led.to * 11
			}
		}
		#expect(Self.stepsOfLibraryCalls.filter { appWork[0][$0, default: 0] <= 0 } == [])
		// The steps that find the ways count what each holds of the layers above it, so their work grows with the layers squared
		// (the test above), which over the first layers is more than the ways grow by. The first counts each declaration of a
		// place’s lists that a way copies and each label collected to tell which lists it can leave alone, not only the ways.
		#expect(stepsThatGrowFaster == [.findingSeamWays, .holdingFieldsOfSeamWays])
		#expect(appWork.map { $0[.findingSeamWays, default: 0] } == [66, 394, 1_224, 2_542])
		#expect(appWork.map { $0[.holdingFieldsOfSeamWays, default: 0] } == [4, 24, 76, 182])
	}

	/// Each way to the place of a library binds a label of its own, which the others lack. A library that hands the place on,
	/// or fills it with a type that leaves a place of its own, and an app above that library work for each way and what it
	/// tells anew, never for each way times the labels of all.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheWays_whenLibraryHandsOnOrFillsPlaceWhoseWaysEachBindLabelOfTheirOwn(isFilled: Bool) async throws {
		var workOfMiddle = [[GenerationWork.Step: Int]]()
		var workOfApp = [[GenerationWork.Step: Int]]()
		for layers in [3, 4, 5] {
			let modules = Self.libraryAbovePlace(layers: layers, fillingIt: isFilled)
			let workBeneathMiddle = try await countedWork(of: Array(modules.prefix(1)))
			let workBeneathApp = try await countedWork(of: Array(modules.prefix(2)))
			workOfMiddle.append(workBeneathApp.merging(workBeneathMiddle) { $0 - $1 })
			try await workOfApp.append(countedWork(of: modules).merging(workBeneathApp) { $0 - $1 })
		}
		func countsThatGrowFasterThanTheWays(_ work: [[GenerationWork.Step: Int]]) -> [GenerationWork.Step: [Int]] {
			Dictionary(uniqueKeysWithValues: GenerationWork.Step.allCases.map { step in (step, work.map { $0[step, default: 0] }) }).filter { _, counts in
				// Twice the ways are one layer more too, and a way holds the labels of each layer: two times the work and a
				// little more. A way that holds the labels of every other way is four times the work.
				!(counts[2] - counts[1]).isAtMost(3, times: counts[1] - counts[0])
			}
		}
		#expect(countsThatGrowFasterThanTheWays(workOfMiddle) == [:])
		#expect(countsThatGrowFasterThanTheWays(workOfApp) == [:])
	}

	// MARK: Shapes

	/// One call of a library with many places.
	enum PlacesOfOneCall: CaseIterable {
		/// One place, which every type of the library leads to, so the call has one fill.
		case waysToOnePlace
		/// Places of a protocol each, whose fills all build one type of the app.
		case placesWhoseFillsBuildOneType

		func modules(places: Int) -> [ModuleFixture] {
			switch self {
			case .waysToOnePlace:
				SafeDIToolSeamCallGrowthTests.screenWhoseTypesShareAPlace(places: places, typesInFill: 1)
			case .placesWhoseFillsBuildOneType:
				[
					module("Lib", (0..<places).map { placeProtocol("Place\($0)") } + [
						seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: (0..<places).map { "@Instantiated let place\($0): any Place\($0)" }),
					]),
					module("App", [finalClass("Part"), finalClass("Shared", ["@Instantiated let part: Part"])]
						+ (0..<places).map { fill("Fill\($0)", of: "Place\($0)", ["@Instantiated let shared: Shared"]) }
						+ [root("Root", ["@Instantiated let screen: Screen"])], importing: ["Lib"]),
				]
			}
		}
	}

	/// A library `House` that fills every place of its one call of `Screen`, and an app that fills the places those fills hold.
	enum PlacesFilledByLibrary: CaseIterable {
		/// Each fill holds a place of its own.
		case fillsHoldPlaces
		/// Each fill calls a library type of its own, whose place `House` fills too, with a type that holds a place.
		case fillsAreFilledThemselves

		func modules(places: Int) -> [ModuleFixture] {
			let numbers = 0..<places
			let screens = module("Screens", numbers.map { placeProtocol("Place\($0)") } + [
				seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: numbers.map { "@Instantiated let place\($0): any Place\($0)" }),
			])
			let ownPlaces = numbers.map { placeProtocol("Own\($0)") }
			let house = seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let screen: Screen"])
			func app(importing modules: [String]) -> ModuleFixture {
				module("App", numbers.map { fill("OwnFill\($0)", of: "Own\($0)", []) } + [root("Root", ["@Instantiated let house: House"])], importing: modules)
			}
			switch self {
			case .fillsHoldPlaces:
				return [
					screens,
					module("Houses", ownPlaces + numbers.map { fill("Fill\($0)", of: "Place\($0)", ["@Instantiated let own\($0): any Own\($0)"]) } + [house], importing: ["Screens"]),
					app(importing: ["Houses", "Screens"]),
				]
			case .fillsAreFilledThemselves:
				return [
					screens,
					module("Pages", numbers.flatMap {
						[
							placeProtocol("Paper\($0)"),
							seamFixtureType(named: "Page\($0)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let paper\($0): any Paper\($0)"]),
						]
					}),
					module("Houses", ownPlaces + numbers.flatMap {
						[
							fill("Fill\($0)", of: "Place\($0)", ["@Instantiated let page\($0): Page\($0)"]),
							fill("PaperFill\($0)", of: "Paper\($0)", ["@Instantiated let own\($0): any Own\($0)"]),
						]
					} + [house], importing: ["Pages", "Screens"]),
					app(importing: ["Houses", "Pages", "Screens"]),
				]
			}
		}
	}

	/// The steps of every app whose roots reach a library's call: a test that compares steps of such apps expects each counted,
	/// since a step that nothing records grows with nothing.
	private static let stepsOfLibraryCalls: [GenerationWork.Step] = [.readingFillTrees, .comparingLibraryLevels, .bindingTypeBodies, .orderingRowsOfTypeBodies, .settlingReadsOfRoot]

	/// Library calls that every root of an app reaches through one builder of `Hall`.
	enum SharedCalls: CaseIterable {
		/// `Hall` holds every call.
		case besideOneAnother
		/// The fill of each call holds the next.
		case oneInsideAnother

		func modules(calls: Int, roots: Int) -> [ModuleFixture] {
			var library = [String]()
			var app = [String]()
			for call in 0..<calls {
				library.append(placeProtocol("Place\(call)"))
				library.append(seamFixtureType(named: "Page\(call)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let place\(call): any Place\(call)"]))
				switch self {
				case .besideOneAnother:
					app.append(fill("Fill\(call)", of: "Place\(call)", []))
				case .oneInsideAnother:
					app.append(fill("Fill\(call)", of: "Place\(call)", call + 1 < calls ? ["@Instantiated let page\(call + 1): Page\(call + 1)"] : []))
				}
			}
			let callsOfHall = switch self {
			case .besideOneAnother:
				(0..<calls).map { "@Instantiated let page\($0): Page\($0)" }
			case .oneInsideAnother:
				["@Instantiated let page0: Page0"]
			}
			app.append(finalClass("Hall", callsOfHall))
			app += (0..<roots).map { root("Root\($0)", ["@Instantiated let hallBuilder: Instantiator<Hall>"]) }
			return [module("Lib", library), module("App", app, importing: ["Lib"])]
		}
	}

	/// Levels of places whose ways multiply while the declarations do not.
	enum LibraryLevels: CaseIterable {
		/// One library, whose types are a chain that each holds every place and two builders of the next.
		case typesOfOneLibrary
		/// Libraries that the app's fills open one beneath another, the last fills opening the first again.
		case librariesOpenedByFills
		/// Libraries that each call the one before and fill its places with types that hold places of their own.
		case librariesThatCallOneAnother

		/// The levels of `levels` whose places the app fills with functions of their own. The first library of
		/// `librariesThatCallOneAnother` calls none, so its places are filled beneath the next library's.
		func filledLevels(of levels: Int) -> Int {
			switch self {
			case .typesOfOneLibrary, .librariesOpenedByFills:
				levels
			case .librariesThatCallOneAnother:
				levels - 1
			}
		}

		/// - Parameters:
		///   - values: The values the first level declares, or `nil` for each level to declare one. Every fill reads them all.
		///   - roots: The app's roots that call the last library. Only `librariesThatCallOneAnother` takes other than one.
		///   - rootsWithoutLibrary: The app's roots that call no library, in `librariesThatCallOneAnother`.
		func modules(levels: Int, places: Int, values: Int? = nil, roots: [String] = ["Root0"], rootsWithoutLibrary: [String] = []) -> [ModuleFixture] {
			switch self {
			case .typesOfOneLibrary:
				Self.typesOfOneLibrary(levels: levels, places: places)
			case .librariesOpenedByFills:
				Self.librariesOpenedByFills(levels: levels, places: places)
			case .librariesThatCallOneAnother:
				Self.librariesThatCallOneAnother(levels: levels, places: places, values: values, roots: roots, rootsWithoutLibrary: rootsWithoutLibrary)
			}
		}

		private static func typesOfOneLibrary(levels: Int, places: Int) -> [ModuleFixture] {
			var library = (0..<places).map { placeProtocol("Place\($0)") }
			for level in 0..<levels {
				let next = level + 1 < levels ? ["left", "right"].map { "@Instantiated let \($0)Builder\(level + 1): Instantiator<Step\(level + 1)>" } : []
				library.append(finalClass("Mark\(level)"))
				library.append(finalClass("Step\(level)", ["@Instantiated let mark\(level): Mark\(level)"] + (0..<places).map { "@Instantiated let place\($0): any Place\($0)" } + next))
			}
			library.append(seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let step0: Step0"]))
			let fills = (0..<places).map { fill("Fill\($0)", of: "Place\($0)", ["@Received let mark0: Mark0", "@Received let store: Store"]) }
			return [module("Lib", library), module("App", [finalClass("Store")] + fills + [root("Root", ["@Instantiated let store: Store", "@Instantiated let screen: Screen"])], importing: ["Lib"])]
		}

		private static func librariesOpenedByFills(levels: Int, places: Int) -> [ModuleFixture] {
			var library = [String]()
			var app = [finalClass("Store")]
			for level in 0..<levels {
				library += (0..<places).map { placeProtocol("Place\(level)x\($0)") } + [finalClass("Mark\(level)")]
				library.append(seamFixtureType(named: "Page\(level)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let mark\(level): Mark\(level)"] + (0..<places).map { "@Instantiated let place\(level)x\($0): any Place\(level)x\($0)" }))
				let declarations = level + 1 < levels
					? ["@Instantiated let page\(level + 1): Page\(level + 1)"]
					: (0..<levels).map { "@Received let mark\($0): Mark\($0)" } + ["@Received let store: Store", "@Instantiated let page0Builder: Instantiator<Page0>"]
				app += (0..<places).map { fill("Fill\(level)x\($0)", of: "Place\(level)x\($0)", declarations) }
			}
			app.append(root("Root", ["@Instantiated let store: Store", "@Instantiated let page0: Page0"]))
			return [module("Lib", library), module("App", app, importing: ["Lib"])]
		}

		private static func librariesThatCallOneAnother(levels: Int, places: Int, values: Int?, roots: [String], rootsWithoutLibrary: [String]) -> [ModuleFixture] {
			let marks = Array(0..<(values ?? levels))
			let libraryNames = (0..<levels).map { "Lib\($0)" }
			var modules = [ModuleFixture]()
			for level in 0..<levels {
				let marksHere = values == nil ? [level] : level == 0 ? marks : []
				let markDeclarations = marksHere.map { "@Instantiated let mark\($0): Mark\($0)" }
				let placeDeclarations = (0..<places).map { "@Instantiated let place\(level)x\($0): any Place\(level)x\($0)" }
				var types = (0..<places).map { placeProtocol("Place\(level)x\($0)") } + marksHere.map { finalClass("Mark\($0)") }
				if level == 0 {
					types.append(seamFixtureType(named: "Page0", isSeam: true, isFinalClass: true, declarations: markDeclarations + placeDeclarations))
				} else {
					types += (0..<places).map { fill("Part\(level)x\($0)", of: "Place\(level - 1)x\($0)", placeDeclarations) }
					types.append(seamFixtureType(named: "Page\(level)", isSeam: true, isFinalClass: true, declarations: markDeclarations + ["@Instantiated let page\(level - 1): Page\(level - 1)"]))
				}
				modules.append(module("Lib\(level)", types, importing: Array(libraryNames[..<level])))
			}
			let reads = marks.map { "@Received let mark\($0): Mark\($0)" } + ["@Received let store: Store"]
			let app = [finalClass("Store")]
				+ (0..<places).map { fill("Fill\($0)", of: "Place\(levels - 1)x\($0)", reads) }
				+ roots.map { root($0, ["@Instantiated let store: Store", "@Instantiated let page: Page\(levels - 1)"]) }
				+ rootsWithoutLibrary.map { root($0, ["@Instantiated let store: Store"]) }
			return modules + [module("App", app, importing: libraryNames)]
		}
	}

	/// What doubles in a library that hands its values at its places.
	enum HandedValues: CaseIterable {
		case moreValues
		case morePlaces
		case moreOfBoth

		var growsValues: Bool {
			self != .morePlaces
		}

		var growsPlaces: Bool {
			self != .moreValues
		}
	}

	/// Numbers of levels, each twice the one before it, with the same number of places on each level.
	struct LevelsAndPlaces: CustomTestStringConvertible {
		init(_ levels: [Int], places: Int) {
			self.levels = levels
			self.places = places
		}

		let levels: [Int]
		let places: Int

		var testDescription: String {
			"\(levels) levels of \(places) places"
		}
	}

	private static func treeOfLibraries(levels: Int, places: Int) -> [ModuleFixture] {
		var library = [String]()
		var app = [finalClass("Hall", ["@Instantiated let page: Page"])]
		var paths = [""]
		for level in 0..<levels {
			for path in paths {
				let placesHere = (0..<places).map { "\(path)x\($0)" }
				library += placesHere.map { placeProtocol("Place\($0)") }
				library.append(seamFixtureType(named: "Page\(path)", isSeam: true, isFinalClass: true, declarations: placesHere.map { "@Instantiated let place\($0): any Place\($0)" }))
				app += placesHere.map { fill("Fill\($0)", of: "Place\($0)", level + 1 < levels ? ["@Instantiated let page\($0): Page\($0)"] : ["@Instantiated let hallBuilder: Instantiator<Hall>"]) }
			}
			paths = paths.flatMap { path in (0..<places).map { "\(path)x\($0)" } }
		}
		return [module("Lib", library), module("App", app + [root("Root", ["@Instantiated let hallBuilder: Instantiator<Hall>"])], importing: ["Lib"])]
	}

	/// A library type over `count` layers of four screens, each holding a place, and a builder of one screen of the next layer or, in every
	/// second layer, of two.
	private static func libraryOfLayers(_ count: Int) -> [ModuleFixture] {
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
		return [
			module("Lib", [placeProtocol("Place"), finalClass("Service")] + screens),
			module("App", [fill("Fill", of: "Place", ["@Received let service: Service"]), root("Root", ["@Instantiated let service: Service", "@Instantiated let screen: Screen0x0"])], importing: ["Lib"]),
		]
	}

	private static func libraryHandingValues(values: Int, places: Int) -> [ModuleFixture] {
		let library = (0..<places).map { placeProtocol("Place\($0)") } + (0..<values).map { finalClass("Mark\($0)") } + [
			seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: (0..<values).map { "@Instantiated let mark\($0): Mark\($0)" } + (0..<places).map { "@Instantiated let place\($0): any Place\($0)" }),
		]
		let fills = (0..<places).map { fill("Fill\($0)", of: "Place\($0)", (0..<values).map { "@Received let mark\($0): Mark\($0)" }) }
		return [module("Lib", library), module("App", fills + [root("Root", ["@Instantiated let screen: Screen"])], importing: ["Lib"])]
	}

	/// A library whose screens each open two of the next layer, each under a label of its own, and whose last screens each
	/// hold the place, a library whose one type builds the first screen and leaves to the app the place, or the one its own
	/// fill of the place has, and that app. The ways to the place double with each layer.
	private static func libraryAbovePlace(layers: Int, fillingIt isFilled: Bool) -> [ModuleFixture] {
		let firstOfLastLayer = 1 << layers
		let library = [placeProtocol("Place"), finalClass("Panel", ["@Instantiated let place: any Place"])]
			+ (1..<(2 * firstOfLastLayer)).map { screen in
				seamFixtureType(
					named: "Screen\(screen)",
					isSeam: screen == 1,
					isFinalClass: true,
					declarations: screen < firstOfLastLayer
						? [2 * screen, 2 * screen + 1].map { "@Instantiated let screen\($0): Screen\($0)" }
						: ["@Instantiated let panel\(screen): Panel"],
				)
			}
		return [
			module("Lib", library),
			module(
				"Middle",
				(isFilled ? [placeProtocol("Detail"), fill("MiddleFill", of: "Place", ["@Instantiated let detail: any Detail"])] : [])
					+ [seamFixtureType(named: "Shell", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let screen1: Screen1"])],
				importing: ["Lib"],
			),
			module("App", [fill("Fill", of: isFilled ? "Detail" : "Place", []), root("Root", ["@Instantiated let shell: Shell"])], importing: ["Lib", "Middle"]),
		]
	}

	private static func screenWhoseTypesShareAPlace(places: Int, typesInFill: Int) -> [ModuleFixture] {
		var library = [placeProtocol("Place"), finalClass("Panel", ["@Instantiated let place: any Place"])]
		for place in 0..<places {
			library.append(finalClass("Tab\(place)", ["@Instantiated let panel: Panel"]))
		}
		library.append(seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: (0..<places).map { "@Instantiated let tab\($0): Tab\($0)" }))
		var app = [finalClass("Value"), fill("Fill", of: "Place", ["@Received let value: Value", "@Instantiated let part0: Part0"])]
		for part in 0..<typesInFill {
			let nextPart = part + 1 < typesInFill ? ["@Instantiated let part\(part + 1): Part\(part + 1)"] : []
			app.append(finalClass("Part\(part)", ["@Received let value: Value"] + nextPart))
		}
		app.append(root("Root", ["@Instantiated let value: Value", "@Instantiated let screen: Screen"]))
		return [module("Lib", library), module("App", app, importing: ["Lib"])]
	}

	/// `Feature` holds `Inner`, a library type that leaves `second` open, and `Outer`, which opens a type for each of `places`
	/// that leaves a `First` open. `Middle` fills `first` with a chain of `types` types that each declare `value`, which reads a
	/// builder of `Inner`, and build `Inner` again through `calls` builders, and fills `second` with a type that leaves `third` to the app. The app fills
	/// `third` with a type that reads `value`, which no call of `Inner` hands on.
	private static func libraryBuiltAgainBeneathDeclarations(types: Int, calls: Int, places: Int) -> [ModuleFixture] {
		let feature = ["public protocol First {}\npublic protocol Second {}\npublic protocol Third {}"]
			+ [seamFixtureType(named: "Value", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let innerBuilder0: Instantiator<Inner>?"])]
			+ (0..<places).map { seamFixtureType(named: "Place\($0)", declarations: ["@Instantiated let first: any First"]) }
			+ [
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated let second: any Second"]),
				seamFixtureType(named: "Outer", isSeam: true, declarations: (0..<places).map { "@Instantiated let placeBuilder\($0): Instantiator<Place\($0)>" }),
				seamFixtureType(named: "Top", isSeam: true, declarations: ["@Instantiated let outer: Outer", "@Instantiated let inner: Inner"]),
			]
		let declaringTypes = (0..<types).map { index in
			seamFixtureType(
				named: "Declaring\(index)",
				declarations: (0..<calls).map { "@Instantiated let innerBuilder\($0): Instantiator<Inner>" }
					+ ["@Instantiated let value: Value"]
					+ (index + 1 < types ? ["@Instantiated let declaring\(index + 1): Declaring\(index + 1)"] : []),
			)
		}
		let middle = declaringTypes + [
			Self.fulfilling("LiveFirst", "First", ["@Instantiated let declaring0: Declaring0"]),
			Self.fulfilling("LiveSecond", "Second", ["@Instantiated let third: any Third"]),
			seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let top: Top"]),
		]
		let app = [
			Self.fulfilling("LiveThird", "Third", ["@Received(onlyIfAvailable: true) let value: Value?"]),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let host: Host"]),
		]
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: middle.map { "import Feature\n\n\($0)" }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: app.map { "import Feature\nimport Middle\n\n\($0)" }, dependencies: ["Feature", "Middle"]),
		]
	}

	/// A public struct named `name` that fulfills `fulfilledType`, with `declarations`.
	private static func fulfilling(_ name: String, _ fulfilledType: String, _ declarations: [String]) -> String {
		seamFixtureType(named: name, declarations: declarations, conformances: ", \(fulfilledType)")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilledType).self])\n")
	}

	/// `Panel` holds `places` types with a place each, whose fill reads a value of an internal type the library declares.
	private static func libraryHandingInternalValueToEachPlace(_ places: Int) -> [ModuleFixture] {
		let tabs = (0..<places).map { finalClass("Tab\($0)", ["@Instantiated let place: any Place"]) }
		let panel = finalClass("Panel", (0..<places).map { "@Instantiated let tab\($0): Tab\($0)" })
		let screen = seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let panel: Panel", "@Instantiated let value: Value"])
		return [
			module("Lib", [placeProtocol("Place"), finalClass("Value").replacingOccurrences(of: "public final class", with: "final class")] + tabs + [panel, screen]),
			module("App", [fill("Fill", of: "Place", ["@Received let value: Value"]), root("Root", ["@Instantiated let screen: Screen"])], importing: ["Lib"]),
		]
	}

	private static func typeWithCalls(_ calls: Int) -> [ModuleFixture] {
		let library = (0..<calls).flatMap { [placeProtocol("Place\($0)"), seamFixtureType(named: "Screen\($0)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let place\($0): any Place\($0)"])] }
		let fills = (0..<calls).map { fill("Fill\($0)", of: "Place\($0)", ["@Received let value\($0): Value\($0)"]) }
		// The calls stand before the values their fills read, so each fill's read moves its call behind its value.
		let declarations = (0..<calls).map { "@Instantiated let screen\($0): Screen\($0)" } + (0..<calls).map { "@Instantiated let value\($0): Value\($0)" }
		return [module("Lib", library), module("App", (0..<calls).map { finalClass("Value\($0)") } + fills + [root("Root", declarations)], importing: ["Lib"])]
	}

	private static func libraryOpenedAgainBeneathItsFill(types: Int, placeStandsBesideChain: Bool) -> [ModuleFixture] {
		let badge = ["@Instantiated let badge: any Badge"]
		let links = (0..<types).map { link in
			finalClass("Link\(link)", ["@Instantiated let value\(link): Value\(link)", "@Instantiated let home\(link)Builder: Instantiator<Home>"] + (link + 1 < types ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : placeStandsBesideChain ? [] : badge))
		}
		return [
			module("Lib", [placeProtocol("Slot"), seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let slot: any Slot"])]),
			module("Middle", [placeProtocol("Badge"), fill("Shelf", of: "Slot", ["@Instantiated let link0: Link0"] + (placeStandsBesideChain ? badge : []))] + links + (0..<types).map { finalClass("Value\($0)") } + [
				seamFixtureType(named: "Outer", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let home: Home"]),
			], importing: ["Lib"]),
		]
	}

	private static func libraryWhoseTypesEachOpenALibraryType(_ count: Int) -> [ModuleFixture] {
		let builtRooms = (0..<count).map { "@Instantiated let room\($0): Room\($0)" }
		let rooms = (0..<count).map { finalClass("Room\($0)", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?", "@Instantiated let door: SendableInstantiator<Door>"]) }
		return [
			module("Doors", [placeProtocol("Hall"), seamFixtureType(named: "Door", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let hall: any Hall"])]),
			module("Houses", [placeProtocol("Window"), fill("Passage", of: "Hall", builtRooms)] + rooms + [seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: builtRooms)], importing: ["Doors"]),
		]
	}

	private static func libraryTypesWhoseFillLeadsBackToTheirCaller(_ count: Int) -> [ModuleFixture] {
		let gates = (0..<count).map { seamFixtureType(named: "Gate\($0)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let shed: Shed"]) }
		return [
			module("Porches", [placeProtocol("Post"), seamFixtureType(named: "Shed", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let post: any Post"])] + gates),
			module("Houses", [
				placeProtocol("Window"),
				finalClass("Room", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?"] + (0..<count).map { "@Instantiated let gate\($0): SendableInstantiator<Gate\($0)>" }),
				fill("Pole", of: "Post", ["@Instantiated let room: Instantiator<Room>"]),
				seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let room: Instantiator<Room>"]),
			], importing: ["Porches"]),
		]
	}

	private static func houseOfRoomsWhoseGatesLeadBackToThemAll(_ count: Int) -> [ModuleFixture] {
		let gates = (0..<count).map { seamFixtureType(named: "Gate\($0)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let shed: Shed"]) }
		let rooms = (0..<count).map { finalClass("Room\($0)", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?", "@Instantiated let gate\($0): Instantiator<Gate\($0)>"]) }
		let opened = (0..<count).map { "@Instantiated let room\($0): Instantiator<Room\($0)>" }
		return [
			module("Porches", [placeProtocol("Post"), seamFixtureType(named: "Shed", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let post: any Post"])] + gates),
			module("Houses", [placeProtocol("Window")] + rooms + [
				fill("Pole", of: "Post", opened),
				seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: opened),
			], importing: ["Porches"]),
		]
	}

	private static func libraryOfShelvesWhoseFillsLeadBackToTheRoom(_ count: Int) -> [ModuleFixture] {
		let shelves = (0..<count).map { index in
			finalClass("Shelf\(index)", ["@Instantiated let lamp\(index)A: Lamp", "@Instantiated let lamp\(index)B: Lamp", "@Instantiated let post: any Post"] + (index + 1 < count ? ["@Instantiated let next: SendableInstantiator<Shelf\(index + 1)>"] : []))
		}
		let gates = (0..<2).map { seamFixtureType(named: "Gate\($0)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let shed: Shed"]) }
		return [
			module("Porches", [placeProtocol("Post"), finalClass("Lamp")] + shelves + [seamFixtureType(named: "Shed", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let shelf: SendableInstantiator<Shelf0>"])] + gates),
			module("Houses", [
				placeProtocol("Window"),
				finalClass("Room", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?"] + (0..<2).map { "@Instantiated let gate\($0): SendableInstantiator<Gate\($0)>" }),
				fill("Pole", of: "Post", ["@Instantiated let room: Instantiator<Room>"]),
				seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let room: Instantiator<Room>"]),
			], importing: ["Porches"]),
		]
	}

	private static func hubOfScreensThatLeadBack(_ count: Int) -> [ModuleFixture] {
		let screens = (0..<count).map { screen in
			finalClass("Screen\(screen)", (0..<4).map { "@Received let service\(4 * screen + $0): Service" } + ["@Instantiated let bar: Bar"])
		}
		let hub = finalClass("Hub", (0..<4 * count).map { "@Instantiated let service\($0): Service" } + (0..<count).map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" })
		return [
			module("Bars", [placeProtocol("Opening"), finalClass("Service"), seamFixtureType(named: "Bar", isSeam: true, isFinalClass: true, declarations: ["@Instantiated(fulfilledByType: \"Router\") let openerBuilder: ErasedInstantiator<(), any Opening>"])]),
			module("Hubs", [
				placeProtocol("Banner"),
				fill("Router", of: "Opening", ["@Instantiated let hubBuilder: Instantiator<Hub>", "@Instantiated(onlyIfAvailable: true) let banner: (any Banner)?"]),
				hub,
				seamFixtureType(named: "Flow", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let hub: Hub"]),
			] + screens, importing: ["Bars"]),
		]
	}

	private static func libraryCallingAnotherFromManyTypes(_ calls: Int) -> [ModuleFixture] {
		let pages = (0..<calls).map { finalClass("Page\($0)", ["@Instantiated let car: Car"]) }
		let garage = seamFixtureType(named: "Garage", isSeam: true, isFinalClass: true, declarations: (0..<calls).map { "@Instantiated let page\($0)Builder: Instantiator<Page\($0)>" })
		return [
			module("Cars", [placeProtocol("Drive"), seamFixtureType(named: "Car", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let drive: any Drive"])]),
			module("Garages", [placeProtocol("Spark"), fill("Motor", of: "Drive", ["@Instantiated let spark: any Spark"])] + pages + [garage], importing: ["Cars"]),
		]
	}

	private static func libraryOpeningLibraryTypes(_ count: Int, forwarding values: Int) -> [ModuleFixture] {
		let library = (0..<values).map { finalClass("Value\($0)") } + (0..<count).flatMap { screen in
			[placeProtocol("Place\(screen)"), seamFixtureType(named: "Screen\(screen)", isSeam: true, isFinalClass: true, declarations: (0..<values).map { "@Forwarded let value\($0): Value\($0)" } + ["@Instantiated let place\(screen): SendableLazilyInstantiated<any Place\(screen)>"])]
		}
		let panel = seamFixtureType(named: "Panel", isSeam: true, isFinalClass: true, declarations: (0..<count).map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" })
		return [module("Lib", library), module("App", [panel], importing: ["Lib"])]
	}

	/// `Panel`, a library type over `Lib`’s: each of `count` types is forwarded `values` values and leaves a place of each of
	/// `placesPerType` types open in a `Sendable` builder. `App` fills them.
	private static func libraryOpeningLibraryTypes(_ count: Int, forwarding values: Int, placesPerType: Int) -> [ModuleFixture] {
		let declarations = (0..<values).map { "@Forwarded let value\($0): Value\($0)" } + (0..<placesPerType).map { "@Instantiated(fulfilledByType: \"Fill\($0)\") let place\($0): SendableErasedInstantiator<(), any Place\($0)>" }
		let library = (0..<values).map { finalClass("Value\($0)") } + (0..<placesPerType).map { placeProtocol("Place\($0)") } + (0..<count).map { screen in
			seamFixtureType(named: "Screen\(screen)", isSeam: true, isFinalClass: true, declarations: declarations)
		}
		let panel = seamFixtureType(named: "Panel", isSeam: true, isFinalClass: true, declarations: (0..<count).map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" })
		return [
			module("Lib", library),
			module("Middle", [panel], importing: ["Lib"]),
			module("App", (0..<placesPerType).map { fill("Fill\($0)", of: "Place\($0)", []) } + [root("Root", ["@Instantiated let panel: Panel"])], importing: ["Lib", "Middle"]),
		]
	}

	private static func libraryFillingPlacesOfAnother(_ filledPlaces: Int, withTypesThatLeadToPlacesOf openTypes: Int) -> [ModuleFixture] {
		let house = seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: (0..<filledPlaces).map { "@Instantiated let wall\($0): any Wall\($0)" })
		let bricks = (0..<filledPlaces).map { fill("Brick\($0)", of: "Wall\($0)", ["@Instantiated let paint\($0 % openTypes): any Paint\($0 % openTypes)"]) }
		return [
			module("Houses", (0..<filledPlaces).map { placeProtocol("Wall\($0)") } + [house]),
			module("Streets", (0..<openTypes).map { placeProtocol("Paint\($0)") } + bricks + [seamFixtureType(named: "Street", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let house: House"])], importing: ["Houses"]),
		]
	}

	private static func libraryWithUnrelatedTypes(_ count: Int) -> [ModuleFixture] {
		let library = [placeProtocol("Place"), seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let place: any Place"])]
			+ (0..<count).map { finalClass("Unrelated\($0)", $0 + 1 < count ? ["@Instantiated let next: Unrelated\($0 + 1)"] : []) }
		return [module("Lib", library), module("App", [fill("Fill", of: "Place", []), root("Root", ["@Instantiated let screen: Screen"])], importing: ["Lib"])]
	}

	/// `count` roots over one chain of `count` types, whose last builds `Panel` of another package.
	private static func rootsOverAChainToLibraryThatOmitsAValue(_ count: Int) -> [ModuleFixture] {
		let library = ModuleFixture(name: "Feature", packageName: "Library", swiftFileContent: [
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
		])
		let chain = (0..<count).map { index in
			finalClass("Step\(index)", [index + 1 < count ? "@Instantiated let step\(index + 1): Step\(index + 1)" : "@Instantiated let panel: Panel"])
		}
		let roots = (0..<count).map { root("Root\($0)", ["@Instantiated let step0: Step0"]) }
		return [library, module("App", chain + roots, importing: ["Feature"])]
	}

	/// `roots` roots that open `Holder`, which is forwarded a `theme` and holds a chain of `steps` types, whose last builds
	/// `calls` types of another package’s library, each of which takes a `theme` only from its own package.
	private static func rootsOverAChainThatHoldsAValueLibrariesOmit(roots: Int, steps: Int, calls: Int, above: TypesAboveHolder, providerIsReadable: Bool) -> [ModuleFixture] {
		let library = ModuleFixture(name: "Feature", packageName: "Library", swiftFileContent: (0..<calls).flatMap { index in
			[
				seamFixtureType(named: "Service\(index)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let badge\(index): Badge\(index)"]),
				"""
				@Instantiable
				public final class Badge\(index): Instantiable {
				    package init(theme: [3 of Int]?) {
				        self.theme = theme
				    }

				    @Received(onlyIfAvailable: true) let theme: [3 of Int]?
				}
				""",
			]
		})
		let chain = [finalClass("Holder", ["@Forwarded let theme: [3 of Int]", "@Instantiated let step0: Step0"])] + (0..<steps).map { index in
			finalClass("Step\(index)", index + 1 < steps ? ["@Instantiated let step\(index + 1): Step\(index + 1)"] : (0..<calls).map { "@Instantiated let service\($0): Service\($0)" })
		}
		let holderBuilder = "@Instantiated let holderBuilder: Instantiator<Holder>"
		let callersOfHolder: [String]
		let types: [String]
		switch above {
		case .roots:
			callersOfHolder = []
			types = (0..<roots).map { root("Root\($0)", [holderBuilder]) }
		case .chainWithRootAtEachStep:
			callersOfHolder = []
			types = (0..<roots).flatMap { index in
				[
					finalClass("Above\(index)", [index + 1 < roots ? "@Instantiated let above\(index + 1): Above\(index + 1)" : holderBuilder]),
					root("Root\(index)", ["@Instantiated let above\(index): Above\(index)"]),
				]
			}
		case .callersInModuleOfHolder:
			callersOfHolder = (0..<roots).map { finalClass("Caller\($0)", [holderBuilder]) }
			types = (0..<roots).map { root("Root\($0)", ["@Instantiated let caller\($0): Caller\($0)"]) }
		}
		guard !providerIsReadable else { return [library, module("App", chain + callersOfHolder + types, importing: ["Feature"])] }
		return [
			library,
			ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: (chain + callersOfHolder).map { "import Feature\n\n\($0)" }, dependencies: ["Feature"], deletesSwiftFilesAfterRunning: true),
			module("App", types, importing: ["Feature", "Base"]),
		]
	}

	/// How the roots of `rootsOverAChainThatHoldsAValueLibrariesOmit(roots:steps:calls:above:providerIsReadable:)` lead to `Holder`.
	private enum TypesAboveHolder {
		case roots
		/// Each root holds one more step of one chain, whose last step opens `Holder`.
		case chainWithRootAtEachStep
		/// Each root holds a type of `Holder`’s module that opens it.
		case callersInModuleOfHolder
	}

	/// `count` types that each hold `Service`, which takes a `theme` only from its own package. `Base`’s `Holder`, whose file can’t
	/// be read, is forwarded one. Where `othersAreRoots`, it builds the `count` types, and `count` roots open it. Otherwise one
	/// root opens it beside `count` providers of the app, each above the one `Page` that builds the types.
	private static func typesThatCallALibraryBeneathProviders(_ count: Int, othersAreRoots: Bool) -> [ModuleFixture] {
		let callers = (0..<count).map { finalClass("Caller\($0)", ["@Instantiated let service: Service"]) }
		let heldCallers = (0..<count).map { "@Instantiated let caller\($0): Caller\($0)" }
		let theme = "@Forwarded let theme: [3 of Int]"
		let holderBuilder = "@Instantiated let holderBuilder: Instantiator<Holder>"
		return [
			ModuleFixture(name: "Feature", packageName: "Library", swiftFileContent: [
				seamFixtureType(named: "Service", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let badge: Badge"]),
				"""
				@Instantiable
				public final class Badge: Instantiable {
				    package init(theme: [3 of Int]?) {
				        self.theme = theme
				    }

				    @Received(onlyIfAvailable: true) let theme: [3 of Int]?
				}
				""",
			]),
			ModuleFixture(
				name: "Base",
				packageName: "Shop",
				swiftFileContent: (othersAreRoots ? [finalClass("Holder", [theme] + heldCallers)] + callers : [finalClass("Holder", [theme, "@Instantiated let service: Service"])]).map { "import Feature\n\n\($0)" },
				dependencies: ["Feature"],
				deletesSwiftFilesAfterRunning: true,
			),
			module(
				"App",
				othersAreRoots
					? (0..<count).map { root("Root\($0)", [holderBuilder]) }
					: [root("Root", [holderBuilder] + (0..<count).map { "@Instantiated let provider\($0)Builder: Instantiator<Provider\($0)>" }), finalClass("Page", heldCallers)] + callers + (0..<count).map { finalClass("Provider\($0)", [theme, "@Instantiated let page: Page"]) },
				importing: ["Feature", "Base"],
			),
		]
	}

	private static func rootsOverAChainToPlaceWhoseFillHoldsAnOmittedValue(_ count: Int) -> [ModuleFixture] {
		let library = ModuleFixture(name: "Feature", packageName: "Library", swiftFileContent: [
			placeProtocol("Content"),
			seamFixtureType(named: "Frame", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let content: any Content"]),
			seamFixtureType(named: "Service", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let badge: Badge"]),
			"""
			@Instantiable
			public final class Badge: Instantiable {
			    package init(theme: [3 of Int]?) {
			        self.theme = theme
			    }

			    @Received(onlyIfAvailable: true) let theme: [3 of Int]?
			}
			""",
		])
		let chain = (0..<count).map { index in
			finalClass("Step\(index)", [index + 1 < count ? "@Instantiated let step\(index + 1): Step\(index + 1)" : "@Instantiated let frame: Frame"])
		}
		let roots = (0..<count).map { root("Root\($0)", ["@Instantiated let step0: Step0"]) }
		let filled = [
			fill("Sheet", of: "Content", ["@Instantiated let holderBuilder: Instantiator<Holder>"]),
			finalClass("Holder", ["@Forwarded let theme: [3 of Int]", "@Instantiated let service: Service"]),
		]
		return [library, module("App", chain + roots + filled, importing: ["Feature"])]
	}

	private static func placeProtocol(_ name: String) -> String {
		"public protocol \(name): AnyObject {}"
	}

	private static func finalClass(_ name: String, _ declarations: [String] = []) -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: declarations)
	}

	private static func root(_ name: String, _ declarations: [String]) -> String {
		seamFixtureType(named: name, isRoot: true, isFinalClass: true, declarations: declarations)
	}

	private static func fill(_ name: String, of fulfilled: String, _ declarations: [String]) -> String {
		LibraryAppType(name, .fulfilling(fulfilled), declarations).source(reversed: false, isInOneModule: false, isSendable: false)
	}

	private static func module(_ name: String, _ types: [String], importing dependencies: [String] = []) -> ModuleFixture {
		let imports = dependencies.map { "import \($0)\n" }.joined()
		return ModuleFixture(name: name, packageName: "Shop", swiftFileContent: types.map { imports.isEmpty ? $0 : "\(imports)\n\($0)" }, dependencies: dependencies)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// What `App`'s generated code holds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func appCodeCount(of modules: [ModuleFixture], compileVerification: MultiModuleCompileVerification = .skipped) async throws -> AppCodeCount {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: compileVerification, filesToDelete: &filesToDelete)
		return try AppCodeCount(of: #require(output.modules["App"]?.generatedFiles["App.swift"]))
	}

	/// The names that the generated code of `modules` writes.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func generatedNames(of modules: [ModuleFixture]) async throws -> Int {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		return output.modules.values.flatMap(\.generatedFiles.values).reduce(0) { $0 + AppCodeCount(of: $1).names }
	}

	/// The functions every file of `App` can call, by the generated file that declares them, where `roots` stand over three
	/// libraries that call one another. Compiled, so a function missing or declared twice fails the test.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func sharedFunctionsByFile(roots: [String], rootsWithoutLibrary: [String] = []) async throws -> [String: [String]] {
		let modules = LibraryLevels.librariesThatCallOneAnother.modules(levels: 3, places: 2, roots: roots, rootsWithoutLibrary: rootsWithoutLibrary)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, compileVerification: .recordingIssues, filesToDelete: &filesToDelete)
		return try #require(output.modules["App"]).generatedFiles.compactMapValues { source in
			let functions = Parser.parse(source: source).statements.compactMap { $0.item.as(FunctionDeclSyntax.self) }.filter { function in
				!function.modifiers.contains { ["private", "fileprivate"].contains($0.name.text) }
			}
			return functions.isEmpty ? nil : functions.map(\.trimmedDescription)
		}
	}

	private static func rootsBesideLibraryType(_ rootCount: Int) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["""
			@Instantiable(generateDependencyTree: true)
			public final class Shelf: Instantiable {
			    public init() {}
			}
			\((0..<rootCount).map { number in
				"""
				@Instantiable(isRoot: true)
				public final class Demo\(number): Instantiable {
				    public init(part\(number): Part\(number)) { self.part\(number) = part\(number) }
				    @Instantiated let part\(number): Part\(number)
				}
				@Instantiable
				public final class Part\(number): Instantiable {
				    public init() {}
				}
				"""
			}.joined(separator: "\n"))
			"""]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContent: ["""
			import Kit

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(shelf: Shelf) { self.shelf = shelf }
			    @Instantiated let shelf: Shelf
			}
			"""], dependencies: ["Kit"]),
		]
	}

	/// The elements each counted step of `generate` counts over `modules`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func countedWork(of modules: [ModuleFixture], integration: MultiModuleIntegration = .moduleInfo) async throws -> [GenerationWork.Step: Int] {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
		}
		return work.recorded.reduce(into: [:]) { $0[$1.step] = $1.elementCount }
	}
}

/// What `generate_addsAsMuchForMoreForwardedValues_whateverThePlacesOfTheTypesPanelOpens` doubles.
enum SeamTypeDoubled: CaseIterable {
	case types
	case values
	case places
}

/// What a file of generated code holds: the names it writes, its functions, and the parameters no function body reads.
private struct AppCodeCount {
	init(of source: String) {
		let file = Parser.parse(source: source)
		names = file.tokens(viewMode: .sourceAccurate).reduce(into: 0) { count, token in
			if case .identifier = token.tokenKind {
				count += 1
			}
		}
		let functions = FunctionFinder(viewMode: .sourceAccurate).functions(in: file)
		self.functions = functions.count
		unreadParameters = functions.flatMap { function in
			let read = Set(function.body?.tokens(viewMode: .sourceAccurate).map(\.text) ?? [])
			return function.signature.parameterClause.parameters.map { ($0.secondName ?? $0.firstName).text }
				.filter { $0 != "_" && !read.contains($0) }
				.map { "\(function.name.text)(\($0):)" }
		}
	}

	let names: Int
	let functions: Int
	let unreadParameters: [String]

	private final class FunctionFinder: SyntaxVisitor {
		func functions(in file: SourceFileSyntax) -> [FunctionDeclSyntax] {
			walk(file)
			return found
		}

		override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
			found.append(node)
			return .visitChildren
		}

		private var found = [FunctionDeclSyntax]()
	}
}

extension Int {
	/// Whether the count is at most `factor` times `smaller`, with a tenth more allowed: enough for the lines a file writes
	/// once, and not for a factor more on each level.
	fileprivate func isAtMost(_ factor: Int, times smaller: Int) -> Bool {
		self * 10 <= smaller * factor * 11
	}
}
