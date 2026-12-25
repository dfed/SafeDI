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
		#expect(Self.growsNoFasterThanTheChain(bytes))
	}

	/// What the fills around a call hide is hidden from each place the call passes up, so the file could name every hidden
	/// value once for each place.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesModuleInfoInProportionToThePlaces_whenFillsAroundCallHideAsManyValuesAsItPassesUpPlaces() async throws {
		var bytes = [Int]()
		for count in [16, 32, 64] {
			try await bytes.append(output(ofLastOf: Self.libraryHidingValuesFromPassedUpPlaces(count)).moduleInfoBytes)
		}
		#expect(Self.growsNoFasterThanTheChain(bytes))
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
		#expect(stepsThatGrowFaster.filter { $0 != .readingLevelsRecords && $0 != .bindingTypeBodies } == [])
		// Each library’s file repeats the levels of those beneath it, and a run reads every file beneath: the square of the chain.
		let reading = work.map { $0[.readingLevelsRecords, default: 0] }
		#expect((reading[2] - reading[1]) * 10 <= (reading[1] - reading[0]) * 4 * 11)
		withKnownIssue("The type of each level spells the types of all the levels it holds.") {
			#expect(!stepsThatGrowFaster.contains(.bindingTypeBodies))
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
			try await work.append(countedWork(of: Self.libraryWhoseFillLeavesPlaceOpen((0..<calls).map { type in
				Self.type("Page\(type)", ["@Instantiated let car: Car"])
			} + [Self.type("Garage", isLibraryType: true, (0..<calls).map { "@Instantiated let page\($0)Builder: Instantiator<Page\($0)>" })])))
		}
		#expect(work.allSatisfy { $0[.answeringReadsFromAbove, default: 0] > 0 })
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in
			!Self.growsNoFasterThanTheChain(work.map { $0[step, default: 0] })
		}
		// `Garage` hands each of its places every value bound before it, one by one and in order, as its `.safedi` lists them,
		// until a place stores its position among its type’s declarations (piece 3’s head 4). So these two grow with the pairs of
		// calls, and are held to the exact counts. On the way through each call the walk holds the form of every label `Garage`
		// declares, so that step is 22 times the calls squared and 56 for each call. The place
		// beneath each call also says of every builder bound on the way to the call that a caller can’t read it.
		#expect(Set(stepsThatGrowFaster) == [.answeringReadsFromAbove, .orderingRowsOfTypeBodies, .comparingFormsOfSeamWays, .presentingPassedUpPlaces, .readingLevelsRecords])
		#expect(work.map { $0[.comparingFormsOfSeamWays, default: 0] } == Self.lengths.map { 22 * $0 * $0 + 56 * $0 })
		#expect(work.map { $0[.answeringReadsFromAbove, default: 0] } == [27, 61, 177])
		#expect(work.map { $0[.orderingRowsOfTypeBodies, default: 0] } == [34, 72, 196])
		// The record holds with each call the builders bound after it, so reading it takes as many looks.
		#expect(work.map { $0[.readingLevelsRecords, default: 0] } == [155, 279, 719])
	}

	/// `Row` fills the place of each of the lists, so its level in `Home`’s tree has a member for each. Where the places share a
	/// label, the members are told apart by type.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksNoMoreForPlacesOfOneLabel_thanForPlacesOfLabelsApart() async throws {
		for lists in Self.lengths {
			let work = try await countedWork(of: Self.libraryThatFillsPlaces(ofLists: lists, sharingLabel: true))
			let workOfLabelsApart = try await countedWork(of: Self.libraryThatFillsPlaces(ofLists: lists, sharingLabel: false))
			#expect(work[.findingMembersOfFillersLevels, default: 0] >= lists)
			// Only a member that shares its label is named apart: with one name tried for each but the first, and one more for the
			// second, in both families of the level.
			#expect(work[.namingMembersOfLevels, default: 0] - workOfLabelsApart[.namingMembersOfLevels, default: 0] == 2 * lists + 2)
			#expect(GenerationWork.Step.allCases.filter { $0 != .namingMembersOfLevels && work[$0, default: 0] > workOfLabelsApart[$0, default: 0] } == [])
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsMembersInProportionToThePlaces_whenOneLibraryTypeFillsPlacesOfOneLabel() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for lists in Self.lengths {
			try await work.append(countedWork(of: Self.libraryThatFillsPlaces(ofLists: lists, sharingLabel: true)))
		}
		#expect(work.allSatisfy { $0[.findingMembersOfFillersLevels, default: 0] > 0 && $0[.namingMembersOfLevels, default: 0] > 0 })
		// `Home` hands each list the lists bound before it, so the steps that list what a place is handed grow with the pairs of
		// lists, as they do with the calls above, and are held to the exact counts. So does the form of every label `Home`
		// declares, which the walk of the ways to the places holds on the way to each list, and each place says of every list
		// bound on the way to it that a caller can’t read it, as the record does.
		#expect(Set(GenerationWork.Step.allCases.filter { step in !Self.growsNoFasterThanTheChain(work.map { $0[step, default: 0] }) }) == [.comparingFormsOfSeamWays, .presentingPassedUpPlaces, .answeringReadsFromAbove, .orderingRowsOfTypeBodies, .readingLevelsRecords])
		#expect(work.map { $0[.presentingPassedUpPlaces, default: 0] } == [48, 160, 576])
		#expect(work.map { $0[.comparingFormsOfSeamWays, default: 0] } == [418, 1_354, 4_762])
		#expect(work.map { $0[.readingLevelsRecords, default: 0] } == [272, 488, 1_016])
		#expect(work.map { $0[.answeringReadsFromAbove, default: 0] } == [41, 91, 239])
		#expect(work.map { $0[.orderingRowsOfTypeBodies, default: 0] } == [47, 101, 257])
	}

	/// Each place of `Row` that `Home`’s module fills gives `Row`’s level in `Home`’s tree one member at the place of the list.
	/// Only the look-ups and names of these members are judged: each place is handed the values of the places before it, whose
	/// pairs other steps count.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsAndNamesMembersInProportionToFillersOwnPlaces_whenEachIsFilledByTypeThatLeavesItsOwnOpen() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for titles in Self.lengths {
			try await work.append(countedWork(of: Self.libraryThatFillsPlaces(ofLists: 2, sharingLabel: true, titles: titles)))
		}
		#expect(work.allSatisfy { $0[.findingMembersOfFillersLevels, default: 0] > 0 && $0[.namingMembersOfLevels, default: 0] > 0 })
		#expect(Self.growsNoFasterThanTheChain(work.map { $0[.findingMembersOfFillersLevels, default: 0] }))
		#expect(Self.growsNoFasterThanTheChain(work.map { $0[.namingMembersOfLevels, default: 0] }))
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
		#expect(Self.addsNoMoreForTheSameValues(bytes))
	}

	// MARK: Shapes

	private static let lengths = [4, 8, 16]

	/// A library whose `Screen` builds `values` values and then `places` cards, each with a place for a `Detail`.
	private static func library(values: Int, places: Int) -> ModuleFixture {
		let valueTypes = (0..<values).map { type("Value\($0)") }
		let cards = (0..<places).map { type("Card\($0)", [#"@Instantiated(fulfilledByType: "Detail10") let detail: any Detail"#]) }
		let screen = type(
			"Screen",
			isLibraryType: true,
			(0..<values).map { "@Instantiated let value\($0): Value\($0)" } + (0..<places).map { "@Instantiated let card\($0): Card\($0)" },
		)
		return ModuleFixture(name: "Screens", packageName: "Shop", swiftFileContent: ["public protocol Detail: AnyObject {}"] + valueTypes + cards + [screen])
	}

	/// `library(values:places:)` beneath `length` middle libraries. Each builds the library type beneath it and fills that
	/// one’s place with a type that has a place of its own. Their numbers are all of two digits, so that no longer name counts
	/// as growth.
	private static func chainOfMiddleLibraries(_ length: Int) -> [ModuleFixture] {
		var modules = [library(values: 8, places: 1)]
		for index in 10..<(10 + length) {
			let imports = modules.map { "import \($0.name)" }.joined(separator: "\n") + "\n\n"
			let detail = type("Detail\(index)", conformances: ", \(index == 10 ? "Detail" : "Section\(index - 1)")", [#"@Instantiated(fulfilledByType: "Detail\#(index + 1)") let next: any Section\#(index)"#])
			let outer = type("Outer\(index)", isLibraryType: true, ["@Instantiated let opened: \(index == 10 ? "Screen" : "Outer\(index - 1)")"])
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

	/// `Outer`, a library type over `Inner`, whose first place it fills with a type that builds `count` values and then
	/// `Inner` again, and whose second place it fills with one that builds `Deep`, a library type with `count` places.
	private static func libraryHidingValuesFromPassedUpPlaces(_ count: Int) -> [ModuleFixture] {
		let numbers = 10..<(10 + count)
		let core = ["public protocol First: AnyObject {}\n\npublic protocol Second: AnyObject {}"]
			+ numbers.map { "public protocol Gadget\($0): AnyObject {}" }
			+ [
				type("Inner", isLibraryType: true, [#"@Instantiated(fulfilledByType: "LocalFirst") let firstBuilder: ErasedInstantiator<(), any First>"#, "@Instantiated let second: any Second"]),
				type("Deep", isLibraryType: true, numbers.map { "@Instantiated let gadget\($0): any Gadget\($0)" }),
			]
		let session = [
			type("Label"),
			type("LocalFirst", conformances: ", First", numbers.map { "@Instantiated let label\($0): Label" } + ["@Instantiated let innerBuilder: Instantiator<Inner>"]),
			type("LocalSecond", conformances: ", Second", ["@Instantiated let deep: Deep"]),
			type("Outer", isLibraryType: true, ["@Instantiated let inner: Inner"]),
		].map { "import Core\n\n" + $0 }
		return [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: core),
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: session, dependencies: ["Core"]),
		]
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
		return (code, moduleInfo.count)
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
