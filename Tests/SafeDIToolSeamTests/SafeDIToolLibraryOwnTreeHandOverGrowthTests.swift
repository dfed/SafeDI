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

/// How what a library hands to the types an app fills its places with grows: a middle library passes on what the libraries
/// beneath it hand, and a library with many places hands each the values bound before it, so both could be written once for
/// each pair of a place and a value.
struct SafeDIToolLibraryOwnTreeHandOverGrowthTests: ~Copyable {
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

	/// Only the length of the nested type names a middle library writes may grow with the square of the libraries beneath it,
	/// so its functions and the values it names are counted, not its bytes. It names none today, and one for each value of
	/// the libraries beneath once it hands on what they hand it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesFunctionsAndValuesInProportionToTheChain_whenEachMiddleLibraryOpensTheOneBeneathIt() async throws {
		var functions = [Int]()
		var values = [Int]()
		for length in Self.lengths {
			let code = try await output(ofLastOf: Self.chainOfMiddleLibraries(length)).code
			functions.append(code.matches(of: /\b(?:func|init)\b/).count)
			values.append(code.matches(of: /\bvalue\d+\b/).count)
		}
		#expect(functions.allSatisfy { $0 > 0 })
		#expect(Self.growsNoFasterThanTheChain(functions))
		#expect(Self.growsNoFasterThanTheChain(values))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesModuleInfoInProportionToTheChain_whenEachMiddleLibraryOpensTheOneBeneathIt() async throws {
		var bytes = [Int]()
		for length in Self.lengths {
			try await bytes.append(output(ofLastOf: Self.chainOfMiddleLibraries(length)).moduleInfoBytes)
		}
		let growsNoFasterThanTheChain = Self.growsNoFasterThanTheChain(bytes)
		withKnownIssue("A library’s `.safedi` spells the way to each place through every library beneath, until a place names the member of its level (left to the release after 2.4.7).") {
			#expect(growsNoFasterThanTheChain)
		}
		// Measured: 2,650, 4,175 and 7,730 bytes.
		#expect(bytes[2] <= 8_000)
	}

	/// The work of the last middle library is what a chain takes beyond the chain one library shorter.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheChain_whenEachMiddleLibraryOpensTheOneBeneathIt() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for length in Self.lengths {
			let whole = try await countedWork(of: Self.chainOfMiddleLibraries(length))
			let beneath = try await countedWork(of: Self.chainOfMiddleLibraries(length - 1))
			work.append(whole.merging(beneath, uniquingKeysWith: -))
		}
		#expect(work.allSatisfy { $0[.bindingTypeBodies, default: 0] > 0 })
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in
			!Self.growsNoFasterThanTheChain(work.map { $0[step, default: 0] })
		}
		#expect(stepsThatGrowFaster.filter { $0 != .bindingTypeBodies && $0 != .comparingLevelsAskedFor } == [])
		// Seven of them read the order that the library’s values are listed in.
		#expect(work.map { $0[.bindingTypeBodies, default: 0] } == [94, 170, 418])
		withKnownIssue("The type of each level spells the types of all the levels it holds, until a place names the member of its level (left to the release after 2.4.7).") {
			#expect(!stepsThatGrowFaster.contains(.bindingTypeBodies))
			#expect(!stepsThatGrowFaster.contains(.comparingLevelsAskedFor))
		}
	}

	/// The library asks its caller for the place `Piston` leaves open, however long the chain that leads to it is.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheChain_whenItLeadsToFillThatLeavesPlaceOpen() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for length in Self.lengths {
			try await work.append(countedWork(of: Self.libraryWhoseFillLeavesPlaceOpen((0..<length).map { type in
				Self.type("Page\(type)", ["@Instantiated let next: \(type == length - 1 ? "Car" : "Page\(type + 1)")"])
			} + [Self.type("Garage", isLibraryType: true, ["@Instantiated let page0Builder: Instantiator<Page0>"])])))
		}
		#expect(work.allSatisfy { $0[.answeringReadsFromAbove, default: 0] > 0 })
		#expect(GenerationWork.Step.allCases.filter { step in !Self.growsNoFasterThanTheChain(work.map { $0[step, default: 0] }) } == [])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheLibraryTypes_whenEachLeadsToFillThatLeavesPlaceOpen() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for libraryTypes in Self.lengths {
			try await work.append(countedWork(of: Self.libraryWhoseFillLeavesPlaceOpen((0..<libraryTypes).flatMap { type in
				[
					Self.type("Page\(type)", ["@Instantiated let car: Car"]),
					Self.type("Garage\(type)", isLibraryType: true, ["@Instantiated let page\(type)Builder: Instantiator<Page\(type)>"]),
				]
			})))
		}
		#expect(work.allSatisfy { $0[.answeringReadsFromAbove, default: 0] > 0 })
		#expect(GenerationWork.Step.allCases.filter { step in !Self.growsNoFasterThanTheChain(work.map { $0[step, default: 0] }) } == [])
	}

	/// `Garage` binds a builder for each call, and the library hands the place beneath each call every builder bound before it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheCalls_whenEachLeadsToFillThatLeavesPlaceOpen() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for calls in Self.lengths {
			try await work.append(countedWork(of: Self.libraryOfCalls(calls)))
		}
		#expect(work.allSatisfy { $0[.answeringReadsFromAbove, default: 0] > 0 })
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in
			!Self.growsNoFasterThanTheChain(work.map { $0[step, default: 0] })
		}
		// `Garage` hands each of its places every value bound before it, one by one and in order, as its `.safedi` lists them,
		// until a place stores its position among its type’s declarations (left to the release after 2.4.7). So these two grow with the pairs of
		// calls, and are held to the exact counts. On the way through each call the walk holds the form of every label `Garage`
		// declares, so that step is 22 times the calls squared and 56 for each call.
		// Too few labels for the forms that are kept: `generate_keepsAsManyFormsForEachFurtherCall_whenTheLabelsFillABlock` asks for them.
		#expect(Set(stepsThatGrowFaster).subtracting([.keepingFormsOfSeamWays]) == [.answeringReadsFromAbove, .orderingRowsOfTypeBodies, .comparingFormsOfSeamWays])
		#expect(work.map { $0[.comparingFormsOfSeamWays, default: 0] } == Self.lengths.map { 22 * $0 * $0 + 56 * $0 })
		#expect(work.map { $0[.answeringReadsFromAbove, default: 0] } == [27, 61, 177])
		#expect(work.map { $0[.orderingRowsOfTypeBodies, default: 0] } == [34, 72, 196])
	}

	/// A route copies the forms of 32 labels at once (`SeamSiteWays.FormsByLabel`). So what each call of `Garage`, or each list of
	/// `Home`, adds grows until the library type declares 32 labels, and no more from there.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_keepsAsManyFormsForEachFurtherCall_whenTheLabelsFillABlock(callsShareOneFiller: Bool) async throws {
		var counts = [Int]()
		for calls in [32, 64, 96] {
			let modules = callsShareOneFiller ? Self.libraryThatFillsPlaces(ofLists: calls, sharingLabel: true) : Self.libraryOfCalls(calls)
			try await counts.append(countedWork(of: modules)[.keepingFormsOfSeamWays, default: 0])
		}
		#expect(counts[0] > 0)
		#expect(counts[2] - counts[1] <= counts[1] - counts[0], "\(counts)")
	}

	/// `Row` fills the place of each of the lists, so its level in `Home`’s tree has a member for each. Where the places share a
	/// label, the members are told apart by type.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksNoMoreButToNameMembers_forPlacesOfOneLabelThanOfLabelsApart() async throws {
		var furtherFormsKept = [Int]()
		for lists in Self.lengths {
			let work = try await countedWork(of: Self.libraryThatFillsPlaces(ofLists: lists, sharingLabel: true))
			let workOfLabelsApart = try await countedWork(of: Self.libraryThatFillsPlaces(ofLists: lists, sharingLabel: false))
			#expect(work[.findingMembersOfFillersLevels, default: 0] >= lists)
			// Only a member that shares its name is named apart. A place takes one name to try for each but the first and one more
			// for the second, and the second of the places of the titles one more, each time the level’s members are named: twice.
			#expect(work[.namingMembersOfLevels, default: 0] - workOfLabelsApart[.namingMembersOfLevels, default: 0] == 2 * lists + 2)
			// Places of one label are ways that have to be told apart, so their forms are hashed, but fewer than are compared.
			let mayDoMore: Set<GenerationWork.Step> = [.namingMembersOfLevels, .hashingFormsOfSeamWays, .keepingFormsOfSeamWays, .comparingDeclarationsOfPresentingCalls]
			// Which declarations two places of one label add is told by the type, looked up once for each: two for each list.
			// With either kind of label, two looks for each list tell which declarations a place passed up by several calls lacks.
			#expect(work[.comparingDeclarationsOfPresentingCalls, default: 0] == 4 * lists + 2)
			#expect(workOfLabelsApart[.comparingDeclarationsOfPresentingCalls, default: 0] == 2 * lists + 4)
			#expect(GenerationWork.Step.allCases.filter { !mayDoMore.contains($0) && work[$0, default: 0] > workOfLabelsApart[$0, default: 0] } == [])
			#expect(work[.hashingFormsOfSeamWays, default: 0] < work[.comparingFormsOfSeamWays, default: 0])
			furtherFormsKept.append(work[.keepingFormsOfSeamWays, default: 0] - workOfLabelsApart[.keepingFormsOfSeamWays, default: 0])
		}
		// The forms told apart are kept for each of these ways too, as many more for each further list once the labels fill a block:
		// `generate_keepsAsManyFurtherFormsForEachFurtherList_whenPlacesOfOneLabelFillABlock`.
		#expect(furtherFormsKept == [0, 0, 68])
	}

	/// Places of one label are ways that have to be told apart, so more forms are kept for them than for places of labels apart.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_keepsAsManyFurtherFormsForEachFurtherList_whenPlacesOfOneLabelFillABlock() async throws {
		var furtherFormsKept = [Int]()
		for lists in [32, 64, 96] {
			let work = try await countedWork(of: Self.libraryThatFillsPlaces(ofLists: lists, sharingLabel: true))
			let workOfLabelsApart = try await countedWork(of: Self.libraryThatFillsPlaces(ofLists: lists, sharingLabel: false))
			furtherFormsKept.append(work[.keepingFormsOfSeamWays, default: 0] - workOfLabelsApart[.keepingFormsOfSeamWays, default: 0])
		}
		#expect(furtherFormsKept == [8, 200, 392])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToThePairsOfPlaces_whenOneLibraryTypeFillsPlacesOfOneLabel() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for lists in Self.lengths {
			try await work.append(countedWork(of: Self.libraryThatFillsPlaces(ofLists: lists, sharingLabel: true)))
		}
		#expect(work.allSatisfy { $0[.findingMembersOfFillersLevels, default: 0] > 0 && $0[.namingMembersOfLevels, default: 0] > 0 })
		// `Home` hands each list the lists bound before it, so the steps that list what a place is handed grow with the pairs of
		// lists, as they do with the calls above, and are held to the exact counts. So does the form of every label `Home`
		// declares, which the walk of the ways to the places holds on the way to each list. What a caller can’t read on the way to
		// the lists is told once for each level, so that step grows with the lists.
		// Too few labels for the forms that are kept: `generate_keepsAsManyFormsForEachFurtherCall_whenTheLabelsFillABlock` asks for them.
		#expect(Set(GenerationWork.Step.allCases.filter { step in !Self.growsNoFasterThanTheChain(work.map { $0[step, default: 0] }) }).subtracting([.keepingFormsOfSeamWays]) == [.comparingFormsOfSeamWays, .hashingFormsOfSeamWays, .answeringReadsFromAbove, .orderingRowsOfTypeBodies])
		#expect(work.map { $0[.hashingFormsOfSeamWays, default: 0] } == [0, 0, 30])
		#expect(work.map { $0[.presentingPassedUpPlaces, default: 0] } == [76, 156, 316])
		#expect(work.map { $0[.comparingFormsOfSeamWays, default: 0] } == [374, 1_206, 4_214])
		#expect(work.map { $0[.answeringReadsFromAbove, default: 0] } == [41, 91, 239])
		#expect(work.map { $0[.orderingRowsOfTypeBodies, default: 0] } == [47, 101, 257])
		#expect(work.map { $0[.makingDeclarationsPlacesLack, default: 0] } == [58, 98, 178])
	}

	/// Each place of `Row` that `Home`’s module fills gives `Row`’s level in `Home`’s tree one member at the place of the list.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToThePairsOfFillersOwnPlaces_whenEachIsFilledByTypeThatLeavesItsOwnOpen() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for titles in Self.lengths {
			try await work.append(countedWork(of: Self.libraryThatFillsPlaces(ofLists: 2, sharingLabel: true, titles: titles)))
		}
		#expect(work.allSatisfy { $0[.findingMembersOfFillersLevels, default: 0] > 0 && $0[.namingMembersOfLevels, default: 0] > 0 })
		#expect(work.map { $0[.findingMembersOfFillersLevels, default: 0] } == [10, 18, 34])
		#expect(work.map { $0[.namingMembersOfLevels, default: 0] } == [32, 56, 104])
		// Each place is handed the values of the places before it, and says of each value that is out of its reach that it is, so
		// these grow with the pairs of the places of `Row`, and are held to the exact counts. The order that a library type’s values
		// are listed in is read once for its bodies too, a step for each declaration and each of its children, which adds as much for
		// each further place. So does asking of each call of a level whether the level gives a value.
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in !Self.growsNoFasterThanTheChain(work.map { $0[step, default: 0] }) }
		#expect(Dictionary(uniqueKeysWithValues: stepsThatGrowFaster.map { step in (step, work.map { $0[step, default: 0] }) }) == [
			.readingInnerRoutes: [54, 202, 786],
			.comparingFormsOfSeamWays: [540, 1_484, 4_716],
			// Kept once per way, until a place’s fields are read per declaring type, in a small release after 2.4.7.
			.keepingFormsOfSeamWays: [148, 404, 1_300],
			.holdingWorldFacts: [2_698, 4_538, 8_794],
			.bindingTypeBodies: [236, 460, 1_100],
			.comparingLibraryLevels: [32, 74, 206],
			.answeringReadsFromAbove: [55, 113, 277],
			.orderingRowsOfTypeBodies: [59, 117, 281],
			.hashingWorldValues: [622, 1_382, 3_862],
			.listingLabelsOutOfReach: [24, 76, 276],
			.makingDeclarationsPlacesLack: [116, 304, 968],
			.joiningFieldsOfACase: [50, 180, 680],
			.listingFieldsOfEveryWay: [200, 720, 2_720],
		])
	}

	/// `Garage` can’t ask for the `package` places beneath its engine, so it lists them, is shaped again without them and keeps
	/// the initializer of SafeDI 2.4.6. The places of its lamp, which it asks for, are looked at for the list too.
	@Test(arguments: ["public", "package"])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToThePlaces_whenInitializerIsKeptBesideNewlyAskedOnes(access: String) async throws {
		var work = [[GenerationWork.Step: Int]]()
		for places in Self.lengths {
			try await work.append(countedWork(of: Self.libraryThatAsksForPlaces(places, access: access)))
		}
		#expect(work.map { $0[.listingPlacesLeftNil, default: 0] } == (access == "package" ? [16, 32, 64] : [0, 0, 0]))
		// `Garage` hands each place every value bound before it, so these five grow with the pairs of places, whether or not the
		// initializer asks for them, and are held to the exact counts. Reading the order of `Garage`’s values for its bodies adds as
		// much for each further place that the initializer asks for.
		#expect(GenerationWork.Step.allCases.filter { step in !Self.growsNoFasterThanTheChain(work.map { $0[step, default: 0] }) } == [.makingDeclarationsPlacesLack, .keepingHiddenValuesOfPlaces, .bindingTypeBodies, .answeringReadsFromAbove, .orderingRowsOfTypeBodies, .listingLabelsOfPresentedWays])
		#expect(work.map { $0[.listingLabelsOfPresentedWays, default: 0] } == [24, 112, 480])
		#expect(work.map { $0[.keepingHiddenValuesOfPlaces, default: 0] } == [88, 240, 736])
		#expect(work.map { $0[.bindingTypeBodies, default: 0] } == (access == "package" ? [236, 436, 1_028] : [156, 272, 600]))
		#expect(work.map { $0[.answeringReadsFromAbove, default: 0] } == (access == "package" ? [168, 392, 1_032] : [62, 154, 434]))
		#expect(work.map { $0[.orderingRowsOfTypeBodies, default: 0] } == (access == "package" ? [40, 104, 328] : [60, 144, 408]))
		#expect(work.map { $0[.makingDeclarationsPlacesLack, default: 0] } == [88, 296, 1_096])
	}

	/// The library’s own code and `.safedi` hold no name that grows with the places.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesNoMoreForPlacesOfOneLabel_thanForPlacesOfLabelsApart() async throws {
		for lists in Self.lengths {
			let output = try await output(ofLastOf: Self.libraryThatFillsPlaces(ofLists: lists, sharingLabel: true))
			let outputOfLabelsApart = try await self.output(ofLastOf: Self.libraryThatFillsPlaces(ofLists: lists, sharingLabel: false))
			#expect(output.code.utf8.count <= outputOfLabelsApart.code.utf8.count)
			#expect(output.moduleInfoBytes <= outputOfLabelsApart.moduleInfoBytes)
		}
	}

	/// A library names each value as often with 32 places beneath its values as with 8.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesNoValueOncePerPlace_whenManyPlacesStandBeneathManyValues() async throws {
		var names = [[Int]]()
		for places in [8, 32] {
			var namesOfPlaces = [Int]()
			for values in [16, 32] {
				let code = try await output(ofLastOf: [Self.library(values: values, places: places)]).code
				namesOfPlaces.append(code.matches(of: /\bvalue\d+\b/).count)
			}
			names.append(namesOfPlaces)
		}
		#expect(names.joined().allSatisfy { $0 > 0 })
		#expect(Self.addsNoMoreForTheSameValues(names))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_listsNoValueOncePerPlaceInModuleInfo_whenManyPlacesStandBeneathManyValues() async throws {
		var bytes = [[Int]]()
		for places in [8, 32] {
			var bytesOfPlaces = [Int]()
			for values in [16, 32] {
				try await bytesOfPlaces.append(output(ofLastOf: [Self.library(values: values, places: places)]).moduleInfoBytes)
			}
			bytes.append(bytesOfPlaces)
		}
		let addsNoMoreForTheSameValues = Self.addsNoMoreForTheSameValues(bytes)
		withKnownIssue("A library’s `.safedi` lists the values bound before a place at each place, until a place stores its position among its type’s declarations (left to the release after 2.4.7).") {
			#expect(addsNoMoreForTheSameValues)
		}
		// Measured: 6,592 and 9,427 bytes with 8 places, 21,052 and 25,194 with 32.
		#expect(bytes[1][1] <= 28_000)
	}

	/// Each type of the chain lists the places beneath the next one, so the lists name each place once for each type above it.
	/// The way to a place is written once, however many lists name it: written in each, it grew with the cube of the chain.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheWayToEachPlaceOnceInModuleInfo_whenEveryTypeOfAChainHasAPlace() async throws {
		var bytes = [Int]()
		for length in [8, 16, 32] {
			try await bytes.append(output(ofLastOf: [Self.chainOfTypesWithPlaces(length)]).moduleInfoBytes)
		}
		// At most four times as much over the second doubling as over the first.
		#expect((bytes[2] - bytes[1]) <= (bytes[1] - bytes[0]) * 4)
		// Measured: 4,170, 9,423 and 25,875 bytes.
		#expect(bytes[2] <= 28_500)
	}

	// MARK: Shapes

	private static let lengths = [4, 8, 16]

	/// A library whose `Screen` builds `values` values and then `places` cards, each with a place for a `Detail`.
	private static func library(values: Int, places: Int) -> ModuleFixture {
		let valueTypes = (0..<values).map { type("Value\($0)") }
		let cards = (0..<places).map { type("Card\($0)", [#"@Instantiated(fulfilledByType: "Detail0") let detail: any Detail"#]) }
		let screen = type(
			"Screen",
			isLibraryType: true,
			(0..<values).map { "@Instantiated let value\($0): Value\($0)" } + (0..<places).map { "@Instantiated let card\($0): Card\($0)" },
		)
		return ModuleFixture(name: "Screens", packageName: "Shop", swiftFileContent: ["public protocol Detail: AnyObject {}"] + valueTypes + cards + [screen])
	}

	/// A library whose `Screen` builds the first of `length` types, each of which has a place and then builds the next one.
	private static func chainOfTypesWithPlaces(_ length: Int) -> ModuleFixture {
		let steps = (0..<length).map { index in
			type("Step\(index)", ["@Instantiated let detail: any Detail"] + (index < length - 1 ? ["@Instantiated let next: Instantiator<Step\(index + 1)>"] : []))
		}
		let screen = type("Screen", isLibraryType: true, ["@Instantiated let first: Step0"])
		return ModuleFixture(name: "Screens", packageName: "Shop", swiftFileContent: ["public protocol Detail: AnyObject {}"] + steps + [screen])
	}

	/// `library(values:places:)` beneath `length` middle libraries. Each builds the library type beneath it and fills that
	/// one’s place with a type that has a place of its own.
	private static func chainOfMiddleLibraries(_ length: Int) -> [ModuleFixture] {
		var modules = [library(values: 8, places: 1)]
		for index in 0..<length {
			let imports = modules.map { "import \($0.name)" }.joined(separator: "\n") + "\n\n"
			let detail = type("Detail\(index)", conformances: ", \(index == 0 ? "Detail" : "Section\(index - 1)")", [#"@Instantiated(fulfilledByType: "Detail\#(index + 1)") let next: any Section\#(index)"#])
			let outer = type("Outer\(index)", isLibraryType: true, ["@Instantiated let opened: \(index == 0 ? "Screen" : "Outer\(index - 1)")"])
			modules.append(ModuleFixture(
				name: "Middle\(index)",
				packageName: "Shop",
				swiftFileContent: ["public protocol Section\(index): AnyObject {}", imports + detail, imports + outer],
				dependencies: modules.map(\.name),
			))
		}
		return modules
	}

	/// `types` in a module that fills the place of a library’s `Motor`, which fills the place of `Car`, with `Piston`, which
	/// leaves a place open itself.
	private static func libraryWhoseFillLeavesPlaceOpen(_ types: [String]) -> [ModuleFixture] {
		let imports = "import Cars\nimport Motors\n\n"
		return [
			ModuleFixture(name: "Cars", packageName: "Shop", swiftFileContent: [
				"public protocol Drive: AnyObject {}",
				type("Car", isLibraryType: true, [#"@Instantiated(fulfilledByType: "Motor") let drive: any Drive"#]),
			]),
			ModuleFixture(name: "Motors", packageName: "Shop", swiftFileContent: [
				"public protocol Engine: AnyObject {}",
				"import Cars\n\n" + type("Motor", isLibraryType: true, conformances: ", Drive", [#"@Instantiated(fulfilledByType: "Piston") let engine: any Engine"#]),
			], dependencies: ["Cars"]),
			ModuleFixture(name: "Garages", packageName: "Shop", swiftFileContent: [
				"public protocol Spark: AnyObject {}",
				imports + type("Piston", isLibraryType: true, conformances: ", Engine", [#"@Instantiated(fulfilledByType: "Plug", onlyIfAvailable: true) let spark: (any Spark)?"#]),
			] + types.map { imports + $0 }, dependencies: ["Cars", "Motors"]),
		]
	}

	/// `Garage`, which opens `calls` pages, each of which leads to the fill that leaves a place open.
	private static func libraryOfCalls(_ calls: Int) -> [ModuleFixture] {
		libraryWhoseFillLeavesPlaceOpen((0..<calls).map { page in
			type("Page\(page)", ["@Instantiated let car: Car"])
		} + [type("Garage", isLibraryType: true, (0..<calls).map { "@Instantiated let page\($0)Builder: Instantiator<Page\($0)>" })])
	}

	/// `Home`, which builds `lists` library types whose places `Row` fills, each under the label `row` or under one of its own.
	/// `Row` has a place that is left open and `titles` that `Home`’s module fills, each with a type that leaves its own open.
	private static func libraryThatFillsPlaces(ofLists lists: Int, sharingLabel: Bool, titles: Int = 1) -> [ModuleFixture] {
		let indices = 10..<(10 + lists)
		return [
			ModuleFixture(name: "Lists", packageName: "Shop", swiftFileContent: indices.flatMap { list in
				[
					"public protocol Item\(list): AnyObject {}",
					type("List\(list)", isLibraryType: true, [#"@Instantiated(fulfilledByType: "Row") let row\#(sharingLabel ? "" : "\(list)"): any Item\#(list)"#]),
				]
			}),
			ModuleFixture(name: "Rows", packageName: "Shop", swiftFileContent: [
				"public protocol Badge: AnyObject {}",
			] + (0..<titles).map { "public protocol Title\($0): AnyObject {}" } + [
				"import Lists\n\n" + type("Row", isLibraryType: true, conformances: indices.map { ", Item\($0)" }.joined(), [
					#"@Instantiated(fulfilledByType: "Star") let badge: any Badge"#,
				] + (0..<titles).map { #"@Instantiated(fulfilledByType: "Text\#($0)") let title\#($0): any Title\#($0)"# }),
			], dependencies: ["Lists"]),
			ModuleFixture(name: "Homes", packageName: "Shop", swiftFileContent: (0..<titles).map { title in
				"import Rows\n\n" + type("Text\(title)", conformances: ", Title\(title)", [#"@Instantiated(fulfilledByType: "Star") let badge: any Badge"#])
			} + [
				"import Lists\n\n" + type("Home", isLibraryType: true, indices.map { "@Instantiated let list\($0): List\($0)" }),
			], dependencies: ["Lists", "Rows"]),
		]
	}

	/// `Garage`, whose car’s engine leaves `places` open, each `access`, and whose lamp leaves as many `public` ones open.
	private static func libraryThatAsksForPlaces(_ places: Int, access: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Cars", packageName: "Shop", swiftFileContent: [
				"public protocol Drive: AnyObject {}",
				type("Car", isLibraryType: true, [#"@Instantiated(fulfilledByType: "Motor") let drive: any Drive"#]),
			]),
			ModuleFixture(name: "Motors", packageName: "Shop", swiftFileContent: [
				"public protocol Engine: AnyObject {}",
				"import Cars\n\n" + type("Motor", isLibraryType: true, conformances: ", Drive", [#"@Instantiated(fulfilledByType: "Piston") let engine: any Engine"#]),
			], dependencies: ["Cars"]),
			ModuleFixture(name: "Garages", packageName: "Shop", swiftFileContent: (0..<places).flatMap { place in
				["\(access) protocol Spark\(place): AnyObject {}", "public protocol Bulb\(place): AnyObject {}"]
			} + [
				"import Cars\nimport Motors\n\n" + type("Piston", isLibraryType: true, conformances: ", Engine", (0..<places).map { #"@Instantiated(fulfilledByType: "Plug\#($0)", onlyIfAvailable: true) let spark\#($0): (any Spark\#($0))?"# })
					.replacingOccurrences(of: "public", with: access),
				type("Lamp", isLibraryType: true, (0..<places).map { #"@Instantiated(fulfilledByType: "Glass\#($0)", onlyIfAvailable: true) let bulb\#($0): (any Bulb\#($0))?"# }),
				"import Cars\nimport Motors\n\n" + type("Garage", isLibraryType: true, ["@Instantiated let car: Car", "@Instantiated let lamp: Lamp"]),
			], dependencies: ["Cars", "Motors"]),
		]
	}

	private static func type(_ name: String, isLibraryType: Bool = false, conformances: String = "", _ declarations: [String] = []) -> String {
		seamFixtureType(named: name, isSeam: isLibraryType, isFinalClass: true, declarations: declarations, conformances: conformances)
	}

	// MARK: Growth

	/// Whether a count at 4, 8 and 16 libraries grows by at most twice as much over the second doubling as over the first,
	/// with a tenth more allowed. Increases are compared, not ratios, since a linear count can start with an offset.
	private static func growsNoFasterThanTheChain(_ counts: [Int]) -> Bool {
		(counts[2] - counts[1]) * 10 <= (counts[1] - counts[0]) * 2 * 11
	}

	/// Whether 16 more values add as much to a library with 32 places as to one with 8, with a tenth more allowed.
	private static func addsNoMoreForTheSameValues(_ counts: [[Int]]) -> Bool {
		(counts[1][1] - counts[1][0]) * 10 <= (counts[0][1] - counts[0][0]) * 11
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The generated code of the last of `modules` without its comments, and the bytes of its `.safedi`, whose view of the
	/// modules beneath refers to their files instead of copying them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func output(ofLastOf modules: [ModuleFixture]) async throws -> (code: String, moduleInfoBytes: Int) {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, viewsReferToModules: true, filesToDelete: &filesToDelete)
		let module = try #require(modules.last.flatMap { output.modules[$0.name] })
		let moduleInfoPath = try #require(module.moduleInfoOutputPath)
		let moduleInfo = try #require(FileManager.default.contents(atPath: moduleInfoPath))
		let code = module.generatedFiles.values
			.flatMap { $0.split(separator: "\n") }
			.filter { !$0.drop { $0 == " " || $0 == "\t" }.hasPrefix("//") }
			.joined(separator: "\n")
		return try (code, Self.byteCount(of: moduleInfo, leavingOut: Data(TestTemporaryDirectory.root.path.utf8)) - Self.byteCountOfChecksums(in: moduleInfo))
	}

	/// How long `data` is without the places where `path` stands in it. A `.safedi` spells the path of each source file, so
	/// that its size would otherwise depend on where the tests keep their files.
	private static func byteCount(of data: Data, leavingOut path: Data) -> Int {
		var count = data.count
		var searched = data.startIndex..<data.endIndex
		while let found = data.range(of: path, in: searched) {
			count -= found.count
			searched = found.upperBound..<data.endIndex
		}
		return count
	}

	/// How many bytes the checksums of the `.safedi` that `data` holds take, its own and one for each module it refers to. A
	/// checksum takes a byte for every seven bits up to its highest one. It covers the paths of the source files too, so its
	/// length changes with the folder of each test, and two equal libraries would otherwise differ by a few bytes.
	private static func byteCountOfChecksums(in data: Data) throws -> Int {
		let moduleInfo = try ModuleInfoFile.reading(moduleInfoData: data, readingView: true)
		let checksums = try [#require(moduleInfo.ownEntryChecksum)] + moduleInfo.view.references.map(\.checksum)
		return checksums.reduce(0) { $0 + max(1, (UInt64.bitWidth - $1.leadingZeroBitCount + 6) / 7) }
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
}
