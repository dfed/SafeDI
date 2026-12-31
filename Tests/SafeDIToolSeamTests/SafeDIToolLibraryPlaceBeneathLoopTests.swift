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

	@Test(arguments: SafeDIToolLibraryValueLeftOutOfLevelTests.Loop.allCases.filter { $0 != .placeIsSendableBuilder && $0 != .wayBackIsSendableBuilder }, [(librariesAround: 1, reversed: false), (1, true), (3, false), (3, true)])
	mutating func generate_throwsDeclarationBoundOnCycleReentry_whenLibrariesStandBetweenTheLoopAndTheApp(loop: SafeDIToolLibraryValueLeftOutOfLevelTests.Loop, form: (librariesAround: Int, reversed: Bool)) async {
		let modules = Self.app(loop.app(), librariesAround: form.librariesAround).modules(reversed: form.reversed)
		let (opening, reopening, remade, builder): (String, String, String, String) = switch loop {
		case .placeIsSendableBuilder, .wayBackIsSendableBuilder:
			preconditionFailure("Its value is lost at the `@Sendable` function, which the next test names.")
		case .roomIsBehindSendableBuilder:
			("`Shelf` instantiates `hat: any Hat`", "Shelf", "Room", "SendableBuilder")
		case .shelfReceivesLampOnlyIfAvailable:
			("`House` instantiates `den: Instantiator<Den>`", "HatFill", "Den", "Builder")
		case .shelfRequiresLampFromAbove:
			("`House` instantiates `den: Instantiator<Den>`", "HatFill", "Den", "Builder")
		case .denIsBehindLoft:
			("`House` instantiates `den: SendableInstantiator<Den>`", "HatFill", "Den", "SendableBuilder")
		case .capIsBeneathSendableDen:
			("`House` instantiates `room: Instantiator<Room>`", "CapFill", "Room", "SendableBuilder")
		case .nookOpensRoomAgainBesideHall:
			("`Room` instantiates `hat: ErasedInstantiator<(), any Hat>`", "Room", "Room", "SendableBuilder")
		}
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):\(6 + form.librariesAround):2: error: `VentFill` receives `lamp: Lamp`, which `\(loop.maker)` declares between where \(opening) and where `\(reopening)` instantiates it again. Inline, the `\(remade)` built again receives `\(loop.maker)`’s `lamp`, but SafeDI can hand the builder for `GrilleFill\(form.librariesAround)`’s `grille: any Grille\(form.librariesAround)` (`grille` of `grille\(form.librariesAround)\(builder)`) the `lamp` of an earlier level of that cycle. Move `VentFill` to module `Upper\(form.librariesAround)` or a module that `Upper\(form.librariesAround)` lists among its SafeDI dependencies.
			\(fixtures[loop.makerModule]!["\(loop.makerModule).swift"]):\(Self.line(ofLampIn: loop.maker, of: modules.first { $0.name == loop.makerModule }!)):2: note: `\(loop.maker)` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The place or the way round is a `Sendable` builder, whose function holds none of the lamps made outside it, so the error names
	/// that function.
	@Test(arguments: [(loop: SafeDIToolLibraryValueLeftOutOfLevelTests.Loop.placeIsSendableBuilder, opened: "vent: SendableErasedInstantiator<(), any Vent>"), (.wayBackIsSendableBuilder, "hat: SendableErasedInstantiator<(), any Hat>")], [(librariesAround: 1, reversed: false), (1, true), (3, false), (3, true)])
	mutating func generate_throwsDeclarationOutsideSendableFunction_whenLibrariesStandBetweenTheAppAndLoopThroughSendableBuilder(way: (loop: SafeDIToolLibraryValueLeftOutOfLevelTests.Loop, opened: String), form: (librariesAround: Int, reversed: Bool)) async {
		let (librariesAround, reversed) = form
		let modules = Self.app(way.loop.app(), librariesAround: librariesAround).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):\(6 + librariesAround):2: error: `VentFill` receives `lamp: Lamp`, which `\(way.loop.maker)` declares outside the `@Sendable` function that builds `\(way.opened)`, and SafeDI hands the builder for `GrilleFill\(librariesAround)`’s `grille: any Grille\(librariesAround)` (`grille` of `grille\(librariesAround)SendableBuilder`) only what that function binds. Move `VentFill` to module `Upper\(librariesAround)` or a module that `Upper\(librariesAround)` lists among its SafeDI dependencies.
			\(fixtures[way.loop.makerModule]!["\(way.loop.makerModule).swift"]):\(Self.line(ofLampIn: way.loop.maker, of: modules.first { $0.name == way.loop.makerModule }!)):2: note: `\(way.loop.maker)` declares `lamp: Lamp` here.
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

	/// The same app, but `GrilleFill1`’s place, the `Sendable` builder that lacks the lamp, is filled by a further library, whose own
	/// place takes no such builder. What fills that place is built inside the same function, so it lacks the lamp too.
	@Test(arguments: [2, 3], [false, true])
	mutating func generate_throwsUncarriedDeclaration_whenFurtherLibraryFillsThePlaceThatLacksTheLamp(librariesAround: Int, reversed: Bool) async {
		let modules = Self.app(Self.onlyLevelHoldsLamp, librariesAround: librariesAround, firstPlaceIsSendableBuilder: true).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):\(6 + librariesAround):2: error: `VentFill` receives `lamp: Lamp`, which `CapFill` declares in `House`’s tree. SafeDI hands it to what fills `HatFill`’s `vent: any Vent`, but not to the builder for `GrilleFill\(librariesAround)`’s `grille: any Grille\(librariesAround)` (`grille` of `grille\(librariesAround)SendableBuilder`) beneath it. Move `VentFill` to module `Upper\(librariesAround)` or a module that `Upper\(librariesAround)` lists among its SafeDI dependencies.
			\(fixtures["Middle"]!["Middle.swift"]):\(Self.line(ofLampIn: "CapFill", of: modules.first { $0.name == "Middle" }!)):2: note: `CapFill` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same app, but each library makes a lamp for its own place, so nothing beneath the `Sendable` builder needs the loop’s.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenFurtherLibraryMakesOneBeneathThePlaceThatLacksIt(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(Self.onlyLevelHoldsLamp, librariesAround: 2, makesLamp: true, firstPlaceIsSendableBuilder: true), reversed: reversed)
	}

	/// `CapFill` opens `Room` again, which takes no lamp from it, but the function that builds that `Room` captures the lamp of its
	/// round. With plain builders alone, the builder of `GrilleFill1`’s place is made there.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenPlainBuilderBeneathCapturesTheLampThatReenteredRoomLeavesOut(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(Self.nookMakesLampBeforeRoomOpensAgain, librariesAround: 1), reversed: reversed)
	}

	/// The same app, but `GrilleFill1`’s place is a `Sendable` builder, whose function captures no lamp of the round.
	@Test(arguments: [false, true])
	mutating func generate_throwsFieldOfReenteredPlace_whenSendableBuilderBeneathNeedsTheLampThatReenteredRoomLeavesOut(reversed: Bool) async {
		let modules = Self.app(Self.nookMakesLampBeforeRoomOpensAgain, librariesAround: 1, lastPlaceIsSendableBuilder: true).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:2: error: `VentFill` receives `lamp: Lamp`, which the builder for `Nook`’s `cap: ErasedInstantiator<(), any Cap>` (`cap` of `capFill_CapBuilder`) carries from `Nook`, and that builder’s fill instantiates `Room` again (`room`). Inline, `VentFill` would read `Nook`’s `lamp` inside that `Room`, but the call passes the builder on as module `Middle` fills it, whose scope there does not carry `lamp`, so `VentFill` would get another value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or move the type that fulfills `Hat`, and the types it instantiates, to module `Kit` or a module that `Kit` lists among its SafeDI dependencies.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What `generate_throwsUncarriedDeclaration_whenOnlyLevelAboveThePlaceHoldsTheLamp`’s error advises.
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

	/// `CapFill` makes a lamp and opens the next `Room`, whose `HatFill` receives it. `Middle` hands the lamp to `HatFill` itself, and
	/// only its levels hold it for the place beneath, whose `Sendable` builder is made outside them.
	@Test(arguments: [false, true], [false, true])
	mutating func generate_throwsUncarriedDeclaration_whenTypeAroundThePlaceReceivesTheLampOfItsRound(onlyIfAvailable: Bool, reversed: Bool) async {
		let modules = Self.app(Self.hatFillReceivesLamp(onlyIfAvailable: onlyIfAvailable), librariesAround: 1, lastPlaceIsSendableBuilder: true).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:2: error: `VentFill` receives `lamp: Lamp`, which `CapFill` declares in `House`’s tree. SafeDI hands it to what fills `HatFill`’s `vent: any Vent`, but not to the builder for `GrilleFill1`’s `grille: SendableErasedInstantiator<(), any Grille1>` (`grille` of `ventFill_Grille1SendableBuilder`) beneath it. Move `VentFill` to module `Upper1` or a module that `Upper1` lists among its SafeDI dependencies.
			\(fixtures["Middle"]!["Middle.swift"]):\(Self.line(ofLampIn: "CapFill", of: modules.first { $0.name == "Middle" }!)):2: note: `CapFill` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same app with a plain place beneath, whose builder is made where the levels of its round are read.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenTypeAroundPlainPlaceReceivesTheLampOfItsRound(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(Self.hatFillReceivesLamp(onlyIfAvailable: false), librariesAround: 1), reversed: reversed)
	}

	/// Each `Room` is opened with a lamp and opens its `Shelf` through a `Sendable` builder. The builder of `HatFill`’s place is made
	/// inside the function that builds the shelf, where `Room`’s level holds the lamp of that round.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenPlainPlaceIsBehindSendableBuilderOfRoomOpenedWithOne(reversed: Bool) async throws {
		try await compareWithOneModule(Self.roomIsOpenedWithLamp(hat: "any Hat"), reversed: reversed)
	}

	/// The same app, but `HatFill` is behind a `Sendable` builder itself, so the builder of its place is made outside that function
	/// and holds the app’s lamp in every round.
	@Test(arguments: [false, true])
	mutating func generate_throwsUncarriedDeclaration_whenPlaceIsSendableBuilderOfRoomOpenedWithLamp(reversed: Bool) async {
		let modules = Self.roomIsOpenedWithLamp(hat: "SendableErasedInstantiator<(), any Hat>").modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:2: error: `VentFill` receives `lamp: Lamp`, which `Room` declares in `Back`’s tree. SafeDI hands it to what fills `Shelf`’s `hat: SendableErasedInstantiator<(), any Hat>`, but not to the builder for `HatFill`’s `vent: any Vent` (`vent` of `ventSendableBuilder`) beneath it. Move `VentFill` to module `Middle` or a module that `Middle` lists among its SafeDI dependencies.
			\(fixtures["Kit"]!["Kit.swift"]):\(Self.line(ofLampIn: "Room", of: modules.first { $0.name == "Kit" }!)):2: note: `Room` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// One way to `Shelf` hands on `Nook0`’s lamp and the other the caller’s, only if available. `Nook0` alone makes one, and each
	/// round’s level is opened in that round, so the place beneath gets the nearest lamp on both ways.
	@Test(arguments: [1, 2], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenOneTypeAloneMakesOneAndTheOtherWayHandsOnTheCallersOnlyIfAvailable(librariesAround: Int, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(Self.oneNookMakesLampForShelfThatTakesOptionalOne, librariesAround: librariesAround), reversed: reversed)
	}

	/// Nothing opens itself again. `House` only receives a lamp, so its levels hold the one that the app makes, which `VentFill` reads
	/// there itself. The place beneath is a `Sendable` builder, whose function takes nothing from those levels.
	@Test(arguments: [1, 2], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsThePlaceTheAppsLamp_whenLibraryTypeAroundItOnlyReceivesOne(librariesAround: Int, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(Self.houseReceivesLamp, librariesAround: librariesAround, lastPlaceIsSendableBuilder: true), reversed: reversed)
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
		#expect(steps == [1_051, 1_061, 1_081, 1_121])
		#expect(steps[3] - steps[2] <= 2 * (steps[2] - steps[1]))
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `app` with `count` libraries between `Middle` and the app. The first fills the place `vent` with a type that has a place of its
	/// own, each further one the place of the one before, and each opens the library type of the one before.
	/// - Parameters:
	///   - makesLamp: Whether each of the types that fill those places makes a lamp.
	///   - firstPlaceIsSendableBuilder: Whether the place that the second of at least two libraries fills is a `Sendable` builder.
	///   - lastPlaceIsSendableBuilder: Whether the place that the app fills is a `Sendable` builder.
	///   - lastPlaceIsFilledByItsLibrary: Whether `VentFill` stands in the last of those libraries.
	private static func app(_ app: LibraryOwnTreeApp, librariesAround count: Int, makesLamp: Bool = false, firstPlaceIsSendableBuilder: Bool = false, lastPlaceIsSendableBuilder: Bool = false, lastPlaceIsFilledByItsLibrary: Bool = false) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.type
		let libraries = (1...count).map { number in
			let (place, inner) = number == 1 ? ("Vent", "House") : ("Grille\(number - 1)", "Tower\(number - 1)")
			let grille = lastPlaceIsSendableBuilder && number == count || firstPlaceIsSendableBuilder && number == 1
				? "@Instantiated(fulfilledByType: \"\(number == count ? "VentFill" : "GrilleFill\(number + 1)")\") let grille: SendableErasedInstantiator<(), any Grille\(number)>"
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
	private static let onlyLevelHoldsLamp: LibraryOwnTreeApp = SafeDIToolLibraryValueLeftOutOfLevelTests.Loop.app(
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

	private static let oneNookMakesLampForShelfThatTakesOptionalOne: LibraryOwnTreeApp = SafeDIToolLibraryValueLeftOutOfLevelTests.Loop.app(
		kit: [
			("Room", ["@Instantiated let nook1Builder: Instantiator<Nook1>", "@Instantiated let nook0Builder: Instantiator<Nook0>"]),
			("Nook0", ["@Instantiated let shelfBuilder: Instantiator<Shelf>", "@Instantiated let lamp: Lamp"]),
			("Nook1", ["@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
			("Shelf", ["@Instantiated let hat: any Hat", "@Instantiated let vent: any Vent", "@Received(onlyIfAvailable: true) let lamp: Lamp?"]),
		],
		middle: [
			("HatFill", ["@Instantiated let den: Instantiator<Den>"]),
			("Den", ["@Instantiated let room: Room"]),
			("House", ["@Instantiated let den: SendableInstantiator<Den>"]),
		],
	)

	private static let houseReceivesLamp: LibraryOwnTreeApp = SafeDIToolLibraryValueLeftOutOfLevelTests.Loop.app(
		kit: [
			("Room", ["@Instantiated let nook: Nook"]),
			("Nook", ["@Instantiated let vent: any Vent"]),
		],
		middle: [
			("Den", ["@Instantiated let room: Room"]),
			("House", ["@Instantiated let den: Den", "@Received(onlyIfAvailable: true) let lamp: Lamp?"]),
		],
		readsOnlyIfAvailable: true,
	)

	/// `Room`’s two places are filled by `Middle`: `CapFill` opens the next `Room` and makes a lamp, and `HatFill` receives one.
	private static func hatFillReceivesLamp(onlyIfAvailable: Bool) -> LibraryOwnTreeApp {
		SafeDIToolLibraryValueLeftOutOfLevelTests.Loop.app(
			kit: [
				("Room", ["@Instantiated let hat: any Hat", "@Instantiated let cap: any Cap"]),
			],
			middle: [
				("CapFill", ["@Instantiated let lamp: Lamp", "@Instantiated let roomBuilder: Instantiator<Room>"]),
				("HatFill", [onlyIfAvailable ? "@Received(onlyIfAvailable: true) let lamp: Lamp?" : "@Received let lamp: Lamp", "@Instantiated let vent: any Vent"]),
				("House", ["@Instantiated let room: Room"]),
			],
		)
	}

	/// `Room` takes the lamp of its round from the call that opens it, and `Back`, a library type between `Kit` and `Middle`, makes
	/// that call. The walk opens six rounds, each with a lamp of its own.
	private static func roomIsOpenedWithLamp(hat: String) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.type
		let hatOfShelf = hat == "any Hat" ? "shelf.hat" : "shelf.hat.instantiate()"
		return LibraryOwnTreeApp(
			name: "room is opened with a lamp",
			text: """
			// module: Kit package: shop
			public protocol Hat: AnyObject, Sendable {}
			public protocol Vent: AnyObject, Sendable {}
			\(type("Lamp", false, false, nil, nil, []))
			\(type("Room", true, false, nil, nil, ["@Forwarded let lamp: Lamp", "@Instantiated let shelfBuilder: SendableInstantiator<Shelf>"]))
			\(type("Shelf", false, false, nil, nil, ["@Received let lamp: Lamp", "@Instantiated\(hat == "any Hat" ? "" : "(fulfilledByType: \"HatFill\")") let hat: \(hat)"]))
			// module: Corridor package: shop
			import Kit
			\(type("Back", true, false, nil, nil, ["@Instantiated let roomBuilder: Instantiator<Room>"]))
			// module: Middle package: shop
			import Corridor
			import Kit
			\(type("HatFill", false, false, "Hat", "(any Hat)", ["@Instantiated let vent: any Vent", "@Instantiated let backBuilder: Instantiator<Back>"]))
			\(type("House", true, false, nil, nil, ["@Instantiated let backBuilder: Instantiator<Back>"]))
			// module: App package: shop
			import Corridor
			import Kit
			import Middle
			\(type("VentFill", false, false, "Vent", "(any Vent)", ["@Received let lamp: Lamp"]))
			\(type("Root", false, true, nil, nil, ["@Instantiated let lamp: Lamp", "@Instantiated let house: Instantiator<House>"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: """
			{
				var back = Root().house.instantiate().backBuilder.instantiate()
				var rooms = [Room]()
				var fills = [HatFill]()
				for _ in 0..<6 {
					let room = back.roomBuilder.instantiate(Lamp())
					let shelf = room.shelfBuilder.instantiate()
					let fill = \(hatOfShelf) as! HatFill
					rooms.append(room)
					fills.append(fill)
					back = fill.backBuilder.instantiate()
				}
				return (rooms, fills)
			}()
			""",
		)
	}

	/// `Nook` makes a lamp in each round and hands it to its place, whose fill opens `Room` again without it.
	private static let nookMakesLampBeforeRoomOpensAgain: LibraryOwnTreeApp = SafeDIToolLibraryValueLeftOutOfLevelTests.Loop.app(
		kit: [
			("Room", ["@Instantiated let nookBuilder: Instantiator<Nook>", "@Instantiated let hat: any Hat"]),
			("Nook", ["@Instantiated let lamp: Lamp", "@Instantiated(fulfilledByType: \"CapFill\") let cap: ErasedInstantiator<(), any Cap>"]),
		],
		middle: [
			("CapFill", ["@Instantiated let room: Instantiator<Room>"]),
			("HatFill", ["@Instantiated let vent: any Vent"]),
			("House", ["@Instantiated let room: Room"]),
		],
	)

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
