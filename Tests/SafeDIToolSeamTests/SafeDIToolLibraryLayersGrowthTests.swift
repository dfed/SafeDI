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

/// How the work of a library's own module grows with the layers beneath its library types, in the shapes where a place's
/// ways meet something else that multiplies: several library types over the same layers, and layers that lead back to the
/// first. `SafeDIToolLibraryOwnTreeGrowthTests` holds the shape with one library type and no loop.
struct SafeDIToolLibraryLayersGrowthTests: ~Copyable {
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

	@Test(arguments: LayeredLibrary.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheLayers_whenManyWaysLeadToThePlaces(library: LayeredLibrary) async throws {
		var work = [[GenerationWork.Step: Int]]()
		for layers in LayeredLibrary.layerCounts {
			try await work.append(countedWork(of: [library.module(layers: layers)]))
		}
		#expect(work.allSatisfy { $0[.findingSeamWays, default: 0] > 0 }, "The step that finds the ways to the places counted nothing, so its growth shows nothing.")
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in
			let counts = work.map { $0[step, default: 0] }
			return !(counts[2] - counts[1]).isAtMostAsMuch(as: counts[1] - counts[0])
		}
		#expect(stepsThatGrowFaster == library.stepsThatGrowFasterThanTheLayers)
		for step in stepsThatGrowFaster {
			let counts = work.map { $0[step, default: 0] }
			#expect(Double(counts[2] - counts[1]) <= library.mostGrowthForTwoFurtherLayers * Double(counts[1] - counts[0]), "\(step.rawValue) \(counts)")
		}
	}

	@Test(arguments: LayeredLibrary.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesAsMuchModuleInfoForEachFurtherLayer_whenManyWaysLeadToThePlaces(library: LayeredLibrary) async throws {
		var sizes = [Int]()
		for layers in LayeredLibrary.layerCounts {
			try await sizes.append(outputSize(of: library.module(layers: layers)).moduleInfoBytes)
		}
		let growsByAsMuch = (sizes[2] - sizes[1]).isAtMostAsMuch(as: sizes[1] - sizes[0])
		withKnownIssue("A library’s `.safedi` lists each place with the whole way to it, which gets longer with each layer, until the file names no way (left to the release after 2.4.7).") {
			#expect(growsByAsMuch)
		}
		#expect(Double(sizes[2] - sizes[1]) <= library.mostGrowthForTwoFurtherLayers * Double(sizes[1] - sizes[0]))
	}

	@Test(arguments: LayeredLibrary.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesAsMuchCodeForEachFurtherLayer_whenManyWaysLeadToThePlaces(library: LayeredLibrary) async throws {
		var sizes = [Int]()
		for layers in LayeredLibrary.layerCounts {
			try await sizes.append(outputSize(of: library.module(layers: layers)).codeBytes)
		}
		#expect((sizes[2] - sizes[1]).isAtMostAsMuch(as: sizes[1] - sizes[0]))
	}

	/// Each layer builds both types of the next, so the ways to the last layer double with each layer. The last layer holds
	/// the only places, so nothing on the way to them is told apart by a place.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheLayers_whenEachLayerBuildsBothTypesOfTheNext() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for layers in [8, 12, 16, 20] {
			try await work.append(countedWork(of: [moduleWhoseLayersBuildBothTypesOfTheNext(layers: layers)]))
		}
		#expect(work.allSatisfy { $0[.walkingTreeForBuilders, default: 0] > 0 })
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in
			let counts = work.map { $0[step, default: 0] }
			let growth = zip(counts.dropFirst(), counts).map { $0 - $1 }
			return !zip(growth.dropFirst(), growth).allSatisfy { $0.isAtMostAsMuch(as: $1) }
		}
		// Each layer tells the labels of the layers above it, so what each adds grows with the layers, not with the ways.
		#expect(stepsThatGrowFaster.filter { $0 != .comparingFormsOfSeamWays } == [])
		// These are upper limits, today’s counts, and should go down once only the labels that differ between two routes are
		// compared (item 99 of the 2.4.8 list). A change may lower them and never raise them.
		let limits = [8, 12, 16, 20].map { 64 * $0 * $0 + 144 * $0 - 592 }
		#expect(zip(work, limits).allSatisfy { $0[.comparingFormsOfSeamWays, default: 0] > 0 && $0[.comparingFormsOfSeamWays, default: 0] <= $1 })
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheListedPlaces_whenFilledPlaceStandsInLoopsOfTheLibrary() async throws {
		// Each screen builds every screen, so the sets of screens that can be being built above the one place double with each
		// screen, and each screen’s title is bound on some of those ways alone. The library lists the place once, with
		// one way more that tells of a title. The app asks for the ways of the place, which looks at each screen’s label a
		// fixed number of times.
		var work = [Int]()
		var workOfLibraries = [[GenerationWork.Step: Int]]()
		var listedPlaces = [Int]()
		for screens in 4...6 {
			let names = (0..<screens).map { "Screen\($0)" }
			let library = ModuleFixture(
				name: "Feature",
				packageName: "Shop",
				swiftFileContent: ["public protocol Place: AnyObject {}", seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let screen0Builder: Instantiator<Screen0>"])] + names.enumerated().map { index, name in
					seamFixtureType(named: name, isFinalClass: true, declarations: (index == screens - 1 ? ["@Instantiated let place: any Place"] : []) + (0..<screens).map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" } + ["@Instantiated let title\(index): Title"])
				} + [seamFixtureType(named: "Title", isFinalClass: true, declarations: [])],
			)
			let app = ModuleFixture(
				name: "App",
				packageName: "Shop",
				swiftFileContent: [
					"import Feature\n\n" + LibraryAppType("LivePlace", .fulfilling("Place"), []).source(reversed: false, isInOneModule: false, isSendable: false),
					"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let home: Home"]),
				],
				dependencies: ["Feature"],
			)
			let allWorkOfLibrary = try await countedWork(of: [library])
			workOfLibraries.append(allWorkOfLibrary)
			let workOfApp = try await countedWork(of: [library, app])[.findingSeamWays, default: 0] - allWorkOfLibrary[.findingSeamWays, default: 0]
			let output = try await executeSafeDIToolMultiModuleTest(modules: [library], integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			let signature = try #require(output.modules["Feature"]?.unobservedGenerateOutput?.seamSignaturesWrittenToModuleInfo?.first?.signature)
			listedPlaces.append(signature.holes.count)
			work.append(workOfApp)
		}
		#expect(listedPlaces == [1, 1, 1])
		#expect(work == [27, 35, 43])
		// The library's run finds what a loop hands on once for the ways and the places together, and reads the loop's calls once
		// for each loop that is left when screens built above are taken out, never for each order of them. These counts are twice
		// the tool's, since a test's run looks at each library a second time to confirm what the tool skips.
		#expect(workOfLibraries.map { $0[.findingSeamReentrySteps, default: 0] } == [426, 1_422, 4_070])
		// What the loop hands each fill on a way grows with the fills and their labels.
		#expect(workOfLibraries.map { $0[.findingValuesOfLaterRounds, default: 0] } == [14, 20, 26])
		#expect(workOfLibraries.map { $0[.findingSeamWays, default: 0] } == [30, 74, 152])
		#expect(workOfLibraries.map { $0[.comparingFormsOfSeamWays, default: 0] } == [714, 2_062, 4_818])
	}

