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
			\(fixtures["App"]!["App.swift"]):12:5: error: `Picture` receives `lamp: Lamp`, which `House` builds where it calls `Room`, but `House` passes the builder for `Room`’s `viewBuilder: ErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingBuilder`) on from its own caller, which cannot hand it `House`’s values. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `View` in module `Houses` or a module it lists among its SafeDI dependencies, so `House` fills the builder itself.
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
			\(fixtures["App"]!["App.swift"]):22:5: error: `View` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `viewBuilder: SendableErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingSendableBuilder`) on from its own caller, which cannot hand it that value. Instantiate `lamp` outside `Street` and declare `@Received let lamp: Lamp` on `Street`, so the builder’s caller reads its own, or declare an @Instantiable type that fulfills `View` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 11 : 10):5: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfPlaceFilledByLibrary(erasure: "Sendable", isLampBuiltByHouse: true)).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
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
			\(fixtures["App"]!["App.swift"]):13:5: error: `Picture` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `viewBuilder: SendableErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingSendableBuilder`) on from its own caller, which cannot hand it that value. Instantiate `lamp` outside `Street` and declare `@Received let lamp: Lamp` on `Street`, so the builder’s caller reads its own, or declare an @Instantiable type that fulfills `View` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself.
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
			\(fixtures["App"]!["App.swift"]):13:5: error: `Picture` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builders for `Room`’s `porchBuilder: ErasedInstantiator<(), any Viewing>` (`porchBuilder` of `view_ViewingBuilder`) and `Room`’s `viewBuilder: SendableErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingSendableBuilder`) on from its own caller, which cannot hand them that value. Instantiate `lamp` outside `Street` and declare `@Received let lamp: Lamp` on `Street`, so the builders’ caller reads its own, or declare an @Instantiable type that fulfills `View` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builders itself. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builders, or declare an @Instantiable type that fulfills `View` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builders itself.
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
		let app = Self.app(text: Self.textOfHallOpenedInsidePane(hallType: hallType, isLampReceivedByPane: true, isHallOpenedByVillaToo: false))
		_ = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
	}

	/// `Villa` opens the hall beside a lamp of its own, and nothing leaves that hall out.
	@Test(arguments: ["Hall", "SendableInstantiator<Hall>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampOfTheWayThatIsBuilt_whenLibraryLeavesAnotherWayToThePlaceNil(hallType: String, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):23:5: error: `Picture` receives `lamp: Lamp`, which `Villa` builds above `Town`’s call of `Hall`, but `Town` passes the builder for `Hall`’s `wall: (any Hanging)?` (`wall` of `hangingOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Hall`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Hanging` in module `Towns` or a module it lists among its SafeDI dependencies, so `Town` fills the builder itself.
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
			\(fixtures["App"]!["App.swift"]):23:5: error: `Picture` receives `lamp: Lamp`, which `Villa` builds above `Town`’s call of `Hall`, but `Town` passes the builder for `Hall`’s `wall: (any Hanging)?` (`wall` of `hangingOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Hall`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Hanging` in module `Towns` or a module it lists among its SafeDI dependencies, so `Town` fills the builder itself.
			\(fixtures["Towns"]!["Towns.swift"]):\(reversed ? 26 : 25):5: note: `Villa` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfHallOpenedInsidePane(hallType: "Hall", isLampReceivedByPane: false, isHallOpenedByVillaToo: true)).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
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

	/// `Region` opens the room in `Yard`, whose lamp nothing hands on, and through `Town`, another library that passes the place
	/// up and whose `House` hands its lamp on. The picture in the yard’s room would silently get the root’s lamp, whichever of
	/// the two `Region` lists first.
	@Test(arguments: MultiModuleIntegration.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampLibraryKeepsToItself_whenAnotherLibraryOnAnotherWayHandsOnItsOwn(integration: MultiModuleIntegration, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(ofModule: "App", fixtures: fixtures, integration: integration)):12:5: error: `Picture` receives `lamp: Lamp`, which `Yard` builds above `Region`’s call of `Room`, but `Region` passes the builder for `Room`’s `view: any Viewing` (`view` of `viewingBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Viewing` in module `Regions` or a module it lists among its SafeDI dependencies, so `Region` fills the builder itself.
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
			\(fixtures["App"]!["App.swift"]):11:5: error: `Picture` receives `lamp: Lamp`, which `House` builds above `Town`’s call of `Attic` and `Room`, but `Town` passes the builders for `Attic`’s `viewBuilder: SendableErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingSendableBuilder`) in `Attic`’s tree and `Room`’s `viewBuilder: SendableErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingSendableBuilder`) in `Room`’s tree on from its own caller, which cannot hand them that value. Instantiate `lamp` outside `Town` and declare `@Received let lamp: Lamp` on `Town`, so the builders’ caller reads its own, or declare an @Instantiable type that fulfills `View` in module `Towns` or a module it lists among its SafeDI dependencies, so `Town` fills the builders itself.
			\(fixtures["Core"]!["Core.swift"]):\(reversed ? 24 : 22):5: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfForwardedLamp(.anotherLibraryFillsHouse, isAtticBesideRoom: true)).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The fill of the window builds `House` again, beneath the `Porch` that declares a lamp of its own. The wall that stands
	/// in the view itself would get another lamp there than inline; the attic beside it hands its wall one of its own.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampOfThePlaceWhoseFillBuildsItsLibraryAgain_whenAnotherWayToThePlaceDeclaresItsOwn(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):10:5: error: `Picture` receives `lamp: Lamp`, which the builder for `Porch`’s `window: any Glazing` (`window` of `glazingBuilder`) carries from `Porch`, and that builder’s fill instantiates `House` again (`houseBuilder`). Inline, `Picture` would read `Porch`’s `lamp` inside that `House`, but the call passes the builder on as module `Towns` fills it, whose scope there does not carry `lamp`, so `Picture` would get another value. Declare `@Received let lamp: Lamp` on `House`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Viewing` in module `Houses` or a module it lists among its SafeDI dependencies.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfHouseBuiltAgainBeneathItsWindow).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Core`’s `Nook` keeps its lamp to itself above the attic, where nothing hands one. `Rooms` has a type of its own, beneath a
	/// room that is forwarded a lamp, which stands on the way to the corner alone: whether it is called `Nook` too changes nothing.
	@Test(arguments: ["Nook", "Recess"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampLibraryKeepsToItself_whenAnotherModulesTypeOfTheNameStandsBeneathAForwardedLamp(other: String, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):11:5: error: `Picture` receives `lamp: Lamp`, which `Nook` builds above `Town`’s call of `Attic` and `Corner`, but `Town` passes the builders for `Attic`’s `viewBuilder: SendableErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingSendableBuilder`) in `Attic`’s tree and `Corner`’s `viewBuilder: SendableErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingSendableBuilder`) in `Corner`’s tree on from its own caller, which cannot hand them that value. Instantiate `lamp` outside `Town` and declare `@Received let lamp: Lamp` on `Town`, so the builders’ caller reads its own, or declare an @Instantiable type that fulfills `View` in module `Towns` or a module it lists among its SafeDI dependencies, so `Town` fills the builders itself.
			\(fixtures["Core"]!["Core.swift"]):\(reversed ? 21 : 19):5: note: `Nook` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.textOfNooks(other: other)).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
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

	/// `Town` calls `Street`, whose `Block` opens a `House` with a lamp, and in it a `Room` with a window. `Pane` fills the window,
	/// receives the lamp and opens a `Hall`. The app’s `Frame` fills the hall’s wall and opens a `Gallery`, whose place `Picture`
	/// fills, which receives the lamp. Where `Pane` receives none, `House`’s own level hands its lamp on.
	private static func textOfHallOpenedInsidePane(hallType: String, isLampReceivedByPane: Bool, isHallOpenedByVillaToo: Bool) -> String {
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
		    public init(wall: (any Hanging)?) {
		        self.wall = wall
		    }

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
		    public init(window: (any Viewing)?) {
		        self.window = window
		    }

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

	/// `Town` opens `houseCount` houses with a lamp each, or a `Manor` with one around each, and in each house a `Room` that is forwarded
	/// another lamp. The app’s `View` fills the room’s place, or that of the `Corner` in it, and opens a `Hall`, whose place `Picture`
	/// fills, which receives the lamp.
	private static func textOfForwardedLamp(_ app: ForwardedLampApp, isAtticBesideRoom: Bool = false, houseCount: Int = 1, isLampOptional: Bool = false, isPlaceOfCorner: Bool = false) -> String {
		let forwardedLamp = isLampOptional ? "Lamp?" : "Lamp"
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
		    public init(lamp: \(forwardedLamp)) {
		        self.lamp = lamp
		    }

		    @Received\(isLampOptional ? "(onlyIfAvailable: true)" : "") public let lamp: \(forwardedLamp)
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

	private static func textOfRegion(isRoomOpenedByYard: Bool) -> String {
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
		return """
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

		@Instantiable(generateDependencyTree: true)
		public final class Region: Instantiable, @unchecked Sendable {
		    public init(yardBuilder: Instantiator<\(isRoomOpenedByYard ? "Yard" : "House")>, townBuilder: SendableInstantiator<Town>) {
		        self.yardBuilder = yardBuilder
		        self.townBuilder = townBuilder
		    }

		    @Instantiated public let yardBuilder: Instantiator<\(isRoomOpenedByYard ? "Yard" : "House")>
		    @Instantiated public let townBuilder: SendableInstantiator<Town>
		}

		// module: App package: shop
		import Core
		import Regions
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
		    public init(hallBuilder: SendableInstantiator<Hall>) {
		        self.hallBuilder = hallBuilder
		    }

		    @Instantiated public let hallBuilder: SendableInstantiator<Hall>
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(lamp: Lamp, region: Region) {
		        self.lamp = lamp
		        self.region = region
		    }

		    @Instantiated public let lamp: Lamp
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
