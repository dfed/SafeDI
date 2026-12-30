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

/// A library’s loop leaves a value out of a level (`SafeDIToolLibraryValueLeftOutOfLevelTests`), and the module that fills the loop’s
/// place `vent` is a library too. Its `VentFill` has a place of its own, `grille`, which it leaves to the next module, and so on up to
/// the app. However many libraries stand between, the last fill reads what the loop’s level holds, so the app is refused as if it
/// filled `vent` itself.
struct SafeDIToolLibraryPlaceBeneathLoopTests: ~Copyable {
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

	@Test(arguments: SafeDIToolLibraryValueLeftOutOfLevelTests.Loop.allCases, [(librariesAround: 1, reversed: false), (1, true), (3, false), (3, true)])
	mutating func generate_throwsDeclarationBoundOnCycleReentry_whenLibrariesStandBetweenTheLoopAndTheApp(loop: SafeDIToolLibraryValueLeftOutOfLevelTests.Loop, form: (librariesAround: Int, reversed: Bool)) async {
		let modules = Self.app(loop.app(), librariesAround: form.librariesAround).modules(reversed: form.reversed)
		let (opening, reopening, remade, builder) = switch loop {
		case .placeIsSendableBuilder:
			("`Room` instantiates `cap: ErasedInstantiator<(), any Cap>`", "Room", "Room", "SendableBuilder")
		case .wayBackIsSendableBuilder:
			("`Shelf` instantiates `hat: SendableErasedInstantiator<(), any Hat>`", "Shelf", "Room", "SendableBuilder")
		case .roomIsBehindSendableBuilder:
			("`Shelf` instantiates `hat: any Hat`", "Shelf", "Room", "SendableBuilder")
		case .shelfReceivesLampOnlyIfAvailable:
			("`House` instantiates `den: Instantiator<Den>`", "HatFill", "Den", "Builder")
		case .denIsBehindLoft:
			("`House` instantiates `den: SendableInstantiator<Den>`", "HatFill", "Den", "SendableBuilder")
		case .hatFillOpensRoomItself:
			("`House` instantiates `room: Instantiator<Room>`", "HatFill", "Room", "Builder")
		}
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):\(6 + form.librariesAround):2: error: `VentFill` receives `lamp: Lamp`, which `\(loop.maker)` declares between where \(opening) and where `\(reopening)` instantiates it again. Inline, the `\(remade)` built again receives `\(loop.maker)`’s `lamp`, but SafeDI hands the builder for `GrilleFill\(form.librariesAround)`’s `grille: any Grille\(form.librariesAround)` (`grille` of `grille\(form.librariesAround)\(builder)`) the same values at every level of that cycle. Move `VentFill` to module `Upper\(form.librariesAround)` or a module that `Upper\(form.librariesAround)` lists among its SafeDI dependencies.
			\(fixtures[loop.makerModule]!["\(loop.makerModule).swift"]):\(Self.line(ofLampIn: loop.maker, of: modules.first { $0.name == loop.makerModule }!)):2: note: `\(loop.maker)` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The library between makes a lamp beneath the loop, which is the nearest one in every round. The loops leave one out whose
	/// `Middle` doesn’t compile in the order as written, whatever stands around it: Swift finds a `LazilyInstantiated<Lamp?>` where
	/// `Den`’s `Sendable` builder takes a `SendableLazilyInstantiated<Lamp?>`.
	@Test(arguments: SafeDIToolLibraryValueLeftOutOfLevelTests.Loop.allCases.filter { $0 != .roomIsBehindSendableBuilder }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenLibraryBetweenMakesOne(loop: SafeDIToolLibraryValueLeftOutOfLevelTests.Loop, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(loop.app(), librariesAround: 1, makesLamp: true), reversed: reversed)
	}