	/// Each screen opens the next two, the last ones the first again, so the ways around the loop grow by a factor with each
	/// screen. What the loop hands on is read off its calls, two for each screen, for each place a cycle closes on, so the work
	/// grows with the square of the screens.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLoopsCallsInProportionToTheSquareOfTheScreens_whenEachScreenOpensTheNextTwo() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for screens in [6, 9, 12, 15] {
			try await work.append(countedWork(of: [libraryOfScreens(screens) { [($0 + 1) % screens, ($0 + 2) % screens] }]))
		}
		// From nine screens on, two passes over the calls find for a declaration of a screen what every way round to it passes,
		// at most eight calls read for each pair of screens.
		#expect(work.map { $0[.findingSeamReentrySteps, default: 0] } == [254, 868, 1_716, 2_928])
		// What the loop hands each fill on a way grows as its calls do.
		#expect(work.map { $0[.findingValuesOfLaterRounds, default: 0] } == [38, 68, 98, 128])
		#expect(work.map { $0[.collectingCycleReentriesFromFacts, default: 0] } == [54, 122, 216, 338])
	}

	/// Each screen opens every screen, so the calls grow with the square of the screens and the ways around the loop with their
	/// factorial. The loops left when screens built above are taken out are read once each, which makes the work grow with about
	/// the sixth power of the screens: a further screen multiplies it by 2.5, 2.2 and 2, and by less with each more. A walk of
	/// each way counted 1,000,109 for nine screens in one look at the library. More than nine screens take a test minutes, as
	/// the checks that run beside `generate` there walk each way.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLoopsCallsOnceForEachLoopLeft_whenEveryScreenOpensEveryScreen() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for screens in [6, 7, 8, 9] {
			try await work.append(countedWork(of: [libraryOfScreens(screens) { _ in Array(0..<screens) }]))
		}
		#expect(work.map { $0[.findingSeamReentrySteps, default: 0] } == [4_070, 9_998, 21_682, 42_626])
		#expect(work.map { $0[.findingValuesOfLaterRounds, default: 0] } == [26, 32, 38, 44])
		#expect(work.map { $0[.collectingCycleReentriesFromFacts, default: 0] } == [502, 1_126, 2_228, 4_010])
	}

	/// A library whose `Home` opens the first of `count` screens. Each opens the screens that `opened` gives for it and builds a
	/// title of its own, and the last one holds the place.
	private func libraryOfScreens(_ count: Int, opened: (Int) -> [Int]) -> ModuleFixture {
		let screens = (0..<count).map { index in
			let place = index == count - 1 ? ["@Instantiated let place: any Place"] : []
			let builders = opened(index).map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" }
			return seamFixtureType(named: "Screen\(index)", isFinalClass: true, declarations: place + builders + ["@Instantiated let title\(index): Title"])
		}
		let home = seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let screen0Builder: Instantiator<Screen0>"])
		let title = seamFixtureType(named: "Title", isFinalClass: true, declarations: [])
		return ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["public protocol Place: AnyObject {}", home] + screens + [title])
	}

	/// `Home` builds the screens, which all build `Panel`, and `Panel` holds the places. Each place tells of every other one and
	/// of the screens built before its own, and the app reads that on each way, so the app's work grows with the square of the
	/// places and with the square of the ways: half of places times (ways - 1) times (places + 2 times ways - 3).
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheSquaresOfPlacesAndWays_whenOneTypeReachedOnSeveralWaysHoldsThemAll() async throws {
		var work = [(ways: Int, fields: Int)]()
		for (ways, places) in [(10, 5), (10, 10), (10, 20), (20, 10), (40, 10)] {
			try await work.append(workOfApp(filling: [
				seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: (0..<ways).map { "@Instantiated let screen\($0): Screen\($0)" }),
				seamFixtureType(named: "Panel", isFinalClass: true, declarations: (0..<places).map { "@Instantiated let place\($0): any Place" }),
			] + (0..<ways).map { seamFixtureType(named: "Screen\($0)", isFinalClass: true, declarations: ["@Instantiated let panel: Panel"]) }))
		}
		#expect(work.prefix(3).map(\.ways) == [745, 1_890, 5_380])
		#expect(work.map(\.fields) == [495, 1_215, 3_330, 4_465, 16_965])
	}

	/// Each of the library's screens holds the one place, and the app's type that fills it builds every screen again. The app
	/// walks that type once for each screen it stands in, so its work grows with the square of the screens.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheSquareOfTheScreens_whenFillOfTheirPlaceBuildsEachScreenAgain() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for screens in [5, 10, 20] {
			try await work.append(workOfAppByStep(
				filling: [
					seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: (0..<screens).map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" }),
				] + (0..<screens).map { seamFixtureType(named: "Screen\($0)", isFinalClass: true, declarations: ["@Instantiated let place: any Place"]) },
				withDeclarations: (0..<screens).map { "@Instantiated let tab\($0)Builder: Instantiator<Screen\($0)>" },
			))
		}
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in
			let counts = work.map { $0[step, default: 0] }
			return !(counts[2] - counts[1]).isAtMostAsMuch(as: 2 * (counts[1] - counts[0]))
		}
		// Every screen’s builder is in reach of every place too, and the app lists, compares, joins and binds what is in reach of each.
		#expect(Dictionary(uniqueKeysWithValues: stepsThatGrowFaster.map { step in (step, work.map { $0[step, default: 0] }) }) == [
			.findingPlaceWays: [70, 240, 880],
			.comparingLibraryLevels: [25, 75, 250],
			.bindingTypeBodies: [124, 314, 919],
			.joiningFieldsOfACase: [10, 45, 190],
			.listingFieldsOfEveryWay: [30, 135, 570],
		])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksAndWritesInProportionToTheSiblings_whenSiblingsOfOneTypeLeadToOnePlace() async throws {
		// On the way through one screen, the screens before it are built already and those after it aren't yet, so each way
		// tells the others' labels in another combination, and the declarations it lacks as built after another sibling.
		var workOfApps = [(ways: Int, fields: Int)]()
		var workOfLibraries = [[GenerationWork.Step: Int]]()
		var factsOfOtherWays = [Int]()
		var moduleInfoBytes = [Int]()
		for screens in [8, 16, 32] {
			let library = ModuleFixture(
				name: "Feature",
				packageName: "Shop",
				swiftFileContent: [
					"public protocol Place: AnyObject {}",
					seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: (0..<screens).map { "@Instantiated let screen\($0): Screen\($0)" }),
					seamFixtureType(named: "Panel", isFinalClass: true, declarations: ["@Instantiated let place: any Place"]),
				] + (0..<screens).map { seamFixtureType(named: "Screen\($0)", isFinalClass: true, declarations: ["@Instantiated let panel: Panel"]) },
			)
			let app = ModuleFixture(
				name: "App",
				packageName: "Shop",
				swiftFileContent: [
					"import Feature\n\n" + LibraryAppType("LivePlace", .fulfilling("Place"), []).source(reversed: false, isInOneModule: false, isSendable: false),
					"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let home: Home"]),
				],
				dependencies: ["Feature"],
			)
			let allWorkOfLibrary = try await countedWork(of: [library])
			workOfLibraries.append(allWorkOfLibrary)
			let workOfApp = try await countedWork(of: [library, app]).merging(allWorkOfLibrary) { $0 - $1 }
			workOfApps.append((ways: workOfApp[.findingSeamWays, default: 0], fields: workOfApp[.holdingFieldsOfSeamWays, default: 0]))
			let output = try await executeSafeDIToolMultiModuleTest(modules: [library], integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			let signature = try #require(output.modules["Feature"]?.unobservedGenerateOutput?.seamSignaturesWrittenToModuleInfo?.first?.signature)
			#expect(signature.holes.count == 1)
			factsOfOtherWays.append(signature.holes.reduce(0) { $0 + $1.factsOfOtherWays.count })
			try await moduleInfoBytes.append(outputSize(of: library).moduleInfoBytes)
		}
		// The app's run makes a hole of the place for each way, since each way declares `panel` in another type, and each holds
		// the screens built before it as fields. What a way leaves uncarried of the other screens it copies for one way alone.
		#expect(factsOfOtherWays.allSatisfy { $0 > 0 })
		// The library's run looks at each screen's label on the way through each other, screens times screens, as 2.4.6's did,
		// and hands the place on each way the screens built before it, one by one.
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in
			let counts = workOfLibraries.map { $0[step, default: 0] }
			return !(counts[2] - counts[1]).isAtMostAsMuch(as: 2 * (counts[1] - counts[0]))
		}
		#expect(stepsThatGrowFaster == [.comparingFormsOfSeamWays, .answeringReadsFromAbove, .orderingRowsOfTypeBodies])
		#expect(workOfLibraries.map { $0[.comparingFormsOfSeamWays, default: 0] } == [602, 2_234, 8_570])
		#expect(workOfLibraries.map { $0[.answeringReadsFromAbove, default: 0] } == [45, 153, 561])
		#expect(workOfLibraries.map { $0[.orderingRowsOfTypeBodies, default: 0] } == [61, 185, 625])
		#expect(workOfApps.allSatisfy { $0.ways > 0 })
		#expect(workOfApps[2].ways - workOfApps[1].ways <= 2 * (workOfApps[1].ways - workOfApps[0].ways))
		#expect(workOfApps.map(\.fields) == [49, 225, 961])
		#expect(factsOfOtherWays[2] - factsOfOtherWays[1] <= 2 * (factsOfOtherWays[1] - factsOfOtherWays[0]))
		#expect((moduleInfoBytes[2] - moduleInfoBytes[1]).isAtMostAsMuch(as: 2 * (moduleInfoBytes[1] - moduleInfoBytes[0])))
	}

	/// Each library of a chain fills both places of the library before it with types that leave two places of their own open. It
	/// writes a function for each way through the filled places, and the ways double with each library, so its code and its work
	/// are exponential in the libraries of the chain. The debt is listed in `Documentation/Design/growth-debt.md` (item 218 of the
	/// 2.4.8 list). Only the steps that read the ways in the functions’ types, or the levels that each level holds, grow faster
	/// than the lines written.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheLinesItWrites_whenEachLibraryOfAChainFillsTwoPlacesOfTheOneBefore() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for libraries in [4, 6, 8, 10] {
			try await work.append(countedWork(of: chainOfLibraries(libraries)))
		}
		let lines = work.map { $0[.writingFunctionLines, default: 0] }
		#expect(lines == [156, 724, 3_020, 12_228])
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in
			let counts = work.map { $0[step, default: 0] }
			return zip(zip(counts.dropFirst(), counts), zip(lines.dropFirst(), lines)).contains { counts, lines in counts.0 * lines.1 * 10 > counts.1 * lines.0 * 11 }
		}
		#expect(Dictionary(uniqueKeysWithValues: stepsThatGrowFaster.map { step in (step, work.map { $0[step, default: 0] }) }) == [
			.bindingTypeBodies: [496, 2_004, 8_824, 41_260],
			.comparingLibraryLevels: [71, 371, 1_607, 6_587],
			.findingFunctionsOfCarriedLevels: [252, 1_992, 9_780, 41_760],
		])
	}

	/// `count` modules. Each holds a library type that builds the one of the module before, and two types that fill the places of
	/// the module before and hold two places each, which the next module fills.
	private func chainOfLibraries(_ count: Int) -> [ModuleFixture] {
		(0..<count).map { index in
			let places = (0..<2).map { "@Instantiated let place\($0): any Place\(index)x\($0)" }
			let library = seamFixtureType(named: "Library\(index)", isSeam: true, isFinalClass: true, declarations: index == 0 ? places : ["@Instantiated let library\(index - 1): Library\(index - 1)"])
			let fills = (0..<(index == 0 ? 0 : 2)).map { LibraryAppType("Fill\(index)x\($0)", .fulfilling("Place\(index - 1)x\($0)"), places).source(reversed: false, isInOneModule: false, isSendable: false) }
			let imports = (0..<index).map { "import Lib\($0)\n" }.joined()
			return ModuleFixture(
				name: "Lib\(index)",
				packageName: "Shop",
				swiftFileContent: ["public protocol Place\(index)x0: AnyObject {}\n\npublic protocol Place\(index)x1: AnyObject {}"] + ([library] + fills).map { imports + "\n" + $0 },
				dependencies: (0..<index).map { "Lib\($0)" },
			)
		}
	}

	/// Each loop has three types and a place of the app’s, and leads through a place of another library that a fourth type of
	/// this library fills. The loops share nothing but the lamp that each makes anew.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_staysWithinLimitsOfItsWork_whenLibraryHoldsManySeparateLoops() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for loops in [4, 8, 16] {
			let porches = ModuleFixture(
				name: "Porches",
				packageName: "Shop",
				swiftFileContent: (0..<loops).map { "public protocol Post\($0): AnyObject, Sendable {}\n\n" + seamFixtureType(named: "Porch\($0)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let post: any Post\($0)"]) },
			)
			let houses = ModuleFixture(
				name: "Houses",
				packageName: "Shop",
				swiftFileContent: [
					"public protocol Window: AnyObject, Sendable {}",
					seamFixtureType(named: "Lamp", isFinalClass: true, declarations: []),
					seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let lamp: Lamp"] + (0..<loops).map { "@Instantiated let room\($0)Builder: Instantiator<Room\($0)>" }),
				] + (0..<loops).flatMap { loop in
					[
						seamFixtureType(named: "Room\(loop)", isFinalClass: true, declarations: ["@Instantiated let window: any Window", "@Instantiated let atticBuilder: Instantiator<Attic\(loop)>"]),
						seamFixtureType(named: "Attic\(loop)", isFinalClass: true, declarations: ["@Instantiated let hallBuilder: Instantiator<Hall\(loop)>", "@Instantiated let window: any Window"]),
						"import Porches\n\n" + seamFixtureType(named: "Hall\(loop)", isFinalClass: true, declarations: ["@Instantiated let lamp: Lamp", "@Instantiated let next: LazilyInstantiated<Room\(loop)>", "@Instantiated let porchBuilder: SendableInstantiator<Porch\(loop)>"]),
						"import Porches\n\n" + LibraryAppType("Pole\(loop)", .fulfilling("Post\(loop)"), ["@Instantiated let atticBuilder: SendableInstantiator<Attic\(loop)>"]).source(reversed: false, isInOneModule: false, isSendable: true),
					]
				},
				dependencies: ["Porches"],
			)
			try await work.append(countedWork(of: [porches, houses]).merging(countedWork(of: [porches])) { $0 - $1 })
		}
		#expect(work.allSatisfy { $0[.findingSeamReentrySteps, default: 0] > 0 }, "No loop leads through a fill, so the growth shows nothing.")
		// `House` holds a builder of each loop, so the walk of a loop’s places looks at a label of each other loop. These are upper
		// limits, today’s counts. A change may lower them and never raise them.
		let limits: [GenerationWork.Step: [Int]] = [
			.comparingFormsOfSeamWays: [5_246, 12_940, 35_672],
			.answeringReadsFromAbove: [190, 396, 856],
			.findingValuesMadeAnew: [6_894, 14_382, 31_278],
			.findingSeamWays: [190, 428, 1_048],
			.findingValuesOfLaterRounds: [4_120, 11_168, 33_904],
			.listingFieldsOfEveryWay: [52, 136, 400],
		]
		for step in GenerationWork.Step.allCases {
			let counts = work.map { $0[step, default: 0] }
			if step == .findingValuesOfLaterRounds, let limits = limits[step] {
				withKnownIssue("Whether a level beneath hides a label is asked again for each level above it.") {
					#expect(zip(counts, limits).allSatisfy { $0 <= $1 }, "\(step.rawValue): \(counts)")
				}
				#expect(counts == [4_760, 12_384, 36_272])
			} else if let limits = limits[step] {
				#expect(zip(counts, limits).allSatisfy { $0 <= $1 }, "\(step.rawValue): \(counts)")
			} else {
				#expect((counts[2] - counts[1]).isAtMostAsMuch(as: 2 * (counts[1] - counts[0])), "\(step.rawValue): \(counts)")
			}
		}
	}

	/// `Room` makes many lamps above a place of its own, and a loop leads back to it through the fill of another library’s place.
	/// Each lamp is looked up by its label wherever the loop is walked. A walk that listed all that `Room` declares, or went
	/// through its labels one by one, for each of them took steps in proportion to the square of the lamps.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheLamps_whenLoopThroughFillLeadsBackToTheTypeThatMakesThem() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for lamps in [32, 64, 128] {
			let window = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
			let porches = ModuleFixture(
				name: "Porches",
				packageName: "Shop",
				swiftFileContent: [
					"public protocol Post: Sendable {}",
					seamFixtureType(named: "Porch", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let post: any Post"]),
				],
			)
			let houses = ModuleFixture(
				name: "Houses",
				packageName: "Shop",
				swiftFileContent: ["public protocol Window: AnyObject, Sendable {}"] + (0..<lamps).map { seamFixtureType(named: "Lamp\($0)", isFinalClass: true, declarations: []) } + [
					seamFixtureType(named: "Room", isFinalClass: true, declarations: (0..<lamps).map { "@Instantiated let lamp\($0): Lamp\($0)" } + ["@Instantiated let atticBuilder: SendableInstantiator<Attic>", window]),
					"import Porches\n\n" + seamFixtureType(named: "Attic", isFinalClass: true, declarations: [window, "@Instantiated let porchBuilder: SendableInstantiator<Porch>"]),
					"import Porches\n\n" + LibraryAppType("Pole", .fulfilling("Post"), ["@Instantiated let attic: SendableInstantiator<Attic>", "@Instantiated let room: Instantiator<Room>"]).source(reversed: false, isInOneModule: false, isSendable: true),
					seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let room: Room"]),
				],
				dependencies: ["Porches"],
			)
			try await work.append(countedWork(of: [porches, houses]).merging(countedWork(of: [porches])) { $0 - $1 })
		}
		#expect(work.allSatisfy { $0[.makingStatesInsideFills, default: 0] > 0 }, "No fill opens a type again, so the growth shows nothing.")
		for step in GenerationWork.Step.allCases {
			let counts = work.map { $0[step, default: 0] }
			#expect((counts[2] - counts[1]).isAtMostAsMuch(as: 2 * (counts[1] - counts[0])), "\(step.rawValue): \(counts)")
		}
	}

	/// `House` and `Pole`, the fill of another library’s place, each open many doors, all of which lead into the same loop of `Room`
	/// and `Attic`. Each door is one more step that a level for `window` may take, and each step is followed once for each type
	/// that hands the level on, not once for each door that leads there.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForTypesWithLevelInProportionToTheDoors_whenEachLeadsBackIntoTheLoopThroughTheFill() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for doors in [4, 8, 16] {
			let porches = ModuleFixture(
				name: "Porches",
				packageName: "Shop",
				swiftFileContent: [
					"public protocol Post: Sendable {}",
					seamFixtureType(named: "Porch", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let post: any Post"]),
				],
			)
			let doorBuilders = (0..<doors).map { "@Instantiated let door\($0)Builder: Instantiator<Door\($0)>" }
			let houses = ModuleFixture(
				name: "Houses",
				packageName: "Shop",
				swiftFileContent: ["public protocol Window: AnyObject, Sendable {}", seamFixtureType(named: "Lamp", isFinalClass: true, declarations: [])] + (0..<doors).map { seamFixtureType(named: "Door\($0)", isFinalClass: true, declarations: ["@Instantiated let roomBuilder: Instantiator<Room>"]) } + [
					seamFixtureType(named: "Room", isFinalClass: true, declarations: ["@Instantiated let lamp: Lamp", "@Instantiated let attic: Attic"]),
					"import Porches\n\n" + seamFixtureType(named: "Attic", isFinalClass: true, declarations: ["@Instantiated let window: any Window", "@Instantiated let porchBuilder: Instantiator<Porch>"]),
					"import Porches\n\n" + LibraryAppType("Pole", .fulfilling("Post"), doorBuilders).source(reversed: false, isInOneModule: false, isSendable: true),
					seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: doorBuilders),
				],
				dependencies: ["Porches"],
			)
			try await work.append(countedWork(of: [porches, houses]).merging(countedWork(of: [porches])) { $0 - $1 })
		}
		let counts = work.map { $0[.findingTypesWithLevel, default: 0] }
		#expect(counts.allSatisfy { $0 > 0 }, "No level is handed on, so the growth shows nothing.")
		#expect((counts[2] - counts[1]).isAtMostAsMuch(as: 2 * (counts[1] - counts[0])), "\(counts)")
	}

	/// `Room` opens gates, library types of another module that each lead to the place of one more, `Shed`. What `House` fills
	/// that place with opens `Room` again, so inside each gate’s fill `Room` leads into every gate once more. The ways to them
	/// grow with the cube of the gates, and so do the steps that look at each way
	/// (`generate_comparesAsMuchForEachWay_howeverManyLibraryTypesFillsLeadBackToTheirCaller`). No other step grows faster than
	/// the square.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_staysWithinLimitsOfItsWork_whenFillOfOneGateOpensTheTypeThatHoldsThemAll() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for gates in [4, 8, 16] {
			let porches = ModuleFixture(
				name: "Porches",
				packageName: "Shop",
				swiftFileContent: [
					"public protocol Post: Sendable {}",
					seamFixtureType(named: "Shed", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let post: any Post"]),
				] + (0..<gates).map { seamFixtureType(named: "Gate\($0)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let shed: Shed"]) },
			)
			let houses = ModuleFixture(
				name: "Houses",
				packageName: "Shop",
				swiftFileContent: [
					"public protocol Window: AnyObject, Sendable {}",
					"import Porches\n\n" + seamFixtureType(named: "Room", isFinalClass: true, declarations: ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?"] + (0..<gates).map { gate in
						"@Instantiated let gate\(gate): " + (gate.isMultiple(of: 2) ? "Instantiator<Gate\(gate)>" : "SendableInstantiator<Gate\(gate)>")
					}),
					"import Porches\n\n" + LibraryAppType("Pole", .fulfilling("Post"), ["@Instantiated let roomBuilder: Instantiator<Room>"]).source(reversed: false, isInOneModule: false, isSendable: true),
					seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let roomBuilder: Instantiator<Room>"]),
				],
				dependencies: ["Porches"],
			)
			try await work.append(countedWork(of: [porches, houses]).merging(countedWork(of: [porches])) { $0 - $1 })
		}
		#expect(work.allSatisfy { $0[.findingValuesOfLaterRounds, default: 0] > 0 }, "No loop leads through a fill, so the growth shows nothing.")
		// The steps that look at each way, and at each value on it. These are upper limits, today’s counts. A change may lower
		// them and never raise them.
		let limits: [GenerationWork.Step: [Int]] = [
			.comparingFormsOfSeamWays: [5_136, 28_664, 183_048],
			.findingSeamWays: [290, 1_602, 10_370],
			.findingValuesMadeAnew: [2_062, 6_870, 28_390],
			.findingValuesOfLaterRounds: [2_434, 12_930, 80_274],
			.listingPlacesInTrees: [772, 3_684, 22_180],
		]
		for step in GenerationWork.Step.allCases {
			let counts = work.map { $0[step, default: 0] }
			if let limits = limits[step] {
				#expect(zip(counts, limits).allSatisfy { $0 <= $1 }, "\(step.rawValue): \(counts)")
			} else {
				#expect((counts[2] - counts[1]).isAtMostAsMuch(as: 4 * (counts[1] - counts[0])), "\(step.rawValue): \(counts)")
			}
		}
	}

	/// `Pole`, the fill of another library’s place, opens many cellars, and each opens `Room` again, where the place stands. A place
	/// has to hear of each cellar that a loop comes back to, but the way from one cellar to another only passes that on: one
	/// way to `Room` for each cellar is enough, not one for each pair. The ways through the cellars differ in the cellar alone, so each
	/// is told apart from the others by that and compared with a few of them.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsWaysInProportionToTheCellars_whenEachOpensTheRoomAgainThatOpensAllOfThem() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for cellars in [8, 16, 32] {
			let porches = ModuleFixture(
				name: "Porches",
				packageName: "Shop",
				swiftFileContent: [
					"public protocol Post: Sendable {}",
					seamFixtureType(named: "Porch", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let post: any Post"]),
				],
			)
			let cellarBuilders = (0..<cellars).map { "@Instantiated let cellar\($0): Instantiator<Cellar\($0)>" }
			let houses = ModuleFixture(
				name: "Houses",
				packageName: "Shop",
				swiftFileContent: ["public protocol Window: AnyObject, Sendable {}", seamFixtureType(named: "Lamp", isFinalClass: true, declarations: [])] + (0..<cellars).map { seamFixtureType(named: "Cellar\($0)", isFinalClass: true, declarations: ["@Instantiated let lamp: Lamp", "@Instantiated let room: Instantiator<Room>"]) } + [
					"import Porches\n\n" + seamFixtureType(named: "Room", isFinalClass: true, declarations: ["@Instantiated let lamp: Lamp", "@Instantiated let porch: Instantiator<Porch>", "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]),
					"import Porches\n\n" + LibraryAppType("Pole", .fulfilling("Post"), ["@Instantiated let room: Instantiator<Room>"] + cellarBuilders).source(reversed: false, isInOneModule: false, isSendable: true),
					seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let room: Instantiator<Room>"]),
				],
				dependencies: ["Porches"],
			)
			try await work.append(countedWork(of: [porches, houses]))
		}
		#expect(work.map { $0[.findingSeamWays, default: 0] } == [164, 308, 596])
		// Each way tells of the builder of every cellar, so this grows with the cellars times the labels.
		#expect(work.map { $0[.comparingFormsOfSeamWays, default: 0] } == [6_916, 20_468, 68_308])
	}

	/// `House` enters one loop at each of its yards, beneath each of three foyers, which fill the places of `Passage`’s doors. For each
	/// foyer the step looks which types its level leaves out, and one walk down the yards answers for all three.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsValuesMadeAnewInProportionToTheYards_whenLibraryEntersTheLoopAtEachOneBeneathItsFoyers() async throws {
		var counts = [Int]()
		let foyerCount = 3
		for yardCount in [8, 16, 32] {
			let doorTypes: [String] = (0..<foyerCount).map { index in
				let door = seamFixtureType(named: "Door\(index)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let hall: any Hall\(index)"])
				return "public protocol Hall\(index): AnyObject, Sendable {}\n\n" + door
			}
			let foyers: [String] = (0..<foyerCount).map { index in
				let foyer = LibraryAppType("Foyer\(index)", .fulfilling("Hall\(index)"), ["@Instantiated let yard0: Yard0"])
				return "import Doors\n\n" + foyer.source(reversed: false, isInOneModule: false, isSendable: true)
			}
			let yards: [String] = (0..<yardCount).map { index in
				let isLast = index + 1 == yardCount
				let declarations = isLast ? ["@Instantiated let passage: Instantiator<Passage>", "@Instantiated let lamp: Lamp"] : ["@Instantiated let yard\(index + 1): Yard\(index + 1)"]
				return seamFixtureType(named: "Yard\(index)", isFinalClass: true, declarations: declarations)
			}
			let doorBuilders: [String] = (0..<foyerCount).map { "@Instantiated let door\($0): Instantiator<Door\($0)>" }
			let entrances: [String] = (0..<foyerCount).map { "@Instantiated let foyer\($0): Foyer\($0)" } + (0..<yardCount).map { "@Instantiated let yard\($0): Yard\($0)" }
			let otherTypes: [String] = [
				"public protocol Window: AnyObject, Sendable {}",
				seamFixtureType(named: "Lamp", isFinalClass: true, declarations: []),
				"import Doors\n\n" + seamFixtureType(named: "Passage", isFinalClass: true, declarations: ["@Instantiated let window: any Window"] + doorBuilders),
				seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: entrances),
			]
			let doors = ModuleFixture(name: "Doors", packageName: "Shop", swiftFileContent: doorTypes)
			let homes = ModuleFixture(name: "Homes", packageName: "Shop", swiftFileContent: otherTypes + foyers + yards, dependencies: ["Doors"])
			try await counts.append(countedWork(of: [doors, homes])[.findingValuesMadeAnew, default: 0])
		}
		#expect(counts == [5_774, 9_902, 19_694])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// What the run of an app counts for the ways to the places of a library of `types`, all of which `LivePlace` fills, and for
	/// the values it holds of each way.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func workOfApp(filling types: [String]) async throws -> (ways: Int, fields: Int) {
		let work = try await workOfAppByStep(filling: types, withDeclarations: [])
		return (ways: work[.findingSeamWays, default: 0], fields: work[.holdingFieldsOfSeamWays, default: 0])
	}

	/// What each step of the run of an app counts beyond the run of its library of `types`, all of whose places `LivePlace`,
	/// which makes `declarations`, fills.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func workOfAppByStep(filling types: [String], withDeclarations declarations: [String]) async throws -> [GenerationWork.Step: Int] {
		let library = ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["public protocol Place: AnyObject {}"] + types)
		let app = ModuleFixture(
			name: "App",
			packageName: "Shop",
			swiftFileContent: [
				"import Feature\n\n" + LibraryAppType("LivePlace", .fulfilling("Place"), declarations).source(reversed: false, isInOneModule: false, isSendable: false),
				"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let home: Home"]),
			],
			dependencies: ["Feature"],
		)
		return try await countedWork(of: [library, app]).merging(countedWork(of: [library])) { $0 - $1 }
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

	/// The bytes of the module's `.safedi` and of its generated code.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func outputSize(of module: ModuleFixture) async throws -> (moduleInfoBytes: Int, codeBytes: Int) {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [module], integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let generated = try #require(output.modules[module.name])
		let moduleInfoPath = try #require(generated.moduleInfoOutputPath)
		let moduleInfo = try #require(FileManager.default.contents(atPath: moduleInfoPath))
		return (moduleInfoBytes: moduleInfo.count, codeBytes: generated.generatedFiles.values.map(\.utf8.count).reduce(0, +))
	}
}

