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

/// An app whose type fills a library’s place and opens a second library type, whose place another type of the app fills. That
/// second fill reads the nearest `lamp` above it, which is a value the first library declares and can’t hand out. `Town`,
/// which opens the second library type itself too, is what hid this: SafeDI looked at the second fill there alone, and it
/// silently got the root’s lamp inside the first fill.
struct SafeDIToolLibraryPlaceFilledInsideFillTests: ~Copyable {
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

	@Test(arguments: OpensHall.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampLibraryKeepsToItself_whenFillStandsInsideFillAndLibraryOpensItsPlaceToo(opens: OpensHall, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):12:5: error: `Picture` receives `lamp: Lamp`, which `House` builds where it calls `Room`, but `House` passes the builder for `Room`’s `viewBuilder: ErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingBuilder`) on from its own caller, which cannot hand it `House`’s values. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or move `View` and the types it instantiates to module `Houses` or a module that `Houses` lists among its SafeDI dependencies, so `House` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 22 : 21):5: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.text(opens: opens)).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The line the error names cures it: `Room` receives the lamp, so its builder hands it on.
	@Test(arguments: OpensHall.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillInsideFillTheNearestLamp_whenLibrarysTypeReceivesIt(opens: OpensHall, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(text: Self.text(opens: opens, lampOfRoom: "Lamp"), opens: opens, reversed: reversed)
	}

	/// The builder hands `Room`’s optional lamp on, which gives nothing to a type that requires one: the lamp of `Root` would
	/// silently take its place.
	@Test(arguments: OpensHall.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsOnlyOptionalLampHandedOn_whenLibrarysTypeReceivesItOnlyIfAvailable(opens: OpensHall, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):12:5: error: `Picture` receives `lamp: Lamp`, which SafeDI hands the builder for `Room`’s `viewBuilder: ErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingBuilder`) only as `lamp: Lamp?`, since `Room`’s tree receives it only if available. Declare `@Received let lamp: Lamp` on `Room`, or receive it on `Picture` with `@Received(onlyIfAvailable: true) let lamp: Lamp?`.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 10 : 11):5: note: `Room` receives `lamp: Lamp?` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.text(opens: opens, lampOfRoom: "Lamp?")).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The other line that error names: `Picture` receives the lamp only if available, too.
	@Test(arguments: OpensHall.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillInsideFillTheNearestLamp_whenBothReceiveItOnlyIfAvailable(opens: OpensHall, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(text: Self.text(opens: opens, lampOfRoom: "Lamp?", lampOfPicture: "Lamp?"), opens: opens, reversed: reversed)
	}

	/// A lamp of the first fill’s own is nearer than the library’s, so nothing is left out.
	@Test(arguments: OpensHall.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillInsideFillTheOuterFillsLamp_whenOuterFillBuildsOne(opens: OpensHall, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(text: Self.text(opens: opens, isLampBuiltByView: true), opens: opens, reversed: reversed)
	}

	/// `House` receives the lamp it hands the place that `Room` fills, so the lamp is the one above `House`, which the caller
	/// of `Street` reads itself: a type beneath `Room` that receives it is no error, which is what the message
	/// asks for where `House` builds it.
	@Test(arguments: ["", "Sendable"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheCallersLamp_whenLibraryTypeBetweenHandsItsPlaceALampItReceives(erasure: String, reversed: Bool) async throws {
		let app = Self.app(text: Self.textOfPlaceFilledByLibrary(erasure: erasure, isLampBuiltByHouse: false), openedValues: """
		{
			let root = Root()
			let room = root.street.house.den as! Room
			return [root.lamp, root.street.house.lamp, (room.viewBuilder.instantiate() as! View).lamp] as [Any]
		}()
		""")
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampLibraryKeepsToItself_whenLibraryTypeBetweenHandsItsPlaceALampItBuilds(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):22:5: error: `View` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `viewBuilder: SendableErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingSendableBuilder`) on from its own caller, which cannot hand it that value. Instantiate `lamp` outside `Street` and declare `@Received let lamp: Lamp` on `Street`, so the builder’s caller reads its own, or move `View` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 11 : 10):5: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfPlaceFilledByLibrary(erasure: "Sendable", isLampBuiltByHouse: true)).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Hall` stands in a loop that goes round inside the fill of `Porch`’s place and outside it, so the walk for the place of
	/// `Room` comes back into the same fill later, with ways that it hadn’t met there before.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceTheRootsLampOnEachWay_whenLoopGoesRoundInsideTheFillOfAnotherLibraryAndOutsideIt(reversed: Bool) async throws {
		let app = Self.app(text: Self.textOfLoopInsideAndOutsideFill, openedValues: """
		{
			let root = Root()
			func lamp(of attic: Attic) -> Lamp {
				(attic.hallBuilder.instantiate().roomBuilder.instantiate().door as! Gate).lamp
			}
			let attic = root.house.atticBuilder.instantiate()
			let bench = root.house.porchBuilder.instantiate().seat as! Bench
			return [
				root.lamp,
				lamp(of: attic),
				lamp(of: attic.hallBuilder.instantiate().benchBuilder.instantiate().atticBuilder.instantiate()),
				lamp(of: bench.atticBuilder.instantiate()),
				lamp(of: bench.benchBuilder.instantiate().atticBuilder.instantiate()),
				lamp(of: bench.atticBuilder.instantiate().hallBuilder.instantiate().benchBuilder.instantiate().atticBuilder.instantiate()),
			] as [Any]
		}()
		""")
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// Where the builder is plain, the caller’s code makes `House`’s own level around `Room`’s, which hands the fill the lamp.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillInsideFillTheNearestLamp_whenLevelBetweenHandsIt(reversed: Bool) async throws {
		let app = Self.app(text: Self.textOfPlaceFilledByLibrary(erasure: "", isLampBuiltByHouse: true, opensHall: true), openedValues: """
		{
			let root = Root()
			let room = root.street.house.den as! Room
			let view = room.viewBuilder.instantiate() as! View
			return [root.lamp, root.street.house.lamp] + [root.street.hall, view.hall].map { ($0.wallBuilder.instantiate() as! Picture).lamp } as [Any]
		}()
		""")
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// A `Sendable` builder captures `Room`’s level alone, so nothing hands the fill inside it `House`’s lamp.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampLibraryKeepsToItself_whenFillStandsInsideSendableFillOfPlaceAnotherLibraryFills(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):13:5: error: `Picture` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `viewBuilder: SendableErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingSendableBuilder`) on from its own caller, which cannot hand it that value. Instantiate `lamp` outside `Street` and declare `@Received let lamp: Lamp` on `Street`, so the builder’s caller reads its own, or move `View` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 11 : 10):5: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfPlaceFilledByLibrary(erasure: "Sendable", isLampBuiltByHouse: true, opensHall: true)).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Room` opens its view from a plain builder too, and there `House`’s level hands its lamp on. The view that the `Sendable`
	/// builder opens would still silently get the root’s.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampLibraryKeepsToItself_whenOnlyPlainOneOfTwoBuildersOfThePlaceHandsItOn(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):13:5: error: `Picture` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builders for `Room`’s `porchBuilder: ErasedInstantiator<(), any Viewing>` (`porchBuilder` of `view_ViewingBuilder`) and `Room`’s `viewBuilder: SendableErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingSendableBuilder`) on from its own caller, which cannot hand them that value. Instantiate `lamp` outside `Street` and declare `@Received let lamp: Lamp` on `Street`, so the builders’ caller reads its own, or move `View` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builders itself. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builders, or move `View` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builders itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 11 : 10):5: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfPlaceFilledByLibrary(erasure: "Sendable", isLampBuiltByHouse: true, opensHall: true, opensPorch: true)).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Towns` leaves `Room`’s window `nil`, since its `Pane` receives a lamp that `House` keeps to itself. So nothing builds the
	/// hall inside the pane, and `House`’s lamp is not one that a fill of the hall’s wall could miss.
	@Test(arguments: ["Hall", "SendableInstantiator<Hall>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_acceptsFillInsideFill_whenLibraryLeavesTheOnlyPlaceAroundItNil(hallType: String, reversed: Bool) async throws {
		let app = Self.app(text: Self.textOfHallOpenedInsidePane(hallType: hallType, isLampReceivedByPane: true, isHallOpenedByVillaToo: false)).withLibraryTypesForRoots
		_ = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
	}

	/// `Villa` opens the hall beside a lamp of its own, and nothing leaves that hall out.
	@Test(arguments: ["Hall", "SendableInstantiator<Hall>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampOfTheWayThatIsBuilt_whenLibraryLeavesAnotherWayToThePlaceNil(hallType: String, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):23:5: error: `Picture` receives `lamp: Lamp`, which `Villa` builds above `Town`’s call of `Hall`, but `Town` passes the builder for `Hall`’s `wall: (any Hanging)?` (`wall` of `hangingOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Hall`, so SafeDI hands it to the builder, or move `Frame` and the types it instantiates to module `Towns` or a module that `Towns` lists among its SafeDI dependencies, so `Town` fills the builder itself. With only that receive, `window` of `Room` stays `nil`. To fill it too, declare `@Received let lamp: Lamp` on `Room`.
			\(fixtures["Towns"]!["Towns.swift"]):\(reversed ? 26 : 25):5: note: `Villa` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfHallOpenedInsidePane(hallType: hallType, isLampReceivedByPane: true, isHallOpenedByVillaToo: true)).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Two ways lead to the hall, each beneath a lamp of its own. `House`’s level hands on the first, and nothing `Villa`’s,
	/// whichever `Town` opens first.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampThatNoLevelHandsOn_whenLevelHandsOnTheLampOfAnotherWayToThePlace(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):23:5: error: `Picture` receives `lamp: Lamp`, which `Villa` builds above `Town`’s call of `Hall`, but `Town` passes the builder for `Hall`’s `wall: (any Hanging)?` (`wall` of `hangingOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Hall`, so SafeDI hands it to the builder, or move `Frame` and the types it instantiates to module `Towns` or a module that `Towns` lists among its SafeDI dependencies, so `Town` fills the builder itself. With only that receive, `window` of `Room` stays `nil`. To fill it too, declare `@Received let lamp: Lamp` on `Room`.
			\(fixtures["Towns"]!["Towns.swift"]):\(reversed ? 26 : 25):5: note: `Villa` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfHallOpenedInsidePane(hallType: "Hall", isLampReceivedByPane: false, isHallOpenedByVillaToo: true)).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The receives that the two errors above name fill the window too, and each picture reads the lamp nearest above it: the
	/// one in the pane’s hall `House`’s, the one in the villa’s hall `Villa`’s.
	@Test(arguments: [("Hall", true), ("SendableInstantiator<Hall>", true), ("Hall", false)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachFillTheNearestLamp_whenHallAndRoomReceiveItAsTheErrorAdvises(shape: (hallType: String, isLampReceivedByPane: Bool), reversed: Bool) async throws {
		let app = Self.app(text: Self.textOfHallOpenedInsidePane(hallType: shape.hallType, isLampReceivedByPane: shape.isLampReceivedByPane, isHallOpenedByVillaToo: true, isLampReceivedByHallAndRoom: true), openedValues: """
		{
			let root = Root()
			func lamps(of hall: Hall) -> [Any] {
				[hall.lamp, ((hall.wall as! Frame).gallery.spotBuilder.instantiate() as! Picture).lamp]
			}
			let house = root.town.street.block.houseBuilder.instantiate() as! House
			let pane = (house.den as! Room).window as! Pane
			return [root.lamp, house.lamp, root.town.villa.lamp] + lamps(of: pane.hallBuilder\(shape.hallType == "Hall" ? "" : ".instantiate()")) + lamps(of: root.town.villa.hall) as [Any]
		}()
		""")
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// `Manor` hands the lamp it receives to its own house, and `Wing` has one of its own for another house. One fill serves the
	/// places of both houses and can’t be handed the wing’s lamp, so SafeDI stops the app, whichever of the two `Manor` declares
	/// first, where one of the houses would silently get the root’s lamp.
	@Test(arguments: [
		AppOfManor(),
		AppOfManor(lampOfManor: .receivedOnlyIfAvailable),
		AppOfManor(lampOfManor: .receivedByItsHouseAlone),
		AppOfManor(lampOfWing: .forwarded),
		AppOfManor(lampOfWing: .madeLazily),
		AppOfManor(lampOfWing: .renamed),
		AppOfManor(hasSecondHouse: true),
		AppOfManor(reader: .view),
		AppOfManor(lampOfWing: .madeLazily, reader: .view),
		AppOfManor(place: .builder, reader: .view),
		AppOfManor(place: .optional, reader: .view),
		AppOfManor(lampOfManor: .receivedOnlyIfAvailable, place: .optional, reader: .view),
		AppOfManor(place: .value, reader: .view),
		AppOfManor(lampOfWing: .forwarded, reader: .view),
		AppOfManor(lampOfWing: .forwarded, place: .builder, reader: .view),
		AppOfManor(lampOfWing: .forwarded, place: .optional, reader: .view),
		AppOfManor(lampOfManor: .receivedOnlyIfAvailable, place: .builder, reader: .view),
		AppOfManor(place: .builder, reader: .viewOnlyIfAvailable),
		AppOfManor(place: .builder, isHallOpenedByStreet: false),
		AppOfManor(place: .optional, isHallOpenedByStreet: false),
		AppOfManor(place: .value, isHallOpenedByStreet: false),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampLibraryKeepsToItself_whenOneOfTwoHousesOfTheLibraryTypeIsHandedAnotherLamp(app: AppOfManor, isWingFirst: Bool) async {
		let declarations = Self.app(text: app.text(isWingFirst: isWingFirst))
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):\(app.reader.isReadByView ? 22 : 13):5: error: \(app.errorText)
			\(fixtures["Houses"]!["Houses.swift"]):21:5: note: `Wing` declares `\(app.lampOfWing == .madeLazily ? "lamp: LazilyInstantiated<Lamp>" : "lamp: Lamp")` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: declarations.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Where each way hands on the lamp it received, the fill makes a nearer one or reads none, or the place takes the wing’s, the
	/// apps get what they get in one module. `Room` takes it where it receives the lamp itself, as the error for its plain builder advises, and
	/// a plain builder hands it on to what fills a place inside the fill. Where the app’s fill holds a room of the street’s own
	/// module, `View` reads the lamp although `Manor` hands on only a `Lamp?`: the app always makes one, and reads its own.
	@Test(arguments: [
		AppOfManor(lampOfWing: .received),
		AppOfManor(lampOfWing: .received, place: .builder),
		AppOfManor(lampOfWing: .received, reader: .view),
		AppOfManor(lampOfWing: .received, place: .optional, reader: .view),
		AppOfManor(reader: .viewThatMakesTheLamp),
		AppOfManor(lampOfWing: .madeLazily, reader: .viewThatMakesTheLamp),
		AppOfManor(place: .builder),
		AppOfManor(place: .builder, reader: .view, isLampReceivedByRoom: true),
		AppOfManor(place: .optional, reader: .view, isLampReceivedByRoom: true),
		AppOfManor(reader: .nobody),
		AppOfManor(place: .value),
		AppOfManor(lampOfWing: .madeLazily, place: .builder),
		AppOfManor(lampOfManor: .receivedOnlyIfAvailable, place: .builder, reader: .view, isRoomInStreets: true),
		AppOfManor(lampOfManor: .receivedOnlyIfAvailable, place: .optional, reader: .view, isRoomInStreets: true),
		AppOfManor(lampOfManor: .receivedOnlyIfAvailable, place: .value, reader: .view, isRoomInStreets: true),
		AppOfManor(lampOfManor: .receivedOnlyIfAvailable, place: .builder, reader: .viewOnlyIfAvailable, isRoomInStreets: true),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillInsideFillTheLampOfOneModule_whenThePlaceOfEachHouseOfTheLibraryTypeTakesItsLamp(app: AppOfManor, isWingFirst: Bool) async throws {
		let declarations = Self.app(text: app.text(isWingFirst: isWingFirst), openedValues: """
		{
			let root = Root()
			let manor = root.street.manor
			return [root.lamp] + [manor.house, manor.wing.house].flatMap { house in
				let view = \(app.place.view)
				return \(app.reader.lampsRead)
			} as [Any]
		}()
		""")
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: declarations.name, modules: declarations.modules(reversed: false), oneModule: declarations.oneModule(reversed: false), probe: declarations.probe, filesToDelete: &files)
	}

	/// `Street` builds `Manor`, which builds `House`, both library types, and the place of `House` is `Street`’s to pass up. What
	/// they receive of the lamp comes from the app, so the fill inside `Room`’s `Sendable` builder reads the root’s lamp, as in
	/// one module.
	@Test(arguments: [
		AppOfLibraryTypesInARow(),
		AppOfLibraryTypesInARow(lampOfManor: .absent),
		AppOfLibraryTypesInARow(lampOfHouse: .receivedOnlyIfAvailable),
		AppOfLibraryTypesInARow(hasCottageBetween: true),
		AppOfLibraryTypesInARow(lampOfManor: .absent, hasCottageBetween: true),
		AppOfLibraryTypesInARow(lampOfWing: .received),
		AppOfLibraryTypesInARow(lampOfWing: .absent),
		AppOfLibraryTypesInARow(isLampReadByView: true),
		AppOfLibraryTypesInARow(isLampReadOnlyIfAvailable: true),
		AppOfLibraryTypesInARow(isHallOpenedByStreet: false),
		AppOfLibraryTypesInARow(isManorTheOnlyLibraryOfHouses: true, isRoomBuiltByStreet: true),
		AppOfLibraryTypesInARow(lampOfWing: .received, isManorTheOnlyLibraryOfHouses: true, isRoomBuiltByStreet: true),
		AppOfLibraryTypesInARow(lampOfWing: .received, isLampReadByRoom: true, isManorTheOnlyLibraryOfHouses: true, isRoomBuiltByStreet: true),
		AppOfLibraryTypesInARow(isLampReadOnlyIfAvailable: true, isManorTheOnlyLibraryOfHouses: true, isRoomBuiltByStreet: true),
		AppOfLibraryTypesInARow(lampOfWing: .received, lampOfStreet: .received, isManorTheOnlyLibraryOfHouses: true, isRoomBuiltByStreet: true),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillInsideSendableFillTheCallersLamp_whenLibraryTypesInARowOnlyReceiveIt(app: AppOfLibraryTypesInARow, reversed: Bool) async throws {
		let declarations = Self.app(text: app.text, openedValues: app.openedValues)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: declarations.name, modules: declarations.modules(reversed: reversed), oneModule: declarations.oneModule(reversed: reversed), probe: declarations.probe, filesToDelete: &files)
	}

	/// A lamp that one of the library types makes or is forwarded isn’t the app’s, and no fill inside `Room`’s `Sendable` builder
	/// can be handed it. The error names the type that declares it, wherever in the row it stands and whichever way to the
	/// place comes first.
	@Test(arguments: [
		AppOfLibraryTypesInARow(lampOfManor: .made),
		AppOfLibraryTypesInARow(lampOfManor: .forwarded),
		AppOfLibraryTypesInARow(lampOfHouse: .made),
		AppOfLibraryTypesInARow(lampOfHouse: .forwarded),
		AppOfLibraryTypesInARow(lampOfManor: .absent, lampOfHouse: .forwarded),
		AppOfLibraryTypesInARow(lampOfManor: .made, hasCottageBetween: true),
		AppOfLibraryTypesInARow(lampOfManor: .forwarded, hasCottageBetween: true),
		AppOfLibraryTypesInARow(lampOfHouse: .forwarded, hasCottageBetween: true),
		AppOfLibraryTypesInARow(lampOfWing: .made),
		AppOfLibraryTypesInARow(lampOfWing: .forwarded),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampLibraryKeepsToItself_whenOneOfLibraryTypesInARowDeclaresIt(app: AppOfLibraryTypesInARow, reversed: Bool) async {
		let modules = Self.app(text: app.text).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):\(Self.line(ofLampIn: "Picture", module: "App", of: modules)):5: error: `Picture` receives `lamp: Lamp`, which `\(app.typeDeclaringLamp)` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `viewBuilder: SendableErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingSendableBuilder`) on from its own caller, which cannot hand it that value. Instantiate `lamp` outside `Street` and declare `@Received let lamp: Lamp` on `Street`, so the builder’s caller reads its own, or move `View` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(Self.line(ofLampIn: app.typeDeclaringLamp, module: "Houses", of: modules)):5: note: `\(app.typeDeclaringLamp)` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Door` hands what leads to each room it opens the pass it is forwarded, so the guest that fills the room’s place inside
	/// `Frame`’s panel reads that one, and never `Frame`’s.
	@Test(arguments: [
		ForwardedPassApp(forwarded: .room, isDoorAtRoot: false, isDoorBeneathGate: false, isGuestLazy: true, isDoorInModuleBetween: false, readsPassOnlyIfAvailable: false),
		ForwardedPassApp(forwarded: .hall, isDoorAtRoot: true, isDoorBeneathGate: true, isGuestLazy: false, isDoorInModuleBetween: true, readsPassOnlyIfAvailable: true),
		ForwardedPassApp(forwarded: .attic, isDoorAtRoot: true, isDoorBeneathGate: false, isGuestLazy: true, isDoorInModuleBetween: false, readsPassOnlyIfAvailable: false),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillInsideSendableFillThePassItsRoomIsForwarded_whenLibraryAroundTheOuterFillBuildsAnother(forwardedPass: ForwardedPassApp, reversed: Bool) async throws {
		let app = Self.app(text: forwardedPass.text, openedValues: forwardedPass.openedValues)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	@Test(arguments: ForwardedPassApp.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_acceptsFillInsideSendableFill_whenEveryWayToItsPlaceHandsTheValueItReads(forwardedPass: ForwardedPassApp, reversed: Bool) async throws {
		_ = try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: forwardedPass.text).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
	}

	/// `Door` opens a `Room` and a `Loft`, each with a pass that it is forwarded, and one type of the app fills the place of both.
	/// The guest of each reads the pass of its own, never `Frame`’s.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachFillThePassOfItsPlace_whenDoorOpensTwoTypesThatAreForwardedAPass(reversed: Bool) async throws {
		let app = Self.app(text: Self.textOfRoomAndLoft, openedValues: """
		{
			let passes = (0..<4).map { _ in Pass() }
			func guests(of door: Door, _ first: Pass, _ second: Pass) -> [LiveGuest] {
				[door.roomBuilder.instantiate(first).guest.instance as! LiveGuest, door.loftBuilder.instantiate(second).guest.instance as! LiveGuest]
			}
			let outside = guests(of: Root().door, passes[0], passes[1])
			let inside = outside.flatMap { guests(of: ($0.frame.panel.instance as! LivePanel).door, passes[2], passes[3]) }
			return passes + (outside + inside).flatMap { [$0.pass, $0.frame.pass] }
		}()
		""")
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// `Region` opens the room in `Yard`, whose lamp nothing hands on, and through `Town`, another library that passes the place
	/// up and whose `House` hands its lamp on. The picture in the yard’s room would silently get the root’s lamp, whichever of
	/// the two `Region` lists first.
	@Test(arguments: MultiModuleIntegration.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampLibraryKeepsToItself_whenAnotherLibraryOnAnotherWayHandsOnItsOwn(integration: MultiModuleIntegration, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(ofModule: "App", fixtures: fixtures, integration: integration)):12:5: error: `Picture` receives `lamp: Lamp`, which `Yard` builds above `Region`’s call of `Room`, but `Region` passes the builder for `Room`’s `view: any Viewing` (`view` of `viewingBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or move `View` and the types it instantiates to module `Regions` or a module that `Regions` lists among its SafeDI dependencies, so `Region` fills the builder itself.
			\(Self.path(ofModule: "Regions", fixtures: fixtures, integration: integration)):\(reversed ? 12 : 13):5: note: `Yard` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfRegion(isRoomOpenedByYard: true)).modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Where both ways lead through a `House`, each picture gets the lamp of its own.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillInsideFillTheNearestLamp_whenLibrariesOnBothWaysHandOnTheirOwn(reversed: Bool) async throws {
		let app = Self.app(text: Self.textOfRegion(isRoomOpenedByYard: false), openedValues: """
		{
			let root = Root()
			let houses = [root.region.yardBuilder.instantiate(), root.region.townBuilder.instantiate().house]
			return [root.lamp] + houses.flatMap { house in
				let view = (house.den as! Room).view as! View
				return [house.lamp, (view.hallBuilder.instantiate().wallBuilder.instantiate() as! Picture).lamp]
			} as [Any]
		}()
		""")
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// The `Room` around the picture is forwarded a lamp of its own, which is nearer than the one that `House` declares.
	@Test(arguments: ForwardedLampApp.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillInsideSendableFillTheForwardedLamp_whenLibraryTypeAboveItsRoomDeclaresAnother(forwardedLamp: ForwardedLampApp, reversed: Bool) async throws {
		let app = Self.app(text: Self.textOfForwardedLamp(forwardedLamp), openedValues: """
		{
			let root = Root()
			let house = root.town.houseBuilder.instantiate()\(forwardedLamp == .manorAboveHouse ? ".house" : "")
			let lamp = Lamp()
			let room = house.denBuilder.instantiate(lamp)\(forwardedLamp == .houseOpensRoomItself ? "" : " as! Room")
			let view = room.viewBuilder.instantiate() as! View
			return [root.lamp, lamp, room.lamp] + [root.town.hallBuilder, view.hallBuilder].map { ($0.instantiate().wallBuilder.instantiate() as! Picture).lamp } as [Any]
		}()
		""")
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// The `Room` around the picture is forwarded the lamp inside a wrapper that builds it when it is first read.
	@Test(arguments: ForwardedLampApp.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillInsideSendableFillTheLampInsideForwardedWrapper_whenLibraryTypeAboveItsRoomDeclaresAnother(forwardedLamp: ForwardedLampApp, reversed: Bool) async throws {
		let app = Self.app(text: Self.textOfForwardedLamp(forwardedLamp, isLampInsideWrapper: true), openedValues: """
		{
			let root = Root()
			let house = root.town.houseBuilder.instantiate()\(forwardedLamp == .manorAboveHouse ? ".house" : "")
			let lamp = SendableLazilyInstantiated { Lamp() }
			let room = house.denBuilder.instantiate(lamp)\(forwardedLamp == .houseOpensRoomItself ? "" : " as! Room")
			let view = room.viewBuilder.instantiate() as! View
			return [root.lamp, lamp.instance] + [root.town.hallBuilder, view.hallBuilder].map { ($0.instantiate().wallBuilder.instantiate() as! Picture).lamp } as [Any]
		}()
		""")
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// The room is forwarded a lamp or none, and the picture gets just that, `nil` too, never `House`’s lamp or the root’s. Where the
	/// room’s place is `Corner`’s, a second `Sendable` builder stands beneath the room.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillInsideSendableFillWhatItsRoomIsForwarded_whenRoomTakesOptionalLamp(isPlaceOfCorner: Bool, reversed: Bool) async throws {
		let app = Self.app(text: Self.textOfForwardedLamp(.anotherLibraryFillsHouse, isLampOptional: true, isPlaceOfCorner: isPlaceOfCorner), openedValues: """
		{
			let root = Root()
			let house = root.town.houseBuilder.instantiate()
			let lamp: Lamp? = Lamp()
			return [root.lamp, house.lamp, lamp as Any] + [lamp, nil].map { forwarded in
				let room = house.denBuilder.instantiate(forwarded) as! Room
				let view = room.\(isPlaceOfCorner ? "cornerBuilder.instantiate()." : "")viewBuilder.instantiate() as! View
				return (view.hallBuilder.instantiate().wallBuilder.instantiate() as! Picture).lamp as Any
			}
		}()
		""")
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// `Room` is forwarded a lamp, but the `Attic` that `House` opens beside it is not, so the picture in the attic would
	/// silently get the root’s lamp.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampLibraryKeepsToItself_whenOnlyOneOfTwoWaysToThePlaceIsForwardedALamp(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):11:5: error: `Picture` receives `lamp: Lamp`, which `House` builds above `Town`’s call of `Attic` and `Room`, but `Town` passes the builders for `Attic`’s `viewBuilder: SendableErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingSendableBuilder`) in `Attic`’s tree and `Room`’s `viewBuilder: SendableErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingSendableBuilder`) in `Room`’s tree on from its own caller, which cannot hand them that value. Instantiate `lamp` outside `Town` and declare `@Received let lamp: Lamp` on `Town`, so the builders’ caller reads its own, or move `View` and the types it instantiates to module `Towns` or a module that `Towns` lists among its SafeDI dependencies, so `Town` fills the builders itself.
			\(fixtures["Core"]!["Core.swift"]):\(reversed ? 24 : 22):5: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfForwardedLamp(.anotherLibraryFillsHouse, isAtticBesideRoom: true)).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Core`’s `Nook` keeps its lamp to itself above the attic, where nothing hands one. `Rooms` has a type of its own, beneath a
	/// room that is forwarded a lamp, which stands on the way to the corner alone: whether it is called `Nook` too changes nothing.
	@Test(arguments: ["Nook", "Recess"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampLibraryKeepsToItself_whenAnotherModulesTypeOfTheNameStandsBeneathAForwardedLamp(other: String, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):11:5: error: `Picture` receives `lamp: Lamp`, which `Nook` builds above `Town`’s call of `Attic` and `Corner`, but `Town` passes the builders for `Attic`’s `viewBuilder: SendableErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingSendableBuilder`) in `Attic`’s tree and `Corner`’s `viewBuilder: SendableErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingSendableBuilder`) in `Corner`’s tree on from its own caller, which cannot hand them that value. Instantiate `lamp` outside `Town` and declare `@Received let lamp: Lamp` on `Town`, so the builders’ caller reads its own, or move `View` and the types it instantiates to module `Towns` or a module that `Towns` lists among its SafeDI dependencies, so `Town` fills the builders itself.
			\(fixtures["Core"]!["Core.swift"]):\(reversed ? 21 : 19):5: note: `Nook` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfNooks(other: other)).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The fill of the window builds `House` again, beneath the `Porch` that declares a lamp of its own. The wall that stands
	/// in the view itself would get another lamp there than inline; the attic beside it hands its wall one of its own.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampOfThePlaceWhoseFillBuildsItsLibraryAgain_whenAnotherWayToThePlaceDeclaresItsOwn(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):10:5: error: `Picture` receives `lamp: Lamp`, which the builder for `Porch`’s `window: any Glazing` (`window` of `glazingBuilder`) carries from `Porch`, and that builder’s fill instantiates `House` again (`houseBuilder`). Inline, `Picture` would read `Porch`’s `lamp` inside that `House`, but the call passes the builder on as module `Towns` fills it, whose scope there does not carry `lamp`, so `Picture` would get another value. Declare `@Received let lamp: Lamp` on `House`, so SafeDI hands it to the builder, or move the type that fulfills `Viewing`, and the types it instantiates, to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfHouseBuiltAgainBeneathItsWindow).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `House` keeps its lamp to itself above `Corner`’s place. `Room`, which fills the house, opens the corner by a `Sendable`
	/// builder, which leaves the house’s level out, beside the corner itself, which takes it in: without the first way the
	/// picture would silently get the root’s lamp there.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampLibraryKeepsToItself_whenOneOfTwoWaysToThePlaceLeavesTheLibrarysLevelOut(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):11:5: error: `Picture` receives `lamp: Lamp`, which `House` builds above `Town`’s call of `Corner`, but `Town` passes the builder for `Corner`’s `view: any Viewing` (`view` of `viewingBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Corner`, so SafeDI hands it to the builder, or move `View` and the types it instantiates to module `Towns` or a module that `Towns` lists among its SafeDI dependencies, so `Town` fills the builder itself.
			\(fixtures["Core"]!["Core.swift"]):\(reversed ? 19 : 18):5: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfCornerOpenedInBothForms).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The guests’ `queue` can’t follow what opens the music into the `Sendable` builder. Of two ways from there to a row’s menu
	/// only the playlist’s makes a queue of its own, so the menu on the other would silently get the root’s, whichever way the
	/// screen declares first.
	@Test(arguments: ["Queue", "Queue?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueDeclaredOutsideSendableFunction_whenOnlyOneOfTwoWaysToThePlaceMakesItsOwn(queueType: String, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):9:5: error: `SongMenuActions` receives `queue: \(queueType)`, which `GuestList` declares outside the `@Sendable` function that builds `guestMenuBuilder: SendableErasedInstantiator<(), any GuestMenu>`, and SafeDI hands the builder for `GuestList`’s `guestMenuBuilder: SendableErasedInstantiator<(), any GuestMenu>` (`guestMenuBuilder` of `openGuestsMusic_GuestMenuSendableBuilder`) only what that function binds. Instantiate `queue` outside `GuestList` and declare `@Received let queue: Queue` on `GuestList`, so the builder’s caller reads its own, or move `OpenGuestsMusic` and the types it instantiates to module `Music` or a module that `Music` lists among its SafeDI dependencies.
			\(fixtures["Music"]!["Music.swift"]):\(reversed ? 48 : 49):5: note: `GuestList` declares `queue: Queue` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: MusicApp.onlyPlaylistMakesQueue.text(queueType: queueType)).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The menus get the queues that they get in one module where the builder is plain, where each way makes a queue, where the
	/// screen is forwarded one, and where the app follows the error’s advice to the end.
	@Test(arguments: MusicApp.allCases.filter { $0 != .onlyPlaylistMakesQueue }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillInsideFillTheQueueOfOneModule_whenEachWayToThePlaceHandsIt(app: MusicApp, reversed: Bool) async throws {
		let app = Self.app(text: app.text(queueType: "Queue"), openedValues: """
		{
			let root = Root()
			let screen = \(app.screen)
			return [root.queue, root.guestList.queue] + [\(app == .eachWayMakesQueue ? "screen.nowPlaying.songRow" : "screen.songRow"), screen.playlist.songRow].map { ($0.songMenu as! SongMenuActions).queue } + [screen.playlist.queue] as [Any]
		}()
		""")
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// Twice the houses, each with a room that is forwarded a lamp, are twice the levels to read.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsReadsOfValuesLeftOutInProportionToTheLevels_whenEachHouseOpensARoomThatIsForwardedALamp() async throws {
		var counts = [Int]()
		for houseCount in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfForwardedLamp(.anotherLibraryFillsHouse, houseCount: houseCount)).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			counts.append(work.recorded.filter { $0.step == .findingReadsOfValuesPlacesLeaveOut }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(counts[0] > 0)
		#expect((counts[2] - counts[1]) * 10 <= (counts[1] - counts[0]) * 2 * 11)
	}

	/// Whether a type beneath a fill receives a value is found once for the module, so twice the views, each inside the one
	/// before, are twice the work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsReadsOfValuesLeftOutInProportionToTheFills_whenEveryFillOpensTheNextLibraryType() async throws {
		var counts = [Int]()
		for viewCount in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfViews(count: viewCount)).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			counts.append(work.recorded.filter { $0.step == .findingReadsOfValuesPlacesLeaveOut }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(counts[0] > 0)
		#expect((counts[2] - counts[1]) * 10 <= (counts[1] - counts[0]) * 2 * 11)
	}

	/// `House` opens a room through each of `size` builders and forwards it `size` lamps, which are handed on in `size` times `size`
	/// lines. Twice the size is four times the work, as each builder’s lamps are read once and not once for each lamp.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsReadsOfValuesLeftOutInProportionToTheValuesHandedOn_whenManyBuildersEachHandOnManyLamps() async throws {
		var counts = [Int]()
		for size in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfForwardedLamps(roomCount: size, lampCount: size)).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			counts.append(work.recorded.filter { $0.step == .findingReadsOfValuesPlacesLeaveOut }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(counts[0] > 0)
		#expect((counts[2] - counts[1]) * 10 <= (counts[1] - counts[0]) * 4 * 11, "\(counts)")
	}

	/// `House` leaves values of its own out at places that views fill, and the views’ pictures read them all. Each place lists each
	/// value, so twice the places or twice the values are twice the work, and both together four times.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsReadsOfValuesLeftOutInProportionToWhatThePlacesList_whenPlacesAndValuesOfOneLevelDouble() async throws {
		var counts = [Int]()
		for (placeCount, valueCount) in [(4, 4), (8, 4), (16, 4), (4, 8), (4, 16), (8, 8), (16, 16)] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfHouse(places: placeCount, values: valueCount)).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			counts.append(work.recorded.filter { $0.step == .findingReadsOfValuesPlacesLeaveOut }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(counts == [42, 70, 126, 66, 114, 110, 342])
		#expect(counts[2] - counts[1] <= 2 * (counts[1] - counts[0]))
		#expect(counts[4] - counts[3] <= 2 * (counts[3] - counts[0]))
		#expect(counts[6] <= 4 * counts[5])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The type through which the first fill opens the second library’s `Hall`.
	enum OpensHall: String, CaseIterable, CustomTestStringConvertible {
		case itself
		case anotherTypeOfTheApp
		case theLibraryAbove

		var testDescription: String {
			rawValue
		}

		/// The property of `View` that leads to a `Hall`.
		fileprivate var property: (label: String, type: String) {
			switch self {
			case .itself: ("hallBuilder", "Instantiator<Hall>")
			case .anotherTypeOfTheApp: ("corridorBuilder", "Instantiator<Corridor>")
			case .theLibraryAbove: ("townBuilder", "Instantiator<Town>")
			}
		}

		/// What leads from an instance of what `property` builds to its hall.
		fileprivate var pathToHall: String {
			switch self {
			case .itself: ""
			case .anotherTypeOfTheApp, .theLibraryAbove: ".hall"
			}
		}
	}

	/// `GuestList` makes a queue and opens, through what the app fills its builder with, a `MusicScreen`, whose rows each hold a
	/// menu that the app fills and that reads the queue.
	enum MusicApp: String, CaseIterable, CustomTestStringConvertible {
		case onlyPlaylistMakesQueue
		case eachWayMakesQueue
		case builderIsPlain
		case screenIsForwardedQueue
		case adviceIsFollowed

		var testDescription: String {
			rawValue
		}

		/// The screen that the guests open.
		var screen: String {
			let menu = "(root.guestList.guestMenuBuilder.instantiate() as! OpenGuestsMusic)"
			return self == .screenIsForwardedQueue ? "\(menu).musicScreenBuilder.instantiate(Queue())" : "\(menu).musicScreen"
		}

		func text(queueType: String) -> String {
			let builder = self == .builderIsPlain ? "ErasedInstantiator" : "SendableErasedInstantiator"
			func type(_ attribute: String, _ name: String, conformingTo protocolName: String? = nil, _ properties: [(macro: String, name: String, type: String)]) -> String {
				"""
				@Instantiable\(attribute)
				public final class \(name): Instantiable\(protocolName.map { ", \($0)" } ?? ""), @unchecked Sendable {
				    public init(\(properties.map { "\($0.name): \($0.type)" }.joined(separator: ", "))) {
				\(properties.map { "        self.\($0.name) = \($0.name)" }.joined(separator: "\n"))
				    }

				\(properties.map { "    @\($0.macro) public let \($0.name): \($0.type)" }.joined(separator: "\n"))
				}

				"""
			}
			let queue = (macro: "Instantiated", name: "queue", type: "Queue")
			let row = (macro: "Instantiated", name: "songRow", type: "SongRow")
			let library = "(generateDependencyTree: true)"
			let opensMusic = type("(fulfillingAdditionalTypes: [(any GuestMenu).self])", "OpenGuestsMusic", conformingTo: "GuestMenu", [self == .screenIsForwardedQueue ? (macro: "Instantiated", name: "musicScreenBuilder", type: "Instantiator<MusicScreen>") : (macro: "Instantiated", name: "musicScreen", type: "MusicScreen")])
			let screenQueue: [(macro: String, name: String, type: String)] = switch self {
			case .onlyPlaylistMakesQueue, .eachWayMakesQueue, .builderIsPlain: []
			case .screenIsForwardedQueue: [(macro: "Forwarded", name: "queue", type: "Queue")]
			case .adviceIsFollowed: [(macro: "Received", name: "queue", type: "Queue")]
			}
			return """
			// module: Music package: shop

			public protocol SongMenu: AnyObject, Sendable {}
			public protocol GuestMenu: AnyObject, Sendable {}

			@Instantiable
			public final class Queue: Instantiable, Sendable {
			    public init() {}
			}

			\(type("", "SongRow", [(macro: "Instantiated", name: "songMenu", type: "any SongMenu")]))
			\(type("", "Playlist", [row, queue]))
			\(type(library, "MusicScreen", [self == .eachWayMakesQueue ? (macro: "Instantiated", name: "nowPlaying", type: "NowPlaying") : row, (macro: "Instantiated", name: "playlist", type: "Playlist")] + screenQueue))
			\(type(library, "GuestList", [(macro: "Instantiated(fulfilledByType: \"OpenGuestsMusic\")", name: "guestMenuBuilder", type: "\(builder)<(), any GuestMenu>"), queue]))
			\(self == .eachWayMakesQueue ? type("", "NowPlaying", [row, queue]) : "")
			\(self == .adviceIsFollowed ? opensMusic : "")
			// module: App package: shop
			import Music

			\(type("(fulfillingAdditionalTypes: [(any SongMenu).self])", "SongMenuActions", conformingTo: "SongMenu", [(macro: queueType == "Queue" ? "Received" : "Received(onlyIfAvailable: true)", name: "queue", type: queueType)]))
			\(self == .adviceIsFollowed ? "" : opensMusic)
			\(type("(isRoot: true)", "Root", [queue, (macro: "Instantiated", name: "guestList", type: "GuestList")]))
			"""
		}
	}

	/// Where the library type that declares the farther lamp stands above the room.
	enum ForwardedLampApp: String, CaseIterable, CustomTestStringConvertible {
		/// `House` opens the room, a type of its own module, directly.
		case houseOpensRoomItself
		/// `Room` of another module fills the place in `House`’s builder.
		case anotherLibraryFillsHouse
		/// As above, and `Manor` around the house declares the lamp.
		case manorAboveHouse

		var testDescription: String {
			rawValue
		}
	}

	/// An app that opens a `Room` with a pass, whose guest opens a `Frame` with a pass of its own. The panel that fills the frame
	/// opens a `Door`, which opens a room again.
	struct ForwardedPassApp: CaseIterable, CustomTestStringConvertible {
		/// The type that is forwarded the pass, and leads to the room.
		enum Forwarded: String, CaseIterable {
			case room
			case hall
			case attic

			fileprivate var builder: (label: String, type: String) {
				("\(rawValue)Builder", "Instantiator<\(rawValue.capitalized)>")
			}

			fileprivate var pathToRoom: String {
				switch self {
				case .room: ""
				case .hall: ".room"
				case .attic: ".hall.room"
				}
			}
		}

		let forwarded: Forwarded
		/// Whether the app’s root opens a `Door`, and not what the door opens.
		let isDoorAtRoot: Bool
		/// Whether the panel opens the door through another library type.
		let isDoorBeneathGate: Bool
		let isGuestLazy: Bool
		let isDoorInModuleBetween: Bool
		/// Whether the guest receives the pass as a `Pass?`, only if available.
		let readsPassOnlyIfAvailable: Bool

		static let allCases = Forwarded.allCases.flatMap { forwarded in
			(0..<32).map { bits in
				ForwardedPassApp(forwarded: forwarded, isDoorAtRoot: bits & 1 != 0, isDoorBeneathGate: bits & 2 != 0, isGuestLazy: bits & 4 != 0, isDoorInModuleBetween: bits & 8 != 0, readsPassOnlyIfAvailable: bits & 16 != 0)
			}
		}

		var testDescription: String {
			"\(forwarded.rawValue)\(isDoorAtRoot ? ", door at the root" : "")\(isDoorBeneathGate ? ", gate" : "")\(isGuestLazy ? ", lazy" : "")\(isDoorInModuleBetween ? ", module between" : "")\(readsPassOnlyIfAvailable ? ", only if available" : "")"
		}

		fileprivate var openedValues: String {
			let guest = "\(forwarded.pathToRoom).\(isGuestLazy ? "guest.instance" : "guestBuilder.instantiate()") as! LiveGuest"
			return """
			{
				let first = Pass()
				let second = Pass()
				let guest = Root()\(isDoorAtRoot ? ".door" : "").\(forwarded.builder.label).instantiate(first)\(guest)
				let panel = guest.frame.panel.instance as! LivePanel
				let guestInside = panel\(isDoorBeneathGate ? ".gate" : "").door.\(forwarded.builder.label).instantiate(second)\(guest)
				return [first, guest.pass, guest.frame.pass, second, guestInside.pass, guestInside.frame.pass]
			}()
			"""
		}

		fileprivate var text: String {
			let hall = """
			@Instantiable(generateDependencyTree: true)
			public final class Hall: Instantiable, @unchecked Sendable {
			    public init(pass: Pass, room: Room) {
			        self.pass = pass
			        self.room = room
			    }

			    @\(forwarded == .hall ? "Forwarded" : "Received") public let pass: Pass
			    @Instantiated public let room: Room
			}
			"""
			let attic = """
			@Instantiable(generateDependencyTree: true)
			public final class Attic: Instantiable, @unchecked Sendable {
			    public init(pass: Pass, hall: Hall) {
			        self.pass = pass
			        self.hall = hall
			    }

			    @Forwarded public let pass: Pass
			    @Instantiated public let hall: Hall
			}
			"""
			let gate = """
			@Instantiable(generateDependencyTree: true)
			public final class Gate: Instantiable, @unchecked Sendable {
			    public init(door: Door) {
			        self.door = door
			    }

			    @Instantiated public let door: Door
			}
			"""
			return """
			// module: Feature package: shop

			public protocol Guest: AnyObject, Sendable {}
			public protocol Panel: AnyObject, Sendable {}

			@Instantiable
			public final class Pass: Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable(generateDependencyTree: true)
			public final class Room: Instantiable, @unchecked Sendable {
			    public init(pass: Pass, \(isGuestLazy ? "guest" : "guestBuilder"): \(isGuestLazy ? "SendableLazilyInstantiated<any Guest>" : "SendableErasedInstantiator<(), any Guest>")) {
			        self.pass = pass
			        self.\(isGuestLazy ? "guest" : "guestBuilder") = \(isGuestLazy ? "guest" : "guestBuilder")
			    }

			    @\(forwarded == .room ? "Forwarded" : "Received") public let pass: Pass
			    @Instantiated\(isGuestLazy ? "" : "(fulfilledByType: \"LiveGuest\")") public let \(isGuestLazy ? "guest" : "guestBuilder"): \(isGuestLazy ? "SendableLazilyInstantiated<any Guest>" : "SendableErasedInstantiator<(), any Guest>")
			}

			\(forwarded == .room ? "" : hall)

			\(forwarded == .attic ? attic : "")

			@Instantiable(generateDependencyTree: true)
			public final class Frame: Instantiable, @unchecked Sendable {
			    public init(pass: Pass, panel: SendableLazilyInstantiated<any Panel>) {
			        self.pass = pass
			        self.panel = panel
			    }

			    @Instantiated public let pass: Pass
			    @Instantiated public let panel: SendableLazilyInstantiated<any Panel>
			}

			\(isDoorInModuleBetween ? "// module: Middle package: shop\nimport Feature" : "")

			@Instantiable(generateDependencyTree: true)
			public final class Door: Instantiable, @unchecked Sendable {
			    public init(\(forwarded.builder.label): \(forwarded.builder.type)) {
			        self.\(forwarded.builder.label) = \(forwarded.builder.label)
			    }

			    @Instantiated public let \(forwarded.builder.label): \(forwarded.builder.type)
			}

			\(isDoorBeneathGate ? gate : "")

			// module: App package: shop
			import Feature
			\(isDoorInModuleBetween ? "import Middle" : "")

			@Instantiable(fulfillingAdditionalTypes: [Guest.self])
			public final class LiveGuest: Instantiable, Guest, @unchecked Sendable {
			    public init(pass: Pass\(readsPassOnlyIfAvailable ? "?" : ""), frame: Frame) {
			        self.pass = pass
			        self.frame = frame
			    }

			    \(readsPassOnlyIfAvailable ? "@Received(onlyIfAvailable: true)" : "@Received") public let pass: Pass\(readsPassOnlyIfAvailable ? "?" : "")
			    @Instantiated public let frame: Frame
			}

			@Instantiable(fulfillingAdditionalTypes: [Panel.self])
			public final class LivePanel: Instantiable, Panel, @unchecked Sendable {
			    public init(\(isDoorBeneathGate ? "gate" : "door"): \(isDoorBeneathGate ? "Gate" : "Door")) {
			        self.\(isDoorBeneathGate ? "gate" : "door") = \(isDoorBeneathGate ? "gate" : "door")
			    }

			    @Instantiated public let \(isDoorBeneathGate ? "gate" : "door"): \(isDoorBeneathGate ? "Gate" : "Door")
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(\(isDoorAtRoot ? "door" : forwarded.builder.label): \(isDoorAtRoot ? "Door" : forwarded.builder.type)) {
			        self.\(isDoorAtRoot ? "door" : forwarded.builder.label) = \(isDoorAtRoot ? "door" : forwarded.builder.label)
			    }

			    @Instantiated public let \(isDoorAtRoot ? "door" : forwarded.builder.label): \(isDoorAtRoot ? "Door" : forwarded.builder.type)
			}
			"""
		}
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(text: String, opens: OpensHall, reversed: Bool) async throws {
		let app = Self.app(text: text, openedValues: """
		{
			let town = Root().town
			let view = town.houseBuilder.instantiate().room.viewBuilder.instantiate() as! View
			let opened = view.\(opens.property.label).instantiate()
			return [town.hall, opened\(opens.pathToHall)].map { ($0.wallBuilder.instantiate() as! Picture).lamp as Any }
		}()
		""")
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// The path of the one file of the module `name`, as an error spells it.
	private static func path(ofModule name: String, fixtures: [String: FixturePaths], integration: MultiModuleIntegration) -> String {
		switch integration {
		case .moduleInfo:
			fixtures[name]!["\(name).swift"]
		case .swiftPackagePlugin:
			NormalizedFilePath(fixtures[name]!.compilerPath(of: "\(name).swift")).path
		}
	}

	private static func app(text: String, openedValues: String? = nil) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: "fill-inside-fill", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, openedValues: openedValues)
	}

	private static func text(opens: OpensHall, isLampBuiltByView: Bool = false, lampOfRoom: String? = nil, lampOfPicture: String = "Lamp") -> String {
		func receive(_ type: String) -> String {
			"@Received\(type == "Lamp" ? "" : "(onlyIfAvailable: true)") public let lamp: \(type)"
		}
		return """
		// module: Plans package: shop

		public protocol Viewing: AnyObject {}
		public protocol Hanging: AnyObject {}

		@Instantiable
		public final class Lamp: Instantiable {
		    public init() {}
		}

		// module: Houses package: shop
		import Plans

		@Instantiable(generateDependencyTree: true)
		public final class Room: Instantiable {
		    public init(\(lampOfRoom.map { "lamp: \($0), " } ?? "")viewBuilder: ErasedInstantiator<(), any Viewing>) {
		        \(lampOfRoom == nil ? "" : "self.lamp = lamp")
		        self.viewBuilder = viewBuilder
		    }

		    @Instantiated(fulfilledByType: "View") public let viewBuilder: ErasedInstantiator<(), any Viewing>
		    \(lampOfRoom.map(receive) ?? "")
		}

		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable {
		    public init(lamp: Lamp, room: Room) {
		        self.lamp = lamp
		        self.room = room
		    }

		    @Instantiated public let lamp: Lamp
		    @Instantiated public let room: Room
		}

		// module: Halls package: shop
		import Plans

		@Instantiable(generateDependencyTree: true)
		public final class Hall: Instantiable {
		    public init(wallBuilder: ErasedInstantiator<(), any Hanging>) {
		        self.wallBuilder = wallBuilder
		    }

		    @Instantiated(fulfilledByType: "Picture") public let wallBuilder: ErasedInstantiator<(), any Hanging>
		}

		// module: Towns package: shop
		import Halls
		import Houses
		import Plans

		@Instantiable(generateDependencyTree: true)
		public final class Town: Instantiable {
		    public init(houseBuilder: Instantiator<House>, hall: Hall) {
		        self.houseBuilder = houseBuilder
		        self.hall = hall
		    }

		    @Instantiated public let houseBuilder: Instantiator<House>
		    @Instantiated public let hall: Hall
		}

		// module: App package: shop
		import Halls
		import Houses
		import Plans
		import Towns

		@Instantiable(fulfillingAdditionalTypes: [Hanging.self])
		public final class Picture: Instantiable, Hanging {
		    public init(lamp: \(lampOfPicture)) {
		        self.lamp = lamp
		    }

		    \(receive(lampOfPicture))
		}

		@Instantiable(fulfillingAdditionalTypes: [Viewing.self])
		public final class View: Instantiable, Viewing {
		    public init(\(isLampBuiltByView ? "lamp: Lamp, " : "")\(opens.property.label): \(opens.property.type)) {
		        \(isLampBuiltByView ? "self.lamp = lamp" : "")
		        self.\(opens.property.label) = \(opens.property.label)
		    }

		    @Instantiated public let \(opens.property.label): \(opens.property.type)
		    \(isLampBuiltByView ? "@Instantiated public let lamp: Lamp" : "")
		}

		@Instantiable
		public final class Corridor: Instantiable {
		    public init(hall: Hall) {
		        self.hall = hall
		    }

		    @Instantiated public let hall: Hall
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(lamp: Lamp, town: Town) {
		        self.lamp = lamp
		        self.town = town
		    }

		    @Instantiated public let lamp: Lamp
		    @Instantiated public let town: Town
		}
		"""
	}

	/// A library type `Street` that builds `House`, whose place `Room` of a third library fills. `Room` leaves a place open
	/// itself. The app’s `View` fills it and receives the lamp, or where it `opensHall`, opens a library type whose place
	/// `Picture` fills, which receives the lamp. `Street` opens that type too. Where the room `opensPorch`, a plain builder opens
	/// the view beside the other one.
	private static let textOfLoopInsideAndOutsideFill = """
	// module: Porches package: shop

	public protocol Seat: AnyObject {}

	@Instantiable(generateDependencyTree: true)
	public final class Porch: Instantiable {
	    public init(seat: any Seat) {
	        self.seat = seat
	    }

	    @Instantiated public let seat: any Seat
	}

	// module: Houses package: shop
	import Porches

	public protocol Door: AnyObject {}

	@Instantiable
	public final class Room: Instantiable {
	    public init(door: any Door) {
	        self.door = door
	    }

	    @Instantiated public let door: any Door
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(roomBuilder: Instantiator<Room>, benchBuilder: Instantiator<Bench>) {
	        self.roomBuilder = roomBuilder
	        self.benchBuilder = benchBuilder
	    }

	    @Instantiated public let roomBuilder: Instantiator<Room>
	    @Instantiated public let benchBuilder: Instantiator<Bench>
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Seat).self])
	public final class Bench: Instantiable, Seat {
	    public init(benchBuilder: Instantiator<Bench>, atticBuilder: Instantiator<Attic>) {
	        self.benchBuilder = benchBuilder
	        self.atticBuilder = atticBuilder
	    }

	    @Instantiated public let benchBuilder: Instantiator<Bench>
	    @Instantiated public let atticBuilder: Instantiator<Attic>
	}

	@Instantiable
	public final class Attic: Instantiable {
	    public init(hallBuilder: Instantiator<Hall>) {
	        self.hallBuilder = hallBuilder
	    }

	    @Instantiated public let hallBuilder: Instantiator<Hall>
	}

	@Instantiable(generateDependencyTree: true)
	public final class House: Instantiable {
	    public init(atticBuilder: Instantiator<Attic>, porchBuilder: Instantiator<Porch>) {
	        self.atticBuilder = atticBuilder
	        self.porchBuilder = porchBuilder
	    }

	    @Instantiated public let atticBuilder: Instantiator<Attic>
	    @Instantiated public let porchBuilder: Instantiator<Porch>
	}

	// module: App package: shop
	import Houses
	import Porches

	@Instantiable
	public final class Lamp: Instantiable {
	    public init() {}
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Door).self])
	public final class Gate: Instantiable, Door {
	    public init(lamp: Lamp) {
	        self.lamp = lamp
	    }

	    @Received public let lamp: Lamp
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(lamp: Lamp, house: House) {
	        self.lamp = lamp
	        self.house = house
	    }

	    @Instantiated public let lamp: Lamp
	    @Instantiated public let house: House
	}
	"""

	private static func textOfPlaceFilledByLibrary(erasure: String, isLampBuiltByHouse: Bool, opensHall: Bool = false, opensPorch: Bool = false) -> String {
		"""
		// module: Plans package: shop

		public protocol Viewing: Sendable {}
		public protocol Resting: Sendable {}
		public protocol Hanging: Sendable {}

		@Instantiable
		public final class Lamp: Instantiable, Sendable {
		    public init() {}
		}

		// module: Houses package: shop
		import Plans

		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable {
		    public init(lamp: Lamp, den: any Resting) {
		        self.lamp = lamp
		        self.den = den
		    }

		    \(isLampBuiltByHouse ? "@Instantiated" : "@Received") public let lamp: Lamp
		    @Instantiated public let den: any Resting
		}

		// module: Rooms package: shop
		import Plans

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Resting.self])
		public final class Room: Instantiable, Resting, @unchecked Sendable {
		    public init(viewBuilder: \(erasure)ErasedInstantiator<(), any Viewing>\(opensPorch ? ", porchBuilder: ErasedInstantiator<(), any Viewing>" : "")) {
		        self.viewBuilder = viewBuilder
		        \(opensPorch ? "self.porchBuilder = porchBuilder" : "")
		    }

		    @Instantiated(fulfilledByType: "View") public let viewBuilder: \(erasure)ErasedInstantiator<(), any Viewing>
		    \(opensPorch ? "@Instantiated(fulfilledByType: \"View\") public let porchBuilder: ErasedInstantiator<(), any Viewing>" : "")
		}

		// module: Halls package: shop
		import Plans

		@Instantiable(generateDependencyTree: true)
		public final class Hall: Instantiable, @unchecked Sendable {
		    public init(wallBuilder: ErasedInstantiator<(), any Hanging>) {
		        self.wallBuilder = wallBuilder
		    }

		    @Instantiated(fulfilledByType: "Picture") public let wallBuilder: ErasedInstantiator<(), any Hanging>
		}

		// module: Streets package: shop
		import Halls
		import Houses
		import Plans
		import Rooms

		@Instantiable(generateDependencyTree: true)
		public final class Street: Instantiable {
		    public init(house: House\(opensHall ? ", hall: Hall" : "")) {
		        self.house = house
		        \(opensHall ? "self.hall = hall" : "")
		    }

		    @Instantiated public let house: House
		    \(opensHall ? "@Instantiated public let hall: Hall" : "")
		}

		// module: App package: shop
		import Halls
		import Houses
		import Plans
		import Rooms
		import Streets

		@Instantiable(fulfillingAdditionalTypes: [Hanging.self])
		public final class Picture: Instantiable, Hanging {
		    public init(lamp: Lamp) {
		        self.lamp = lamp
		    }

		    @Received public let lamp: Lamp
		}

		@Instantiable(fulfillingAdditionalTypes: [Viewing.self])
		public final class View: Instantiable, Viewing {
		    public init(\(opensHall ? "hall: Hall" : "lamp: Lamp")) {
		        \(opensHall ? "self.hall = hall" : "self.lamp = lamp")
		    }

		    \(opensHall ? "@Instantiated public let hall: Hall" : "@Received public let lamp: Lamp")
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(lamp: Lamp, street: Street) {
		        self.lamp = lamp
		        self.street = street
		    }

		    @Instantiated public let lamp: Lamp
		    @Instantiated public let street: Street
		}
		"""
	}

	/// Where `Street` fills the place of `House` with a plain type of its own module, the place that this type leaves open is
	/// `Street`’s own. A lamp that a library type makes or is forwarded is nearer than the app’s, and the fill inside `Room`’s
	/// `Sendable` builder can’t be handed it. Where `Street` makes the lamp, the `Hall` that it opens itself has an error too.
	@Test(arguments: [
		(app: AppOfLibraryTypesInARow(lampOfHouse: .made, isManorTheOnlyLibraryOfHouses: true, isRoomBuiltByStreet: true), declaring: "House"),
		(app: AppOfLibraryTypesInARow(lampOfWing: .made, isManorTheOnlyLibraryOfHouses: true, isRoomBuiltByStreet: true), declaring: "Wing"),
		(app: AppOfLibraryTypesInARow(lampOfManor: .forwarded, isManorTheOnlyLibraryOfHouses: true, isRoomBuiltByStreet: true), declaring: "Manor"),
		(app: AppOfLibraryTypesInARow(lampOfStreet: .made, isManorTheOnlyLibraryOfHouses: true, isRoomBuiltByStreet: true), declaring: "Manor"),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampOutsideSendableFunction_whenLampIsMadeOrForwardedAboveTheCallersOwnFill(app: (app: AppOfLibraryTypesInARow, declaring: String), reversed: Bool) async {
		let modules = Self.app(text: app.app.text).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):\(Self.line(ofLampIn: "Picture", module: "App", of: modules)):5: error: `Picture` receives `lamp: Lamp`, which `\(app.declaring)` declares outside the `@Sendable` function that builds `viewBuilder: SendableErasedInstantiator<(), any Viewing>`, and SafeDI hands the builder for `Room`’s `viewBuilder: SendableErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingSendableBuilder`) only what that function binds. Move `View` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):\(Self.line(ofLampIn: app.declaring, module: "Houses", of: modules)):5: note: `\(app.declaring)` declares `lamp: Lamp` here.
			""" + (app.app.lampOfStreet == .made ? """

			\(fixtures["App"]!["App.swift"]):\(Self.line(ofLampIn: "Picture", module: "App", of: modules)):5: error: `Picture` receives `lamp: Lamp`, which `Street` builds where it calls `Hall`, but `Street` passes the builder for `Hall`’s `wallBuilder: ErasedInstantiator<(), any Hanging>` (`wallBuilder` of `picture_HangingBuilder`) on from its own caller, which cannot hand it `Street`’s values. Declare `@Received let lamp: Lamp` on `Hall`, so SafeDI hands it to the builder, or move `Picture` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Streets"]!["Streets.swift"]):\(Self.line(ofLampIn: "Street", module: "Streets", of: modules)):5: note: `Street` declares `lamp: Lamp` here.
			""" : "")
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The line of the lamp that `type` declares or receives in `module`’s file.
	private static func line(ofLampIn type: String, module: String, of modules: [ModuleFixture]) -> Int {
		let lines = modules.first { $0.name == module }!.swiftFileContentByFilePath["\(module).swift"]!.components(separatedBy: "\n")
		let start = lines.firstIndex { $0.hasPrefix("public final class \(type):") }!
		return lines[start...].firstIndex { $0.hasSuffix(" let lamp: Lamp") }! + 1
	}

	/// `Street` builds `Manor`, which builds `House`, whose place `Room` of a third library fills. All of them are library types.
	/// `Room` leaves a place open in turn, which the app’s `View` fills. `View` opens `Hall`, whose place `Picture` fills, which
	/// receives the lamp.
	struct AppOfLibraryTypesInARow: CustomTestStringConvertible {
		/// How a library type on the way to the place comes to a lamp.
		enum LampOnTheWay: String {
			case absent = ""
			case received = "@Received public let lamp: Lamp"
			case receivedOnlyIfAvailable = "@Received(onlyIfAvailable: true) public let lamp: Lamp?"
			case made = "@Instantiated public let lamp: Lamp"
			case forwarded = "@Forwarded public let lamp: Lamp"
		}

		var lampOfManor = LampOnTheWay.received
		var lampOfHouse = LampOnTheWay.received
		/// Whether `Manor` builds a `Cottage`, a library type too, that builds the house.
		var hasCottageBetween = false
		/// What `Wing`, a library type that `Manor` builds beside the house and that builds another, does with the lamp. `nil` for
		/// no wing.
		var lampOfWing: LampOnTheWay?
		var isLampReadByView = false
		var isLampReadOnlyIfAvailable = false
		/// Whether `Street` opens the hall itself, beside the one that `View` opens.
		var isHallOpenedByStreet = true
		var lampOfStreet = LampOnTheWay.absent
		var isLampReadByRoom = false
		/// Whether `House` and `Wing` are plain types, so that `Manor` leaves the place of `House` open.
		var isManorTheOnlyLibraryOfHouses = false
		/// Whether `Room` is a plain type of the module of `Street`, so that `Street` leaves the place of `Room` open.
		var isRoomBuiltByStreet = false

		var testDescription: String {
			"manor \(lampOfManor) house \(lampOfHouse)\(hasCottageBetween ? " cottage" : "")\(lampOfWing.map { " wing \($0)" } ?? "")\(isLampReadByView ? " read by view" : "")\(isLampReadOnlyIfAvailable ? " only if available" : "")\(isHallOpenedByStreet ? "" : " no hall in street")\(lampOfStreet == .absent ? "" : " street \(lampOfStreet)")\(isLampReadByRoom ? " read by room" : "")\(isManorTheOnlyLibraryOfHouses ? " plain house" : "")\(isRoomBuiltByStreet ? " room of street" : "")"
		}

		/// The type whose lamp is nearest above `Room` and isn’t the app’s.
		var typeDeclaringLamp: String {
			if [.made, .forwarded].contains(lampOfHouse) {
				"House"
			} else if [.made, .forwarded].contains(lampOfManor) {
				"Manor"
			} else {
				"Wing"
			}
		}

		var openedValues: String {
			let house = "manor.house\(hasCottageBetween ? ".house" : "")"
			return """
			{
				let root = Root()
				let manor = root.street.manor
				return [root.lamp\(lampOfManor == .absent ? "" : ", manor.lamp")\([nil, .absent].contains(lampOfWing) ? "" : ", manor.wing.lamp")] + [\(house)\(lampOfWing == nil ? "" : ", manor.wing.house")].flatMap { house in
					let view = (house.den as! Room).viewBuilder.instantiate() as! View
					return [house.lamp, (view.hall.wallBuilder.instantiate() as! Picture).lamp\(isLampReadByView ? ", view.lamp" : "")] as [Any?]
				} as [Any?]
			}()
			"""
		}

		var text: String {
			func libraryType(_ name: String, lamp: LampOnTheWay, building properties: [(label: String, type: String)], isPlain: Bool = false) -> String {
				let lampParameter = switch lamp {
				case .absent: [(label: String, type: String)]()
				case .receivedOnlyIfAvailable: [(label: "lamp", type: "Lamp?")]
				case .received, .made, .forwarded: [(label: "lamp", type: "Lamp")]
				}
				let parameters = lampParameter + properties
				return """
				@Instantiable\(isPlain ? "" : "(generateDependencyTree: true)")
				public final class \(name): Instantiable {
				    public init(\(parameters.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
				        \(parameters.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; "))
				    }

				    \(lamp.rawValue)
				    \(properties.map { "@Instantiated public let \($0.label): \($0.type)" }.joined(separator: "\n    "))
				}

				"""
			}
			func built(_ name: String, lamp: LampOnTheWay) -> String {
				lamp == .forwarded ? "Instantiator<\(name)>" : name
			}
			let house = (label: "house", type: built("House", lamp: lampOfHouse))
			let wing = lampOfWing.map { [(label: "wing", type: built("Wing", lamp: $0))] } ?? []
			let read = isLampReadOnlyIfAvailable ? (type: "Lamp?", declaration: LampOnTheWay.receivedOnlyIfAvailable.rawValue) : (type: "Lamp", declaration: LampOnTheWay.received.rawValue)
			let room = """
			@Instantiable(\(isRoomBuiltByStreet ? "" : "generateDependencyTree: true, ")fulfillingAdditionalTypes: [Resting.self])
			public final class Room: Instantiable, Resting, @unchecked Sendable {
			    public init(\(isLampReadByRoom ? "lamp: Lamp, " : "")viewBuilder: SendableErasedInstantiator<(), any Viewing>) {
			        \(isLampReadByRoom ? "self.lamp = lamp; " : "")self.viewBuilder = viewBuilder
			    }

			    \(isLampReadByRoom ? LampOnTheWay.received.rawValue : "")
			    @Instantiated(fulfilledByType: "View") public let viewBuilder: SendableErasedInstantiator<(), any Viewing>
			}

			"""
			return """
			// module: Plans package: shop

			public protocol Viewing: Sendable {}
			public protocol Resting: Sendable {}
			public protocol Hanging: Sendable {}

			@Instantiable
			public final class Lamp: Instantiable, Sendable {
			    public init() {}
			}

			// module: Houses package: shop
			import Plans

			\(libraryType("House", lamp: lampOfHouse, building: [(label: "den", type: "any Resting")], isPlain: isManorTheOnlyLibraryOfHouses))
			\(hasCottageBetween ? libraryType("Cottage", lamp: .received, building: [house]) : "")
			\(lampOfWing.map { libraryType("Wing", lamp: $0, building: [house], isPlain: isManorTheOnlyLibraryOfHouses) } ?? "")
			\(libraryType("Manor", lamp: lampOfManor, building: [hasCottageBetween ? (label: "house", type: "Cottage") : house] + wing))
			\(isRoomBuiltByStreet ? "" : "// module: Rooms package: shop\nimport Plans\n\n\(room)")
			// module: Halls package: shop
			import Plans

			@Instantiable(generateDependencyTree: true)
			public final class Hall: Instantiable, @unchecked Sendable {
			    public init(wallBuilder: ErasedInstantiator<(), any Hanging>) {
			        self.wallBuilder = wallBuilder
			    }

			    @Instantiated(fulfilledByType: "Picture") public let wallBuilder: ErasedInstantiator<(), any Hanging>
			}

			// module: Streets package: shop
			import Halls
			import Houses
			import Plans
			\(isRoomBuiltByStreet ? "" : "import Rooms")

			\(isRoomBuiltByStreet ? room : "")
			\(libraryType("Street", lamp: lampOfStreet, building: [(label: "manor", type: built("Manor", lamp: lampOfManor))] + (isHallOpenedByStreet ? [(label: "hall", type: "Hall")] : [])))
			// module: App package: shop
			import Halls
			import Houses
			import Plans
			\(isRoomBuiltByStreet ? "" : "import Rooms")
			import Streets

			@Instantiable(fulfillingAdditionalTypes: [Hanging.self])
			public final class Picture: Instantiable, Hanging {
			    public init(lamp: \(read.type)) {
			        self.lamp = lamp
			    }

			    \(read.declaration)
			}

			@Instantiable(fulfillingAdditionalTypes: [Viewing.self])
			public final class View: Instantiable, Viewing, @unchecked Sendable {
			    public init(\(isLampReadByView ? "lamp: \(read.type), " : "")hall: Hall) {
			        \(isLampReadByView ? "self.lamp = lamp; " : "")self.hall = hall
			    }

			    \(isLampReadByView ? read.declaration : "")
			    @Instantiated public let hall: Hall
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(lamp: Lamp, street: Street) {
			        self.lamp = lamp
			        self.street = street
			    }

			    @Instantiated public let lamp: Lamp
			    @Instantiated public let street: Street
			}
			"""
		}
	}

	/// `Street` builds `Manor`, whose module also holds `House`, with a place that `Room` of a third library fills, and `Wing`, with
	/// a second `House`. The app’s `View` fills `Room`’s place and opens `Hall`, whose place `Picture` fills.
	struct AppOfManor: CustomTestStringConvertible {
		/// How `Manor` comes to the lamp it hands its own house.
		enum LampOfManor: String {
			case received = "@Received public let lamp: Lamp"
			case receivedOnlyIfAvailable = "@Received(onlyIfAvailable: true) public let lamp: Lamp?"
			case receivedByItsHouseAlone = ""
		}

		/// How `Wing` comes to the lamp above its house.
		enum LampOfWing: String {
			case received = "@Received public let lamp: Lamp"
			case made = "@Instantiated public let lamp: Lamp"
			case madeLazily = "@Instantiated public let lamp: LazilyInstantiated<Lamp>"
			case forwarded = "@Forwarded public let lamp: Lamp"
			case renamed = "@Received(fulfilledByDependencyNamed: \"mainLamp\", ofType: Lamp.self) public let lamp: Lamp"
		}

		/// The place of `Room` that `View` fills.
		enum PlaceOfRoom: String {
			case sendableBuilder = "@Instantiated(fulfilledByType: \"View\") public let viewBuilder: SendableErasedInstantiator<(), any Viewing>"
			case builder = "@Instantiated(fulfilledByType: \"View\") public let viewBuilder: ErasedInstantiator<(), any Viewing>"
			case optional = "@Instantiated(onlyIfAvailable: true) public let view: (any Viewing)?"
			case value = "@Instantiated public let view: any Viewing"

			/// The parameter of `Room`’s initializer.
			var parameter: String {
				switch self {
				case .sendableBuilder: "viewBuilder: SendableErasedInstantiator<(), any Viewing>"
				case .builder: "viewBuilder: ErasedInstantiator<(), any Viewing>"
				case .optional: "view: (any Viewing)?"
				case .value: "view: any Viewing"
				}
			}

			/// What the parameter is called by the place’s member and the error.
			var label: String {
				switch self {
				case .sendableBuilder, .builder: "viewBuilder"
				case .optional, .value: "view"
				}
			}

			/// The view of `house`, opened where the place holds a builder.
			var view: String {
				switch self {
				case .sendableBuilder, .builder: "(house.den as! Room).viewBuilder.instantiate() as! View"
				case .optional, .value: "(house.den as! Room).view as! View"
				}
			}
		}

		/// Which of the app’s types reads the lamp.
		enum Reader: String {
			case picture
			case view
			case viewOnlyIfAvailable
			/// `View` makes a lamp of its own, which `Picture` receives.
			case viewThatMakesTheLamp
			case nobody

			/// The lamps that the types beneath `view` read.
			var lampsRead: String {
				switch self {
				case .picture: "[(view.hall.wallBuilder.instantiate() as! Picture).lamp]"
				case .view: "[view.lamp]"
				case .viewOnlyIfAvailable: "[view.lamp as Any]"
				case .viewThatMakesTheLamp: "[view.lamp, (view.hall.wallBuilder.instantiate() as! Picture).lamp]"
				case .nobody: "[view.hall.wallBuilder.instantiate()]"
				}
			}

			/// Whether `Picture` receives the lamp.
			var isReadByPicture: Bool {
				switch self {
				case .picture, .viewThatMakesTheLamp: true
				case .view, .viewOnlyIfAvailable, .nobody: false
				}
			}

			/// Whether `View` receives or makes the lamp.
			var isReadByView: Bool {
				switch self {
				case .view, .viewOnlyIfAvailable, .viewThatMakesTheLamp: true
				case .picture, .nobody: false
				}
			}
		}

		var lampOfManor = LampOfManor.received
		var lampOfWing = LampOfWing.made
		var place = PlaceOfRoom.sendableBuilder
		var reader = Reader.picture
		/// Whether `Manor` builds a third house, which it hands its own lamp as well.
		var hasSecondHouse = false
		/// Whether `Room` receives the lamp above it.
		var isLampReceivedByRoom = false
		/// Whether `Room` is a plain type of the module that fills the house’s place, and no library type of its own module.
		var isRoomInStreets = false
		/// Whether `Street` opens the hall itself, beside the one that `View` opens.
		var isHallOpenedByStreet = true

		var testDescription: String {
			"\(lampOfManor) \(lampOfWing) \(place) \(reader)\(hasSecondHouse ? " second house" : "")\(isLampReceivedByRoom ? " lamp in room" : "")\(isRoomInStreets ? " room in streets" : "")\(isHallOpenedByStreet ? "" : " no hall in street")"
		}

		/// What SafeDI reports where the wing’s lamp can’t be handed.
		var errorText: String {
			let builderMember = switch place {
			case .sendableBuilder: "`viewBuilder` of `view_ViewingSendableBuilder`"
			case .builder: "`viewBuilder` of `view_ViewingBuilder`"
			case .optional: "`view` of `viewingOptionalBuilder`"
			case .value: "`view` of `viewingBuilder`"
			}
			let advice = switch place {
			case .sendableBuilder: "Instantiate `lamp` outside `Street` and declare `@Received let lamp: \(lampOfWing == .madeLazily ? "LazilyInstantiated<Lamp>" : "Lamp")` on `Street`, so the builder’s caller reads its own"
			case .builder, .optional, .value: "Declare `\(reader == .viewOnlyIfAvailable ? "@Received(onlyIfAvailable: true) let lamp: Lamp?" : "@Received let lamp: Lamp")` on `Room`, so SafeDI hands it to the builder"
			}
			let movedTypes = reader.isReadByView ? "`View`" : "`View` and the types it instantiates"
			return "`\(reader.isReadByView ? "View" : "Picture")` receives `lamp: \(reader == .viewOnlyIfAvailable ? "Lamp?" : "Lamp")`, which `Wing` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `\(place.parameter)` (\(builderMember)) on from its own caller, which cannot hand it that value. \(advice), or move \(movedTypes) to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself."
		}

		func text(isWingFirst: Bool) -> String {
			let typeOfLamp = lampOfManor == .receivedOnlyIfAvailable ? "Lamp?" : "Lamp"
			let ownHouse = (label: "house", type: "House")
			let wing = lampOfWing == .forwarded ? (label: "wingBuilder", type: "Instantiator<Wing>") : (label: "wing", type: "Wing")
			let houses = (isWingFirst ? [wing, ownHouse] : [ownHouse, wing]) + (hasSecondHouse ? [(label: "secondHouse", type: "House")] : [])
			let lampOfManorParameter = lampOfManor == .receivedByItsHouseAlone ? [] : [(label: "lamp", type: typeOfLamp)]
			let parametersOfManor = lampOfManorParameter + houses
			let lampOfView = switch reader {
			case .picture, .nobody: ""
			case .view: "@Received public let lamp: Lamp"
			case .viewOnlyIfAvailable: "@Received(onlyIfAvailable: true) public let lamp: Lamp?"
			case .viewThatMakesTheLamp: "@Instantiated public let lamp: Lamp"
			}
			let mainLamp = lampOfWing == .renamed ? (parameter: "mainLamp: Lamp, ", assignment: "self.mainLamp = mainLamp; ", declaration: "@Instantiated public let mainLamp: Lamp") : (parameter: "", assignment: "", declaration: "")
			let room = """
			@Instantiable(\(isRoomInStreets ? "" : "generateDependencyTree: true, ")fulfillingAdditionalTypes: [Resting.self])
			public final class Room: Instantiable, Resting, @unchecked Sendable {
			    public init(\(isLampReceivedByRoom ? "lamp: Lamp, " : "")\(place.parameter)) {
			        \(isLampReceivedByRoom ? "self.lamp = lamp; " : "")self.\(place.label) = \(place.label)
			    }

			    \(isLampReceivedByRoom ? "@Received public let lamp: Lamp" : "")
			    \(place.rawValue)
			}
			"""
			let importOfRooms = isRoomInStreets ? "" : "import Rooms"
			return """
			// module: Plans package: shop

			public protocol Viewing: Sendable {}
			public protocol Resting: Sendable {}
			public protocol Hanging: Sendable {}

			@Instantiable
			public final class Lamp: Instantiable, Sendable {
			    public init() {}
			}

			// module: Houses package: shop
			import Plans

			@Instantiable
			public final class House: Instantiable {
			    public init(lamp: \(typeOfLamp), den: any Resting) {
			        self.lamp = lamp
			        self.den = den
			    }

			    \(lampOfManor == .receivedOnlyIfAvailable ? "@Received(onlyIfAvailable: true)" : "@Received") public let lamp: \(typeOfLamp)
			    @Instantiated public let den: any Resting
			}

			@Instantiable
			public final class Wing: Instantiable {
			    public init(lamp: \(lampOfWing == .madeLazily ? "LazilyInstantiated<Lamp>" : "Lamp"), house: House) {
			        self.lamp = lamp
			        self.house = house
			    }

			    \(lampOfWing.rawValue)
			    @Instantiated public let house: House
			}

			@Instantiable(generateDependencyTree: true)
			public final class Manor: Instantiable {
			    public init(\(parametersOfManor.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			        \(parametersOfManor.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; "))
			    }

			    \(lampOfManor.rawValue)
			    \(houses.map { "@Instantiated public let \($0.label): \($0.type)" }.joined(separator: "\n    "))
			}

			\(isRoomInStreets ? "" : "// module: Rooms package: shop\nimport Plans\n\n\(room)")

			// module: Halls package: shop
			import Plans

			@Instantiable(generateDependencyTree: true)
			public final class Hall: Instantiable, @unchecked Sendable {
			    public init(wallBuilder: ErasedInstantiator<(), any Hanging>) {
			        self.wallBuilder = wallBuilder
			    }

			    @Instantiated(fulfilledByType: "Picture") public let wallBuilder: ErasedInstantiator<(), any Hanging>
			}

			// module: Streets package: shop
			import Halls
			import Houses
			import Plans
			\(importOfRooms)

			\(isRoomInStreets ? room : "")

			@Instantiable(generateDependencyTree: true)
			public final class Street: Instantiable {
			    public init(manor: Manor\(isHallOpenedByStreet ? ", hall: Hall" : "")) {
			        self.manor = manor
			        \(isHallOpenedByStreet ? "self.hall = hall" : "")
			    }

			    @Instantiated public let manor: Manor
			    \(isHallOpenedByStreet ? "@Instantiated public let hall: Hall" : "")
			}

			// module: App package: shop
			import Halls
			import Houses
			import Plans
			\(importOfRooms)
			import Streets

			@Instantiable(fulfillingAdditionalTypes: [Hanging.self])
			public final class Picture: Instantiable, Hanging {
			    public init(\(reader.isReadByPicture ? "lamp: Lamp" : "")) {
			        \(reader.isReadByPicture ? "self.lamp = lamp" : "")
			    }

			    \(reader.isReadByPicture ? "@Received public let lamp: Lamp" : "")
			}

			@Instantiable(fulfillingAdditionalTypes: [Viewing.self])
			public final class View: Instantiable, Viewing, @unchecked Sendable {
			    public init(\(reader.isReadByView ? "lamp: \(reader == .viewOnlyIfAvailable ? "Lamp?" : "Lamp"), " : "")hall: Hall) {
			        \(reader.isReadByView ? "self.lamp = lamp; " : "")self.hall = hall
			    }

			    \(lampOfView)
			    @Instantiated public let hall: Hall
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(lamp: Lamp, \(mainLamp.parameter)street: Street) {
			        self.lamp = lamp
			        \(mainLamp.assignment)self.street = street
			    }

			    @Instantiated public let lamp: Lamp
			    \(mainLamp.declaration)
			    @Instantiated public let street: Street
			}
			"""
		}
	}

	/// `Town` calls `Street`, whose `Block` opens a `House` with a lamp, and in it a `Room` with a window. `Pane` fills the window,
	/// receives the lamp and opens a `Hall`. The app’s `Frame` fills the hall’s wall and opens a `Gallery`, whose place `Picture`
	/// fills, which receives the lamp. Where `Pane` receives none, `House`’s own level hands its lamp on.
	private static func textOfHallOpenedInsidePane(hallType: String, isLampReceivedByPane: Bool, isHallOpenedByVillaToo: Bool, isLampReceivedByHallAndRoom: Bool = false) -> String {
		let villa = """
		@Instantiable
		public final class Villa: Instantiable, @unchecked Sendable {
		    public init(lamp: Lamp, hall: Hall) {
		        self.lamp = lamp
		        self.hall = hall
		    }

		    @Instantiated public let lamp: Lamp
		    @Instantiated public let hall: Hall
		}
		"""
		return """
		// module: Plans package: shop
		public protocol Resting: Sendable {}
		public protocol Homing: Sendable {}
		public protocol Viewing: Sendable {}
		public protocol Hanging: Sendable {}
		public protocol Showing: Sendable {}

		@Instantiable
		public final class Lamp: Instantiable, Sendable {
		    public init() {}
		}

		@Instantiable(generateDependencyTree: true)
		public final class Block: Instantiable, @unchecked Sendable {
		    public init(houseBuilder: ErasedInstantiator<(), any Homing>) {
		        self.houseBuilder = houseBuilder
		    }

		    @Instantiated(fulfilledByType: "House") public let houseBuilder: ErasedInstantiator<(), any Homing>
		}

		// module: Halls package: shop
		import Plans

		@Instantiable(generateDependencyTree: true)
		public final class Hall: Instantiable, @unchecked Sendable {
		    public init(\(isLampReceivedByHallAndRoom ? "lamp: Lamp, " : "")wall: (any Hanging)?) {
		        \(isLampReceivedByHallAndRoom ? "self.lamp = lamp" : "")
		        self.wall = wall
		    }

		    \(isLampReceivedByHallAndRoom ? "@Received public let lamp: Lamp" : "")
		    @Instantiated(onlyIfAvailable: true) public let wall: (any Hanging)?
		}

		@Instantiable(generateDependencyTree: true)
		public final class Gallery: Instantiable, @unchecked Sendable {
		    public init(spotBuilder: ErasedInstantiator<(), any Showing>) {
		        self.spotBuilder = spotBuilder
		    }

		    @Instantiated(fulfilledByType: "Picture") public let spotBuilder: ErasedInstantiator<(), any Showing>
		}

		// module: Houses package: shop
		import Plans

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Homing.self])
		public final class House: Instantiable, Homing, @unchecked Sendable {
		    public init(lamp: Lamp, den: any Resting) {
		        self.lamp = lamp
		        self.den = den
		    }

		    @Instantiated public let lamp: Lamp
		    @Instantiated public let den: any Resting
		}

		// module: Rooms package: shop
		import Plans

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Resting.self])
		public final class Room: Instantiable, Resting, @unchecked Sendable {
		    public init(\(isLampReceivedByHallAndRoom ? "lamp: Lamp, " : "")window: (any Viewing)?) {
		        \(isLampReceivedByHallAndRoom ? "self.lamp = lamp" : "")
		        self.window = window
		    }

		    \(isLampReceivedByHallAndRoom ? "@Received public let lamp: Lamp" : "")
		    @Instantiated(onlyIfAvailable: true) public let window: (any Viewing)?
		}

		// module: Streets package: shop
		import Houses
		import Plans
		import Rooms

		@Instantiable(generateDependencyTree: true)
		public final class Street: Instantiable, @unchecked Sendable {
		    public init(block: Block) {
		        self.block = block
		    }

		    @Instantiated public let block: Block
		}

		// module: Towns package: shop
		import Halls
		import Houses
		import Plans
		import Rooms
		import Streets

		@Instantiable(fulfillingAdditionalTypes: [Viewing.self])
		public final class Pane: Instantiable, Viewing, @unchecked Sendable {
		    public init(\(isLampReceivedByPane ? "lamp: Lamp, " : "")hallBuilder: \(hallType)) {
		        \(isLampReceivedByPane ? "self.lamp = lamp" : "")
		        self.hallBuilder = hallBuilder
		    }

		    \(isLampReceivedByPane ? "@Received public let lamp: Lamp" : "")
		    @Instantiated public let hallBuilder: \(hallType)
		}

		\(isHallOpenedByVillaToo ? villa : "")

		@Instantiable(generateDependencyTree: true)
		public final class Town: Instantiable, @unchecked Sendable {
		    public init(street: Street, gallery: Gallery\(isHallOpenedByVillaToo ? ", villa: Villa" : "")) {
		        self.street = street
		        self.gallery = gallery
		        \(isHallOpenedByVillaToo ? "self.villa = villa" : "")
		    }

		    @Instantiated public let street: Street
		    @Instantiated public let gallery: Gallery
		    \(isHallOpenedByVillaToo ? "@Instantiated public let villa: Villa" : "")
		}

		// module: App package: shop
		import Halls
		import Houses
		import Plans
		import Rooms
		import Streets
		import Towns

		@Instantiable(fulfillingAdditionalTypes: [Hanging.self])
		public final class Frame: Instantiable, Hanging, @unchecked Sendable {
		    public init(gallery: Gallery) {
		        self.gallery = gallery
		    }

		    @Instantiated public let gallery: Gallery
		}

		@Instantiable(fulfillingAdditionalTypes: [Showing.self])
		public final class Picture: Instantiable, Showing, @unchecked Sendable {
		    public init(lamp: Lamp) {
		        self.lamp = lamp
		    }

		    @Received public let lamp: Lamp
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(lamp: Lamp, town: Town) {
		        self.lamp = lamp
		        self.town = town
		    }

		    @Instantiated public let lamp: Lamp
		    @Instantiated public let town: Town
		}
		"""
	}

	/// `Manor` declares `lampCount` lamps. Its `House` opens a `Room` through each of `roomCount` builders, and each room is forwarded
	/// lamps of its own. The app’s `View` fills the room’s place and opens a `Hall`, whose place `Picture` fills, which receives
	/// every lamp.
	private static func textOfForwardedLamps(roomCount: Int, lampCount: Int) -> String {
		func type(_ name: String, _ arguments: String, conformances: String = "", _ declarations: [String]) -> String {
			let properties = declarations.map { String($0.split(separator: " let ", maxSplits: 1)[1]) }
			let labels = properties.map { String($0.prefix { $0 != ":" }) }
			return """
			@Instantiable\(arguments)
			public final class \(name): Instantiable\(conformances), @unchecked Sendable {
			    public init(\(properties.joined(separator: ", "))) { \(labels.map { "self.\($0) = \($0)" }.joined(separator: "; ")) }
			\(declarations.map { "    \($0)" }.joined(separator: "\n"))
			}

			"""
		}
		func lamps(_ source: String) -> [String] {
			(0..<lampCount).map { "@\(source) public let lamp\($0): Lamp\($0)" }
		}
		let library = "(generateDependencyTree: true)"
		return """
		// module: Core package: shop

		public protocol Viewing: AnyObject, Sendable {}
		public protocol Hanging: AnyObject, Sendable {}
		\((0..<lampCount).map { type("Lamp\($0)", "", []) }.joined())
		\(type("Hall", library, ["@Instantiated(fulfilledByType: \"Picture\") public let wallBuilder: ErasedInstantiator<(), any Hanging>"]))
		\(type("Room", library, lamps("Forwarded") + ["@Instantiated(fulfilledByType: \"View\") public let viewBuilder: SendableErasedInstantiator<(), any Viewing>"]))
		\(type("House", library, (0..<roomCount).map { "@Instantiated public let room\($0)Builder: Instantiator<Room>" }))
		\(type("Manor", library, lamps("Instantiated") + ["@Instantiated public let house: House"]))
		// module: Towns package: shop

		import Core

		\(type("Town", library, ["@Instantiated public let manorBuilder: SendableInstantiator<Manor>", "@Instantiated public let hallBuilder: Instantiator<Hall>"]))
		// module: App package: shop

		import Core
		import Towns

		\(type("Picture", "(fulfillingAdditionalTypes: [Hanging.self])", conformances: ", Hanging", lamps("Received")))
		\(type("View", "(fulfillingAdditionalTypes: [Viewing.self])", conformances: ", Viewing", ["@Instantiated public let hallBuilder: Instantiator<Hall>"]))
		\(type("Root", "(isRoot: true)", lamps("Instantiated") + ["@Instantiated public let town: Town"]))
		"""
	}

	/// `Town` opens `houseCount` houses with a lamp each, or a `Manor` with one around each, and in each house a `Room` that is forwarded
	/// another lamp. The app’s `View` fills the room’s place, or that of the `Corner` in it, and opens a `Hall`, whose place `Picture`
	/// fills, which receives the lamp.
	private static func textOfForwardedLamp(_ app: ForwardedLampApp, isAtticBesideRoom: Bool = false, houseCount: Int = 1, isLampOptional: Bool = false, isPlaceOfCorner: Bool = false, isLampInsideWrapper: Bool = false) -> String {
		let receivedLamp = isLampOptional ? "Lamp?" : "Lamp"
		let forwardedLamp = isLampInsideWrapper ? "SendableLazilyInstantiated<\(receivedLamp)>" : receivedLamp
		let place = isPlaceOfCorner
			? (label: "cornerBuilder", type: "SendableInstantiator<Corner>")
			: (label: "viewBuilder", type: "SendableErasedInstantiator<(), any Viewing>")
		let room = """
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Resting.self])
		public final class Room: Instantiable, Resting, @unchecked Sendable {
		    public init(lamp: \(forwardedLamp), \(place.label): \(place.type)) {
		        self.lamp = lamp
		        self.\(place.label) = \(place.label)
		    }

		    @Forwarded public let lamp: \(forwardedLamp)
		    @Instantiated\(isPlaceOfCorner ? "" : "(fulfilledByType: \"View\")") public let \(place.label): \(place.type)
		}
		"""
		let corner = """
		@Instantiable
		public final class Corner: Instantiable, @unchecked Sendable {
		    public init(viewBuilder: SendableErasedInstantiator<(), any Viewing>) {
		        self.viewBuilder = viewBuilder
		    }

		    @Instantiated(fulfilledByType: "View") public let viewBuilder: SendableErasedInstantiator<(), any Viewing>
		}
		"""
		let attic = """
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Lofting.self])
		public final class Attic: Instantiable, Lofting, @unchecked Sendable {
		    public init(viewBuilder: SendableErasedInstantiator<(), any Viewing>) {
		        self.viewBuilder = viewBuilder
		    }

		    @Instantiated(fulfilledByType: "View") public let viewBuilder: SendableErasedInstantiator<(), any Viewing>
		}
		"""
		let manor = """
		@Instantiable(generateDependencyTree: true)
		public final class Manor: Instantiable, @unchecked Sendable {
		    public init(lamp: Lamp, house: House) {
		        self.lamp = lamp
		        self.house = house
		    }

		    @Instantiated public let lamp: Lamp
		    @Instantiated public let house: House
		}
		"""
		let isRoomInHousesModule = app == .houseOpensRoomItself
		let houseBuildsLamp = app != .manorAboveHouse
		let suffixes = (0..<houseCount).map { $0 == 0 ? "" : "\($0)" }
		let houseType = houseBuildsLamp ? "House" : "Manor"
		return """
		// module: Core package: shop

		public protocol Resting: AnyObject, Sendable {}
		public protocol Lofting: AnyObject, Sendable {}
		public protocol Viewing: AnyObject, Sendable {}
		public protocol Hanging: AnyObject, Sendable {}

		@Instantiable
		public final class Lamp: Instantiable, Sendable {
		    public init() {}
		}

		\(isRoomInHousesModule ? room : "")

		\(suffixes.map { suffix in
			"""
			@Instantiable(generateDependencyTree: true)
			public final class House\(suffix): Instantiable, @unchecked Sendable {
			    public init(\(houseBuildsLamp ? "lamp: Lamp, " : "")denBuilder: \(isRoomInHousesModule ? "Instantiator<Room>" : "ErasedInstantiator<\(forwardedLamp), any Resting>")\(isAtticBesideRoom ? ", loft: any Lofting" : "")) {
			        \(houseBuildsLamp ? "self.lamp = lamp" : "")
			        self.denBuilder = denBuilder
			        \(isAtticBesideRoom ? "self.loft = loft" : "")
			    }

			    \(houseBuildsLamp ? "@Instantiated public let lamp: Lamp" : "")
			    @Instantiated\(isRoomInHousesModule ? "" : "(fulfilledByType: \"Room\")") public let denBuilder: \(isRoomInHousesModule ? "Instantiator<Room>" : "ErasedInstantiator<\(forwardedLamp), any Resting>")
			    \(isAtticBesideRoom ? "@Instantiated public let loft: any Lofting" : "")
			}
			"""
		}.joined(separator: "\n\n"))

		\(houseBuildsLamp ? "" : manor)

		@Instantiable(generateDependencyTree: true)
		public final class Hall: Instantiable, @unchecked Sendable {
		    public init(wallBuilder: ErasedInstantiator<(), any Hanging>) {
		        self.wallBuilder = wallBuilder
		    }

		    @Instantiated(fulfilledByType: "Picture") public let wallBuilder: ErasedInstantiator<(), any Hanging>
		}

		// module: Rooms package: shop
		import Core

		public enum RoomsModule {}

		\(isRoomInHousesModule ? "" : room)

		\(isAtticBesideRoom ? attic : "")

		\(isPlaceOfCorner ? corner : "")

		// module: Towns package: shop
		import Core
		import Rooms

		@Instantiable(generateDependencyTree: true)
		public final class Town: Instantiable, @unchecked Sendable {
		    public init(\(suffixes.map { "house\($0)Builder: SendableInstantiator<\(houseType)\($0)>, " }.joined())hallBuilder: Instantiator<Hall>) {
		        \(suffixes.map { "self.house\($0)Builder = house\($0)Builder" }.joined(separator: "\n        "))
		        self.hallBuilder = hallBuilder
		    }

		    \(suffixes.map { "@Instantiated public let house\($0)Builder: SendableInstantiator<\(houseType)\($0)>" }.joined(separator: "\n    "))
		    @Instantiated public let hallBuilder: Instantiator<Hall>
		}

		// module: App package: shop
		import Core
		import Rooms
		import Towns

		@Instantiable(fulfillingAdditionalTypes: [Hanging.self])
		public final class Picture: Instantiable, Hanging, @unchecked Sendable {
		    public init(lamp: \(receivedLamp)) {
		        self.lamp = lamp
		    }

		    @Received\(isLampOptional ? "(onlyIfAvailable: true)" : "") public let lamp: \(receivedLamp)
		}

		@Instantiable(fulfillingAdditionalTypes: [Viewing.self])
		public final class View: Instantiable, Viewing, @unchecked Sendable {
		    public init(hallBuilder: Instantiator<Hall>) {
		        self.hallBuilder = hallBuilder
		    }

		    @Instantiated public let hallBuilder: Instantiator<Hall>
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(lamp: Lamp, town: Town) {
		        self.lamp = lamp
		        self.town = town
		    }

		    @Instantiated public let lamp: Lamp
		    @Instantiated public let town: Town
		}
		"""
	}

	private static let textOfRoomAndLoft = """
	// module: Feature package: shop

	public protocol Guest: AnyObject, Sendable {}
	public protocol Panel: AnyObject, Sendable {}

	@Instantiable
	public final class Pass: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Room: Instantiable, @unchecked Sendable {
	    public init(pass: Pass, guest: SendableLazilyInstantiated<any Guest>) {
	        self.pass = pass
	        self.guest = guest
	    }

	    @Forwarded public let pass: Pass
	    @Instantiated public let guest: SendableLazilyInstantiated<any Guest>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Loft: Instantiable, @unchecked Sendable {
	    public init(pass: Pass, guest: SendableLazilyInstantiated<any Guest>) {
	        self.pass = pass
	        self.guest = guest
	    }

	    @Forwarded public let pass: Pass
	    @Instantiated public let guest: SendableLazilyInstantiated<any Guest>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Frame: Instantiable, @unchecked Sendable {
	    public init(pass: Pass, panel: SendableLazilyInstantiated<any Panel>) {
	        self.pass = pass
	        self.panel = panel
	    }

	    @Instantiated public let pass: Pass
	    @Instantiated public let panel: SendableLazilyInstantiated<any Panel>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Door: Instantiable, @unchecked Sendable {
	    public init(roomBuilder: Instantiator<Room>, loftBuilder: Instantiator<Loft>) {
	        self.roomBuilder = roomBuilder
	        self.loftBuilder = loftBuilder
	    }

	    @Instantiated public let roomBuilder: Instantiator<Room>
	    @Instantiated public let loftBuilder: Instantiator<Loft>
	}

	// module: App package: shop
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [Guest.self])
	public final class LiveGuest: Instantiable, Guest, @unchecked Sendable {
	    public init(pass: Pass, frame: Frame) {
	        self.pass = pass
	        self.frame = frame
	    }

	    @Received public let pass: Pass
	    @Instantiated public let frame: Frame
	}

	@Instantiable(fulfillingAdditionalTypes: [Panel.self])
	public final class LivePanel: Instantiable, Panel, @unchecked Sendable {
	    public init(door: Door) {
	        self.door = door
	    }

	    @Instantiated public let door: Door
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(door: Door) {
	        self.door = door
	    }

	    @Instantiated public let door: Door
	}
	"""

	private static let textOfCornerOpenedInBothForms = """
	// module: Core package: shop

	public protocol Resting: AnyObject, Sendable {}
	public protocol Viewing: AnyObject, Sendable {}
	public protocol Hanging: AnyObject, Sendable {}

	@Instantiable
	public final class Lamp: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class House: Instantiable, @unchecked Sendable {
	    public init(lamp: Lamp, den: any Resting) {
	        self.lamp = lamp
	        self.den = den
	    }

	    @Instantiated public let lamp: Lamp
	    @Instantiated public let den: any Resting
	}

	@Instantiable(generateDependencyTree: true)
	public final class Hall: Instantiable, @unchecked Sendable {
	    public init(wall: any Hanging) {
	        self.wall = wall
	    }

	    @Instantiated public let wall: any Hanging
	}

	// module: Rooms package: shop
	import Core

	@Instantiable(generateDependencyTree: true)
	public final class Corner: Instantiable, @unchecked Sendable {
	    public init(view: any Viewing) {
	        self.view = view
	    }

	    @Instantiated public let view: any Viewing
	}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Resting.self])
	public final class Room: Instantiable, Resting, @unchecked Sendable {
	    public init(cornerBuilder: SendableInstantiator<Corner>, corner: Corner) {
	        self.cornerBuilder = cornerBuilder
	        self.corner = corner
	    }

	    @Instantiated public let cornerBuilder: SendableInstantiator<Corner>
	    @Instantiated public let corner: Corner
	}

	// module: Towns package: shop
	import Core
	import Rooms

	@Instantiable(generateDependencyTree: true)
	public final class Town: Instantiable, @unchecked Sendable {
	    public init(house: House, hallBuilder: Instantiator<Hall>) {
	        self.house = house
	        self.hallBuilder = hallBuilder
	    }

	    @Instantiated public let house: House
	    @Instantiated public let hallBuilder: Instantiator<Hall>
	}

	// module: App package: shop
	import Core
	import Rooms
	import Towns

	@Instantiable(fulfillingAdditionalTypes: [Hanging.self])
	public final class Picture: Instantiable, Hanging, @unchecked Sendable {
	    public init(lamp: Lamp) {
	        self.lamp = lamp
	    }

	    @Received public let lamp: Lamp
	}

	@Instantiable(fulfillingAdditionalTypes: [Viewing.self])
	public final class View: Instantiable, Viewing, @unchecked Sendable {
	    public init(hall: Hall) {
	        self.hall = hall
	    }

	    @Instantiated public let hall: Hall
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(lamp: Lamp, town: Town) {
	        self.lamp = lamp
	        self.town = town
	    }

	    @Instantiated public let lamp: Lamp
	    @Instantiated public let town: Town
	}
	"""

	/// `Loft` opens its `Shelf` directly, where the lamp of the `Wing` around it reaches the keeper, and inside a `Nook` with a lamp of
	/// its own. Each round of the loop makes the wing’s lamp again, so the error tells of the `Nook`’s, and never says that the
	/// wing’s stays behind when `Keeper` opens the next hall.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNookKeepsItsLampOutsideSendableFunction_whenEachRoundOfLoopMakesTheWingsLampAgain(isNookFirst: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):10:5: error: `Picture` receives `lamp: Lamp`, which `Nook` declares outside the `@Sendable` function that builds `pictureBuilder: SendableErasedInstantiator<(), any Hanging>`, and SafeDI hands the builder for `Keeper`’s `pictureBuilder: SendableErasedInstantiator<(), any Hanging>` (`pictureBuilder` of `picture_HangingSendableBuilder`) only what that function binds. Move `Picture` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.
			\(fixtures["Lofts"]!["Lofts.swift"]):28:5: note: `Nook` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfLoft(isNookFirst: isNookFirst)).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	private static func textOfLoft(isNookFirst: Bool) -> String {
		let openings = isNookFirst ? ["nookBuilder: Instantiator<Nook>", "shelf: Shelf"] : ["shelf: Shelf", "nookBuilder: Instantiator<Nook>"]
		return """
		// module: Lofts package: shop

		public protocol Keeping: AnyObject, Sendable {}
		public protocol Hanging: AnyObject, Sendable {}

		@Instantiable
		public final class Lamp: Instantiable, Sendable {
		    public init() {}
		}

		@Instantiable(generateDependencyTree: true)
		public final class Loft: Instantiable, @unchecked Sendable {
		    public init(\(openings[0]), \(openings[1])) {
		        self.nookBuilder = nookBuilder
		        self.shelf = shelf
		    }

		    @Instantiated public let \(openings[0])
		    @Instantiated public let \(openings[1])
		}

		@Instantiable
		public final class Nook: Instantiable, @unchecked Sendable {
		    public init(lamp: Lamp, shelf: Shelf) {
		        self.lamp = lamp
		        self.shelf = shelf
		    }

		    @Instantiated public let lamp: Lamp
		    @Instantiated public let shelf: Shelf
		}

		@Instantiable
		public final class Shelf: Instantiable, @unchecked Sendable {
		    public init(keeper: any Keeping) {
		        self.keeper = keeper
		    }

		    @Instantiated public let keeper: any Keeping
		}

		// module: Houses package: shop
		import Lofts

		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable, @unchecked Sendable {
		    public init(hallBuilder: Instantiator<Hall>) {
		        self.hallBuilder = hallBuilder
		    }

		    @Instantiated public let hallBuilder: Instantiator<Hall>
		}

		@Instantiable
		public final class Hall: Instantiable, @unchecked Sendable {
		    public init(wing: Wing) {
		        self.wing = wing
		    }

		    @Instantiated public let wing: Wing
		}

		@Instantiable
		public final class Wing: Instantiable, @unchecked Sendable {
		    public init(lamp: Lamp, loftBuilder: Instantiator<Loft>) {
		        self.lamp = lamp
		        self.loftBuilder = loftBuilder
		    }

		    @Instantiated public let lamp: Lamp
		    @Instantiated public let loftBuilder: Instantiator<Loft>
		}

		@Instantiable(fulfillingAdditionalTypes: [Keeping.self])
		public final class Keeper: Instantiable, Keeping, @unchecked Sendable {
		    public init(hallBuilder: Instantiator<Hall>, pictureBuilder: SendableErasedInstantiator<(), any Hanging>) {
		        self.hallBuilder = hallBuilder
		        self.pictureBuilder = pictureBuilder
		    }

		    @Instantiated public let hallBuilder: Instantiator<Hall>
		    @Instantiated(fulfilledByType: "Picture") public let pictureBuilder: SendableErasedInstantiator<(), any Hanging>
		}

		// module: App package: shop
		import Houses
		import Lofts

		@Instantiable(fulfillingAdditionalTypes: [Hanging.self])
		public final class Picture: Instantiable, Hanging, @unchecked Sendable {
		    public init(lamp: Lamp) {
		        self.lamp = lamp
		    }

		    @Received public let lamp: Lamp
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(house: House) {
		        self.house = house
		    }

		    @Instantiated public let house: House
		}
		"""
	}

	/// `Attic` binds `lamp` to a `Rug` on a third way to the room, so the picture asks for a lamp only if available. The library
	/// tells of the rug and of both lamps, and the yard’s, which nothing hands on, stands for the lamps in every order. In one
	/// order, the picture in the yard’s room would otherwise silently get none.
	@Test(arguments: [
		[.yard, .town, .attic], [.yard, .attic, .town], [.town, .yard, .attic], [.town, .attic, .yard], [.attic, .yard, .town], [.attic, .town, .yard],
	] as [[OpeningOfRegion]])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampLibraryKeepsToItself_whenThirdWayBindsItsLabelToAnotherType(openings: [OpeningOfRegion]) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):12:5: error: `Picture` receives `lamp: Lamp?`, which `Yard` builds above `Region`’s call of `Room`, but `Region` passes the builder for `Room`’s `view: any Viewing` (`view` of `viewingBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Room`, so SafeDI hands it to the builder, or move `View` and the types it instantiates to module `Regions` or a module that `Regions` lists among its SafeDI dependencies, so `Region` fills the builder itself.
			\(fixtures["Regions"]!["Regions.swift"]):13:5: note: `Yard` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfRegion(isRoomOpenedByYard: true, openings: openings, isLampOfPictureOptional: true)).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	enum OpeningOfRegion: String, CustomTestStringConvertible {
		case yard = "Instantiator<Yard>"
		case town = "SendableInstantiator<Town>"
		case attic = "Instantiator<Attic>"

		var testDescription: String {
			label
		}

		var label: String {
			switch self {
			case .yard: "yardBuilder"
			case .town: "townBuilder"
			case .attic: "atticBuilder"
			}
		}
	}

	/// - Parameter isLampOfPictureOptional: Whether the picture asks for a lamp only if available, and the app has none of its own.
	private static func textOfRegion(isRoomOpenedByYard: Bool, openings: [OpeningOfRegion] = [.yard, .town], isLampOfPictureOptional: Bool = false) -> String {
		let yard = """
		@Instantiable
		public final class Yard: Instantiable, @unchecked Sendable {
		    public init(room: LazilyInstantiated<Room>, lamp: Lamp) {
		        self.room = room
		        self.lamp = lamp
		    }

		    @Instantiated public let room: LazilyInstantiated<Room>
		    @Instantiated public let lamp: Lamp
		}
		"""
		let attic = """
		@Instantiable
		public final class Attic: Instantiable, @unchecked Sendable {
		    public init(room: LazilyInstantiated<Room>, lamp: Rug) {
		        self.room = room
		        self.lamp = lamp
		    }

		    @Instantiated public let room: LazilyInstantiated<Room>
		    @Instantiated public let lamp: Rug
		}
		"""
		let typeOfOpening = { (opening: OpeningOfRegion) in opening == .yard && !isRoomOpenedByYard ? "Instantiator<House>" : opening.rawValue }
		let lamp = isLampOfPictureOptional ? "Lamp?" : "Lamp"
		return """
		// module: Core package: shop

		public protocol Resting: AnyObject, Sendable {}
		public protocol Viewing: AnyObject, Sendable {}
		public protocol Hanging: AnyObject, Sendable {}

		@Instantiable
		public final class Lamp: Instantiable, Sendable {
		    public init() {}
		}

		@Instantiable
		public final class Rug: Instantiable, Sendable {
		    public init() {}
		}

		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable, @unchecked Sendable {
		    public init(den: any Resting, lamp: Lamp) {
		        self.den = den
		        self.lamp = lamp
		    }

		    @Instantiated public let den: any Resting
		    @Instantiated public let lamp: Lamp
		}

		@Instantiable(generateDependencyTree: true)
		public final class Hall: Instantiable, @unchecked Sendable {
		    public init(wallBuilder: ErasedInstantiator<(), any Hanging>) {
		        self.wallBuilder = wallBuilder
		    }

		    @Instantiated(fulfilledByType: "Picture") public let wallBuilder: ErasedInstantiator<(), any Hanging>
		}

		// module: Rooms package: shop
		import Core

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Resting.self])
		public final class Room: Instantiable, Resting, @unchecked Sendable {
		    public init(view: any Viewing) {
		        self.view = view
		    }

		    @Instantiated public let view: any Viewing
		}

		// module: Towns package: shop
		import Core
		import Rooms

		@Instantiable(generateDependencyTree: true)
		public final class Town: Instantiable, @unchecked Sendable {
		    public init(house: House, hallBuilder: SendableInstantiator<Hall>) {
		        self.house = house
		        self.hallBuilder = hallBuilder
		    }

		    @Instantiated public let house: House
		    @Instantiated public let hallBuilder: SendableInstantiator<Hall>
		}

		// module: Regions package: shop
		import Core
		import Rooms
		import Towns

		\(isRoomOpenedByYard ? yard : "")
		\(openings.contains(.attic) ? attic : "")

		@Instantiable(generateDependencyTree: true)
		public final class Region: Instantiable, @unchecked Sendable {
		    public init(\(openings.map { "\($0.label): \(typeOfOpening($0))" }.joined(separator: ", "))) {
		        \(openings.map { "self.\($0.label) = \($0.label)" }.joined(separator: "\n        "))
		    }

		    \(openings.map { "@Instantiated public let \($0.label): \(typeOfOpening($0))" }.joined(separator: "\n    "))
		}

		// module: App package: shop
		import Core
		import Regions
		import Rooms
		import Towns

		@Instantiable(fulfillingAdditionalTypes: [Hanging.self])
		public final class Picture: Instantiable, Hanging, @unchecked Sendable {
		    public init(lamp: \(lamp)) {
		        self.lamp = lamp
		    }

		    @Received\(isLampOfPictureOptional ? "(onlyIfAvailable: true)" : "") public let lamp: \(lamp)
		}

		@Instantiable(fulfillingAdditionalTypes: [Viewing.self])
		public final class View: Instantiable, Viewing, @unchecked Sendable {
		    public init(hallBuilder: SendableInstantiator<Hall>) {
		        self.hallBuilder = hallBuilder
		    }

		    @Instantiated public let hallBuilder: SendableInstantiator<Hall>
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(\(isLampOfPictureOptional ? "" : "lamp: Lamp, ")region: Region) {
		        \(isLampOfPictureOptional ? "" : "self.lamp = lamp")
		        self.region = region
		    }

		    \(isLampOfPictureOptional ? "" : "@Instantiated public let lamp: Lamp")
		    @Instantiated public let region: Region
		}
		"""
	}

	/// `Core`’s `Nook` builds a lamp, a `Room` that is forwarded another, and an `Attic` with a place. `Room` holds `Rooms`’ own type
	/// `other`, which leads to a `Corner` with a place of the same type. `Town` passes both places up. The app’s `View` fills them and
	/// opens a `Hall`, whose place `Picture` fills, which receives the lamp.
	private static func textOfNooks(other: String) -> String {
		"""
		// module: Core package: shop
		public protocol Resting: AnyObject, Sendable {}
		public protocol Lofting: AnyObject, Sendable {}
		public protocol Viewing: AnyObject, Sendable {}
		public protocol Hanging: AnyObject, Sendable {}

		@Instantiable
		public final class Lamp: Instantiable, Sendable {
		    public init() {}
		}

		@Instantiable
		final class Nook: Instantiable, @unchecked Sendable {
		    init(lamp: Lamp, denBuilder: ErasedInstantiator<Lamp, any Resting>, loft: any Lofting) {
		        self.lamp = lamp
		        self.denBuilder = denBuilder
		        self.loft = loft
		    }

		    @Instantiated let lamp: Lamp
		    @Instantiated(fulfilledByType: "Room") let denBuilder: ErasedInstantiator<Lamp, any Resting>
		    @Instantiated let loft: any Lofting
		}

		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable, @unchecked Sendable {
		    init(nook: Nook) {
		        self.nook = nook
		    }

		    @Instantiated let nook: Nook
		}

		@Instantiable(generateDependencyTree: true)
		public final class Hall: Instantiable, @unchecked Sendable {
		    public init(wallBuilder: ErasedInstantiator<(), any Hanging>) {
		        self.wallBuilder = wallBuilder
		    }

		    @Instantiated(fulfilledByType: "Picture") public let wallBuilder: ErasedInstantiator<(), any Hanging>
		}

		// module: Rooms package: shop
		import Core

		@Instantiable(generateDependencyTree: true)
		public final class Corner: Instantiable, @unchecked Sendable {
		    public init(lamp: Lamp, viewBuilder: SendableErasedInstantiator<(), any Viewing>) {
		        self.lamp = lamp
		        self.viewBuilder = viewBuilder
		    }

		    @Forwarded public let lamp: Lamp
		    @Instantiated(fulfilledByType: "View") public let viewBuilder: SendableErasedInstantiator<(), any Viewing>
		}

		@Instantiable
		final class Shelf: Instantiable, @unchecked Sendable {
		    init(cornerBuilder: SendableInstantiator<Corner>) {
		        self.cornerBuilder = cornerBuilder
		    }

		    @Instantiated let cornerBuilder: SendableInstantiator<Corner>
		}

		@Instantiable
		final class \(other): Instantiable, @unchecked Sendable {
		    init(shelf: Shelf) {
		        self.shelf = shelf
		    }

		    @Instantiated let shelf: Shelf
		}

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Resting.self])
		public final class Room: Instantiable, Resting, @unchecked Sendable {
		    init(lamp: Lamp, recess: \(other)) {
		        self.lamp = lamp
		        self.recess = recess
		    }

		    @Forwarded let lamp: Lamp
		    @Instantiated let recess: \(other)
		}

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Lofting.self])
		public final class Attic: Instantiable, Lofting, @unchecked Sendable {
		    public init(viewBuilder: SendableErasedInstantiator<(), any Viewing>) {
		        self.viewBuilder = viewBuilder
		    }

		    @Instantiated(fulfilledByType: "View") public let viewBuilder: SendableErasedInstantiator<(), any Viewing>
		}

		// module: Towns package: shop
		import Core
		import Rooms

		@Instantiable(generateDependencyTree: true)
		public final class Town: Instantiable, @unchecked Sendable {
		    public init(houseBuilder: SendableInstantiator<House>, hallBuilder: Instantiator<Hall>) {
		        self.houseBuilder = houseBuilder
		        self.hallBuilder = hallBuilder
		    }

		    @Instantiated public let houseBuilder: SendableInstantiator<House>
		    @Instantiated public let hallBuilder: Instantiator<Hall>
		}

		// module: App package: shop
		import Core
		import Rooms
		import Towns

		@Instantiable(fulfillingAdditionalTypes: [Hanging.self])
		public final class Picture: Instantiable, Hanging, @unchecked Sendable {
		    public init(lamp: Lamp) {
		        self.lamp = lamp
		    }

		    @Received public let lamp: Lamp
		}

		@Instantiable(fulfillingAdditionalTypes: [Viewing.self])
		public final class View: Instantiable, Viewing, @unchecked Sendable {
		    public init(hallBuilder: Instantiator<Hall>) {
		        self.hallBuilder = hallBuilder
		    }

		    @Instantiated public let hallBuilder: Instantiator<Hall>
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(lamp: Lamp, town: Town) {
		        self.lamp = lamp
		        self.town = town
		    }

		    @Instantiated public let lamp: Lamp
		    @Instantiated public let town: Town
		}
		"""
	}

	private static let textOfHouseBuiltAgainBeneathItsWindow = """
	// module: Houses package: shop

	public protocol Viewing: AnyObject, Sendable {}
	public protocol Glazing: AnyObject, Sendable {}

	@Instantiable
	public final class Lamp: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Porch: Instantiable, @unchecked Sendable {
	    public init(lamp: Lamp, window: any Glazing) {
	        self.lamp = lamp
	        self.window = window
	    }

	    @Instantiated public let lamp: Lamp
	    @Instantiated public let window: any Glazing
	}

	@Instantiable(generateDependencyTree: true)
	public final class House: Instantiable, @unchecked Sendable {
	    public init(view: any Viewing, porch: Porch) {
	        self.view = view
	        self.porch = porch
	    }

	    @Instantiated public let view: any Viewing
	    @Instantiated public let porch: Porch
	}

	// module: Towns package: shop
	import Houses

	public protocol Hanging: AnyObject, Sendable {}

	@Instantiable
	public final class Wall: Instantiable, @unchecked Sendable {
	    public init(picture: any Hanging) {
	        self.picture = picture
	    }

	    @Instantiated public let picture: any Hanging
	}

	@Instantiable
	public final class Attic: Instantiable, @unchecked Sendable {
	    public init(lamp: Lamp, wall: Wall) {
	        self.lamp = lamp
	        self.wall = wall
	    }

	    @Instantiated public let lamp: Lamp
	    @Instantiated public let wall: Wall
	}

	@Instantiable(fulfillingAdditionalTypes: [Viewing.self])
	public final class View: Instantiable, Viewing, @unchecked Sendable {
	    public init(wall: Wall, attic: Attic) {
	        self.wall = wall
	        self.attic = attic
	    }

	    @Instantiated public let wall: Wall
	    @Instantiated public let attic: Attic
	}

	@Instantiable(fulfillingAdditionalTypes: [Glazing.self])
	public final class Window: Instantiable, Glazing, @unchecked Sendable {
	    public init(houseBuilder: Instantiator<House>) {
	        self.houseBuilder = houseBuilder
	    }

	    @Instantiated public let houseBuilder: Instantiator<House>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Town: Instantiable, @unchecked Sendable {
	    public init(house: House) {
	        self.house = house
	    }

	    @Instantiated public let house: House
	}

	// module: App package: shop
	import Houses
	import Towns

	@Instantiable(fulfillingAdditionalTypes: [Hanging.self])
	public final class Picture: Instantiable, Hanging, @unchecked Sendable {
	    public init(lamp: Lamp) {
	        self.lamp = lamp
	    }

	    @Received public let lamp: Lamp
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(lamp: Lamp, town: Town) {
	        self.lamp = lamp
	        self.town = town
	    }

	    @Instantiated public let lamp: Lamp
	    @Instantiated public let town: Town
	}
	"""

	/// `House` builds `values` lamps, and `places` views, each of which builds lamps of its own for its picture. The first view opens
	/// `House` again.
	private static func textOfHouse(places: Int, values: Int) -> String {
		func type(_ name: String, _ arguments: String, conformances: String = "", _ declarations: [String]) -> String {
			let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
			return """
			@Instantiable\(arguments)
			public final class \(name): Instantiable\(conformances) {
			    public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
			\(declarations.map { "    \($0)" }.joined(separator: "\n"))
			}
			"""
		}
		let lamps = (0..<values).map { "@Instantiated public let lamp\($0): Lamp\($0)" }
		return """
		// module: Plans package: shop
		\((0..<places).map { "public protocol Viewing\($0): AnyObject {}" }.joined(separator: "\n"))
		\((0..<values).map { type("Lamp\($0)", "", []) }.joined(separator: "\n"))
		// module: Houses package: shop
		import Plans
		\(type("House", "(generateDependencyTree: true)", (0..<places).map { "@Instantiated(fulfilledByType: \"View\($0)\") public let view\($0)Builder: ErasedInstantiator<(), any Viewing\($0)>" } + lamps))
		// module: App package: shop
		import Houses
		import Plans
		\((0..<places).map { view in
			type("View\(view)", "(fulfillingAdditionalTypes: [Viewing\(view).self])", conformances: ", Viewing\(view)", lamps + ["@Instantiated public let picture: Picture"] + (view == 0 ? ["@Instantiated public let houseBuilder: Instantiator<House>"] : []))
		}.joined(separator: "\n"))
		\(type("Picture", "", (0..<values).map { "@Received public let lamp\($0): Lamp\($0)" }))
		\(type("Root", "(isRoot: true)", ["@Instantiated public let house: House"]))
		"""
	}

	/// `count` library types with a place each, beneath a lamp of its own, and an app whose view of each opens the next one,
	/// the last one the first again. Each view builds a lamp, so no value is left out.
	private static func textOfViews(count: Int) -> String {
		let views = 0..<count
		return """
		// module: Plans package: shop

		\(views.map { "public protocol Viewing\($0): AnyObject {}" }.joined(separator: "\n"))

		@Instantiable
		public final class Lamp: Instantiable {
		    public init() {}
		}

		// module: Houses package: shop
		import Plans

		\(views.map { view in
			"""
			@Instantiable(generateDependencyTree: true)
			public final class House\(view): Instantiable {
			    public init(lamp: Lamp, viewBuilder: ErasedInstantiator<(), any Viewing\(view)>) {
			        self.lamp = lamp
			        self.viewBuilder = viewBuilder
			    }

			    @Instantiated(fulfilledByType: "View\(view)") public let viewBuilder: ErasedInstantiator<(), any Viewing\(view)>
			    @Instantiated public let lamp: Lamp
			}
			"""
		}.joined(separator: "\n\n"))

		// module: App package: shop
		import Houses
		import Plans

		\(views.map { view in
			"""
			@Instantiable(fulfillingAdditionalTypes: [Viewing\(view).self])
			public final class View\(view): Instantiable, Viewing\(view) {
			    public init(lamp: Lamp, picture: Picture, houseBuilder: Instantiator<House\((view + 1) % count)>) {
			        self.lamp = lamp
			        self.picture = picture
			        self.houseBuilder = houseBuilder
			    }

			    @Instantiated public let lamp: Lamp
			    @Instantiated public let picture: Picture
			    @Instantiated public let houseBuilder: Instantiator<House\((view + 1) % count)>
			}
			"""
		}.joined(separator: "\n\n"))

		@Instantiable
		public final class Picture: Instantiable {
		    public init(lamp: Lamp) {
		        self.lamp = lamp
		    }

		    @Received public let lamp: Lamp
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(house: House0) {
		        self.house = house
		    }

		    @Instantiated public let house: House0
		}
		"""
	}
}