	/// Every level of the loop holds the lamp of its round, so the place beneath gets it too.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenEveryLevelOfTheLoopHoldsIt(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(SafeDIToolLibraryValueLeftOutOfLevelTests.Loop.everyWayMakesLamp, librariesAround: 1), reversed: reversed)
	}

	/// `HatFill` gets the lamp from the level that `Room` hands on, and so does `GrilleFill1`, whose own place is a `Sendable` builder.
	/// No type on the way hands that builder the lamp, so without the error `VentFill` would silently get the app’s.
	@Test(arguments: [false, true])
	mutating func generate_throwsUncarriedDeclaration_whenOnlyLevelAboveThePlaceHoldsTheLamp(reversed: Bool) async {
		let modules = Self.app(Self.onlyLevelHoldsLamp, librariesAround: 1, lastPlaceIsSendableBuilder: true).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:2: error: `VentFill` receives `lamp: Lamp`, which `CapFill` declares in `House`’s tree. SafeDI hands it to what fills `HatFill`’s `vent: any Vent`, but not to the builder for `GrilleFill1`’s `grille: SendableErasedInstantiator<(), any Grille1>` (`grille` of `ventFill_Grille1SendableBuilder`) beneath it. Move `VentFill` to module `Upper1` or a module that `Upper1` lists among its SafeDI dependencies.
			\(fixtures["Middle"]!["Middle.swift"]):\(Self.line(ofLampIn: "CapFill", of: modules.first { $0.name == "Middle" }!)):2: note: `CapFill` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What that error advises.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenTheLibraryBetweenFillsItsPlaceItself(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(Self.onlyLevelHoldsLamp, librariesAround: 1, lastPlaceIsSendableBuilder: true, lastPlaceIsFilledByItsLibrary: true), reversed: reversed)
	}

	/// `Shelf` takes the lamp only if available, so what the loop hands the place is optional, also one library further on, though the
	/// loop’s own types make a lamp beside it.
	@Test(arguments: [false, true])
	mutating func generate_throwsOptionalFieldForRequiredReader_whenLibraryStandsBetween(reversed: Bool) async {
		let modules = Self.app(Self.shelfTakesOptionalLamp(), librariesAround: 1).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:2: error: `VentFill` receives `lamp: Lamp`, which SafeDI hands the builder for `GrilleFill1`’s `grille: any Grille1` (`grille` of `grille1Builder`) only as `lamp: Lamp?`, since `Room`’s tree receives it only if available. Declare `@Received let lamp: Lamp` on `Shelf`, or receive it on `VentFill` with `@Received(onlyIfAvailable: true) let lamp: Lamp?`.
			\(fixtures["Kit"]!["Kit.swift"]):\(Self.line(ofLampIn: "Shelf", of: modules.first { $0.name == "Kit" }!)):2: note: `Shelf` receives `lamp: Lamp?` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// That error’s two ways out.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenShelfRequiresLampOrFillTakesOptionalOne(shelfRequiresLamp: Bool, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(Self.shelfTakesOptionalLamp(shelfRequiresLamp: shelfRequiresLamp, fillTakesOptionalLamp: !shelfRequiresLamp), librariesAround: 1), reversed: reversed)
	}

	/// `Shelf` hands on the lamp of its round on every way, so the place beneath gets it though `Den`’s place is a builder.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenOneWayMakesNoneButTheShelfRequiresIt(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(Self.oneWayMakesNoLamp, librariesAround: 1), reversed: reversed)
	}

	// MARK: Growth

	/// Each library reads what the one before tells of its place, once.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesLeftOutInProportionToLibraries_whenEachFillsThePlaceOfTheOneBefore() async {
		var steps = [Int]()
		for libraries in [2, 4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.app(SafeDIToolLibraryValueLeftOutOfLevelTests.Loop.placeIsSendableBuilder.app(), librariesAround: libraries).modules(reversed: false)
			_ = await GenerationWork.$observer.withValue(work.observer) {
				try? await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingValuesLeftOutOfLevels ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [1_091, 1_121, 1_181, 1_301])
		#expect(steps[3] - steps[2] <= 2 * (steps[2] - steps[1]))
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `app` with `count` libraries between `Middle` and the app. The first fills the place `vent` with a type that has a place of its
	/// own, each further one the place of the one before, and each opens the library type of the one before.
	/// - Parameters:
	///   - makesLamp: Whether each of the types that fill those places makes a lamp.
	///   - lastPlaceIsSendableBuilder: Whether the place that the app fills is a `Sendable` builder.
	///   - lastPlaceIsFilledByItsLibrary: Whether `VentFill` stands in the last of those libraries.
	private static func app(_ app: LibraryOwnTreeApp, librariesAround count: Int, makesLamp: Bool = false, lastPlaceIsSendableBuilder: Bool = false, lastPlaceIsFilledByItsLibrary: Bool = false) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.type
		let libraries = (1...count).map { number in
			let (place, inner) = number == 1 ? ("Vent", "House") : ("Grille\(number - 1)", "Tower\(number - 1)")
			let grille = lastPlaceIsSendableBuilder && number == count
				? "@Instantiated(fulfilledByType: \"VentFill\") let grille: SendableErasedInstantiator<(), any Grille\(number)>"
				: "@Instantiated let grille: any Grille\(number)"
			return """
			// module: Upper\(number) package: shop
			import Kit
			import Middle\((1..<number).map { "\nimport Upper\($0)" }.joined())
			public protocol Grille\(number): AnyObject, Sendable {}
			\(type("GrilleFill\(number)", false, false, place, "(any \(place))", (makesLamp ? ["@Instantiated let lamp: Lamp"] : []) + [grille]))
			\(type("Tower\(number)", true, false, nil, nil, ["@Instantiated let inner: Instantiator<\(inner)>"]))

			"""
		}.joined()
		let start = app.text.range(of: "// module: App ")!.lowerBound
		let appModule = app.text[start...]
			.replacingOccurrences(of: "import Middle\n", with: "import Middle\n" + (1...count).map { "import Upper\($0)\n" }.joined())
			.replacingOccurrences(of: "Vent)", with: "Grille\(count))")
			.replacingOccurrences(of: ", Vent,", with: ", Grille\(count),")
			.replacingOccurrences(of: "Instantiator<House>", with: "Instantiator<Tower\(count)>")
		// `VentFill` stands between the imports of the app’s module and its root.
		let startOfFill = appModule.range(of: "@Instantiable(fulfilling")!.lowerBound
		let startOfRoot = appModule.range(of: "@Instantiable(isRoot")!.lowerBound
		let fill = String(appModule[startOfFill..<startOfRoot])
		let appModuleAfterLibraries = lastPlaceIsFilledByItsLibrary ? fill + appModule.replacingOccurrences(of: fill, with: "") : appModule
		return LibraryOwnTreeApp(
			name: "\(app.name), \(count) libraries around",
			text: app.text[..<start].replacingOccurrences(of: "fulfilledByType: \"VentFill\"", with: "fulfilledByType: \"GrilleFill1\"") + libraries + appModuleAfterLibraries,
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
	}

	/// `CapFill` makes a lamp in each round, and only the levels that `Room` hands on hold it where `HatFill` fills its own place.
	private static var onlyLevelHoldsLamp: LibraryOwnTreeApp {
		SafeDIToolLibraryValueLeftOutOfLevelTests.Loop.app(
			kit: [
				("Room", ["@Instantiated(fulfilledByType: \"CapFill\") let cap: ErasedInstantiator<(), any Cap>", "@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				("Shelf", ["@Received let lamp: Lamp", "@Instantiated let hat: any Hat"]),
			],
			middle: [
				("CapFill", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Instantiator<Room>"]),
				("HatFill", ["@Instantiated let vent: any Vent", "@Instantiated let den: SendableInstantiator<Den>"]),
				("Den", ["@Instantiated let room: Room"]),
				("House", ["@Instantiated let den: Instantiator<Den>"]),
			],
		)
	}

	/// `Room` opens its `Shelf`, which has the place `vent` itself, and through a nook that makes a lamp, as `CapFill` does.
	private static func shelfTakesOptionalLamp(shelfRequiresLamp: Bool = false, fillTakesOptionalLamp: Bool = false) -> LibraryOwnTreeApp {
		SafeDIToolLibraryValueLeftOutOfLevelTests.Loop.app(
			kit: [
				("Room", ["@Instantiated let nookBuilder: Instantiator<Nook>", "@Instantiated let shelfBuilder: Instantiator<Shelf>", "@Instantiated(fulfilledByType: \"CapFill\") let cap: ErasedInstantiator<(), any Cap>"]),
				("Nook", ["@Instantiated let shelfBuilder: Instantiator<Shelf>", "@Instantiated let lamp: Lamp"]),
				("Shelf", ["@Instantiated let hat: LazilyInstantiated<any Hat>", "@Instantiated(onlyIfAvailable: true) let vent: (any Vent)?", shelfRequiresLamp ? "@Received let lamp: Lamp" : "@Received(onlyIfAvailable: true) let lamp: Lamp?"]),
			],
			middle: [
				("CapFill", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let lamp: Lamp"]),
				("HatFill", ["@Instantiated let den: Instantiator<Den>"]),
				("Den", ["@Instantiated let room: Instantiator<Room>"]),
				("House", ["@Instantiated let den: Instantiator<Den>"]),
			],
			readsOnlyIfAvailable: fillTakesOptionalLamp,
		)
	}

	/// Of `Room`’s two nooks one makes a lamp, and `Den`’s place is a builder.
	private static var oneWayMakesNoLamp: LibraryOwnTreeApp {
		SafeDIToolLibraryValueLeftOutOfLevelTests.Loop.app(
			kit: [
				("Room", ["@Instantiated let nookBuilder: Instantiator<Nook>", "@Instantiated let bareNookBuilder: Instantiator<BareNook>", "@Instantiated(fulfilledByType: \"CapFill\") let cap: ErasedInstantiator<(), any Cap>"]),
				("Nook", ["@Instantiated let lamp: Lamp", "@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				("BareNook", ["@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				("Shelf", ["@Received let lamp: Lamp", "@Instantiated let hat: any Hat"]),
			],
			middle: [
				("CapFill", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Instantiator<Room>"]),
				("HatFill", ["@Instantiated let den: Instantiator<Den>"]),
				("Den", ["@Instantiated(fulfilledByType: \"GrilleFill1\") let vent: ErasedInstantiator<(), any Vent>", "@Instantiated let room: Instantiator<Room>"]),
				("House", ["@Instantiated let room: SendableInstantiator<Room>"]),
			],
		)
	}

	/// The number of the line of `module`’s file on which `type` declares its lamp.
	private static func line(ofLampIn type: String, of module: ModuleFixture) -> Int {
		let lines = module.swiftFileContentByFilePath["\(module.name).swift"]!.split(separator: "\n", omittingEmptySubsequences: false)
		let start = lines.firstIndex { $0.contains("final class \(type):") }!
		return lines[start...].firstIndex { $0.contains(" let lamp: ") }! + 1
	}

	/// Compiles `app` in its modules and in one, and expects the same objects in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}
}