/// A library over layers of screens, each holding a place the app fills and a builder of one of the two screens of the next
/// layer or, in every second layer, of both, so that every two layers twice as many ways lead to a place.
enum LayeredLibrary: CaseIterable, CustomTestStringConvertible {
	/// Two library types build the first layer.
	case underTwoLibraryTypes
	/// One library type builds the first layer, and each screen of the last layer holds a builder of a screen of the first.
	case leadingBackToTheFirstLayer

	/// Three equally spaced sizes: as large as the work that still multiplies lets a test run in seconds, and with enough
	/// layers that a place is reached with every form its labels take, which the first few layers don't bring yet.
	static let layerCounts = [8, 10, 12]

	var testDescription: String {
		switch self {
		case .underTwoLibraryTypes:
			"two library types over the same layers"
		case .leadingBackToTheFirstLayer:
			"layers that lead back to the first"
		}
	}

	/// The steps of the library's run that grow by more for each further layer, which end once the list of places is written
	/// once per type (piece 3’s landing 4b).
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	var stepsThatGrowFasterThanTheLayers: [GenerationWork.Step] {
		switch self {
		case .underTwoLibraryTypes:
			// Each type’s list of places holds those of every layer beneath it.
			[.comparingFormsOfSeamWays, .listingPlacesInTrees]
		case .leadingBackToTheFirstLayer:
			// The walk enters a type again for each form the labels of the loop’s fields take above it, and a further layer adds
			// forms. It ends once a place’s fields are read per declaring type, not per way.
			[.collectingDeclarationsOfACycle, .collectingCycleReentriesFromFacts, .findingSeamReentrySteps, .findingValuesOfLaterRounds, .findingSeamWays, .comparingFormsOfSeamWays, .listingPlacesInTrees, .findingSeamRouteChildren, .readingPlacesOfEveryHoleType, .walkingTreeForBuilders]
		}
	}

