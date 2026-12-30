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

/// `Street` calls the library type `Block` and fills its place with the library type `House`, whose own place it fills with
/// the library type `Room`. SafeDI 2.4.6 never asked for the `Window` of that `Room`, and gave it `nil`. `Street` now passes it
/// on to the app, whose `Pane` reads a `Lamp` that no builder can hand it, or builds a type of the library again. The app still
/// builds, as with 2.4.6.
struct SafeDIToolLibraryPlaceNothingCanFillTests: ~Copyable {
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

	@Test(arguments: MakerOfLamp.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceNil_whenPlaceNeverAskedForBeforeReadsWhatNoBuilderIsHanded(maker: MakerOfLamp, reversed: Bool) async throws {
		let app = Self.app(lampMadeBy: maker)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "false", splitProbe: Self.windowIsBuilt(lampMadeBy: maker), filesToDelete: &files)
	}

	/// `Square` calls `Block` as `Street` does, and hands its own builder what the `Pane` reads, so only one of the two calls
	/// gives `nil`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfOneCall_whenAnotherCallLeavesPlaceOfTheSameTypeNil(reversed: Bool) async throws {
		let app = Self.app(lampMadeBy: .house, callsRoomToo: true)
		var files = [URL]()
		defer { filesToDelete += files }
		let roomOfItsOwn = "Root().hut.room.window != nil"
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[false, true]", splitProbe: "[\(Self.windowIsBuilt(lampMadeBy: .house)), \(roomOfItsOwn)]", filesToDelete: &files)
	}

	/// SafeDI 2.4.6 asked for the place of the `House` itself.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfFillingLibraryType_whenPlaceOfLibraryTypeBeneathItIsLeftNil(reversed: Bool) async throws {
		let app = Self.app(lampMadeBy: .house, houseHasYard: true)
		var files = [URL]()
		defer { filesToDelete += files }
		let yard = "(Root().street.block.houseBuilder.instantiate() as! House).yard != nil"
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[true, false]", splitProbe: "[\(yard), \(Self.windowIsBuilt(lampMadeBy: .house))]", filesToDelete: &files)
	}

	/// `Pane1` reads the `Lamp1` that its own place isn’t handed, so its place stays `nil`. Each other pane is an error only while the
	/// one before it is made, which reads the lamp that its place isn’t handed. So every second place is filled, in one `Town` and
	/// round a ring of two.
	@Test(arguments: [(towns: 1, panesOfEachTown: 5), (towns: 2, panesOfEachTown: 2)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsEverySecondPlace_whenEachFillIsAnErrorOnlyWhileTheOneBeforeItIsMade(ring: (towns: Int, panesOfEachTown: Int), reversed: Bool) async throws {
		let app = Self.appWhosePanesBuildTownAgain(towns: ring.towns, panesOfEachTown: ring.panesOfEachTown, panesReadNextLamp: true)
		var files = [URL]()
		defer { filesToDelete += files }
		let panes = 1...(ring.towns * ring.panesOfEachTown)
		let probes = panes.map { pane in
			"((\(Self.town(ofPane: pane, panesOfEachTown: ring.panesOfEachTown)).street\(pane).block.houseBuilder.instantiate() as! House\(pane)).den as! Room\(pane)).window != nil"
		}
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "\(panes.map { $0.isMultiple(of: 2) })", splitProbe: "[\(probes.joined(separator: ", "))]", filesToDelete: &files)
	}

	/// `Pane4` would read the `Lamp2` that its place isn’t handed only through the panes before it. None of them is made, since each
	/// reads the `Lamp1` that its own place isn’t handed.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfPaneThatLedOnlyThroughOthers_whenTheirFillsAreErrorsTogether(reversed: Bool) async throws {
		let app = Self.appWhosePanesAreRefusedTogether(panesOfEachTown: 4)
		var files = [URL]()
		defer { filesToDelete += files }
		let probes = (1...4).map { "((Root().town.street\($0).block.houseBuilder.instantiate() as! House\($0)).den as! Room\($0)).window != nil" }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[false, false, false, true]", splitProbe: "[\(probes.joined(separator: ", "))]", filesToDelete: &files)
	}

	/// The same ring of three towns as below, with the places as they are today: one module fills `Pane4`’s and `Pane6`’s too.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfFirstTownsSecondPaneAlone_whenFillsOfRingOfThreeTownsAreDecidedOnlyTogether(reversed: Bool) async throws {
		let app = Self.appWhosePanesBuildTownAgain(towns: 3, panesOfEachTown: 2, panesReadNextLamp: true)
		var files = [URL]()
		defer { filesToDelete += files }
		// The first two are the first town’s. The others are reached through the last pane of the town before, where it is made.
		let probes = (1...6).map { pane in
			let town = pane < 3 ? "Optional(Root().town)" : pane < 5 ? "secondTown" : "thirdTown"
			return "\(town).map { (($0.street\(pane).block.houseBuilder.instantiate() as! House\(pane)).den as! Room\(pane)).window != nil }"
		}
		let splitProbe = """
		{
			let secondTown = (((Root().town.street2.block.houseBuilder.instantiate() as! House2).den as! Room2).window as? Pane2)?.townBuilder.instantiate()
			let thirdTown = secondTown.flatMap { ((($0.street4.block.houseBuilder.instantiate() as! House4).den as! Room4).window as? Pane4)?.townBuilder.instantiate() }
			return [\(probes.joined(separator: ", "))]
		}()
		"""
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[Optional(false), Optional(true), Optional(false), Optional(false), nil, nil]", splitProbe: splitProbe, filesToDelete: &files)
	}

	/// Round a ring of three towns only `Pane2` is certain to be made. `Pane3` is an error only while `Pane5` or `Pane6` leads
	/// back to it, and those in turn depend on `Pane4` and `Pane5`. Only one answer fits,
	/// every second pane, but no single fill settles it. So SafeDI leaves the places from the third on `nil`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfSecondTown_whenFillsOfRingOfThreeTownsAreDecidedOnlyTogether(reversed: Bool) async throws {
		let app = Self.appWhosePanesBuildTownAgain(towns: 3, panesOfEachTown: 2, panesReadNextLamp: true)
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = "((\(Self.town(ofPane: 4, panesOfEachTown: 2)).street4.block.houseBuilder.instantiate() as! House4).den as! Room4).window != nil"
		try await withKnownIssue("The place stays `nil`, since whether its fill is an error depends on fills that depend on it") {
			try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: probe, filesToDelete: &files)
		} when: {
			compileVerificationIsEnabled
		} matching: { issue in
			issue.error == nil && issue.comments.isEmpty
		}
	}

	/// While every fill is made, `Pane1`, which reads the `Lamp1` of the house around it, makes an error of `Pane4`, which leads to
	/// it. Without `Pane1`, `Town` asks for other values than before, and only with those is `Pane4` found to be none.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenItsFillIsFoundRightOnlyOnceTownAsksForOtherValues(reversed: Bool) async throws {
		let app = Self.appWhoseLastPaneLeadsToFirst
		// Beneath `Pane4` the place of `Pane1` stays `nil`, so its own window alone is compared.
		let probe = "{ (root: Root) in (((root.town.street4.block.houseBuilder.instantiate() as! House4).den as! Room4).window as? Pane4)?.lamp5 === root.lamp5 }(Root())"
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: probe, filesToDelete: &files)
	}

	/// `Pane1` is an error only while `Pane2` and `Pane3` are made, `Pane2` only while `Pane3` is, and `Pane3` only while `Pane1` is. So
	/// leaving out one after another never comes to an end, and all three places stay `nil`, the known issue of
	/// `generate_fillsBothPlaces_whenEachFillIsAnErrorOnlyWhileTheOtherIsMade`. `Pane4` is never an error.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlacesNil_whenEachOfThreeFillsIsAnErrorOnlyWhileAnotherIsMade(reversed: Bool) async throws {
		let app = Self.appWhosePanesRefuseOneAnother
		var files = [URL]()
		defer { filesToDelete += files }
		let probes = [(1, 1), (2, 2), (3, 3), (2, 4)].map { town, street in
			"((Root().town\(town).street\(street).block.houseBuilder.instantiate() as! House\(street)).den as! Room\(street)).window != nil"
		}
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[false, false, false, true]", splitProbe: "[\(probes.joined(separator: ", "))]", filesToDelete: &files)
	}

	/// The `Room` builds a `House` again and forwards it a `Lamp` of its own.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceNilInEveryRound_whenLibraryTypeOfPlaceBuildsTheFillAroundItAgain(reversed: Bool) async throws {
		let app = Self.app(lampMadeBy: .forwarded, roomBuildsHouseAgain: true)
		var files = [URL]()
		defer { filesToDelete += files }
		let rounds = (0...2).map { round in
			"((Root().street.block.houseBuilder.instantiate(Lamp()) as! House)" + String(repeating: ".den as! Room).nextHouseBuilder.instantiate(Lamp()) as! House)", count: round) + ".den as! Room).window != nil"
		}.enumerated().map { String(repeating: "((", count: $0.offset) + $0.element }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[false, false, false]", splitProbe: "[\(rounds.joined(separator: ", "))]", filesToDelete: &files)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesPlaceAndSaysWhyItIsNil_whenPlaceReadsWhatNoBuilderIsHanded() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app(lampMadeBy: .house).modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Houses)
		import Houses
		#endif
		#if canImport(Plans)
		import Plans
		#endif
		#if canImport(Rooms)
		import Rooms
		#endif
		#if canImport(Streets)
		import Streets
		#endif

		nonisolated func __safeDI_level_Block_CC2CE12783542F51<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Plans_Block.__safeDI_House_HomeCarrier<__safeDI_Built> {
		    .init(houseBuilder: { { _ in __safeDI_placeBuilder() } })
		}

		nonisolated func __safeDI_level_House_1EA29B003D8C678B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Houses_House.__safeDI_DenCarrier<__safeDI_Built> {
		    .init(den: { values_lamp in __safeDI_placeBuilder() })
		}

		extension Root {
		    public convenience init() {
		        func __safeDI_windowOptionalBuilder<__safeDI_Built>() -> __safeDI_Streets_Street.SafeDIScope_WindowOptional.__safeDI_Builder<__safeDI_Built?> {
		            .init(block_house_HomeBuilder: { _ in __safeDI_level_Block_CC2CE12783542F51(__safeDI_placeBuilder: { __safeDI_block_house_HomeBuilder() }) })
		        }
		        func __safeDI_block_house_HomeBuilder<__safeDI_Built>() -> __safeDI_Streets_Street.SafeDIScope_WindowOptional.House_Scope.__safeDI_Builder<__safeDI_Built?> {
		            .init(houseBuilder_denBuilder: { _ in __safeDI_level_House_1EA29B003D8C678B(__safeDI_placeBuilder: { __safeDI_houseBuilder_denBuilder() }) })
		        }
		        func __safeDI_houseBuilder_denBuilder<__safeDI_Built>() -> __safeDI_Rooms_Room.__safeDI_WindowOptionalCarrier<__safeDI_Built?> {
		            // `window` of `Room` is `nil`: `Pane` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself.
		            .init(window: { nil })
		        }
		        func __safeDI_street() -> Street {
		            _ = Street.__safeDI_Street_4864019799B0DFDD.self // If this line does not compile, compile the code SafeDI generates for module Streets into Streets: under Bazel, add Streets’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Street(__safeDI_windowOptionalBuilder: __safeDI_windowOptionalBuilder())
		        }
		        let street: Street = __safeDI_street()
		        self.init(street: street)
		    }
		}
		""")
	}

	/// The app’s `Pane` builds a `Shell` of the library type `Room` again, which closes a cycle that no code outside that
	/// library can close. Each `Room` a root reaches gives `nil`, whichever library calls it and whoever else does.
	@Test(arguments: CallersOfRoom.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesEveryPlaceNil_whenFillOfPlaceNeverAskedForBeforeClosesCycleInLibrary(callers: CallersOfRoom, reversed: Bool) async throws {
		let app = Self.app(roomCalledBy: callers)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "\(callers.windows.map { _ in false })", splitProbe: "[\(callers.windows.map { "(\($0)).box.window != nil" }.joined(separator: ", "))]", filesToDelete: &files)
	}

	/// The fill of the same place is made where the cycle closes at a type above the `Room`, which one module builds again too.
	/// SafeDI 2.4.6 left the place `nil`.
	@Test(arguments: HolderOfShell.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenItsFillClosesCycleAtTypeAboveTheRoom(holder: HolderOfShell, reversed: Bool) async throws {
		let app = Self.app(shellHeldBy: holder)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "true", splitProbe: "\(holder.room).window is Pane", filesToDelete: &files)
	}

	/// A library type that builds the `Street` in the module of the `Pane` asks its own caller for no `Lamp`: only the window
	/// that stays `nil` reads it.
	@Test(arguments: CallerOfStreet.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_asksCallerForNothing_whenOnlyFillLeftNilReadsValueOfAnotherLibrary(caller: CallerOfStreet, reversed: Bool) async throws {
		let app = Self.app(streetBuiltBy: caller)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "false", splitProbe: Self.windowIsBuilt(lampMadeBy: .house, street: caller.street), filesToDelete: &files)
	}

	/// The library type’s own place carries a value of the `Pane`’s label, but in a form that can’t give the `Pane` what it reads,
	/// so the fill is as much an error as where the place carries none.
	/// Under the SwiftPM plugin, the calling module works out the signature itself.
	@Test(arguments: FormOfLamp.allCases.flatMap { form in [MultiModuleIntegration.moduleInfo, .swiftPackagePlugin].map { (form, $0) } }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_asksCallerForNothing_whenFillLeftNilReadsLabelInAnotherFormThanItsPlaceCarries(formAndIntegration: (FormOfLamp, MultiModuleIntegration), reversed: Bool) async throws {
		let (form, integration) = formAndIntegration
		let app = Self.app(lampReadAs: form)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), integration: integration, oneModule: app.oneModule(reversed: reversed), probe: "false", splitProbe: Self.windowIsBuilt(lampMadeBy: .house, street: "Root().hall.street"), filesToDelete: &files)
	}

	/// Each of `Town`’s two panes reads what the other’s place isn’t handed, and builds a `Town` again. So each fill is an error
	/// only while the other is made, and SafeDI leaves both places `nil`, as 2.4.6 did, though the same types in one module get both
	/// panes. A library type that builds a `Town` and a `Street` of its own leaves the same places `nil`.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsBothPlaces_whenEachFillIsAnErrorOnlyWhileTheOtherIsMade(townIsBuiltByLibrary: Bool, reversed: Bool) async throws {
		let app = Self.appWhosePanesBuildTownAgain(townIsBuiltByLibrary: townIsBuiltByLibrary)
		var files = [URL]()
		defer { filesToDelete += files }
		let town = townIsBuiltByLibrary ? "Root().square.town" : "Root().town"
		let windows = ["\(town).street1", "\(town).street2"] + (townIsBuiltByLibrary ? ["Root().square.street1"] : [])
		let probes = zip(windows, [1, 2, 1]).map { "((\($0).block.houseBuilder.instantiate() as! House\($1)).den as! Room\($1)).window != nil" }
		let probe = "[\(probes.joined(separator: ", "))]"
		try await withKnownIssue("The places stay `nil`, since each fill reads a value that the other’s place isn’t handed") {
			try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: probe, filesToDelete: &files)
		} when: {
			compileVerificationIsEnabled
		} matching: { issue in
			// What isn’t the comparison’s own, such as code that doesn’t compile, still fails the test.
			issue.error == nil && issue.comments.isEmpty
		}
	}

	/// `Square` asks its caller for nothing, since the place whose `Pane1` reads the `Lamp2` stays `nil`. So it is whether or not
	/// one task works out a `Yard` with it, which names `Pane1` where `Square` reaches it as `any Window1` alone.
	@Test(arguments: [false, true], [1, 2])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_asksCallerForNothing_whenAnotherLibraryTypeNamesWhatFillsPlaceLeftNil(paneIsNamedByYard: Bool, taskCount: Int) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let modules = Self.appWhosePanesBuildTownAgain(townIsBuiltByLibrary: true, paneIsNamedByYard: paneIsNamedByYard).modules(reversed: false)
		let output = try await SeamSignatureObservation.$width.withValue(taskCount) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &files)
		}
		let code = try #require(output.modules["App"]?.generatedFiles["App.swift"])
		let extensionsOfSquare = code.components(separatedBy: "\n\nextension ").filter { $0.hasPrefix("Square {") }
		#expect(extensionsOfSquare.first == """
		Square {
		    /// Code you write and code SafeDI generates can both call this initializer.
		    public convenience init() {
		        @inline(never) func __safeDI_window1OptionalBuilder<__safeDI_Built>() -> __safeDI_Streets_Street1.SafeDIScope_Window1Optional.__safeDI_Builder<__safeDI_Built?> {
		            .init(block_house1_Home1Builder: { _ in __safeDI_level_Block1_46EED9F8996B4957(__safeDI_placeBuilder: { __safeDI_block_house1_Home1Builder() }) })
		        }
		        @inline(never) func __safeDI_block_house1_Home1Builder<__safeDI_Built>() -> __safeDI_Streets_Street1.SafeDIScope_Window1Optional.House1_Scope.__safeDI_Builder<__safeDI_Built?> {
		            .init(houseBuilder_den1Builder: { _ in __safeDI_level_House1_72243AEDE7B946C5(__safeDI_placeBuilder: { __safeDI_houseBuilder_den1Builder() }) })
		        }
		        @inline(never) func __safeDI_houseBuilder_den1Builder<__safeDI_Built>() -> __safeDI_Rooms_Room1.__safeDI_Window1OptionalCarrier<__safeDI_Built?> {
		            // `window` of `Room1` is `nil`: `Pane1` leads back to a library type whose own places, once filled, read a value that isn’t handed to it here.
		            .init(window: { nil })
		        }
		        @inline(never) func __safeDI_street1() -> Street1 {
		            _ = Street1.__safeDI_Street1_DF44327E6C0BEC38.self // If this line does not compile, compile the code SafeDI generates for module Streets into Streets: under Bazel, add Streets’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Street1(__safeDI_window1OptionalBuilder: __safeDI_window1OptionalBuilder())
		        }
		        let street1: Street1 = __safeDI_street1()
		        @inline(never) func __safeDI_town() -> Town {
		            _ = Town.__safeDI_Town_CBF29CE484222325.self
		            return Town()
		        }
		        let town: Town = __safeDI_town()
		        self.init(street1: street1, town: town)
		    }
		}
		""")
	}

	/// The same with other library types on the way back to the `Town`, whose places stay `nil` for the same known reason. They would hand what the panes asked for round the ring for
	/// good, though both places stay `nil`, so SafeDI works out the ring’s initializers from the beginning.
	@Test(arguments: [(towns: 1, quietTowns: 1), (towns: 1, quietTowns: 2), (towns: 2, quietTowns: 0), (towns: 3, quietTowns: 2)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlacesNil_whenWayBackToTownLeadsThroughOtherLibraryTypes(ring: (towns: Int, quietTowns: Int), reversed: Bool) async throws {
		let app = Self.appWhosePanesBuildTownAgain(towns: ring.towns, quietTowns: ring.quietTowns)
		var files = [URL]()
		defer { filesToDelete += files }
		let probes = [1, 2].map { "((Root().town.street\($0).block.houseBuilder.instantiate() as! House\($0)).den as! Room\($0)).window != nil" }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[false, false]", splitProbe: "[\(probes.joined(separator: ", "))]", filesToDelete: &files)
	}

	/// A pane builds a library type `Barn` in its `Town`’s stead, whose `Shelf` reads the lamp and which builds the `Town` again.
	/// Each pane is still an error only while the other is made, wherever the reader of the lamp stands, so neither is made alone.
	@Test(arguments: [[1], [2], [1, 2]] as [Set<Int>], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesBothPlacesNil_whenPaneReadsLampThroughAnotherLibraryTypeOfTheRing(panesWithBarn: Set<Int>, reversed: Bool) async throws {
		let app = Self.appWhosePanesBuildTownAgain(panesWithBarn: panesWithBarn)
		var files = [URL]()
		defer { filesToDelete += files }
		let probes = [1, 2].map { "((Root().town.street\($0).block.houseBuilder.instantiate() as! House\($0)).den as! Room\($0)).window != nil" }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[false, false]", splitProbe: "[\(probes.joined(separator: ", "))]", filesToDelete: &files)
	}

	/// Making one of the two panes would have the `Town` ask for the lamp that the pane reads. The `Town` takes nothing in SafeDI
	/// 2.4.6, so code written by hand can call `Town()`, and that has to go on compiling.
	@Test(arguments: [[1], [2]] as [Set<Int>], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_letsHandWrittenCodeBuildTownWithoutLamps_whenFillsOfItsPlacesNeedOneAnother(panesWithBarn: Set<Int>, reversed: Bool) async throws {
		let app = Self.appWhosePanesBuildTownAgain(panesWithBarn: panesWithBarn)
		var files = [URL]()
		defer { filesToDelete += files }
		let probes = [1, 2].map { "((Town().street\($0).block.houseBuilder.instantiate() as! House\($0)).den as! Room\($0)).window != nil" }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[false, false]", splitProbe: "[\(probes.joined(separator: ", "))]", filesToDelete: &files)
	}

	/// The `Shelf` of `Pane1` is a library type with an open place that no loop leads through, reads the lamp only if available or
	/// under another name, or is built with a value forwarded to it. Each still reads the lamp that the other pane’s place isn’t handed.
	@Test(arguments: FormOfShelf.allCases.filter { $0 != .plain }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesBothPlacesNil_whenAnotherFormOfTypeReadsLampBeneathPane(formOfShelf: FormOfShelf, reversed: Bool) async throws {
		let app = Self.appWhosePanesBuildTownAgain(panesWithBarn: [1], formOfShelf: formOfShelf)
		var files = [URL]()
		defer { filesToDelete += files }
		let probes = [1, 2].map { "((Root().town.street\($0).block.houseBuilder.instantiate() as! House\($0)).den as! Room\($0)).window != nil" }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[false, false]", splitProbe: "[\(probes.joined(separator: ", "))]", filesToDelete: &files)
	}

	/// The first `Town` passes a place on to the `Root` too, whose `Pane3` fills it while the other two places stay `nil`, the known
	/// issue above.
	@Test(arguments: [0, 2], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTownThePaneOfItsCaller_whenItsOtherPlacesStayNil(quietTowns: Int, reversed: Bool) async throws {
		let app = Self.appWhosePanesBuildTownAgain(quietTowns: quietTowns, rootFillsLastWindow: true)
		var files = [URL]()
		defer { filesToDelete += files }
		let probes = [1, 2, 3].map { "((Root().town.street\($0).block.houseBuilder.instantiate() as! House\($0)).den as! Room\($0)).window != nil" }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[false, false, true]", splitProbe: "[\(probes.joined(separator: ", "))]", filesToDelete: &files)
	}

	/// `Pane2` reads the `Lamp2` that `House2` hides from it too, so its place stays `nil` whatever the `Town` asks for. Nothing
	/// asks for the `Lamp1` that `House1` hides then, so `Pane1` can be made, whichever place SafeDI looks at first.
	@Test(arguments: [0, 2], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenItsFillIsAnErrorOnlyWhileOneThatStaysNilIsMade(quietTowns: Int, reversed: Bool) async throws {
		let app = Self.appWhosePanesBuildTownAgain(quietTowns: quietTowns, secondPaneReadsHiddenLamp: true)
		var files = [URL]()
		defer { filesToDelete += files }
		let probes = [1, 2].map { "((Root().town.street\($0).block.houseBuilder.instantiate() as! House\($0)).den as! Room\($0)).window != nil" }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[true, false]", splitProbe: "[\(probes.joined(separator: ", "))]", filesToDelete: &files)
	}

	/// The plugin hands a module no signature of another module’s library type, so its own run works that out.
	@Test(arguments: CallerOfStreet.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_worksOutSignatureTheLibraryDeclares_whenPluginBuildsLibraryWithFillLeftNil(caller: CallerOfStreet, reversed: Bool) async throws {
		_ = try await executeSafeDIToolMultiModuleTest(modules: Self.app(streetBuiltBy: caller).modules(reversed: reversed), integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
	}

	/// The fill of a place builds a library type that leads to another place, whose fill is an error. The nearest place on the
	/// way there that SafeDI 2.4.6 never asked for stays `nil`, and every fill around it still gets the `Token` it receives. One
	/// module would build the places left `nil` too, so the expected values are written out (`NestedPlaces.expected`).
	@Test(arguments: NestedPlaces.allBuilt, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesNearestPlaceNeverAskedForBeforeNil_whenPlaceInsideAnotherFillCannotBeFilled(places: NestedPlaces, reversed: Bool) async throws {
		let app = Self.app(places)
		// One module can't leave out what fills a required place, and only prints the values written out.
		let oneModule = places.isInnermostFilledByNothing ? Self.app(.requiredInnermostFilledByApp) : app
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: oneModule.oneModule(reversed: reversed), probe: "\(places.expected)", splitProbe: places.probe, filesToDelete: &files)
	}

	/// SafeDI 2.4.6 asked for the outer place too, so the app never built.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenPlaceAskedForBeforeLeadsToPlaceNothingCanFill(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Towns", diagnostics: { fixtures in
			"""
			\(Self.path(of: "Towns", in: fixtures, .moduleInfo)):14:2: error: `Pane2` receives `lamp: Lamp`, which `Yard2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window2` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(Self.path(of: "Streets", in: fixtures, .moduleInfo)):\(reversed ? 18 : 17):2: note: `Yard2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.fillLeadsToPlaceAskedForBefore, askedForBefore: [true, true]).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// SafeDI 2.4.6 asked for the outer place, and no caller is handed the enum of that place where a `Sendable` builder leads on.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenSendableBuilderInFillOfPlaceAskedForBeforeLeadsToPlaceNothingCanFill(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(of: "App", in: fixtures, .moduleInfo)):9:2: error: `Pane2` receives `lamp: Lamp`, which `Yard2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window2` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(Self.path(of: "Streets", in: fixtures, .moduleInfo)):\(reversed ? 18 : 17):2: note: `Yard2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.sendableBuilderMakesInnerStreet, askedForBefore: [true, true]).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The `Town` leads to the inner place beside the outer one too, where SafeDI 2.4.6 refused it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenPlaceNothingCanFillIsAlsoReachedBesidePlaceNeverAskedForBefore(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Towns", diagnostics: { fixtures in
			"""
			\(Self.path(of: "Towns", in: fixtures, .moduleInfo)):14:2: error: `Pane2` receives `lamp: Lamp`, which `Yard2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window2` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(Self.path(of: "Streets", in: fixtures, .moduleInfo)):\(reversed ? 13 : 12):2: note: `Yard2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.fillLeadsToPlaceAskedForBefore, townLeadsToInnermost: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// SafeDI 2.4.6 generated code that doesn't compile for this app, so the outer place is no silent `nil`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenRequiredPlaceNeverAskedForBeforeIsInsideFillOfPlaceNeverAskedForBefore(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Towns", diagnostics: { fixtures in
			"""
			\(Self.path(of: "Towns", in: fixtures, .moduleInfo)):14:2: error: `Pane2` receives `lamp: Lamp`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: any Window2` (`window` of `window2Builder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window2` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(Self.path(of: "Houses", in: fixtures, .moduleInfo)):\(reversed ? 11 : 10):2: note: `House2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.requiredPlaceNeverAskedForBefore).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// SafeDI 2.4.6's code didn't compile here either. The library asks its caller for the inner place, so the app reports it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenAppCannotFillRequiredPlaceNeverAskedForBefore(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(of: "App", in: fixtures, .moduleInfo)):9:2: error: `Pane2` receives `lamp: Lamp`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: any Window2` (`window` of `window2Builder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window2` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(Self.path(of: "Houses", in: fixtures, .moduleInfo)):\(reversed ? 11 : 10):2: note: `House2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.requiredPlaceNeverAskedForBeforeFilledByApp).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// One way to the required place was asked for before. The other way's error stays, so the outer place is built.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenRequiredPlaceIsAlsoReachedOnAWayNeverAskedForBefore(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Towns", diagnostics: { fixtures in
			"""
			\(Self.path(of: "Towns", in: fixtures, .moduleInfo)):14:2: error: `Pane2` receives `lamp: Lamp`, which `Yard2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: any Window2` (`window` of `window2Builder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window2` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(Self.path(of: "Streets", in: fixtures, .moduleInfo)):\(reversed ? 13 : 12):2: note: `Yard2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.requiredPlaceAlsoAskedForBefore).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// SafeDI 2.4.6 gave the required place around the inner one `nil`, which doesn't compile, so no app relies on a `nil` inside.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenPlaceNothingCanFillIsInsideFillOfRequiredPlaceNeverAskedForBefore(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Towns", diagnostics: { fixtures in
			"""
			\(Self.path(of: "Towns", in: fixtures, .moduleInfo)):14:2: error: `Pane2` receives `lamp: Lamp`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: any Window1` (`window` of `window1Builder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room1`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window1` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street1` fills the builder itself.
			\(Self.path(of: "Houses", in: fixtures, .moduleInfo)):\(reversed ? 6 : 5):2: note: `House1` declares `lamp: Lamp` here.
			\(Self.path(of: "Towns", in: fixtures, .moduleInfo)):14:2: error: `Pane2` receives `lamp: Lamp`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window2` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(Self.path(of: "Houses", in: fixtures, .moduleInfo)):\(reversed ? 12 : 11):2: note: `House2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.neverAskedForBefore, isOutermostRequired: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same, where the inner place's fill leads to a required one that the app's type for it can't be handed.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenPlaceLeadingToRequiredOneIsInsideFillOfRequiredPlaceNeverAskedForBefore(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(of: "App", in: fixtures, .moduleInfo)):9:2: error: `Pane3` receives `lamp: Lamp`, which `Yard3` builds above `Street3`’s call of `Room3`, but `Street3` passes the builder for `Room3`’s `window: any Window3` (`window` of `window3Builder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room3`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window3` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street3` fills the builder itself.
			\(Self.path(of: "Streets", in: fixtures, .moduleInfo)):\(reversed ? 18 : 17):2: note: `Yard3` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.requiredInnermostFilledByApp, askedForBefore: [false, false, true], isOutermostRequired: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same, where the app fills the inner place itself: the signature of the library type it calls tells it that SafeDI 2.4.6
	/// never compiled that type’s module.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenAppFillsPlaceInsideFillOfRequiredPlaceNeverAskedForBefore(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(of: "App", in: fixtures, .moduleInfo)):9:2: error: `Pane2` receives `lamp: Lamp`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window2` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(Self.path(of: "Houses", in: fixtures, .moduleInfo)):\(reversed ? 11 : 10):2: note: `House2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.innermostFilledByApp, askedForBefore: [false, false], isOutermostRequired: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The comment names the place left `nil` and the error inside its fill.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_saysThatFillLeadsToPlaceNothingCanFill_whenOuterPlaceIsLeftNil() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app(.fillLeadsToPlaceAskedForBefore).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let comments = (output.modules["Towns"]?.generatedFiles["Towns.swift"] ?? "").split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.contains("is `nil`: ") }
		#expect(comments == [
			"// `window` of `Room1` is `nil`: what fulfills it leads to a place that nothing can fill. `Pane2` receives `lamp: Lamp`, which `Yard2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window2` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street2` fills the builder itself.",
		])
	}

	/// Two panes call the library type whose place can't be filled, so one reason leaves both outer windows `nil`: each comment
	/// gives it whole.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesReasonForEachOuterPlace_whenTwoFillsLeadToOnePlaceNothingCanFill(isVentRequired: Bool, reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.appWhosePanesCallOneStreet(isVentRequired: isVentRequired).modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		let (vent, builder) = isVentRequired ? ("any Vent", "ventBuilder") : ("(any Vent)?", "ventOptionalBuilder")
		let comments = [1, 2].map { number in
			"// `window\(number)` of `Room` is `nil`: what fulfills it leads to a place that nothing can fill. `Grille` receives `lamp: Lamp`, which `Yard` builds above `Lane`’s call of `Shed`, but `Lane` passes the builder for `Shed`’s `vent: \(vent)` (`vent` of `\(builder)`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Shed`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Vent` in module `Lanes` or a module it lists among its SafeDI dependencies, so `Lane` fills the builder itself."
		}
		#expect(Self.commentsOfPlacesLeftNil(in: output) == (reversed ? comments.reversed() : comments))
	}

	/// SafeDI 2.4.6 never asked for the required place, so an app that can't fill it was built. The outer place stays `nil`, and
	/// the comment names the required one.
	@Test(arguments: [NestedPlaces.requiredInnermostFilledByNothing, .fillHoldsRequiredPlaceItself], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_saysThatFillLeadsToRequiredPlace_whenOuterPlaceIsLeftNil(places: NestedPlaces, reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app(places).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let comments = (output.modules["Towns"]?.generatedFiles["Towns.swift"] ?? "").split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.contains("is `nil`: ") }
		#expect(comments == [
			"// `window` of `Room1` is `nil`: what fulfills it leads to `\(places == .fillHoldsRequiredPlaceItself ? "Pane1`’s `ownWindow" : "Room2`’s `window"): any Window2`, which no type SafeDI can see here fulfills.",
		])
	}

	/// `Pane0` builds nothing and `Pane1` leads to a required place that nothing fills: only the window of `Pane1` stays `nil`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsOtherPlaceOfSameCall_whenFillOfOnePlaceLeadsToRequiredPlace(reversed: Bool) async throws {
		let app = Self.appWhosePanesLeadToRequiredPlace(windows: 2, firstPaneBuildsNothing: true)
		// One module can't leave out what fills a required place, and only prints the values written out.
		let oneModule = Self.appWhosePanesLeadToRequiredPlace(windows: 2, firstPaneBuildsNothing: true, appFillsVent: true)
		let room = "((Root().town.street.block.houseBuilder.instantiate() as? House)?.den as? Room)"
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: oneModule.oneModule(reversed: reversed), probe: "[true, false]", splitProbe: "[(\(room)?.window0 as? Pane0) != nil, (\(room)?.window1 as? Pane1) != nil]", filesToDelete: &files)
	}

	/// The fill of the outer place leads to a required one, whose value SafeDI 2.4.6 never saw. Where the app has a type for that
	/// one, one module builds both places: item 149 of the 2.4.8 list brings the value back.
	@Test(arguments: WayToRequiredPlace.allCases, [(false, false), (false, true), (true, false), (true, true)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesOuterPlaceNil_whenItsFillLeadsToRequiredPlaceInAnyForm(way: WayToRequiredPlace, app: (fillsRequiredPlace: Bool, isReversed: Bool)) async throws {
		// One module can't leave out what fills a required place, and only prints the value written out.
		let (split, oneModule) = (Self.app(leadingBy: way, appFillsRequiredPlace: app.fillsRequiredPlace), Self.app(leadingBy: way, appFillsRequiredPlace: true))
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: split.name, modules: split.modules(reversed: app.isReversed), oneModule: oneModule.oneModule(reversed: app.isReversed), probe: "[true, false]", splitProbe: "{ let den = (Root().town.street1.block.houseBuilder.instantiate() as? House)?.den as? Room1; return [den != nil, den?.window != nil] }()", filesToDelete: &files)
	}

	/// The caller works out the signature of the `Town` it calls, and hands the `Token` that the declared one takes.
	@Test(arguments: NestedPlaces.allBuilt, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_worksOutSignatureTheLibraryDeclares_whenPluginBuildsLibraryWithPlaceInsideFillLeftNil(places: NestedPlaces, reversed: Bool) async throws {
		_ = try await executeSafeDIToolMultiModuleTest(modules: Self.app(places).modules(reversed: reversed), integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
	}

	/// One error stands for the windows of one type. Each comment names its own window alone, so the comments grow with the windows and not with their square.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesOnePlaceInEachComment_whenOneTypeFillsSeveralWindowsLeftNil() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app(lampMadeBy: .house, windows: 3, onePaneFillsEveryWindow: true).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		#expect(Self.commentsOfPlacesLeftNil(in: output) == ["", "1", "2"].map { number in
			"// `window\(number)` of `Room` is `nil`: `Pane` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window\(number): (any Window)?` (`window\(number)` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself."
		})
	}

	/// SafeDI 2.4.6 generated code that doesn't compile for this app.
	@Test
	mutating func generate_throwsFillFinding_whenPlaceNeverAskedForBeforeIsRequired() async {
		let modules = Self.app(lampMadeBy: .house, isWindowRequired: true).modules(reversed: false)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):8:2: error: `Pane` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: any Window` (`window` of `windowBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):5:2: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Street` also calls `Room` itself, beside a `Lamp` of its own. SafeDI 2.4.6 asked for the place of that `Room`, and
	/// reported it.
	@Test
	mutating func generate_throwsFillFinding_whenPlaceAskedForBeforeIsBuiltOnlyIfAvailable() async {
		let modules = Self.app(lampMadeBy: .house, streetCallsRoom: true).modules(reversed: false)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):8:2: error: `Pane` receives `lamp: Lamp`, which `Street` builds where it calls `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it `Street`’s values. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Streets"]!["Streets.swift"]):8:2: note: `Street` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Streets` holds a `House` of its own that only it can name, on the way to the place, and the app a library type of that
	/// name. The way was asked for before all the same, so its finding is an error and the place no silent `nil`.
	@Test(arguments: [MultiModuleIntegration.moduleInfo, .swiftPackagePlugin], [false, true])
	mutating func generate_throwsFillFinding_whenModuleHasLibraryTypeNamedLikeHiddenTypeOnWayToPlace(integration: MultiModuleIntegration, reversed: Bool) async {
		let modules = Self.app(houseOfStreets: .hiddenType).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(of: "App", in: fixtures, integration)):6:2: error: `Pane` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(Self.path(of: "Streets", in: fixtures, integration)):\(reversed ? 8 : 7):2: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The other way round, the `House` of `Streets` is a library type. The place is public, so that `House` is too, and SafeDI
	/// reads no two types of its name.
	@Test(arguments: [MultiModuleIntegration.moduleInfo, .swiftPackagePlugin], [false, true])
	mutating func generate_throwsDuplicateNameError_whenModuleHasTypeNamedLikeLibraryTypeOnWayToPlace(integration: MultiModuleIntegration, reversed: Bool) async {
		let modules = Self.app(houseOfStreets: .publicLibraryType).modules(reversed: reversed)
		let message = "`House` is declared in modules `App` and `Streets`. SafeDI tells apart by name the @Instantiable types a module can name, and every type declared with `generateDependencyTree: true` or `generateMock: .public` that a run reads. Rename one."
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(of: "App", in: fixtures, integration)):8:1: error: \(message)
			\(Self.path(of: "Streets", in: fixtures, integration)):4:1: error: \(message)
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Root` holds, in `Porch`, a builder that forwards other values than its type takes. That error comes alone, before what
	/// is wrong with the `Pane` that fills the window of the `Room` it calls.
	@Test
	mutating func generate_throwsErasedInstantiatorErrorAlone_whenEntryPointAlsoLeadsToPlaceNothingCanFill() async {
		let modules = LibraryOwnTreeApp(name: "builder-forwards-other-values", text: """
		// module: Rooms package: Town
		public protocol Window: AnyObject {}
		\(Self.type("Nook", ["@Instantiated public let window: any Window"]))
		\(Self.type("Room", isLibraryType: true, ["@Instantiated public let nookBuilder: Instantiator<Nook>"]))
		// module: App package: Town
		import Rooms
		public protocol Door: AnyObject {}
		\(Self.type("Pane", conformances: ", Window", fulfilling: "Window", ["@Instantiated public let nookBuilder: Instantiator<Nook>"]))
		\(Self.type("RedDoor", conformances: ", Door", fulfilling: "Door", ["@Forwarded public let name: String"]))
		\(Self.type("Porch", [#"@Instantiated(fulfilledByType: "RedDoor") public let doorBuilder: ErasedInstantiator<Int, any Door>"#]))
		\(Self.type("Root", isRoot: true, ["@Instantiated public let room: Room", "@Instantiated public let porch: Porch"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil).modules(reversed: false)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):16:2: error: The first generic argument of `doorBuilder: ErasedInstantiator<Int, any Door>` on `Porch` must be the @Forwarded properties of `RedDoor`, which it builds. Declare it as `ErasedInstantiator<String, any Door>`.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Growth

	/// The places a call leaves `nil` are the same for every entry point that leads to it, so its fills are judged once. An
	/// entry point adds the steps to the call, however many windows the call leaves `nil`. The bodies of the app's types are
	/// made once too, though its declarations are made again without the fills: made twice, they would add their steps again.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_judgesFillsOnce_whenEveryEntryPointLeadsToWindowsLeftNil() async throws {
		var stepsByRoots = [[Int]]()
		var bodySteps = [Int]()
		for roots in [1, 8, 16] {
			var steps = [Int]()
			for windows in [8, 16] {
				let work = GenerationWorkTotals()
				let modules = Self.app(lampMadeBy: .house, windows: windows, roots: roots).modules(reversed: false)
				_ = try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
				}
				steps.append(work.recorded.reduce(0) { $1.step == .readingFillTrees ? $0 + $1.elementCount : $0 })
				if roots == 1 {
					bodySteps.append(work.recorded.reduce(0) { $1.step == .bindingTypeBodies ? $0 + $1.elementCount : $0 })
				}
			}
			stepsByRoots.append(steps)
		}
		#expect(bodySteps == [362, 830])
		#expect(stepsByRoots == [[163, 259], [249, 345], [345, 441]])
	}

	/// The places that SafeDI 2.4.6 asked for are found once for a library type, however many of its places are left `nil`.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsPlacesAskedForBeforeInProportionToPlaces_whenEveryWindowIsLeftNil() async throws {
		var steps = [Int]()
		for windows in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.app(lampMadeBy: .house, windows: windows).modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingPlacesAskedForBefore ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [76, 148, 292])
	}

	/// The function that each level on the way to a filled place leads to is found by its key, however many functions the call has.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsFunctionsOfLevelsInProportionToPlaces_whenEveryWindowIsFilled() async throws {
		var steps = [Int]()
		for windows in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.app(lampMadeBy: .house, windows: windows, paneReceivesLamp: false).modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingFunctionsOfCarriedLevels ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [56, 112, 224])
	}

	/// Each place is compared with the labels that its fill can't be handed, and what the one type that fills them all reads is
	/// gathered once, not once for each place.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsPlacesLeftNilInProportionToPlaces_whenOneTypeFillsEveryWindow() async throws {
		var steps = [Int]()
		for windows in [4, 8, 16] {
			let modules = Self.app(lampMadeBy: .house, windows: windows, onePaneFillsEveryWindow: true).modules(reversed: false)
			try await steps.append(findingPlacesLeftNil(in: modules))
		}
		#expect(steps == [30, 58, 114])
	}

	/// Every way round the cycle of a `Shell` is a finding of its own, and each keeps its place. The fills are judged once,
	/// since no fill is made again inside another here.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsPlacesLeftNilInProportionToLibraries_whenFillOfEachPlaceClosesACycle() async throws {
		var steps = [Int]()
		for streets in [4, 8, 16] {
			let app = Self.app(streetsOfRoots: [(0..<streets).map { "Street\($0)" }], shellBuilders: ["shellBuilder"], name: "place-closes-cycle-\(streets)-libraries")
			try await steps.append(findingPlacesLeftNil(in: app.modules(reversed: false)))
		}
		#expect(steps == [23, 43, 83])
	}

	/// Every root builds one library type, and so leaves one place `nil`.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsPlacesLeftNilInProportionToRoots_whenEachRootLeavesAPlaceNil() async throws {
		var steps = [Int]()
		for roots in [4, 8, 16] {
			let app = Self.app(streetsOfRoots: Array(repeating: ["Street"], count: roots), shellBuilders: ["shellBuilder"], name: "place-closes-cycle-\(roots)-roots")
			try await steps.append(findingPlacesLeftNil(in: app.modules(reversed: false)))
		}
		#expect(steps == [11, 15, 23])
	}

	/// The walk up from the innermost place climbs every fill around it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsPlacesLeftNilInProportionToFills_whenInnermostOfNestedPlacesCannotBeFilled() async throws {
		var steps = [Int]()
		for places in [4, 8, 16] {
			let app = Self.app(.fillLeadsToPlaceAskedForBefore, askedForBefore: [false] + Array(repeating: true, count: places - 1))
			try await steps.append(findingPlacesLeftNil(in: app.modules(reversed: false)))
		}
		#expect(steps == [87, 183, 375])
	}

	/// Every `Pane` of the library leads to the one required place that nothing fills, so every window stays `nil`.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsPlacesLeftNilInProportionToWindows_whenEveryFillLeadsToRequiredPlace() async throws {
		var found = [Int]()
		for windows in [8, 16, 32] {
			try await found.append(findingPlacesLeftNil(in: Self.appWhosePanesLeadToRequiredPlace(windows: windows).modules(reversed: false)))
		}
		#expect(found == [80, 160, 320])
	}

	/// The library types are settled once with the innermost place left `nil`, then once more with none, as the required place
	/// around them all asks for.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsPlacesLeftNilInProportionToFills_whenRequiredPlaceNeverAskedForBeforeIsAroundThemAll() async throws {
		var steps = [Int]()
		for places in [4, 8, 16] {
			let app = Self.app(.neverAskedForBefore, askedForBefore: [false] + Array(repeating: true, count: places - 2) + [false], isOutermostRequired: true)
			await #expect(throws: SafeDIToolMultiModuleTestError.self) {
				try await findingPlacesLeftNil(in: app.modules(reversed: false)) { steps.append($0) }
			}
		}
		#expect(steps == [112, 240, 496])
	}

	/// Each `Town` of a ring leaves its places `nil`, or one does and the ring leads back to it through the others. Either way each
	/// type is read as often, whatever the ring’s length.
	@Test(arguments: [(townsAreQuiet: false, sizes: [2, 4, 8], expectedSteps: [8, 16, 32]), (townsAreQuiet: true, sizes: [8, 16, 32], expectedSteps: [28, 52, 100])])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_settlesInProportionToTheRing_whenPanesOfEachTownBuildTheNextOne(ring: (townsAreQuiet: Bool, sizes: [Int], expectedSteps: [Int])) async throws {
		var steps = [Int]()
		for towns in ring.sizes {
			let work = GenerationWorkTotals()
			let app = ring.townsAreQuiet ? Self.appWhosePanesBuildTownAgain(quietTowns: towns) : Self.appWhosePanesBuildTownAgain(towns: towns)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .settlingLoopsOfLibraryTypes ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == ring.expectedSteps)
	}

	/// The towns of a ring share a hub of services. More towns, more services or both at once add up, and never multiply: a town
	/// is read without what the hub builds.
	@Test(arguments: GrowthOfTownsWithHub.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsTypesInProportionToTownsAndServices_whenTownsOfRingShareServices(growth: GrowthOfTownsWithHub) async throws {
		var typesRead = [Int]()
		for size in growth.sizes {
			let work = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.appWhosePanesBuildTownAgain(towns: size.towns, services: size.services).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			typesRead.append(work.recorded.reduce(0) { $1.step == .readingTypesOfLoopsOfLibraryTypes ? $0 + $1.elementCount : $0 })
		}
		#expect(typesRead == growth.typesRead)
	}

	/// Each town of a ring builds the next one and hands on the lamps that the others ask for. A ring twice as long has twice the
	/// towns and twice the lamps, so four times the receivers, and finding those of one lamp reads no other lamp’s.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsReceiversOfEachLampOnce_whenEveryTownOfRingHandsOnTheLampsOfTheOthers() async throws {
		var receiversRead = [Int]()
		for towns in [8, 16, 32] {
			let work = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.appWhosePanesBuildTownAgain(towns: towns, panesOfEachTown: 1, panesReadNextLamp: true).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			receiversRead.append(work.recorded.reduce(0) { $1.step == .matchingReceiversToParameters ? $0 + $1.elementCount : $0 })
		}
		#expect(receiversRead == [423, 1_803, 7_443])
	}

	/// Each library type that the ring’s module calls leads to every town. The types beneath all of them are read once for a label
	/// received in two forms, not once for each.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForLabelsInTwoFormsInProportionToTheRing_whenEveryCalledLibraryTypeLeadsToEveryTown() async throws {
		var scopesRead = [Int]()
		for towns in [8, 16, 32] {
			let work = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.appWhosePanesBuildTownAgain(towns: towns, panesOfEachTown: 1, panesReadNextLamp: true).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			scopesRead.append(work.recorded.reduce(0) { $1.step == .findingLabelsNoParameterCanPass ? $0 + $1.elementCount : $0 })
		}
		#expect(scopesRead == [96, 192, 384])
	}

	enum GrowthOfTownsWithHub: String, CaseIterable, CustomTestStringConvertible {
		case towns
		case services
		case both

		var testDescription: String {
			rawValue
		}

		var sizes: [(towns: Int, services: Int)] {
			switch self {
			case .towns: [(2, 16), (4, 16), (8, 16)]
			case .services: [(2, 16), (2, 32), (2, 64)]
			case .both: [(2, 16), (4, 32), (8, 64)]
			}
		}

		var typesRead: [Int] {
			switch self {
			case .towns: [85, 153, 289]
			case .services: [85, 101, 133]
			case .both: [85, 169, 337]
			}
		}
	}

	/// Each fill is an error only while the one before it is made. SafeDI decides them in one go, so it reads the `Town` as often
	/// for a long chain as for a short one. Finding which fills are errors takes each lamp that a fill’s tree reads a few times,
	/// and each tree reads the lamps of every other pane.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_settlesInProportionToTheChain_whenEachFillIsAnErrorOnlyWhileTheOneBeforeItIsMade() async throws {
		var settlingSteps = [Int]()
		var findingSteps = [Int]()
		for panes in [8, 16, 32] {
			let work = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.appWhosePanesBuildTownAgain(panesOfEachTown: panes, panesReadNextLamp: true).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			settlingSteps.append(work.recorded.reduce(0) { $1.step == .settlingLoopsOfLibraryTypes ? $0 + $1.elementCount : $0 })
			findingSteps.append(work.recorded.reduce(0) { $1.step == .findingPlacesLeftNil ? $0 + $1.elementCount : $0 })
		}
		#expect(settlingSteps == [7, 7, 7])
		// These were 697, 1,783 and 4,839 while a place could also be made without that being certain. Settling the loop again for
		// every second pane, as SafeDI did before, takes 1,359, 6,276 and 32,224.
		#expect(findingSteps == [732, 1_858, 4_994])
	}

	enum GrowthOfPanesRefusedTogether: String, CaseIterable, CustomTestStringConvertible {
		case panes
		case towns
		case both

		var testDescription: String {
			rawValue
		}

		var sizes: [(towns: Int, panesOfEachTown: Int)] {
			switch self {
			case .panes: [(2, 4), (2, 8), (2, 16)]
			case .towns: [(2, 4), (4, 4), (8, 4)]
			case .both: [(2, 2), (4, 4), (8, 8)]
			}
		}

		var findingSteps: [Int] {
			switch self {
			case .panes: [622, 1_250, 2_506]
			case .towns: [622, 1_234, 2_458]
			case .both: [308, 1_234, 4_934]
			}
		}
	}

	/// The fills that are surely errors are left out together, and what they all lead to is looked for on other ways once, not once for
	/// each of them. Once for each of them, 4, 8 and 16 panes in each of two towns took 812, 2,016 and 5,576 steps.
	@Test(arguments: GrowthOfPanesRefusedTogether.allCases, [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsPlacesLeftNilInProportionToPanes_whenAllButOneAreErrorsAndLeadToTheLastPlacesLamp(growth: GrowthOfPanesRefusedTogether, reversed: Bool) async throws {
		var steps = [Int]()
		for (towns, panesOfEachTown) in growth.sizes {
			// The walk that the fold is compared with takes every way through the towns, which multiply with the panes of each.
			try await FulfillmentFoldChecks.$comparesFoldWithWalk.withValue(false) {
				try await steps.append(findingPlacesLeftNil(in: Self.appWhosePanesAreRefusedTogether(towns: towns, panesOfEachTown: panesOfEachTown).modules(reversed: reversed)))
			}
		}
		#expect(steps == growth.findingSteps)
	}

	/// What each type of a ring asks for goes round the ring to every other one.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_settlesInProportionToTheRing_whenEachLibraryTypeAsksForAValueOfItsOwn() async throws {
		var steps = [Int]()
		for count in [8, 16, 32] {
			let work = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.ringOfLibraryTypes(count: count).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .settlingLoopsOfLibraryTypes ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [15, 31, 63])
	}

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private func findingPlacesLeftNil(in modules: [ModuleFixture]) async throws -> Int {
		var found = 0
		try await findingPlacesLeftNil(in: modules) { found = $0 }
		return found
	}

	/// Hands `report` the count also where the app is refused.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private func findingPlacesLeftNil(in modules: [ModuleFixture], report: (Int) -> Void) async throws {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer {
			report(work.recorded.reduce(0) { $1.step == .findingPlacesLeftNil ? $0 + $1.elementCount : $0 })
			for file in files {
				try! FileManager.default.removeItem(at: file)
			}
		}
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
	}

	/// A comment that named every window left `nil` named 256, 1,024 and 4,096 of them.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesAsManyPlacesInCommentsAsAreLeftNil_whenOneTypeFillsEveryWindow() async throws {
		var placesNamed = [Int]()
		for windows in [16, 32, 64] {
			let modules = Self.app(lampMadeBy: .house, windows: windows, onePaneFillsEveryWindow: true).modules(reversed: false)
			let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			placesNamed.append((output.modules["App"]?.generatedFiles["App.swift"] ?? "").components(separatedBy: "for `Room`’s `window").count - 1)
		}
		#expect(placesNamed == [16, 32, 64])
	}

	/// Each value a builder can't be handed is printed once to put it in source order, however many it is compared with.
	/// The fills are looked at once: no fill is made again inside another here, so a second look, which leaves out what such a
	/// fill reads, would find the same.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_printsWhyPlacesAreNilInProportionToPlaces_whenEveryWindowIsLeftNil() async throws {
		var steps = [Int]()
		for windows in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.app(lampMadeBy: .house, windows: windows).modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .printingFillFindingsToOrder ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [8, 16, 32])
	}

	/// The first look at the fills stops at the first value a window can't be handed, since the window is `nil` for one as for
	/// all. A run that found each value of each window found 64, 256 and 1,024 of them. No fill is made
	/// again inside another here, so there is no second look.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsWhyPlacesAreNilInProportionToPlaces_whenEveryWindowReadsAsManyHiddenValues() async throws {
		var steps = [Int]()
		for size in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.app(lampMadeBy: .house, windows: size, lamps: size).modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .printingFillFindingsToOrder ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [8, 16, 32])
	}

	/// `Aide`, declared above `Pane`, reads one hidden value and `Pane` another. `Pane` is built first, yet the reason named is
	/// the one that stands first in the source.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesReasonStandingFirstInSource_whenPlaceLeftNilReadsSeveralHiddenValues() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app(lampMadeBy: .house, lamps: 3, aideReadsFirstLamp: true).modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(Self.commentsOfPlacesLeftNil(in: output) == [
			"// `window` of `Room` is `nil`: `Aide` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself.",
		])
	}

	/// `Pane` reads a hidden `Lamp`, and a `Tag` that `Room` receives in another form, which is reported at `Room`. The reason
	/// named is the one that stands in the `Pane`, whichever of the two it declares first.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesReasonStandingInFill_whenLibraryTypeOfPlaceLeftNilReceivesLabelInAnotherForm(reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app(lampMadeBy: .house, roomReceivesTag: true).modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == Self.appWhoseRoomReceivesTag(
			comment: "// `window` of `Room` is `nil`: `Pane` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself.",
			reversed: reversed,
		))
	}

	/// Without the hidden `Lamp` the two forms of `tag` are the reason, and the comment names each type that receives one.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesBothFormsOfLabel_whenPlaceIsLeftNilOnlyBecauseLibraryTypeReceivesAnotherForm(reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app(lampMadeBy: .house, roomReceivesTag: true, paneReceivesLamp: false).modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == Self.appWhoseRoomReceivesTag(
			comment: "// `window` of `Room` is `nil`: SafeDI cannot generate the dependency tree of `Room`: its tree receives `tag` as `tag: LazilyInstantiated<Tag>?` on `Room` and `tag: Tag?` on `Pane`, and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Receive `tag` the same way in every type of the tree, or declare it on `Room` as the form that provides the others: `@Received let tag: LazilyInstantiated<Tag>`.",
			reversed: reversed,
		))
	}

	/// `Frame`, a library type that `Pane` calls, receives two labels in another form than `Room`, so one call passes both on. The
	/// reason named is the label that `Frame` declares first, whichever name sorts first, and where `Frame` passes both to a
	/// `Bracket` that alone receives them, the one that `Bracket` declares first, also where it receives that one under a name
	/// of its own.
	@Test(arguments: [("candle", "lantern"), ("lantern", "candle")], [("Frame", false), ("Bracket", false), ("Bracket", true)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesLabelDeclaredFirst_whenOneCallPassesTwoLabelsReceivedInAnotherForm(labels: (first: String, second: String), receiver: (name: String, renamesFirst: Bool)) async throws {
		let (first, second) = labels
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.appWhoseFrameReceives(first: first, second: second, in: receiver.name, renamesFirst: receiver.renamesFirst).modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(Self.commentsOfPlacesLeftNil(in: output) == [
			"// `window` of `Room` is `nil`: SafeDI cannot generate the dependency tree of `Room`: its tree receives `\(first)` as `\(first): LazilyInstantiated<Lamp>?` on `Room` and `\(first): Lamp?` on `Frame`, and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Receive `\(first)` the same way in every type of the tree, or declare it on `Room` as the form that provides the others: `@Received let \(first): LazilyInstantiated<Lamp>`.",
		])
	}

	/// `Street` calls `Room` itself too, where SafeDI 2.4.6 asked for the place, beside a `Lamp` and a `Bulb` of its own. The
	/// first look stops at one of the two in either order of the properties, and the run reports both.
	@Test(arguments: [false, true])
	mutating func generate_throwsFindingOfEveryValue_whenPlaceAskedForBeforeReadsSeveralHiddenValues(reversed: Bool) async {
		let modules = Self.app(lampMadeBy: .house, streetCallsRoom: true, streetMakesBulb: true).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			(reversed ? ["bulb: Bulb", "lamp: Lamp"] : ["lamp: Lamp", "bulb: Bulb"]).enumerated().map { index, value in
				"""
				\(fixtures["App"]!["App.swift"]):\(8 + index):2: error: `Pane` receives `\(value)`, which `Street` builds where it calls `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it `Street`’s values. Declare `@Received let \(value)` on `Room`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself.
				\(fixtures["Streets"]!["Streets.swift"]):\(8 + index):2: note: `Street` declares `\(value)` here.
				"""
			}.joined(separator: "\n")
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Apps

	/// What makes the `Lamp` that the `Pane` reads.
	enum MakerOfLamp: String, CaseIterable, CustomTestStringConvertible {
		case house
		/// `Block`, which a `House` receives it from.
		case block
		/// `House` forwards it, and builds a `Room` in a `@Sendable` function.
		case forwarded

		var testDescription: String {
			rawValue
		}
	}

	/// Who calls the `Room` whose window closes a cycle.
	enum CallersOfRoom: String, CaseIterable, CustomTestStringConvertible {
		case oneLibrary
		case rootForEachLibrary
		case rootForEachLibraryInReverse
		case oneRootWithBothLibraries
		/// The `Room` builds its `Shell` in a `@Sendable` function too, declared after the plain one, and before it where the
		/// properties are reversed.
		case oneLibraryInTwoForms

		/// The library type that each property of each root builds.
		var streetsOfRoots: [[String]] {
			switch self {
			case .oneLibrary, .oneLibraryInTwoForms: [["Street"]]
			case .rootForEachLibrary: [["Street"], ["Avenue"]]
			case .rootForEachLibraryInReverse: [["Avenue"], ["Street"]]
			case .oneRootWithBothLibraries: [["Street", "Avenue"]]
			}
		}

		var shellBuilders: [String] {
			switch self {
			case .oneLibrary, .rootForEachLibrary, .rootForEachLibraryInReverse, .oneRootWithBothLibraries: ["shellBuilder"]
			case .oneLibraryInTwoForms: ["shellBuilder", "sendableShellBuilder"]
			}
		}

		/// The `Shell` of every `Room` the roots reach.
		var windows: [String] {
			zip(["Root", "SecondRoot"], streetsOfRoots).flatMap { root, streets in
				streets.flatMap { street in
					shellBuilders.map { "((\(root)().\(street.lowercased()).block.houseBuilder.instantiate() as! House).den as! Room).\($0).instantiate()" }
				}
			}
		}

		var testDescription: String {
			rawValue
		}
	}

	/// The library type whose module holds the `Shell` that the `Pane` builds again.
	enum HolderOfShell: String, CaseIterable, CustomTestStringConvertible {
		case block
		case house
		case street

		/// The way from the root to the `Room`.
		var room: String {
			switch self {
			case .block: "((Root().street.block.shellBuilder.instantiate().box.houseBuilder.instantiate() as! House).den as! Room)"
			case .house: "((Root().street.block.houseBuilder.instantiate() as! House).shellBuilder.instantiate().box.den as! Room)"
			case .street: "((Root().street.shellBuilder.instantiate().box.block.houseBuilder.instantiate() as! House).den as! Room)"
			}
		}

		var testDescription: String {
			rawValue
		}
	}

	private static func app(shellHeldBy holder: HolderOfShell) -> LibraryOwnTreeApp {
		/// The library type of `declaration`, with the declaration in the `Box` of its `Shell` where it is the holder.
		func libraryType(_ name: String, isHolder: Bool, conforming conformances: String = "", fulfilling type: String? = nil, _ declaration: String) -> String {
			let shellBuilder = "@Instantiated public let shellBuilder: Instantiator<Shell>"
			let libraryType = self.type(name, isLibraryType: true, conformances: conformances, fulfilling: type, [isHolder ? shellBuilder : declaration])
			return isHolder ? [libraryType, self.type("Shell", ["@Instantiated public let box: Box"]), self.type("Box", [declaration])].joined(separator: "\n") : libraryType
		}
		let text = """
		// module: Plans package: Town
		public protocol Window: Sendable {}
		public protocol Home: Sendable {}
		public protocol Den: Sendable {}
		\(libraryType("Block", isHolder: holder == .block, "@Instantiated(fulfilledByType: \"House\") public let houseBuilder: ErasedInstantiator<(), any Home>"))
		// module: Houses package: Town
		import Plans
		\(libraryType("House", isHolder: holder == .house, conforming: ", Home", fulfilling: "Home", "@Instantiated public let den: any Den"))
		// module: Rooms package: Town
		import Plans
		\(type("Room", isLibraryType: true, conformances: ", Den", fulfilling: "Den", ["@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"]))
		// module: Streets package: Town
		import Houses
		import Plans
		import Rooms
		\(libraryType("Street", isHolder: holder == .street, "@Instantiated public let block: Block"))
		// module: App package: Town
		import Houses
		import Plans
		import Rooms
		import Streets
		\(type("Pane", conformances: ", Window", fulfilling: "Window", ["@Instantiated public let shellBuilder: Instantiator<Shell>"]))
		\(type("Root", isRoot: true, ["@Instantiated public let street: Street"]))
		"""
		return LibraryOwnTreeApp(name: "place-closes-cycle-above-\(holder.rawValue)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func app(roomCalledBy callers: CallersOfRoom) -> LibraryOwnTreeApp {
		app(streetsOfRoots: callers.streetsOfRoots, shellBuilders: callers.shellBuilders, name: "place-closes-cycle-\(callers.rawValue)")
	}

	private static func app(streetsOfRoots: [[String]], shellBuilders: [String], name: String) -> LibraryOwnTreeApp {
		let shells = shellBuilders.map { "@Instantiated public let \($0): \($0 == "shellBuilder" ? "Instantiator" : "SendableInstantiator")<Shell>" }
		let namesOfRoots = ["Root", "SecondRoot"] + streetsOfRoots.indices.dropFirst(2).map { "Root\($0)" }
		let roots = zip(namesOfRoots, streetsOfRoots).map { root, streets in
			type(root, isRoot: true, streets.map { "@Instantiated public let \($0.lowercased()): \($0)" })
		}
		let text = """
		// module: Plans package: Town
		public protocol Window: Sendable {}
		public protocol Home: Sendable {}
		public protocol Den: Sendable {}
		\(type("Block", isLibraryType: true, ["@Instantiated(fulfilledByType: \"House\") public let houseBuilder: ErasedInstantiator<(), any Home>"]))
		// module: Houses package: Town
		import Plans
		\(type("House", isLibraryType: true, conformances: ", Home", fulfilling: "Home", ["@Instantiated public let den: any Den"]))
		// module: Rooms package: Town
		import Plans
		\(type("Room", isLibraryType: true, conformances: ", Den", fulfilling: "Den", shells))
		\(type("Shell", ["@Instantiated public let box: Box"]))
		\(type("Box", ["@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"]))
		// module: Streets package: Town
		import Houses
		import Plans
		import Rooms
		\(Set(streetsOfRoots.joined() + ["Avenue", "Street"]).sorted().reversed().map { type($0, isLibraryType: true, ["@Instantiated public let block: Block"]) }.joined(separator: "\n"))
		// module: App package: Town
		import Houses
		import Plans
		import Rooms
		import Streets
		\(type("Pane", conformances: ", Window", fulfilling: "Window", ["@Instantiated public let shellBuilder: Instantiator<Shell>"]))
		\(roots.joined(separator: "\n"))
		"""
		return LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// Who builds the `Street`, beside the `Pane` in its module.
	enum CallerOfStreet: String, CaseIterable, CustomTestStringConvertible {
		case libraryInModuleOfRoot
		case libraryBeneathModuleOfRoot
		/// A library type builds the library type that builds the `Street`.
		case libraryOfLibrary
		/// The `Pane` also reads a `Token` that the root holds, and hands it on.
		case libraryWhosePaneReadsTokenToo

		/// The way from the root to the `Street`.
		var street: String {
			switch self {
			case .libraryInModuleOfRoot, .libraryBeneathModuleOfRoot, .libraryWhosePaneReadsTokenToo: "Root().hall.street"
			case .libraryOfLibrary: "Root().city.hall.street"
			}
		}

		var testDescription: String {
			rawValue
		}
	}

	private static func app(streetBuiltBy caller: CallerOfStreet) -> LibraryOwnTreeApp {
		let panes = [type("Pane", conformances: ", Window", fulfilling: "Window", ["@Received public let lamp: Lamp"] + (caller == .libraryWhosePaneReadsTokenToo ? ["@Received public let token: Token"] : [])), type("Hall", isLibraryType: true, ["@Instantiated public let street: Street"])]
		let imports = "import Houses\nimport Plans\nimport Rooms\nimport Streets"
		let rootOfHall = type("Root", isRoot: true, ["@Instantiated public let hall: Hall"])
		let modules = switch caller {
		case .libraryInModuleOfRoot: ["// module: App package: Town", imports] + panes + [rootOfHall]
		case .libraryBeneathModuleOfRoot: ["// module: Halls package: Town", imports] + panes + ["// module: App package: Town", imports, "import Halls", rootOfHall]
		case .libraryOfLibrary: ["// module: Halls package: Town", imports] + panes + ["// module: Cities package: Town", imports, "import Halls", type("City", isLibraryType: true, ["@Instantiated public let hall: Hall"]), "// module: App package: Town", imports, "import Cities", "import Halls", type("Root", isRoot: true, ["@Instantiated public let city: City"])]
		case .libraryWhosePaneReadsTokenToo: ["// module: Halls package: Town", imports, type("Token", [])] + panes + ["// module: App package: Town", imports, "import Halls", type("Root", isRoot: true, ["@Instantiated public let token: Token", "@Instantiated public let hall: Hall"])]
		}
		let app = app(lampMadeBy: .house)
		return LibraryOwnTreeApp(name: "\(app.name)-\(caller.rawValue)", text: app.text.components(separatedBy: "// module: App")[0] + modules.joined(separator: "\n"), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// How the `Shelf` beneath a pane reads the lamp that the pane’s place isn’t handed.
	enum FormOfShelf: String, CaseIterable, CustomTestStringConvertible {
		case plain
		case libraryType
		case readsLampOnlyIfAvailable
		case readsLampUnderAnotherName
		case takesForwardedValue

		var testDescription: String {
			rawValue
		}
	}

	/// In which form the `Lamp` that `House` builds is read on the way to the `Pane`, and by it.
	enum FormOfLamp: String, CaseIterable, CustomTestStringConvertible {
		/// The `Room` receives it only if available, and the `Pane` requires it.
		case onlyIfAvailableByRoom
		/// `House` builds it lazily, which the `Pane` reads too, and the `Room` receives the `Lamp` itself.
		case lazilyByPane

		var testDescription: String {
			rawValue
		}
	}

	private static func app(lampReadAs form: FormOfLamp) -> LibraryOwnTreeApp {
		let window = "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"
		func room(_ declarations: [String]) -> String {
			type("Room", isLibraryType: true, conformances: ", Den", fulfilling: "Den", declarations + [window])
		}
		func house(_ lamp: String) -> String {
			type("House", isLibraryType: true, conformances: ", Home", fulfilling: "Home", ["@Instantiated public let lamp: \(lamp)", "@Instantiated public let den: any Den"])
		}
		func pane(_ lamp: String) -> String {
			type("Pane", conformances: ", Window", fulfilling: "Window", ["@Received public let lamp: \(lamp)"])
		}
		let app = app(streetBuiltBy: .libraryInModuleOfRoot)
		let text = switch form {
		case .onlyIfAvailableByRoom:
			app.text
				.replacingOccurrences(of: room([]), with: room(["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]))
		case .lazilyByPane:
			app.text
				.replacingOccurrences(of: room([]), with: room(["@Received public let lamp: Lamp"]))
				.replacingOccurrences(of: house("Lamp"), with: house("LazilyInstantiated<Lamp>"))
				.replacingOccurrences(of: pane("Lamp"), with: pane("LazilyInstantiated<Lamp>"))
		}
		return LibraryOwnTreeApp(name: "\(app.name)-\(form.rawValue)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// Each `Town` builds two streets, and the panes in their rooms build the next `Town` of a ring again: `House1` builds the
	/// `Lamp1` that `Pane2` reads, and `House2` the `Lamp2` that `Pane1` reads.
	///
	/// - Parameters:
	///   - panesOfEachTown: The streets that each `Town` builds.
	///   - quietTowns: The library types on another way from the first `Town` back to it, which hold no place.
	///   - panesReadNextLamp: Whether each pane but the last reads the lamp that the next pane’s place isn’t handed, and the first
	///     its own place’s too, instead of its neighbor’s.
	///   - panesWithBarn: The panes that build a library type `Barn` instead of the `Town`. It builds the `Town`, and a `Shelf` that
	///     reads the lamps in the pane’s stead.
	///   - formOfShelf: How that `Shelf` is declared.
	///   - secondPaneReadsHiddenLamp: Whether `Pane2` reads the `Lamp2` of its own `House2` too, which its place isn’t handed.
	///   - paneIsNamedByYard: Whether a library type `Yard` builds the `Pane1` by its own name, beside a `Town`.
	///   - services: How many services the `Hub` builds that each `Town` builds one of. No `Hub` for none.
	///   - rootFillsLastWindow: Whether the ring is in a module of its own, and the first `Town` builds a street more, whose window
	///     only the module of the `Root` fills.
	private static func appWhosePanesBuildTownAgain(towns: Int = 1, panesOfEachTown: Int = 2, quietTowns: Int = 0, panesReadNextLamp: Bool = false, panesWithBarn: Set<Int> = [], formOfShelf: FormOfShelf = .plain, townIsBuiltByLibrary: Bool = false, secondPaneReadsHiddenLamp: Bool = false, paneIsNamedByYard: Bool = false, services: Int = 0, rootFillsLastWindow: Bool = false) -> LibraryOwnTreeApp {
		let numbers = 1...(panesOfEachTown * towns)
		let lastWindow = numbers.upperBound + 1
		func town(_ index: Int) -> String {
			index % towns == 0 ? "Town" : "Town\(index)"
		}
		func quietTown(_ index: Int) -> String {
			index == quietTowns ? "Town" : "QuietTown\(index)"
		}
		let square = type("Square", isLibraryType: true, ["@Instantiated public let street1: Street1", "@Instantiated public let town: Town"])
		let yard = type("Yard", isLibraryType: true, ["@Instantiated public let pane1: Pane1", "@Instantiated public let town: Town"])
		let hub = services > 0 ? ["@Instantiated public let hub: Hub"] : []
		let typesOfHub = services > 0
			? ([type("Hub", (0..<services).map { "@Instantiated public let service\($0): Service\($0)" })] + (0..<services).map { type("Service\($0)", []) }).joined(separator: "\n")
			: ""
		let ringOfTowns = (0..<towns).map { index in
			let streets = ((1...panesOfEachTown).map { panesOfEachTown * index + $0 } + (index == 0 && rootFillsLastWindow ? [lastWindow] : [])).map { "@Instantiated public let street\($0): Street\($0)" }
			return type(town(index), isLibraryType: true, hub + streets + (index == 0 && quietTowns > 0 ? ["@Instantiated public let nextBuilder: Instantiator<QuietTown0>"] : []))
		} + (0..<quietTowns).map { index in
			type(quietTown(index), isLibraryType: true, ["@Instantiated public let nextBuilder: Instantiator<\(quietTown(index + 1))>"])
		}
		let moduleOfRoot = """
		// module: App package: Town
		import Houses
		import Plans
		import Rooms
		import Streets
		import Towns
		\(type("Pane\(lastWindow)", conformances: ", Window\(lastWindow)", fulfilling: "Window\(lastWindow)", []))
		"""
		let text = """
		\(librariesBeneathTowns(streets: rootFillsLastWindow ? lastWindow : numbers.upperBound))
		// module: \(rootFillsLastWindow ? "Towns" : "App") package: Town
		import Houses
		import Plans
		import Rooms
		import Streets
		\(numbers.map { number in
			let neighbor = number.isMultiple(of: 2) ? number - 1 : number + 1
			let lamps: [Int] = if panesReadNextLamp {
				(number == 1 ? [1] : []) + (number == numbers.upperBound ? [] : [number + 1])
			} else {
				[neighbor] + (secondPaneReadsHiddenLamp && number == 2 ? [2] : [])
			}
			let readsOfLamps = lamps.map { "@Received public let lamp\($0): Lamp\($0)" }
			let townBuilder = "@Instantiated public let townBuilder: Instantiator<\(town((number + panesOfEachTown - 1) / panesOfEachTown))>"
			guard panesWithBarn.contains(number) else {
				return type("Pane\(number)", conformances: ", Window\(number)", fulfilling: "Window\(number)", readsOfLamps + [townBuilder])
			}
			let shelf = switch formOfShelf {
			case .plain: type("Shelf\(number)", readsOfLamps)
			case .libraryType: type("Shelf\(number)", isLibraryType: true, readsOfLamps + ["@Instantiated(onlyIfAvailable: true) public let sign: (any Sign)?"]) + "\npublic protocol Sign: Sendable {}"
			case .readsLampOnlyIfAvailable: type("Shelf\(number)", lamps.map { "@Received(onlyIfAvailable: true) public let lamp\($0): Lamp\($0)?" })
			case .readsLampUnderAnotherName: type("Shelf\(number)", lamps.map { "@Received(fulfilledByDependencyNamed: \"lamp\($0)\", ofType: Lamp\($0).self) public let light\($0): Lamp\($0)" })
			case .takesForwardedValue: type("Shelf\(number)", readsOfLamps + ["@Forwarded public let note: String"])
			}
			return [
				type("Pane\(number)", conformances: ", Window\(number)", fulfilling: "Window\(number)", ["@Instantiated public let barnBuilder: Instantiator<Barn\(number)>"]),
				type("Barn\(number)", isLibraryType: true, [formOfShelf == .takesForwardedValue ? "@Instantiated public let shelfBuilder: Instantiator<Shelf\(number)>" : "@Instantiated public let shelf: Shelf\(number)", townBuilder]),
				shelf,
			].joined(separator: "\n")
		}.joined(separator: "\n"))
		\(ringOfTowns.joined(separator: "\n"))
		\(typesOfHub)
		\(townIsBuiltByLibrary ? square : "")
		\(paneIsNamedByYard ? yard : "")
		\(rootFillsLastWindow ? moduleOfRoot : "")
		\(type("Root", isRoot: true, numbers.map { "@Instantiated public let lamp\($0): Lamp\($0)" } + [townIsBuiltByLibrary ? "@Instantiated public let square: Square" : "@Instantiated public let town: Town"] + (paneIsNamedByYard ? ["@Instantiated public let yard: Yard"] : [])))
		"""
		return LibraryOwnTreeApp(name: "panes-build-town-again-\(towns)-\(panesOfEachTown)-\(quietTowns)\(panesReadNextLamp ? "-next-lamp" : "")\(panesWithBarn.sorted().map { "-barn\($0)" }.joined())\(formOfShelf == .plain ? "" : "-\(formOfShelf)")\(townIsBuiltByLibrary ? "-in-library" : "")\(paneIsNamedByYard ? "-beside-yard" : "")\(rootFillsLastWindow ? "-root-fills" : "")", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// The library modules `Plans`, `Houses`, `Rooms` and `Streets` with `streets` streets, each of which leads to a house that builds
	/// a lamp of its own above a room whose window nothing in these modules fills.
	/// - Parameter lampOfHouse: The number of the lamp that the house of a street builds, by the street’s number.
	private static func librariesBeneathTowns(streets: Int, lampOfHouse: (_ street: Int) -> Int = { $0 }) -> String {
		func ofEach(_ declaration: (_ number: Int) -> String) -> String {
			(1...streets).map(declaration).joined(separator: "\n")
		}
		return """
		// module: Plans package: Town
		\(ofEach { "public protocol Window\($0): Sendable {}\npublic protocol Home\($0): Sendable {}\npublic protocol Den\($0): Sendable {}" })
		\(ofEach { type("Lamp\($0)", []) })
		\(ofEach { type("Block\($0)", isLibraryType: true, ["@Instantiated(fulfilledByType: \"House\($0)\") public let houseBuilder: ErasedInstantiator<(), any Home\($0)>"]) })
		// module: Houses package: Town
		import Plans
		\(ofEach { type("House\($0)", isLibraryType: true, conformances: ", Home\($0)", fulfilling: "Home\($0)", ["@Instantiated public let lamp\(lampOfHouse($0)): Lamp\(lampOfHouse($0))", "@Instantiated public let den: any Den\($0)"]) })
		// module: Rooms package: Town
		import Plans
		\(ofEach { type("Room\($0)", isLibraryType: true, conformances: ", Den\($0)", fulfilling: "Den\($0)", ["@Instantiated(onlyIfAvailable: true) public let window: (any Window\($0))?"]) })
		// module: Streets package: Town
		import Houses
		import Plans
		import Rooms
		\(ofEach { type("Street\($0)", isLibraryType: true, ["@Instantiated public let block: Block\($0)"]) })
		"""
	}

	/// Three towns in a ring, joined by the panes in their rooms. No window’s place is handed the lamp of the house around it, and
	/// each of the first three panes leads to the lamp of its own house only through another of them. `Town2` and `Town3` both call
	/// `Street2`, whose place one `Pane2` fills.
	private static var appWhosePanesRefuseOneAnother: LibraryOwnTreeApp {
		func pane(_ number: Int, readingLamps lamps: [Int], buildingTown town: Int? = nil) -> String {
			type("Pane\(number)", conformances: ", Window\(number)", fulfilling: "Window\(number)", lamps.map { "@Received public let lamp\($0): Lamp\($0)" } + (town.map { ["@Instantiated public let townBuilder: Instantiator<Town\($0)>"] } ?? []))
		}
		func town(_ number: Int, buildingStreets streets: [Int]) -> String {
			type("Town\(number)", isLibraryType: true, streets.map { "@Instantiated public let street\($0): Street\($0)" })
		}
		let text = """
		\(librariesBeneathTowns(streets: 4))
		// module: App package: Town
		import Houses
		import Plans
		import Rooms
		import Streets
		\(pane(1, readingLamps: [3], buildingTown: 2))
		\(pane(2, readingLamps: [], buildingTown: 3))
		\(pane(3, readingLamps: [1, 2], buildingTown: 1))
		\(pane(4, readingLamps: [3]))
		\(town(1, buildingStreets: [1]))
		\(town(2, buildingStreets: [2, 4]))
		\(town(3, buildingStreets: [3, 2]))
		\(type("Root", isRoot: true, (1...4).map { "@Instantiated public let lamp\($0): Lamp\($0)" } + (1...3).map { "@Instantiated public let town\($0): Town\($0)" }))
		"""
		return LibraryOwnTreeApp(name: "panes-refuse-one-another", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// The `Town` leads to `Street3` and `Street4`. `Pane4` builds `Street1`, whose `Pane1` builds the `Tower`, whose `Pane2` builds the
	/// `Town` again. The place of `Pane1` isn’t handed the `Lamp1` of the house around it.
	private static var appWhoseLastPaneLeadsToFirst: LibraryOwnTreeApp {
		func pane(_ number: Int, _ declarations: [String]) -> String {
			type("Pane\(number)", conformances: ", Window\(number)", fulfilling: "Window\(number)", declarations)
		}
		let text = """
		\(librariesBeneathTowns(streets: 4))
		// module: App package: Town
		import Houses
		import Plans
		import Rooms
		import Streets
		\(type("Lamp5", []))
		\(pane(1, ["@Received public let lamp2: Lamp2", "@Received public let lamp1: Lamp1", "@Instantiated public let towerBuilder: Instantiator<Tower>"]))
		\(pane(2, ["@Instantiated public let townBuilder: Instantiator<Town>"]))
		\(pane(3, ["@Received public let lamp4: Lamp4"]))
		\(pane(4, ["@Received public let lamp5: Lamp5", "@Instantiated public let streetBuilder: Instantiator<Street1>"]))
		\(type("Town", isLibraryType: true, ["@Instantiated public let street3: Street3", "@Instantiated public let street4: Street4"]))
		\(type("Tower", isLibraryType: true, ["@Instantiated public let street2: Street2"]))
		\(type("Root", isRoot: true, (1...5).map { "@Instantiated public let lamp\($0): Lamp\($0)" } + ["@Instantiated public let town: Town"]))
		"""
		return LibraryOwnTreeApp(name: "last-pane-leads-to-first", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// A ring of towns, or one `Town`, each of whose panes leads to the next town. The last pane reads a `Lamp3` that its place is
	/// handed, which every town asks for once that pane is made. Every other pane reads the `Lamp1` of the house around it, which its place isn’t
	/// handed, so its fill is surely an error. It also reads the `Lamp2` of the last house, so the last pane is an error only while
	/// one of the others is made.
	private static func appWhosePanesAreRefusedTogether(towns: Int = 1, panesOfEachTown: Int) -> LibraryOwnTreeApp {
		let last = towns * panesOfEachTown
		func town(_ index: Int) -> String {
			"Town\(index % towns == 0 ? "" : "\(index)")"
		}
		let text = """
		\(librariesBeneathTowns(streets: last) { $0 == last ? 2 : 1 })
		// module: App package: Town
		import Houses
		import Plans
		import Rooms
		import Streets
		\((1...last).map { number in
			type("Pane\(number)", conformances: ", Window\(number)", fulfilling: "Window\(number)", (number == last ? ["@Received public let lamp3: Lamp3"] : ["@Received public let lamp1: Lamp1", "@Received public let lamp2: Lamp2"]) + ["@Instantiated public let townBuilder: Instantiator<\(town((number + panesOfEachTown - 1) / panesOfEachTown))>"])
		}.joined(separator: "\n"))
		\((0..<towns).map { index in
			type(town(index), isLibraryType: true, (1...panesOfEachTown).map { "@Instantiated public let street\(panesOfEachTown * index + $0): Street\(panesOfEachTown * index + $0)" })
		}.joined(separator: "\n"))
		\(type("Root", isRoot: true, ["@Instantiated public let lamp1: Lamp1", "@Instantiated public let lamp2: Lamp2", "@Instantiated public let lamp3: Lamp3", "@Instantiated public let town: Town"]))
		"""
		return LibraryOwnTreeApp(name: "panes-refused-together-\(towns)-\(panesOfEachTown)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// How a probe reaches the `Town` that builds the street of `pane`, through the last pane of each `Town` before it.
	private static func town(ofPane pane: Int, panesOfEachTown: Int) -> String {
		(0..<((pane - 1) / panesOfEachTown)).reduce("Root().town") { town, index in
			let lastPane = panesOfEachTown * (index + 1)
			return "(((\(town).street\(lastPane).block.houseBuilder.instantiate() as! House\(lastPane)).den as! Room\(lastPane)).window as! Pane\(lastPane)).townBuilder.instantiate()"
		}
	}

	/// `count` library types in one module, each building the next and the last a builder of the first. Each receives a value of
	/// its own, which nothing in the ring makes, so each hands on every value.
	private static func ringOfLibraryTypes(count: Int) -> LibraryOwnTreeApp {
		let types = (0..<count).map { index in
			type("Stop\(index)", isLibraryType: true, ["@Received public let mark\(index): Mark\(index)", index == count - 1 ? "@Instantiated public let firstBuilder: Instantiator<Stop0>" : "@Instantiated public let next: Stop\(index + 1)"]) + "\n" + type("Mark\(index)", [])
		}
		return LibraryOwnTreeApp(name: "ring-of-library-types-\(count)", text: "// module: Town package: Town\n" + types.joined(separator: "\n"), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// Places inside the fills of places. The fill of each but the innermost builds the library type that leads to the next one,
	/// and the fill of the innermost reads a `Lamp` that no builder can hand it. A `Shade` of the library reads the outermost
	/// place too.
	enum NestedPlaces: String, CaseIterable, CustomTestStringConvertible {
		case tokenRequired
		case tokenRequiredAndRootHasLamp
		case tokenOnlyIfAvailable
		case tokenOnlyIfAvailableAndRootHasLamp
		case threeDeep
		/// SafeDI 2.4.6 never asked for the outer place either.
		case neverAskedForBefore
		/// SafeDI 2.4.6 never asked for the outer place, and nothing is wrong with its own fill: only the inner place, which
		/// SafeDI 2.4.6 asks for, can't be filled.
		case fillLeadsToPlaceAskedForBefore
		case fillLeadsToRequiredPlace
		case fillLeadsThroughAnotherFill
		/// The app, and not the library of the outer fill, declares the type that fills the inner place, which SafeDI 2.4.6 asks
		/// for where a library type leads to it, but never asked the app for, since the library gave the outer place `nil`.
		case innermostFilledByApp
		case innermostFilledByAppAndRootHasLamp
		/// The same, and a `Sendable` builder of the outer fill makes the library type that leads to the inner place.
		case sendableBuilderMakesInnerStreet
		/// The same, and a `Sendable` builder of the innermost room makes the type that holds the inner place.
		case sendableBuilderMakesNestOfInnerRoom
		/// The same with an inner place that is required: SafeDI 2.4.6 built the app, since it never asked for the inner place.
		case requiredInnermostFilledByApp
		case requiredInnermostFilledByAppAndRootHasLamp
		/// No type of the library or the app fills the inner place.
		case requiredInnermostFilledByNothing
		/// The type that fills the outer place holds the inner one itself, and no library type leads to it.
		case fillHoldsRequiredPlaceItself
		/// SafeDI 2.4.6 never asked for the inner place, which is required, so its code didn't compile.
		case requiredPlaceNeverAskedForBefore
		/// The same, and only the app has a type for the inner place, which reads the `Lamp` it can't be handed.
		case requiredPlaceNeverAskedForBeforeFilledByApp
		/// The same, and that type reads nothing.
		case requiredPlaceNeverAskedForBeforeFilledSimplyByApp
		/// The same library type leads to the required place beside the way that SafeDI 2.4.6 asked for it on.
		case requiredPlaceAlsoAskedForBefore

		/// Those that generate code; SafeDI reports the others.
		static let allBuilt = allCases.filter { $0 != .requiredPlaceNeverAskedForBefore && $0 != .requiredPlaceNeverAskedForBeforeFilledByApp && $0 != .requiredPlaceAlsoAskedForBefore }

		/// Whether SafeDI 2.4.6 asked for each place, the outermost first.
		var askedForBefore: [Bool] {
			switch self {
			case .tokenRequired, .tokenRequiredAndRootHasLamp, .tokenOnlyIfAvailable, .tokenOnlyIfAvailableAndRootHasLamp: [true, false]
			case .threeDeep: [true, true, false]
			case .neverAskedForBefore, .requiredPlaceNeverAskedForBefore, .requiredPlaceNeverAskedForBeforeFilledByApp, .requiredPlaceNeverAskedForBeforeFilledSimplyByApp: [false, false]
			case .fillLeadsToPlaceAskedForBefore, .fillLeadsToRequiredPlace, .innermostFilledByApp, .innermostFilledByAppAndRootHasLamp, .sendableBuilderMakesInnerStreet, .sendableBuilderMakesNestOfInnerRoom, .requiredPlaceAlsoAskedForBefore, .requiredInnermostFilledByApp, .requiredInnermostFilledByAppAndRootHasLamp, .requiredInnermostFilledByNothing, .fillHoldsRequiredPlaceItself: [false, true]
			case .fillLeadsThroughAnotherFill: [false, true, true]
			}
		}

		var rootHasLamp: Bool {
			switch self {
			case .tokenRequiredAndRootHasLamp, .tokenOnlyIfAvailableAndRootHasLamp, .innermostFilledByAppAndRootHasLamp, .requiredInnermostFilledByAppAndRootHasLamp: true
			case .tokenRequired, .tokenOnlyIfAvailable, .threeDeep, .neverAskedForBefore, .fillLeadsToPlaceAskedForBefore, .fillLeadsToRequiredPlace, .fillLeadsThroughAnotherFill, .innermostFilledByApp, .sendableBuilderMakesInnerStreet, .sendableBuilderMakesNestOfInnerRoom, .requiredPlaceNeverAskedForBefore, .requiredPlaceNeverAskedForBeforeFilledByApp, .requiredPlaceNeverAskedForBeforeFilledSimplyByApp, .requiredPlaceAlsoAskedForBefore, .requiredInnermostFilledByApp, .requiredInnermostFilledByNothing, .fillHoldsRequiredPlaceItself: false
			}
		}

		/// Whether only the library that leads to the innermost place makes a `Lamp`, so that no other place lacks one.
		var onlyInnermostLacksLamp: Bool {
			switch self {
			case .fillLeadsToPlaceAskedForBefore, .fillLeadsToRequiredPlace, .fillLeadsThroughAnotherFill, .innermostFilledByApp, .innermostFilledByAppAndRootHasLamp, .sendableBuilderMakesInnerStreet, .sendableBuilderMakesNestOfInnerRoom, .requiredPlaceNeverAskedForBefore, .requiredPlaceNeverAskedForBeforeFilledByApp, .requiredPlaceNeverAskedForBeforeFilledSimplyByApp, .requiredPlaceAlsoAskedForBefore, .requiredInnermostFilledByApp, .requiredInnermostFilledByAppAndRootHasLamp, .requiredInnermostFilledByNothing, .fillHoldsRequiredPlaceItself: true
			case .tokenRequired, .tokenRequiredAndRootHasLamp, .tokenOnlyIfAvailable, .tokenOnlyIfAvailableAndRootHasLamp, .threeDeep, .neverAskedForBefore: false
			}
		}

		var isInnermostRequired: Bool {
			switch self {
			case .fillLeadsToRequiredPlace, .requiredPlaceNeverAskedForBefore, .requiredPlaceNeverAskedForBeforeFilledByApp, .requiredPlaceNeverAskedForBeforeFilledSimplyByApp, .requiredPlaceAlsoAskedForBefore, .requiredInnermostFilledByApp, .requiredInnermostFilledByAppAndRootHasLamp, .requiredInnermostFilledByNothing, .fillHoldsRequiredPlaceItself: true
			case .tokenRequired, .tokenRequiredAndRootHasLamp, .tokenOnlyIfAvailable, .tokenOnlyIfAvailableAndRootHasLamp, .threeDeep, .neverAskedForBefore, .fillLeadsToPlaceAskedForBefore, .fillLeadsThroughAnotherFill, .innermostFilledByApp, .innermostFilledByAppAndRootHasLamp, .sendableBuilderMakesInnerStreet, .sendableBuilderMakesNestOfInnerRoom: false
			}
		}

		var isInnermostFilledByApp: Bool {
			switch self {
			case .innermostFilledByApp, .innermostFilledByAppAndRootHasLamp, .sendableBuilderMakesInnerStreet, .sendableBuilderMakesNestOfInnerRoom, .requiredInnermostFilledByApp, .requiredInnermostFilledByAppAndRootHasLamp, .requiredPlaceNeverAskedForBeforeFilledByApp, .requiredPlaceNeverAskedForBeforeFilledSimplyByApp: true
			case .tokenRequired, .tokenRequiredAndRootHasLamp, .tokenOnlyIfAvailable, .tokenOnlyIfAvailableAndRootHasLamp, .threeDeep, .neverAskedForBefore, .fillLeadsToPlaceAskedForBefore, .fillLeadsToRequiredPlace, .fillLeadsThroughAnotherFill, .requiredPlaceNeverAskedForBefore, .requiredPlaceAlsoAskedForBefore, .requiredInnermostFilledByNothing, .fillHoldsRequiredPlaceItself: false
			}
		}

		var isInnermostFilledByNothing: Bool {
			self == .requiredInnermostFilledByNothing || self == .fillHoldsRequiredPlaceItself
		}

		var isTokenRequired: Bool {
			switch self {
			case .tokenRequired, .tokenRequiredAndRootHasLamp, .threeDeep, .neverAskedForBefore, .fillLeadsToPlaceAskedForBefore, .fillLeadsToRequiredPlace, .fillLeadsThroughAnotherFill, .innermostFilledByApp, .innermostFilledByAppAndRootHasLamp, .sendableBuilderMakesInnerStreet, .sendableBuilderMakesNestOfInnerRoom, .requiredPlaceNeverAskedForBefore, .requiredPlaceNeverAskedForBeforeFilledByApp, .requiredPlaceNeverAskedForBeforeFilledSimplyByApp, .requiredPlaceAlsoAskedForBefore, .requiredInnermostFilledByApp, .requiredInnermostFilledByAppAndRootHasLamp, .requiredInnermostFilledByNothing, .fillHoldsRequiredPlaceItself: true
			case .tokenOnlyIfAvailable, .tokenOnlyIfAvailableAndRootHasLamp: false
			}
		}

		/// For each place, whether it is built, and for each but the innermost, whether its fill has the `Token`. The last value is
		/// whether the `Shade` beside the outermost place has it.
		var probe: String {
			var street = "Root().town.street1"
			var values = [String]()
			var windowOfShade = ""
			for (index, isAskedForBefore) in askedForBefore.enumerated() {
				let number = index + 1
				let room = isAskedForBefore ? "\(street).yard.room" : "((\(street).block.houseBuilder.instantiate() as? House\(number))?.den as? Room\(number))?"
				let holder = self == .sendableBuilderMakesNestOfInnerRoom && number == askedForBefore.count ? "\(room).nestBuilder.instantiate()" : room
				let pane = "(\(holder).window as? Pane\(number))"
				values.append("\(pane) != nil")
				if number < askedForBefore.count {
					values.append("(\(pane)?.token as Token?) != nil")
				}
				if index == 0 {
					windowOfShade = "\(room).shade.window"
				}
				if isInnermostFilledByNothing {
					break
				}
				street = "\(pane)?.street\(number + 1)\(self == .sendableBuilderMakesInnerStreet ? "Builder.instantiate()" : "")"
			}
			values.append("(\(windowOfShade) as (any Window1)?) != nil")
			return "[\(values.joined(separator: ", "))]"
		}

		/// What `probe` gives, where SafeDI generates code.
		var expected: [Bool] {
			switch self {
			case .tokenRequired, .tokenRequiredAndRootHasLamp, .tokenOnlyIfAvailable, .tokenOnlyIfAvailableAndRootHasLamp, .innermostFilledByApp, .innermostFilledByAppAndRootHasLamp, .sendableBuilderMakesInnerStreet, .sendableBuilderMakesNestOfInnerRoom: [true, true, false, true]
			case .threeDeep: [true, true, true, true, false, true]
			case .neverAskedForBefore, .fillLeadsToPlaceAskedForBefore, .fillLeadsToRequiredPlace, .requiredInnermostFilledByApp, .requiredInnermostFilledByAppAndRootHasLamp: [false, false, false, false]
			case .requiredInnermostFilledByNothing, .fillHoldsRequiredPlaceItself: [false, false, false]
			case .fillLeadsThroughAnotherFill: [false, false, false, false, false, false]
			case .requiredPlaceNeverAskedForBeforeFilledSimplyByApp: [true, true, true, true]
			case .requiredPlaceNeverAskedForBefore, .requiredPlaceNeverAskedForBeforeFilledByApp, .requiredPlaceAlsoAskedForBefore: []
			}
		}

		var testDescription: String {
			rawValue
		}
	}

	/// How the type that fills the outer place leads to the required one.
	enum WayToRequiredPlace: String, CaseIterable {
		/// It holds the library type whose tree holds the place.
		case libraryType
		/// It holds a builder of that library type.
		case instantiator
		case sendableInstantiator
		/// It holds the place itself.
		case ownProperty

		/// The property of the type that fills the outer place.
		var property: String {
			switch self {
			case .libraryType: "@Instantiated public let street2: Street2"
			case .instantiator: "@Instantiated public let street2Builder: Instantiator<Street2>"
			case .sendableInstantiator: "@Instantiated public let street2Builder: SendableInstantiator<Street2>"
			case .ownProperty: "@Instantiated public let window: any Window2"
			}
		}
	}

	/// `Town` fills the place of `Room1`, which SafeDI 2.4.6 never asked for, with `Pane1`, which leads to a place for a
	/// required `Window2` by `way`.
	private static func app(leadingBy way: WayToRequiredPlace, appFillsRequiredPlace: Bool) -> LibraryOwnTreeApp {
		let spare = "@Instantiated public let spare: Spare"
		let modules: [(name: String, declarations: [String])] = [
			("Plans", [
				"public protocol Window1: Sendable {}\npublic protocol Window2: Sendable {}\npublic protocol Home: Sendable {}\npublic protocol Den: Sendable {}",
				type("Block", isLibraryType: true, ["@Instantiated(fulfilledByType: \"House\") public let houseBuilder: ErasedInstantiator<(), any Home>"]),
			]),
			("Houses", ["import Plans", type("House", isLibraryType: true, conformances: ", Home", fulfilling: "Home", ["@Instantiated public let den: any Den"])]),
			("Rooms", [
				"import Plans",
				type("Room1", isLibraryType: true, conformances: ", Den", fulfilling: "Den", ["@Instantiated(onlyIfAvailable: true) public let window: (any Window1)?"]),
				type("Room2", isLibraryType: true, ["@Instantiated public let window: any Window2"]),
			]),
			("Streets", [
				"import Houses\nimport Plans\nimport Rooms",
				type("Spare", []),
				type("Street1", isLibraryType: true, ["@Instantiated public let block: Block", spare]),
				type("Street2", isLibraryType: true, ["@Instantiated public let room2: Room2", spare]),
			]),
			("Towns", [
				"import Houses\nimport Plans\nimport Rooms\nimport Streets",
				type("Pane1", conformances: ", Window1", fulfilling: "Window1", [way.property]),
				type("Town", isLibraryType: true, ["@Instantiated public let street1: Street1"]),
			]),
			("App", ["import Houses\nimport Plans\nimport Rooms\nimport Streets\nimport Towns"]
				+ (appFillsRequiredPlace ? [type("Pane2", conformances: ", Window2", fulfilling: "Window2", [])] : [])
				+ [type("Root", isRoot: true, ["@Instantiated public let town: Town"])]),
		]
		let text = modules.flatMap { ["// module: \($0.name) package: Town"] + $0.declarations }.joined(separator: "\n")
		return LibraryOwnTreeApp(name: "required-place-by-\(way.rawValue)-\(appFillsRequiredPlace)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// `askedForBefore` says it of each place in place of `places`, and `townLeadsToInnermost` lets the
	/// `Town` build the library type that leads to the innermost place beside the one that leads to the outermost, which
	/// `isOutermostRequired` makes a required place.
	private static func app(_ places: NestedPlaces, askedForBefore: [Bool]? = nil, townLeadsToInnermost: Bool = false, isOutermostRequired: Bool = false) -> LibraryOwnTreeApp {
		let askedForBefore = askedForBefore ?? places.askedForBefore
		let imports = "import Houses\nimport Plans\nimport Rooms\nimport Streets"
		let token = places.isTokenRequired ? "@Received public let token: Token" : "@Received(onlyIfAvailable: true) public let token: Token?"
		var (plans, houses, rooms, streets, panes) = ([type("Lamp", []), type("Token", [])], ["import Plans"], ["import Plans"], ["import Houses\nimport Plans\nimport Rooms"], [String]())
		for (index, isAskedForBefore) in askedForBefore.enumerated() {
			let number = index + 1
			let isInnermost = number == askedForBefore.count
			let lamp = isInnermost || !places.onlyInnermostLacksLamp ? ["@Instantiated public let lamp: Lamp"] : []
			plans.append("public protocol Window\(number): Sendable {}\npublic protocol Home\(number): Sendable {}\npublic protocol Den\(number): Sendable {}")
			let window = (isInnermost && places.isInnermostRequired) || (index == 0 && isOutermostRequired) ? "@Instantiated public let window: any Window\(number)" : "@Instantiated(onlyIfAvailable: true) public let window: (any Window\(number))?"
			if index == 0 {
				rooms.append(type("Shade", ["@Received(onlyIfAvailable: true) public let window: (any Window1)?"]))
			}
			rooms.append(type("Room\(number)", isLibraryType: true, conformances: ", Den\(number)", fulfilling: "Den\(number)", [isInnermost && places == .sendableBuilderMakesNestOfInnerRoom ? "@Instantiated public let nestBuilder: SendableInstantiator<Nest>" : window] + (index == 0 ? ["@Instantiated public let shade: Shade"] : [])))
			if isInnermost, places == .sendableBuilderMakesNestOfInnerRoom {
				rooms.append(type("Nest", [window]))
			}
			let isAlsoReachedByFill = isInnermost && places == .requiredPlaceAlsoAskedForBefore
			var libraryTypesOfStreet = [String]()
			if isAskedForBefore {
				// An ordinary type of the library leads to the place.
				streets.append(type("Yard\(number)", lamp + ["@Instantiated public let room: Room\(number)"]))
				libraryTypesOfStreet.append("@Instantiated public let yard: Yard\(number)")
			}
			if !isAskedForBefore || isAlsoReachedByFill {
				// A library type that fills the place of another one leads to it.
				plans.append(type("Block\(number)", isLibraryType: true, ["@Instantiated(fulfilledByType: \"House\(number)\") public let houseBuilder: ErasedInstantiator<(), any Home\(number)>"]))
				houses.append(type("House\(number)", isLibraryType: true, conformances: ", Home\(number)", fulfilling: "Home\(number)", lamp + ["@Instantiated public let den: any Den\(number)"]))
				libraryTypesOfStreet.append("@Instantiated public let block: Block\(number)")
			}
			streets.append(type("Street\(number)", isLibraryType: true, libraryTypesOfStreet))
			panes.append(type("Pane\(number)", conformances: ", Window\(number)", fulfilling: "Window\(number)", isInnermost ? (places == .requiredPlaceNeverAskedForBeforeFilledSimplyByApp ? [] : ["@Received public let lamp: Lamp"]) : [token, places == .sendableBuilderMakesInnerStreet ? "@Instantiated public let street\(number + 1)Builder: SendableInstantiator<Street\(number + 1)>" : (places == .fillHoldsRequiredPlaceItself ? "@Instantiated public let ownWindow: any Window\(number + 1)" : "@Instantiated public let street\(number + 1): Street\(number + 1)")]))
		}
		let innermost = askedForBefore.count
		let town = type("Town", isLibraryType: true, ["@Instantiated public let street1: Street1"] + (townLeadsToInnermost ? ["@Instantiated public let street\(innermost): Street\(innermost)"] : []))
		let root = type("Root", isRoot: true, ["@Instantiated public let token: Token"] + (places.rootHasLamp ? ["@Instantiated public let lamp: Lamp"] : []) + ["@Instantiated public let town: Town"])
		let innermostPane = places.isInnermostFilledByApp || places.isInnermostFilledByNothing ? [panes.removeLast()] : []
		let panesOfApp = places.isInnermostFilledByApp ? innermostPane : []
		let modules = [("Plans", plans), ("Houses", houses), ("Rooms", rooms), ("Streets", streets), ("Towns", [imports] + panes + [town]), ("App", [imports, "import Towns"] + panesOfApp + [root])]
		let text = modules.flatMap { name, declarations in ["// module: \(name) package: Town"] + declarations }.joined(separator: "\n")
		return LibraryOwnTreeApp(name: "places-inside-fills-\(places.rawValue)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// `Street` fills the place of the library type `Block`, whose `Room` holds `windows` places that SafeDI 2.4.6 never asked
	/// for. A `Pane` of the library `Town` fills each, and holds a required place that nothing fills.
	private static func appWhosePanesLeadToRequiredPlace(windows: Int, firstPaneBuildsNothing: Bool = false, appFillsVent: Bool = false) -> LibraryOwnTreeApp {
		let imports = "import Houses\nimport Plans\nimport Rooms\nimport Streets"
		let numbers = 0..<windows
		let panes: [String] = numbers.map { number in
			let properties = firstPaneBuildsNothing && number == 0 ? [] : ["@Instantiated public let vent: any Vent"]
			return type("Pane\(number)", conformances: ", Window\(number)", fulfilling: "Window\(number)", properties)
		}
		let typesOfApp = appFillsVent ? [type("Grille", conformances: ", Vent", fulfilling: "Vent", [])] : []
		let modules: [(String, [String])] = [
			("Plans", numbers.map { "public protocol Window\($0): Sendable {}" } + ["public protocol Home: Sendable {}\npublic protocol Den: Sendable {}\npublic protocol Vent: Sendable {}", type("Block", isLibraryType: true, ["@Instantiated(fulfilledByType: \"House\") public let houseBuilder: ErasedInstantiator<(), any Home>"])]),
			("Houses", ["import Plans", type("House", isLibraryType: true, conformances: ", Home", fulfilling: "Home", ["@Instantiated public let den: any Den"])]),
			("Rooms", ["import Plans", type("Room", isLibraryType: true, conformances: ", Den", fulfilling: "Den", numbers.map { "@Instantiated(onlyIfAvailable: true) public let window\($0): (any Window\($0))?" })]),
			("Streets", ["import Houses\nimport Plans\nimport Rooms", type("Street", isLibraryType: true, ["@Instantiated public let block: Block"])]),
			("Towns", [imports] + panes + [type("Town", isLibraryType: true, ["@Instantiated public let street: Street"])]),
			("App", [imports, "import Towns"] + typesOfApp + [type("Root", isRoot: true, ["@Instantiated public let town: Town"])]),
		]
		let text = modules.flatMap { name, declarations in ["// module: \(name) package: Town"] + declarations }.joined(separator: "\n")
		return LibraryOwnTreeApp(name: "windows-leading-to-required-place", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// `Room`, which SafeDI 2.4.6 never asked for its windows where `Street` leads to it, holds two. The pane of each calls `Lane`,
	/// whose `Yard` makes a `Lamp` above the call of `Shed`, and the `Grille` that would fill `Shed`’s vent reads that `Lamp`.
	private static func appWhosePanesCallOneStreet(isVentRequired: Bool) -> LibraryOwnTreeApp {
		let modules: [(String, [String])] = [
			("Plans", ["public protocol Window1: Sendable {}\npublic protocol Window2: Sendable {}\npublic protocol Home: Sendable {}\npublic protocol Den: Sendable {}\npublic protocol Vent: Sendable {}", type("Lamp", []), type("Block", isLibraryType: true, ["@Instantiated(fulfilledByType: \"House\") public let houseBuilder: ErasedInstantiator<(), any Home>"])]),
			("Houses", ["import Plans", type("House", isLibraryType: true, conformances: ", Home", fulfilling: "Home", ["@Instantiated public let den: any Den"])]),
			("Rooms", ["import Plans", type("Room", isLibraryType: true, conformances: ", Den", fulfilling: "Den", [1, 2].map { "@Instantiated(onlyIfAvailable: true) public let window\($0): (any Window\($0))?" }), type("Shed", isLibraryType: true, [isVentRequired ? "@Instantiated public let vent: any Vent" : "@Instantiated(onlyIfAvailable: true) public let vent: (any Vent)?"])]),
			("Streets", ["import Houses\nimport Plans\nimport Rooms", type("Street", isLibraryType: true, ["@Instantiated public let block: Block"])]),
			("Lanes", ["import Plans\nimport Rooms", type("Yard", ["@Instantiated public let lamp: Lamp", "@Instantiated public let shed: Shed"]), type("Lane", isLibraryType: true, ["@Instantiated public let yard: Yard"])]),
			("App", ["import Houses\nimport Lanes\nimport Plans\nimport Rooms\nimport Streets"] + [1, 2].map { type("Pane\($0)", conformances: ", Window\($0)", fulfilling: "Window\($0)", ["@Instantiated public let lane: Lane"]) } + [type("Grille", conformances: ", Vent", fulfilling: "Vent", ["@Received public let lamp: Lamp"]), type("Root", isRoot: true, ["@Instantiated public let street: Street"])]),
		]
		let text = modules.flatMap { name, declarations in ["// module: \(name) package: Town"] + declarations }.joined(separator: "\n")
		return LibraryOwnTreeApp(name: "panes-calling-one-lane", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// The path a diagnostic cites `moduleName`’s file by: the plugin’s runs read relative paths and cite resolved ones.
	private static func path(of moduleName: String, in fixtures: [String: FixturePaths], _ integration: MultiModuleIntegration) -> String {
		let path = fixtures[moduleName]!.compilerPath(of: "\(moduleName).swift")
		return switch integration {
		case .moduleInfo: path
		case .swiftPackagePlugin: NormalizedFilePath(path).path
		}
	}

	/// What the `House` is that the `Street` builds on its way to the `Room`, in its own module.
	private enum HouseOfStreets {
		/// An internal type.
		case hiddenType
		case publicLibraryType
	}

	/// `Street` builds a `House` with a `Lamp` and the `Room`, and the app has a `House` of the other kind.
	private static func app(houseOfStreets house: HouseOfStreets) -> LibraryOwnTreeApp {
		let isHidden = house == .hiddenType
		let ownHouse = type("House", isLibraryType: !isHidden, ["@Instantiated public let lamp: Lamp", "@Instantiated public let cot: Cot"])
		let street = type("Street", isLibraryType: true, ["@Instantiated public let house: House"])
		let text = """
		// module: Plans package: Town
		public protocol Window: Sendable {}
		public protocol Den: Sendable {}
		\(type("Lamp", []))
		// module: Cots package: Town
		import Plans
		\(type("Cot", isLibraryType: true, ["@Instantiated public let den: any Den"]))
		// module: Rooms package: Town
		import Plans
		\(type("Room", isLibraryType: true, conformances: ", Den", fulfilling: "Den", ["@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"]))
		// module: Streets package: Town
		import Cots
		import Plans
		import Rooms
		\(isHidden ? ownHouse.replacingOccurrences(of: "public ", with: "") : ownHouse)
		\(isHidden ? street.replacingOccurrences(of: "public init", with: "init").replacingOccurrences(of: "public let", with: "let") : street)
		// module: App package: Other
		import Plans
		import Streets
		\(type("Pane", conformances: ", Window", fulfilling: "Window", ["@Received public let lamp: Lamp"]))
		\(type("House", isLibraryType: isHidden, []))
		\(type("Root", isRoot: true, ["@Instantiated public let street: Street", "@Instantiated public let house: House"]))
		"""
		return LibraryOwnTreeApp(name: "place-behind-house-of-streets", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// Whether the window of the `Room` that the `House` of `street`’s `Block` holds is built.
	private static func windowIsBuilt(lampMadeBy maker: MakerOfLamp, street: String = "Root().street") -> String {
		let house = "(\(street).block.houseBuilder.instantiate(\(maker == .forwarded ? "Lamp()" : "")) as! House)"
		return "(\(house).den\(maker == .forwarded ? "Builder.instantiate()" : "") as! Room).window != nil"
	}

	/// The app’s generated file where its `Root` builds a `Tag` and its `Street`, and the `Window` stays `nil` for the reason that
	/// `comment` gives.
	private static func appWhoseRoomReceivesTag(comment: String, reversed: Bool) -> String {
		"""
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Houses)
		import Houses
		#endif
		#if canImport(Plans)
		import Plans
		#endif
		#if canImport(Rooms)
		import Rooms
		#endif
		#if canImport(Streets)
		import Streets
		#endif

		nonisolated func __safeDI_level_Block_CC2CE12783542F51<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Plans_Block.__safeDI_House_HomeCarrier<__safeDI_Built> {
		    .init(houseBuilder: { { _ in __safeDI_placeBuilder() } })
		}

		nonisolated func __safeDI_level_House_1EA29B003D8C678B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Houses_House.__safeDI_DenCarrier<__safeDI_Built> {
		    .init(den: { values_lamp in __safeDI_placeBuilder() })
		}

		extension Root {
		    public convenience init() {
		\(reversed ? "" : "        let tag = Tag()\n")        func __safeDI_windowOptionalBuilder<__safeDI_Built>() -> __safeDI_Streets_Street.SafeDIScope_WindowOptional.__safeDI_Builder<__safeDI_Built?> {
		            .init(block_house_HomeBuilder: { values in __safeDI_level_Block_CC2CE12783542F51(__safeDI_placeBuilder: { __safeDI_block_house_HomeBuilder() }) })
		        }
		        func __safeDI_block_house_HomeBuilder<__safeDI_Built>() -> __safeDI_Streets_Street.SafeDIScope_WindowOptional.House_Scope.__safeDI_Builder<__safeDI_Built?> {
		            .init(houseBuilder_denBuilder: { _ in __safeDI_level_House_1EA29B003D8C678B(__safeDI_placeBuilder: { __safeDI_houseBuilder_denBuilder() }) })
		        }
		        func __safeDI_houseBuilder_denBuilder<__safeDI_Built>() -> __safeDI_Rooms_Room.__safeDI_WindowOptionalCarrier<__safeDI_Built?> {
		            \(comment)
		            .init(window: { values_tag in nil })
		        }
		        func __safeDI_street() -> Street {
		            _ = Street.__safeDI_Street_2CDB8A2359CC66CE.self // If this line does not compile, compile the code SafeDI generates for module Streets into Streets: under Bazel, add Streets’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Street(__safeDI_tag: nil, __safeDI_windowOptionalBuilder: __safeDI_windowOptionalBuilder())
		        }
		        let street: Street = __safeDI_street()
		\(reversed ? "        let tag = Tag()\n" : "")        self.init(tag: tag, street: street)
		    }
		}
		"""
	}

	/// The comments of `output`’s app that say why a place is `nil`.
	private static func commentsOfPlacesLeftNil(in output: MultiModuleTestOutput) -> [String] {
		(output.modules["App"]?.generatedFiles["App.swift"] ?? "").split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.contains("is `nil`: ") }
	}

	/// An app whose `Pane` calls `Frame`, a library type that reads the instances of two values that `Room` receives lazily.
	private static func appWhoseFrameReceives(first: String, second: String, in receiver: String, renamesFirst: Bool) -> LibraryOwnTreeApp {
		let lazyValues = ["@Received(onlyIfAvailable: true) public let \(first): LazilyInstantiated<Lamp>?", "@Received(onlyIfAvailable: true) public let \(second): LazilyInstantiated<Bulb>?"]
		let firstValue = renamesFirst
			? "@Received(fulfilledByDependencyNamed: \"\(first)\", ofType: Lamp.self, onlyIfAvailable: true) public let light: Lamp?"
			: "@Received(onlyIfAvailable: true) public let \(first): Lamp?"
		let values = [firstValue, "@Received(onlyIfAvailable: true) public let \(second): Bulb?"]
		let text = """
		// module: Plans package: Town
		public protocol Window: Sendable {}
		public protocol Home: Sendable {}
		public protocol Den: Sendable {}
		public protocol Knob: Sendable {}
		\(type("Lamp", []))
		\(type("Bulb", []))
		\(type("Block", isLibraryType: true, ["@Instantiated(fulfilledByType: \"House\") public let houseBuilder: ErasedInstantiator<(), any Home>"]))
		// module: Frames package: Town
		import Plans
		\(receiver == "Frame" ? "" : type(receiver, values) + "\n")\
		\(type("Frame", isLibraryType: true, (receiver == "Frame" ? values : ["@Instantiated public let bracket: \(receiver)"]) + ["@Instantiated public let knob: any Knob"]))
		// module: Houses package: Town
		import Plans
		\(type("House", isLibraryType: true, conformances: ", Home", fulfilling: "Home", ["@Instantiated public let den: any Den"]))
		// module: Rooms package: Town
		import Plans
		\(type("Room", isLibraryType: true, conformances: ", Den", fulfilling: "Den", lazyValues + ["@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"]))
		// module: Streets package: Town
		import Houses
		import Plans
		import Rooms
		\(type("Street", isLibraryType: true, ["@Instantiated public let block: Block"]))
		// module: App package: Town
		import Frames
		import Houses
		import Plans
		import Rooms
		import Streets
		\(type("Dial", conformances: ", Knob", fulfilling: "Knob", []))
		\(type("Pane", conformances: ", Window", fulfilling: "Window", ["@Instantiated public let frame: Frame"]))
		\(type("Root", isRoot: true, ["@Instantiated public let \(first): Lamp", "@Instantiated public let \(second): Bulb", "@Instantiated public let street: Street"]))
		"""
		return LibraryOwnTreeApp(name: "one-call-passes-two-labels", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func app(lampMadeBy maker: MakerOfLamp, isWindowRequired: Bool = false, callsRoomToo: Bool = false, houseHasYard: Bool = false, streetCallsRoom: Bool = false, roomBuildsHouseAgain: Bool = false, windows: Int = 1, onePaneFillsEveryWindow: Bool = false, lamps: Int = 1, streetMakesBulb: Bool = false, aideReadsFirstLamp: Bool = false, roomReceivesTag: Bool = false, paneReceivesLamp: Bool = true, roots: Int = 1) -> LibraryOwnTreeApp {
		let forwarded = maker == .forwarded ? "Lamp" : "()"
		let lampOfHouse = switch maker {
		case .house: "@Instantiated public let lamp: Lamp"
		case .block: "@Received public let lamp: Lamp"
		case .forwarded: "@Forwarded public let lamp: Lamp"
		}
		let den = maker == .forwarded && !roomBuildsHouseAgain
			? "@Instantiated(fulfilledByType: \"Room\") public let denBuilder: SendableErasedInstantiator<(), any Den>"
			: "@Instantiated public let den: any Den"
		let numbersOfMoreLamps = (1..<lamps).map(String.init)
		let moreLampsOfHouse = numbersOfMoreLamps.map { "@Instantiated public let lamp\($0): Lamp\($0)" }
		let tagOfRoom = roomReceivesTag ? ["@Received(onlyIfAvailable: true) public let tag: LazilyInstantiated<Tag>?"] : []
		let valuesOfPane = (roomReceivesTag ? ["@Received(onlyIfAvailable: true) public let tag: Tag?"] : [])
			+ (aideReadsFirstLamp ? ["@Instantiated public let aide: Aide"] : paneReceivesLamp ? ["@Received public let lamp: Lamp"] : [])
			+ numbersOfMoreLamps.map { "@Received public let lamp\($0): Lamp\($0)" }
			+ (streetMakesBulb ? ["@Received public let bulb: Bulb"] : [])
		let madeByStreet = ["@Instantiated public let lamp: Lamp"] + (streetMakesBulb ? ["@Instantiated public let bulb: Bulb"] : [])
		let numbers = [""] + (1..<windows).map(String.init)
		let numbersOfPanes = onePaneFillsEveryWindow ? [""] : numbers
		let windowsOfRoom = numbers.map { isWindowRequired ? "@Instantiated public let window\($0): any Window\($0)" : "@Instantiated(onlyIfAvailable: true) public let window\($0): (any Window\(onePaneFillsEveryWindow ? "" : $0))?" }
		let placeOfHouse = houseHasYard ? ["@Instantiated(onlyIfAvailable: true) public let yard: (any Yard)?"] : []
		let nextHouse = roomBuildsHouseAgain ? ["@Instantiated(fulfilledByType: \"House\") public let nextHouseBuilder: ErasedInstantiator<Lamp, any Home>"] : []
		let text = """
		// module: Plans package: Town
		\(numbersOfPanes.map { "public protocol Window\($0): Sendable {}" }.joined(separator: "\n"))
		public protocol Home: Sendable {}
		public protocol Den: Sendable {}
		public protocol Yard: Sendable {}
		\(([""] + numbersOfMoreLamps).map { type("Lamp\($0)", []) }.joined(separator: "\n"))
		\(streetMakesBulb ? type("Bulb", []) + "\n" : "")\(roomReceivesTag ? type("Tag", []) + "\n" : "")\(type("Block", isLibraryType: true, (maker == .block ? ["@Instantiated public let lamp: Lamp"] : []) + ["@Instantiated(fulfilledByType: \"House\") public let houseBuilder: ErasedInstantiator<\(forwarded), any Home>"]))
		// module: Houses package: Town
		import Plans
		\(type("House", isLibraryType: true, conformances: ", Home", fulfilling: "Home", [lampOfHouse] + moreLampsOfHouse + [den] + placeOfHouse))
		// module: Rooms package: Town
		import Plans
		\(type("Room", isLibraryType: true, conformances: ", Den", fulfilling: "Den", tagOfRoom + nextHouse + windowsOfRoom))
		// module: Streets package: Town
		import Houses
		import Plans
		import Rooms
		\(type("Street", isLibraryType: true, ["@Instantiated public let block: Block"] + (streetCallsRoom ? madeByStreet + ["@Instantiated public let room: Room"] : [])))
		// module: App package: Town
		import Houses
		import Plans
		import Rooms
		import Streets
		\(aideReadsFirstLamp ? type("Aide", ["@Received public let lamp: Lamp"]) + "\n" : "")\(numbersOfPanes.map { type("Pane\($0)", conformances: ", Window\($0)", fulfilling: "Window\($0)", valuesOfPane) }.joined(separator: "\n"))
		\(houseHasYard ? type("Fence", conformances: ", Yard", fulfilling: "Yard", []) : "")
		\(callsRoomToo ? type("Hut", ["@Instantiated public let lamp: Lamp", "@Instantiated public let room: Room"]) : "")
		\(type("Root", isRoot: true, (roomReceivesTag ? ["@Instantiated public let tag: Tag"] : []) + ["@Instantiated public let street: Street"] + (callsRoomToo ? ["@Instantiated public let hut: Hut"] : [])))
		\((1..<roots).map { type("Root\($0)", isRoot: true, ["@Instantiated public let street: Street"]) }.joined(separator: "\n"))
		"""
		return LibraryOwnTreeApp(name: "place-nothing-can-fill-\(maker.rawValue)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformances: String = "", fulfilling type: String? = nil, _ declarations: [String]) -> String {
		let arguments = (isLibraryType ? ["generateDependencyTree: true"] : []) + (isRoot ? ["isRoot: true"] : []) + (type.map { ["fulfillingAdditionalTypes: [(any \($0)).self]"] } ?? [])
		let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
		public final class \(name): Instantiable\(conformances), @unchecked Sendable {
			public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
		\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
		}
		"""
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