	/// How many times as much two further layers may add to a step that grows faster than the layers, and to the module info, as
	/// the two layers before them.
	var mostGrowthForTwoFurtherLayers: Double {
		switch self {
		case .underTwoLibraryTypes:
			// Each layer tells the labels of the layers above it, so what is added grows with the layers.
			1.25
		case .leadingBackToTheFirstLayer:
			// Each layer adds labels, and forms of the labels of the layers above it.
			2.4
		}
	}

	func module(layers: Int) -> ModuleFixture {
		let libraryNames = switch self {
		case .underTwoLibraryTypes:
			["Home", "Settings"]
		case .leadingBackToTheFirstLayer:
			["Home"]
		}
		let libraries = libraryNames.map {
			seamFixtureType(named: $0, isSeam: true, isFinalClass: true, declarations: ["@Received let service: Service", "@Instantiated let screen0x0Builder: Instantiator<Screen0x0>"])
		}
		let screens = (0..<layers).flatMap { layer in
			(0..<2).map { position in
				let next = if layer + 1 < layers {
					(0..<(layer % 2 + 1)).map { "\(layer + 1)x\((position + $0) % 2)" }
				} else {
					switch self {
					case .underTwoLibraryTypes:
						[String]()
					case .leadingBackToTheFirstLayer:
						["0x\(position)"]
					}
				}
				return seamFixtureType(
					named: "Screen\(layer)x\(position)",
					isFinalClass: true,
					declarations: ["@Instantiated let place: any Place", "@Received let service: Service"] + next.map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" },
				)
			}
		}
		return ModuleFixture(
			name: "Lib",
			packageName: "Shop",
			swiftFileContent: ["public protocol Place: AnyObject {}", seamFixtureType(named: "Service", isFinalClass: true, declarations: [])] + libraries + screens,
		)
	}
}

/// A library type over `layers` layers of two types, each of which builds both types of the next layer and each of the last
/// a place that only an app fills.
private func moduleWhoseLayersBuildBothTypesOfTheNext(layers: Int) -> ModuleFixture {
	let bothOfLayer = { (layer: Int) in (0..<2).map { "@Instantiated let screen\(layer)x\($0): Screen\(layer)x\($0)" } }
	let screens = (0..<layers).flatMap { layer in
		(0..<2).map { position in
			seamFixtureType(
				named: "Screen\(layer)x\(position)",
				isFinalClass: true,
				declarations: layer + 1 < layers ? bothOfLayer(layer + 1) : ["@Instantiated(onlyIfAvailable: true) let place: (any Place)?"],
			)
		}
	}
	return ModuleFixture(
		name: "Lib",
		packageName: "Shop",
		swiftFileContent: ["public protocol Place: AnyObject {}", seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: bothOfLayer(0))] + screens,
	)
}

extension Int {
	/// Whether the count is at most `other`, with a tenth more allowed.
	fileprivate func isAtMostAsMuch(as other: Int) -> Bool {
		self * 10 <= other * 11
	}
}
