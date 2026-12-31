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
/// the library type `Room`, which only builds its `Window` if available. `Street` passes that place on to the app, whose `Pane`
/// reads a `Lamp` that no builder can hand it, or builds a type of the library again. SafeDI reports that and never leaves the
/// place `nil`, since the same types in one module fill it.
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
	mutating func generate_throwsFillFinding_whenFillReadsWhatNoBuilderIsHanded(maker: MakerOfLamp, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			switch maker {
			case .block:
				"""
				\(fixtures["App"]!["App.swift"]):8:2: error: `Pane` receives `lamp: Lamp`, which `Block` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or move `Pane` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
				\(fixtures["Plans"]!["Plans.swift"]):\(reversed ? 14 : 13):2: note: `Block` declares `lamp: Lamp` here.
				"""
			case .house, .forwarded:
				"""
				\(fixtures["App"]!["App.swift"]):8:2: error: `Pane` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or move `Pane` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House` declares `lamp: Lamp` here.
				"""
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(lampMadeBy: maker).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Pane1` reads the `Lamp1` that its own place isn’t handed. Each other pane is an error only while the one before it is made,
	/// which reads the lamp that its place isn’t handed.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFindingOfEveryFill_whenEachIsAnErrorOnlyWhileTheOneBeforeItIsMade(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):\(reversed ? 10 : 8):2: error: `Pane1` receives `lamp1: Lamp1`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp1: Lamp1` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House1` declares `lamp1: Lamp1` here.
			\(fixtures["App"]!["App.swift"]):29:1: error: `Town` receives `lamp3: Lamp3`, which `House3` builds above `Street3`’s call of `Room3`, but `Street3` passes the builder for `Room3`’s `window: (any Window3)?` (`window` of `window3OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp3: Lamp3` on `Room3`, so SafeDI hands it to the builder, or move `Pane3` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street3` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 18 : 17):2: note: `House3` declares `lamp3: Lamp3` here.
			\(fixtures["App"]!["App.swift"]):29:1: error: `Town` receives `lamp4: Lamp4`, which `House4` builds above `Street4`’s call of `Room4`, but `Street4` passes the builder for `Room4`’s `window: (any Window4)?` (`window` of `window4OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp4: Lamp4` on `Room4`, so SafeDI hands it to the builder, or move `Pane4` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street4` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 24 : 23):2: note: `House4` declares `lamp4: Lamp4` here.
			\(fixtures["App"]!["App.swift"]):35:1: error: `Town1` receives `lamp1: Lamp1`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp1: Lamp1` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House1` declares `lamp1: Lamp1` here.
			\(fixtures["App"]!["App.swift"]):35:1: error: `Town1` receives `lamp2: Lamp2`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp2: Lamp2` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 12 : 11):2: note: `House2` declares `lamp2: Lamp2` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appWhosePanesBuildTownAgain(towns: 2, panesOfEachTown: 2, panesReadNextLamp: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Pane1`, which reads the `Lamp1` of the house around it, makes an error of `Pane4`, which leads to it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFindingOfFillThatLeadsToAnother_whenOnlyTheOtherReadsWhatNoBuilderIsHanded(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):14:2: error: `Pane1` receives `lamp1: Lamp1`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp1: Lamp1` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House1` declares `lamp1: Lamp1` here.
			\(fixtures["App"]!["App.swift"]):33:1: error: `Town` receives `lamp2: Lamp2`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp2: Lamp2` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 12 : 11):2: note: `House2` declares `lamp2: Lamp2` here.
			\(fixtures["App"]!["App.swift"]):39:1: error: `Tower` receives `lamp1: Lamp1`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp1: Lamp1` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House1` declares `lamp1: Lamp1` here.
			\(fixtures["App"]!["App.swift"]):39:1: error: `Tower` receives `lamp4: Lamp4`, which `House4` builds above `Street4`’s call of `Room4`, but `Street4` passes the builder for `Room4`’s `window: (any Window4)?` (`window` of `window4OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp4: Lamp4` on `Room4`, so SafeDI hands it to the builder, or move `Pane4` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street4` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 24 : 23):2: note: `House4` declares `lamp4: Lamp4` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appWhoseLastPaneLeadsToFirst.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Pane1` is an error only while `Pane2` and `Pane3` are made, `Pane2` only while `Pane3` is, and `Pane3` only while `Pane1` is.
	/// `Pane4` is never an error.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFindingOfEveryFill_whenEachOfThreeIsAnErrorOnlyWhileAnotherIsMade(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):28:1: error: `Town1` receives `lamp3: Lamp3`, which `House3` builds above `Street3`’s call of `Room3`, but `Street3` passes the builder for `Room3`’s `window: (any Window3)?` (`window` of `window3OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp3: Lamp3` on `Room3`, so SafeDI hands it to the builder, or move `Pane3` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street3` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 18 : 17):2: note: `House3` declares `lamp3: Lamp3` here.
			\(fixtures["App"]!["App.swift"]):33:1: error: `Town2` receives `lamp1: Lamp1`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp1: Lamp1` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House1` declares `lamp1: Lamp1` here.
			\(fixtures["App"]!["App.swift"]):39:1: error: `Town3` receives `lamp2: Lamp2`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp2: Lamp2` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 12 : 11):2: note: `House2` declares `lamp2: Lamp2` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appWhosePanesRefuseOneAnother.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The `Room` builds a `House` again and forwards it a `Lamp` of its own.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenLibraryTypeOfPlaceBuildsTheFillAroundItAgain(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):8:2: error: `Pane` receives `lamp: Lamp`, which `Room`’s tree builds where it instantiates `Room` again, but that call passes the builder `Room` takes for `Room`’s `window: (any Window)?` on unchanged, so the caller that fills it cannot hand it those values. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or move `Pane` to module `Rooms` or a module that `Rooms` lists among its SafeDI dependencies, so `Room` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(lampMadeBy: .forwarded, roomBuildsHouseAgain: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The app’s `Pane` builds a `Shell` of the library type `Room` again, which closes a cycle that no code outside that
	/// library can close.
	@Test(arguments: CallersOfRoom.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenFillClosesCycleInLibrary(callers: CallersOfRoom, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			if case .oneLibraryInTwoForms = callers {
				if reversed {
					"""
					\(fixtures["App"]!["App.swift"]):8:2: error: SafeDI cannot fill the builder for `Box`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) in `Room`’s dependency tree: `Pane`, which fills it, instantiates `shellBuilder: Instantiator<Shell>`, which `Room`’s tree is building where it builds `window` (Room -> shellBuilder -> Shell -> box -> Box -> window -> Pane -> shellBuilder, and other ways to the same place). Code generated outside module `Rooms` cannot refer to the function `Room`’s initializer builds `Shell` with, and building it again would hand it other values than `Room`’s tree holds. Instantiate `Room` where `Pane` builds `Shell` (`@Instantiated let roomBuilder: Instantiator<Room>`), so the cycle re-enters through the initializer SafeDI generates for `Room`, or move `Pane` to module `Rooms` or a module that `Rooms` lists among its SafeDI dependencies.
					\(fixtures["Rooms"]!["Rooms.swift"]):6:2: note: `Room` instantiates `shellBuilder: Instantiator<Shell>` here.
					"""
				} else {
					"""
					\(fixtures["App"]!["App.swift"]):8:2: error: SafeDI cannot fill the builder for `Box`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) in `Room`’s dependency tree: `Pane`, which fills it, instantiates `shellBuilder: Instantiator<Shell>`, which `Room`’s tree is building where it builds `window` (Room -> shellBuilder -> Shell -> box -> Box -> window -> Pane -> shellBuilder, and other ways to the same place). Code generated outside module `Rooms` cannot refer to the function `Room`’s initializer builds `Shell` with, and building it again would hand it other values than `Room`’s tree holds. Instantiate `Room` where `Pane` builds `Shell` (`@Instantiated let roomBuilder: Instantiator<Room>`), so the cycle re-enters through the initializer SafeDI generates for `Room`, or move `Pane` to module `Rooms` or a module that `Rooms` lists among its SafeDI dependencies.
					\(fixtures["Rooms"]!["Rooms.swift"]):5:2: note: `Room` instantiates `shellBuilder: Instantiator<Shell>` here.
					\(fixtures["Rooms"]!["Rooms.swift"]):11:2: error: SafeDI cannot fill the builder for `Box`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) in `Room`’s dependency tree: `Shell`, beneath `Pane`, which fills it, instantiates `box: Box`, which `Room`’s tree is building where it builds `window` (Room -> shellBuilder -> Shell -> box -> Box -> window -> Pane -> shellBuilder -> Shell -> box, and other ways to the same place). Code generated outside module `Rooms` cannot refer to the function `Room`’s initializer builds `Box` with, and building it again would hand it other values than `Room`’s tree holds. Instantiate `Room` where `Shell` builds `Box` (`@Instantiated let roomBuilder: Instantiator<Room>`), so the cycle re-enters through the initializer SafeDI generates for `Room`; move `Pane` and the types it instantiates to module `Rooms` or a module that `Rooms` lists among its SafeDI dependencies; or give `box` on `Shell` another label, so the cycle closes at `window` itself.
					\(fixtures["Rooms"]!["Rooms.swift"]):11:2: note: `Shell` instantiates `box: Box` here.
					"""
				}
			} else {
				"""
				\(fixtures["App"]!["App.swift"]):8:2: error: SafeDI cannot fill the builder for `Box`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) in `Room`’s dependency tree: `Pane`, which fills it, instantiates `shellBuilder: Instantiator<Shell>`, which `Room`’s tree is building where it builds `window` (Room -> shellBuilder -> Shell -> box -> Box -> window -> Pane -> shellBuilder). Code generated outside module `Rooms` cannot refer to the function `Room`’s initializer builds `Shell` with, and building it again would hand it other values than `Room`’s tree holds. Instantiate `Room` where `Pane` builds `Shell` (`@Instantiated let roomBuilder: Instantiator<Room>`), so the cycle re-enters through the initializer SafeDI generates for `Room`, or move `Pane` to module `Rooms` or a module that `Rooms` lists among its SafeDI dependencies.
				\(fixtures["Rooms"]!["Rooms.swift"]):5:2: note: `Room` instantiates `shellBuilder: Instantiator<Shell>` here.
				"""
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(roomCalledBy: callers).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The fill of the same place is made where the cycle closes at a type above the `Room`, which one module builds again too.
	@Test(arguments: HolderOfShell.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenItsFillClosesCycleAtTypeAboveTheRoom(holder: HolderOfShell, reversed: Bool) async throws {
		let app = Self.app(shellHeldBy: holder)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "true", splitProbe: "\(holder.room).window is Pane", filesToDelete: &files)
	}

	/// A library type builds the `Street` in the module of the `Pane`.
	@Test(arguments: CallerOfStreet.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenLibraryTypeOfModuleThatFillsPlaceCallsTheOther(caller: CallerOfStreet, reversed: Bool) async {
		let module = caller == .libraryInModuleOfRoot ? "App" : "Halls"
		let line = caller == .libraryWhosePaneReadsTokenToo ? (reversed ? 14 : 13) : 8
		await assertThrowsMultiModuleError(inModule: module, diagnostics: { fixtures in
			"""
			\(fixtures[module]!["\(module).swift"]):\(line):2: error: `Pane` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or move `Pane` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(streetBuiltBy: caller).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The library type’s own place carries a value of the `Pane`’s label, but in a form that can’t give the `Pane` what it reads,
	/// so the fill is as much an error as where the place carries none.
	/// Under the SwiftPM plugin, the calling module works out the signature itself.
	@Test(arguments: FormOfLamp.allCases.flatMap { form in [MultiModuleIntegration.moduleInfo, .swiftPackagePlugin].map { (form, $0) } }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenFillReadsLabelInAnotherFormThanItsPlaceCarries(formAndIntegration: (form: FormOfLamp, integration: MultiModuleIntegration), reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			switch formAndIntegration.form {
			case .lazilyByPane:
				"""
				\(fixtures["App"]!.compilerPath(of: "App.swift")):8:2: error: `Pane` receives `lamp: LazilyInstantiated<Lamp>`, which `House` builds where it calls `Room`, but SafeDI hands the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) only its instance, `lamp: Lamp`, which `Room`’s tree receives. Declare `@Received let lamp: LazilyInstantiated<Lamp>` on `Room`, so SafeDI hands it to the builder.
				\(fixtures["Houses"]!.compilerPath(of: "Houses.swift")):\(reversed ? 6 : 5):2: note: `House` declares `lamp: LazilyInstantiated<Lamp>` here.
				"""
			case .onlyIfAvailableByRoom:
				"""
				\(fixtures["App"]!.compilerPath(of: "App.swift")):8:2: error: `Pane` receives `lamp: Lamp`, which SafeDI hands the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) only as `lamp: Lamp?`, since `Room`’s tree receives it only if available. Declare `@Received let lamp: Lamp` on `Room`, or receive it on `Pane` with `@Received(onlyIfAvailable: true) let lamp: Lamp?`.
				\(fixtures["Rooms"]!.compilerPath(of: "Rooms.swift")):\(reversed ? 6 : 5):2: note: `Room` receives `lamp: Lamp?` here.
				"""
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(lampReadAs: formAndIntegration.form).modules(reversed: reversed), integration: formAndIntegration.integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Each of `Town`’s two panes reads what the other’s place isn’t handed, and builds a `Town` again.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFindingOfBothFills_whenEachIsAnErrorOnlyWhileTheOtherIsMade(townIsBuiltByLibrary: Bool, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):17:1: error: `Town` receives `lamp1: Lamp1`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp1: Lamp1` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House1` declares `lamp1: Lamp1` here.
			\(fixtures["App"]!["App.swift"]):17:1: error: `Town` receives `lamp2: Lamp2`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp2: Lamp2` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 12 : 11):2: note: `House2` declares `lamp2: Lamp2` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appWhosePanesBuildTownAgain(townIsBuiltByLibrary: townIsBuiltByLibrary).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFindingOfBothFills_whenWayBackToTownLeadsThroughOtherLibraryTypes(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):17:1: error: `Town` receives `lamp1: Lamp1`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp1: Lamp1` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House1` declares `lamp1: Lamp1` here.
			\(fixtures["App"]!["App.swift"]):17:1: error: `Town` receives `lamp2: Lamp2`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp2: Lamp2` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 12 : 11):2: note: `House2` declares `lamp2: Lamp2` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appWhosePanesBuildTownAgain(quietTowns: 2).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// A pane builds a library type `Barn` in its `Town`’s stead, whose `Shelf` reads the lamp and which builds the `Town` again.
	@Test(arguments: [[1], [2], [1, 2]] as [Set<Int>], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFindingOfBothFills_whenPaneReadsLampThroughAnotherLibraryTypeOfTheRing(panesWithBarn: Set<Int>, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			switch (panesWithBarn.contains(1), panesWithBarn.contains(2)) {
			case (true, true):
				"""
				\(fixtures["App"]!["App.swift"]):10:1: error: `Barn1` receives `lamp1: Lamp1`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp1: Lamp1` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House1` declares `lamp1: Lamp1` here.
				\(fixtures["App"]!["App.swift"]):26:1: error: `Barn2` receives `lamp2: Lamp2`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp2: Lamp2` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 12 : 11):2: note: `House2` declares `lamp2: Lamp2` here.
				"""
			case (true, false):
				"""
				\(fixtures["App"]!["App.swift"]):10:1: error: `Barn1` receives `lamp1: Lamp1`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp1: Lamp1` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House1` declares `lamp1: Lamp1` here.
				\(fixtures["App"]!["App.swift"]):27:1: error: `Town` receives `lamp2: Lamp2`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp2: Lamp2` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 12 : 11):2: note: `House2` declares `lamp2: Lamp2` here.
				"""
			case (false, _):
				"""
				\(fixtures["App"]!["App.swift"]):16:1: error: `Barn2` receives `lamp2: Lamp2`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp2: Lamp2` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 12 : 11):2: note: `House2` declares `lamp2: Lamp2` here.
				\(fixtures["App"]!["App.swift"]):27:1: error: `Town` receives `lamp1: Lamp1`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp1: Lamp1` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House1` declares `lamp1: Lamp1` here.
				"""
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appWhosePanesBuildTownAgain(panesWithBarn: panesWithBarn).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The `Shelf` of `Pane1` is a library type with an open place that no loop leads through, reads the lamp only if available or
	/// under another name, or is built with a value forwarded to it. Each still reads the lamp that the other pane’s place isn’t handed.
	@Test(arguments: FormOfShelf.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFindingOfBothFills_whenAnotherFormOfTypeReadsLampBeneathPane(formOfShelf: FormOfShelf, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			switch formOfShelf {
			case .plain, .readsLampUnderAnotherName:
				"""
				\(fixtures["App"]!["App.swift"]):10:1: error: `Barn1` receives `lamp1: Lamp1`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp1: Lamp1` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House1` declares `lamp1: Lamp1` here.
				\(fixtures["App"]!["App.swift"]):27:1: error: `Town` receives `lamp2: Lamp2`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp2: Lamp2` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 12 : 11):2: note: `House2` declares `lamp2: Lamp2` here.
				"""
			case .takesForwardedValue:
				"""
				\(fixtures["App"]!["App.swift"]):10:1: error: `Barn1` receives `lamp1: Lamp1`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp1: Lamp1` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House1` declares `lamp1: Lamp1` here.
				\(fixtures["App"]!["App.swift"]):28:1: error: `Town` receives `lamp2: Lamp2`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp2: Lamp2` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 12 : 11):2: note: `House2` declares `lamp2: Lamp2` here.
				"""
			case .libraryType:
				"""
				\(fixtures["App"]!["App.swift"]):10:1: error: `Barn1` receives `lamp1: Lamp1`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp1: Lamp1` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House1` declares `lamp1: Lamp1` here.
				\(fixtures["App"]!["App.swift"]):29:1: error: `Town` receives `lamp2: Lamp2`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp2: Lamp2` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 12 : 11):2: note: `House2` declares `lamp2: Lamp2` here.
				"""
			case .readsLampOnlyIfAvailable:
				"""
				\(fixtures["App"]!["App.swift"]):10:1: error: `Barn1` receives `lamp1: Lamp1`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp1: Lamp1` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House1` declares `lamp1: Lamp1` here.
				\(fixtures["App"]!["App.swift"]):27:1: error: `Town` receives `lamp2: Lamp2?`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received(onlyIfAvailable: true) let lamp2: Lamp2?` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 12 : 11):2: note: `House2` declares `lamp2: Lamp2` here.
				"""
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appWhosePanesBuildTownAgain(panesWithBarn: [1], formOfShelf: formOfShelf).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The fill of a place builds a library type that leads to another place, whose fill is an error.
	@Test(arguments: NestedPlaces.allRefused, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenPlaceInsideAnotherFillCannotBeFilled(places: NestedPlaces, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: places.refusedModule, diagnostics: { fixtures in
			switch places {
			case .innermostFilledByApp, .innermostFilledByAppAndRootHasLamp, .sendableBuilderMakesInnerStreet:
				"""
				\(fixtures["App"]!["App.swift"]):9:2: error: `Pane2` receives `lamp: Lamp`, which `Yard2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Streets"]!["Streets.swift"]):\(reversed ? 13 : 12):2: note: `Yard2` declares `lamp: Lamp` here.
				"""
			case .fillHoldsRequiredPlaceItself:
				"""
				\(fixtures["App"]!["App.swift"]):\(reversed ? 9 : 10):2: error: No @Instantiable type or extension that module `App` can see fulfills `Window2`, which @Instantiated property `ownWindow: any Window2` instantiates in chain: Root -> Town -> Street1 -> Block1 -> House1 -> Room1 -> Pane1. `Town` generates its dependency tree in module `Towns`, which cannot see one either, so the initializer SafeDI generated for it takes `window2Builder`, whose member `ownWindow` builds `ownWindow`, and the root `Root` must fill it. Decorate `Window2`, or an extension of it, with @Instantiable; list `Window2` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it; or, if such a declaration is in another module, make that module one SafeDI reads for this target: add its target to this target’s `dependencies` in `Package.swift`, declare that module with `safedi_swift_library` (or a `safedi_compile` rule) and list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, or give its target `SafeDI.preCompileScript` and list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist.
				\(fixtures["Towns"]!["Towns.swift"]):\(reversed ? 8 : 9):2: note: `Pane1` instantiates `ownWindow: any Window2` here.
				"""
			case .requiredInnermostFilledByApp, .requiredInnermostFilledByAppAndRootHasLamp:
				"""
				\(fixtures["App"]!["App.swift"]):9:2: error: `Pane2` receives `lamp: Lamp`, which `Yard2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: any Window2` (`window` of `window2Builder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Streets"]!["Streets.swift"]):\(reversed ? 13 : 12):2: note: `Yard2` declares `lamp: Lamp` here.
				"""
			case .requiredPlaceBehindBuilderFilledByApp:
				"""
				\(fixtures["App"]!["App.swift"]):9:2: error: `Pane2` receives `lamp: Lamp`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: any Window2` (`window` of `window2Builder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 11 : 10):2: note: `House2` declares `lamp: Lamp` here.
				"""
			case .requiredInnermostFilledByNothing:
				"""
				\(fixtures["App"]!["App.swift"]):\(reversed ? 9 : 10):2: error: No @Instantiable type or extension that module `App` can see fulfills `Window2`, which @Instantiated property `window: any Window2` instantiates in chain: Root -> Town -> Street1 -> Block1 -> House1 -> Room1 -> Pane1 -> Street2 -> Yard2 -> Room2. `Room2` generates its dependency tree in module `Rooms`, which cannot see one either, so the initializer SafeDI generated for it takes `window2Builder`, whose member `window` builds `window`, and the root `Root` must fill it. Decorate `Window2`, or an extension of it, with @Instantiable; list `Window2` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it; or, if such a declaration is in another module, make that module one SafeDI reads for this target: add its target to this target’s `dependencies` in `Package.swift`, declare that module with `safedi_swift_library` (or a `safedi_compile` rule) and list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, or give its target `SafeDI.preCompileScript` and list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist.
				\(fixtures["Rooms"]!["Rooms.swift"]):16:2: note: `Room2` instantiates `window: any Window2` here.
				"""
			case .sendableBuilderMakesNestOfInnerRoom:
				"""
				\(fixtures["App"]!["App.swift"]):9:2: error: `Pane2` receives `lamp: Lamp`, which `Yard2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Nest`’s `window: (any Window2)?` (`window` of `window2OptionalSendableBuilder`) on from its own caller, which cannot hand it that value. Instantiate `lamp` outside `Street2` and declare `@Received let lamp: Lamp` on `Street2`, so the builder’s caller reads its own, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Streets"]!["Streets.swift"]):\(reversed ? 13 : 12):2: note: `Yard2` declares `lamp: Lamp` here.
				"""
			case .tokenRequired, .tokenRequiredAndRootHasLamp, .tokenOnlyIfAvailable, .tokenOnlyIfAvailableAndRootHasLamp:
				"""
				\(fixtures["Towns"]!["Towns.swift"]):14:2: error: `Pane2` receives `lamp: Lamp`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House2` declares `lamp: Lamp` here.
				\(fixtures["Towns"]!["Towns.swift"]):14:2: error: `Pane2` receives `lamp: Lamp`, which `Yard1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
				\(fixtures["Streets"]!["Streets.swift"]):\(reversed ? 8 : 7):2: note: `Yard1` declares `lamp: Lamp` here.
				"""
			case .fillLeadsToPlaceInYard:
				"""
				\(fixtures["Towns"]!["Towns.swift"]):14:2: error: `Pane2` receives `lamp: Lamp`, which `Yard2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Streets"]!["Streets.swift"]):\(reversed ? 13 : 12):2: note: `Yard2` declares `lamp: Lamp` here.
				"""
			case .fillLeadsToRequiredPlace, .requiredPlaceAlsoReachedInYard:
				"""
				\(fixtures["Towns"]!["Towns.swift"]):14:2: error: `Pane2` receives `lamp: Lamp`, which `Yard2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: any Window2` (`window` of `window2Builder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Streets"]!["Streets.swift"]):\(reversed ? 13 : 12):2: note: `Yard2` declares `lamp: Lamp` here.
				"""
			case .threeDeep:
				"""
				\(fixtures["Towns"]!["Towns.swift"]):20:2: error: `Pane3` receives `lamp: Lamp`, which `House3` builds above `Street3`’s call of `Room3`, but `Street3` passes the builder for `Room3`’s `window: (any Window3)?` (`window` of `window3OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room3`, so SafeDI hands it to the builder, or move `Pane3` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street3` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House3` declares `lamp: Lamp` here.
				\(fixtures["Towns"]!["Towns.swift"]):20:2: error: `Pane3` receives `lamp: Lamp`, which `Yard1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
				\(fixtures["Streets"]!["Streets.swift"]):\(reversed ? 8 : 7):2: note: `Yard1` declares `lamp: Lamp` here.
				\(fixtures["Towns"]!["Towns.swift"]):20:2: error: `Pane3` receives `lamp: Lamp`, which `Yard2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Streets"]!["Streets.swift"]):\(reversed ? 19 : 18):2: note: `Yard2` declares `lamp: Lamp` here.
				"""
			case .fillLeadsThroughAnotherFill:
				"""
				\(fixtures["Towns"]!["Towns.swift"]):20:2: error: `Pane3` receives `lamp: Lamp`, which `Yard3` builds above `Street3`’s call of `Room3`, but `Street3` passes the builder for `Room3`’s `window: (any Window3)?` (`window` of `window3OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room3`, so SafeDI hands it to the builder, or move `Pane3` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street3` fills the builder itself.
				\(fixtures["Streets"]!["Streets.swift"]):\(reversed ? 23 : 22):2: note: `Yard3` declares `lamp: Lamp` here.
				"""
			case .bothBehindBuilders:
				"""
				\(fixtures["Towns"]!["Towns.swift"]):14:2: error: `Pane2` receives `lamp: Lamp`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: (any Window1)?` (`window` of `window1OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House1` declares `lamp: Lamp` here.
				\(fixtures["Towns"]!["Towns.swift"]):14:2: error: `Pane2` receives `lamp: Lamp`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 12 : 11):2: note: `House2` declares `lamp: Lamp` here.
				"""
			case .requiredPlaceBehindBuilder:
				"""
				\(fixtures["Towns"]!["Towns.swift"]):14:2: error: `Pane2` receives `lamp: Lamp`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: any Window2` (`window` of `window2Builder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 11 : 10):2: note: `House2` declares `lamp: Lamp` here.
				"""
			case .requiredPlaceBehindBuilderFilledSimplyByApp:
				// The one that builds.
				""
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(places).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// A type of the app that receives nothing fills the required place inside the fill of the outer one.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsBothPlaces_whenAppFillsTheOneInsideTheFillOfTheOther(reversed: Bool) async throws {
		let app = Self.app(.requiredPlaceBehindBuilderFilledSimplyByApp)
		let outerPane = "(((Root().town.street1.block.houseBuilder.instantiate() as! House1).den as! Room1).window as? Pane1)"
		let innerPane = "((((\(outerPane)?.street2)?.block.houseBuilder.instantiate() as? House2)?.den as? Room2)?.window as? Pane2)"
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[true, true]", splitProbe: "[\(outerPane) != nil, \(innerPane) != nil]", filesToDelete: &files)
	}

	/// The fill of the outer place, which stands in the `Room` that `Yard` builds, leads to a place that nothing can fill.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenFillLeadsToPlaceNothingCanFill(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Towns", diagnostics: { fixtures in
			"""
			\(Self.path(of: "Towns", in: fixtures, .moduleInfo)):14:2: error: `Pane2` receives `lamp: Lamp`, which `Yard2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(Self.path(of: "Streets", in: fixtures, .moduleInfo)):\(reversed ? 18 : 17):2: note: `Yard2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.fillLeadsToPlaceInYard, standsInYard: [true, true]).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same, where a `Sendable` builder leads on from the fill, so no caller is handed the enum of the outer place.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenSendableBuilderInFillLeadsToPlaceNothingCanFill(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(of: "App", in: fixtures, .moduleInfo)):9:2: error: `Pane2` receives `lamp: Lamp`, which `Yard2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(Self.path(of: "Streets", in: fixtures, .moduleInfo)):\(reversed ? 18 : 17):2: note: `Yard2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.sendableBuilderMakesInnerStreet, standsInYard: [true, true]).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The `Town` leads to the inner place beside the outer one too.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenPlaceNothingCanFillIsAlsoReachedBesideTheFillThatLeadsThere(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Towns", diagnostics: { fixtures in
			"""
			\(Self.path(of: "Towns", in: fixtures, .moduleInfo)):14:2: error: `Pane2` receives `lamp: Lamp`, which `Yard2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(Self.path(of: "Streets", in: fixtures, .moduleInfo)):\(reversed ? 13 : 12):2: note: `Yard2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.fillLeadsToPlaceInYard, townLeadsToInnermost: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The inner place is required, and the library’s own type for it reads what no builder is handed.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenRequiredPlaceIsInsideFillOfPlaceBuiltOnlyIfAvailable(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Towns", diagnostics: { fixtures in
			"""
			\(Self.path(of: "Towns", in: fixtures, .moduleInfo)):14:2: error: `Pane2` receives `lamp: Lamp`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: any Window2` (`window` of `window2Builder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(Self.path(of: "Houses", in: fixtures, .moduleInfo)):\(reversed ? 11 : 10):2: note: `House2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.requiredPlaceBehindBuilder).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The library asks its caller for the inner place, so the app reports it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenAppCannotFillRequiredPlaceInsideFillOfItsLibrary(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(of: "App", in: fixtures, .moduleInfo)):9:2: error: `Pane2` receives `lamp: Lamp`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: any Window2` (`window` of `window2Builder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(Self.path(of: "Houses", in: fixtures, .moduleInfo)):\(reversed ? 11 : 10):2: note: `House2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.requiredPlaceBehindBuilderFilledByApp).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// One way to the required place was asked for before. The other way's error stays, so the outer place is built.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenRequiredPlaceIsReachedOnTwoWays(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Towns", diagnostics: { fixtures in
			"""
			\(Self.path(of: "Towns", in: fixtures, .moduleInfo)):14:2: error: `Pane2` receives `lamp: Lamp`, which `Yard2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: any Window2` (`window` of `window2Builder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(Self.path(of: "Streets", in: fixtures, .moduleInfo)):\(reversed ? 13 : 12):2: note: `Yard2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.requiredPlaceAlsoReachedInYard).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The place around the inner one is required.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenPlaceNothingCanFillIsInsideFillOfRequiredPlace(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Towns", diagnostics: { fixtures in
			"""
			\(Self.path(of: "Towns", in: fixtures, .moduleInfo)):14:2: error: `Pane2` receives `lamp: Lamp`, which `House1` builds above `Street1`’s call of `Room1`, but `Street1` passes the builder for `Room1`’s `window: any Window1` (`window` of `window1Builder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room1`, so SafeDI hands it to the builder, or move `Pane1` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street1` fills the builder itself.
			\(Self.path(of: "Houses", in: fixtures, .moduleInfo)):\(reversed ? 6 : 5):2: note: `House1` declares `lamp: Lamp` here.
			\(Self.path(of: "Towns", in: fixtures, .moduleInfo)):14:2: error: `Pane2` receives `lamp: Lamp`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(Self.path(of: "Houses", in: fixtures, .moduleInfo)):\(reversed ? 12 : 11):2: note: `House2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.bothBehindBuilders, isOutermostRequired: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same, where the inner place's fill leads to a required one that the app's type for it can't be handed.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenPlaceLeadingToRequiredOneIsInsideFillOfRequiredPlace(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(of: "App", in: fixtures, .moduleInfo)):9:2: error: `Pane3` receives `lamp: Lamp`, which `Yard3` builds above `Street3`’s call of `Room3`, but `Street3` passes the builder for `Room3`’s `window: any Window3` (`window` of `window3Builder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room3`, so SafeDI hands it to the builder, or move `Pane3` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street3` fills the builder itself.
			\(Self.path(of: "Streets", in: fixtures, .moduleInfo)):\(reversed ? 18 : 17):2: note: `Yard3` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.requiredInnermostFilledByApp, standsInYard: [false, false, true], isOutermostRequired: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same, where the app fills the inner place itself.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenAppFillsPlaceInsideFillOfRequiredPlace(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(of: "App", in: fixtures, .moduleInfo)):9:2: error: `Pane2` receives `lamp: Lamp`, which `House2` builds above `Street2`’s call of `Room2`, but `Street2` passes the builder for `Room2`’s `window: (any Window2)?` (`window` of `window2OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room2`, so SafeDI hands it to the builder, or move `Pane2` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street2` fills the builder itself.
			\(Self.path(of: "Houses", in: fixtures, .moduleInfo)):\(reversed ? 11 : 10):2: note: `House2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.innermostFilledByApp, standsInYard: [false, false], isOutermostRequired: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Pane0` builds nothing and `Pane1` leads to a required place that nothing fills.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnfilledHole_whenFillOfOnlyOnePlaceLeadsToRequiredPlace(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):9:2: error: No @Instantiable type or extension that module `App` can see fulfills `Vent`, which @Instantiated property `vent: any Vent` instantiates in chain: Root -> Town -> Street -> Block -> House -> Room -> Pane1. `Town` generates its dependency tree in module `Towns`, which cannot see one either, so the initializer SafeDI generated for it takes `ventBuilder`, whose member `vent` builds `vent`, and the root `Root` must fill it. Decorate `Vent`, or an extension of it, with @Instantiable; list `Vent` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it; or, if such a declaration is in another module, make that module one SafeDI reads for this target: add its target to this target’s `dependencies` in `Package.swift`, declare that module with `safedi_swift_library` (or a `safedi_compile` rule) and list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, or give its target `SafeDI.preCompileScript` and list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist.
			\(fixtures["Towns"]!["Towns.swift"]):13:2: note: `Pane1` instantiates `vent: any Vent` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appWhosePanesLeadToRequiredPlace(windows: 2, firstPaneBuildsNothing: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The fill of the outer place leads to a required one, which no type fills.
	@Test(arguments: WayToRequiredPlace.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnfilledHole_whenFillLeadsToRequiredPlaceNothingFulfills(way: WayToRequiredPlace, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			switch way {
			case .instantiator, .sendableInstantiator, .libraryType:
				"""
				\(fixtures["App"]!["App.swift"]):9:2: error: No @Instantiable type or extension that module `App` can see fulfills `Window2`, which @Instantiated property `window: any Window2` instantiates in chain: Root -> Town -> Street1 -> Block -> House -> Room1 -> Pane1 -> Street2 -> Room2. `Room2` generates its dependency tree in module `Rooms`, which cannot see one either, so the initializer SafeDI generated for it takes `window2Builder`, whose member `window` builds `window`, and the root `Root` must fill it. Decorate `Window2`, or an extension of it, with @Instantiable; list `Window2` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it; or, if such a declaration is in another module, make that module one SafeDI reads for this target: add its target to this target’s `dependencies` in `Package.swift`, declare that module with `safedi_swift_library` (or a `safedi_compile` rule) and list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, or give its target `SafeDI.preCompileScript` and list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist.
				\(fixtures["Rooms"]!["Rooms.swift"]):10:2: note: `Room2` instantiates `window: any Window2` here.
				"""
			case .ownProperty:
				"""
				\(fixtures["App"]!["App.swift"]):9:2: error: No @Instantiable type or extension that module `App` can see fulfills `Window2`, which @Instantiated property `window: any Window2` instantiates in chain: Root -> Town -> Street1 -> Block -> House -> Room1 -> Pane1. `Town` generates its dependency tree in module `Towns`, which cannot see one either, so the initializer SafeDI generated for it takes `window2Builder`, whose member `window` builds `window`, and the root `Root` must fill it. Decorate `Window2`, or an extension of it, with @Instantiable; list `Window2` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it; or, if such a declaration is in another module, make that module one SafeDI reads for this target: add its target to this target’s `dependencies` in `Package.swift`, declare that module with `safedi_swift_library` (or a `safedi_compile` rule) and list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, or give its target `SafeDI.preCompileScript` and list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist.
				\(fixtures["Towns"]!["Towns.swift"]):8:2: note: `Pane1` instantiates `window: any Window2` here.
				"""
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(leadingBy: way, appFillsRequiredPlace: false).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same, and the app has a type for the required place. SafeDI 2.4.6 left the outer one `nil`.
	@Test(arguments: WayToRequiredPlace.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsOuterPlace_whenItsFillLeadsToRequiredPlaceTheAppFills(way: WayToRequiredPlace, reversed: Bool) async throws {
		let app = Self.app(leadingBy: way, appFillsRequiredPlace: true)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "{ let den = (Root().town.street1.block.houseBuilder.instantiate() as? House)?.den as? Room1; return [den != nil, den?.window != nil] }()", filesToDelete: &files)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesEveryPlaceInOneError_whenOneTypeFillsSeveralWindows() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):8:2: error: `Pane` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`), `Room`’s `window1: (any Window)?` (`window1` of `windowOptionalBuilder`), and `Room`’s `window2: (any Window)?` (`window2` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or move `Pane` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):5:2: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(lampMadeBy: .house, windows: 3, onePaneFillsEveryWindow: true).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The `Window` is required, and not only built if available.
	@Test
	mutating func generate_throwsFillFinding_whenPlaceIsRequired() async {
		let modules = Self.app(lampMadeBy: .house, isWindowRequired: true).modules(reversed: false)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):8:2: error: `Pane` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: any Window` (`window` of `windowBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or move `Pane` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):5:2: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Street` also calls `Room` itself, beside a `Lamp` of its own.
	@Test
	mutating func generate_throwsFillFinding_whenLibraryTypeCallsTheOtherBesideValueOfItsOwn() async {
		let modules = Self.app(lampMadeBy: .house, streetCallsRoom: true).modules(reversed: false)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):8:2: error: `Pane` receives `lamp: Lamp`, which `Street` builds where it calls `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it `Street`’s values. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or move `Pane` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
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
			\(Self.path(of: "App", in: fixtures, integration)):6:2: error: `Pane` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or move `Pane` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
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

	/// What generating refused modules takes.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private func workBeforeTheErrors(of modules: [ModuleFixture]) async -> GenerationWorkTotals {
		let work = GenerationWorkTotals()
		var files = [URL]()
		await #expect(throws: (any Error).self) {
			try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
		}
		for file in files {
			try! FileManager.default.removeItem(at: file)
		}
		return work
	}

	/// The fills of a call are the same for every entry point that leads to it, so they are read once. An entry point adds the
	/// steps to the call, however many windows the call has.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsFillsOnce_whenEveryEntryPointLeadsToTheFilledWindows() async throws {
		var stepsByRoots = [[Int]]()
		for roots in [1, 8, 16] {
			var steps = [Int]()
			for windows in [8, 16] {
				let work = GenerationWorkTotals()
				_ = try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: Self.app(lampMadeBy: .house, windows: windows, paneReceivesLamp: false, roots: roots).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
				}
				steps.append(work.recorded.reduce(0) { $1.step == .readingFillTrees ? $0 + $1.elementCount : $0 })
			}
			stepsByRoots.append(steps)
		}
		#expect(stepsByRoots == [[123, 187], [166, 230], [214, 278]])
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
		#expect(steps == [40, 80, 160])
	}

	/// Each `Town` of a ring has places that nothing can fill, or one does and the ring leads back to it through the others. Either way each
	/// type is read as often, whatever the ring’s length.
	@Test(arguments: [(townsAreQuiet: false, sizes: [2, 4, 8], expectedSteps: [12, 24, 48]), (townsAreQuiet: true, sizes: [8, 16, 32], expectedSteps: [30, 54, 102])])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_settlesInProportionToTheRing_whenPanesOfEachTownBuildTheNextOne(ring: (townsAreQuiet: Bool, sizes: [Int], expectedSteps: [Int])) async {
		var steps = [Int]()
		for towns in ring.sizes {
			let app = ring.townsAreQuiet ? Self.appWhosePanesBuildTownAgain(quietTowns: towns) : Self.appWhosePanesBuildTownAgain(towns: towns)
			let work = await workBeforeTheErrors(of: app.modules(reversed: false))
			steps.append(work.recorded.reduce(0) { $1.step == .settlingLoopsOfLibraryTypes ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == ring.expectedSteps)
	}

	/// The towns of a ring share a hub of services. More towns, more services or both at once add up, and never multiply: a town
	/// is read without what the hub builds.
	@Test(arguments: GrowthOfTownsWithHub.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsTypesInProportionToTownsAndServices_whenTownsOfRingShareServices(growth: GrowthOfTownsWithHub) async {
		var typesRead = [Int]()
		for size in growth.sizes {
			let work = await workBeforeTheErrors(of: Self.appWhosePanesBuildTownAgain(towns: size.towns, services: size.services).modules(reversed: false))
			typesRead.append(work.recorded.reduce(0) { $1.step == .readingTypesOfLoopsOfLibraryTypes ? $0 + $1.elementCount : $0 })
		}
		#expect(typesRead == growth.typesRead)
	}

	/// Each town of a ring builds the next one and hands on the lamps that the others ask for. A ring twice as long has twice the
	/// towns and twice the lamps, so four times the receivers, and finding those of one lamp reads no other lamp’s.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsReceiversOfEachLampOnce_whenEveryTownOfRingHandsOnTheLampsOfTheOthers() async {
		var receiversRead = [Int]()
		for towns in [8, 16, 32] {
			let work = await workBeforeTheErrors(of: Self.appWhosePanesBuildTownAgain(towns: towns, panesOfEachTown: 1, panesReadNextLamp: true).modules(reversed: false))
			receiversRead.append(work.recorded.reduce(0) { $1.step == .matchingReceiversToParameters ? $0 + $1.elementCount : $0 })
		}
		#expect(receiversRead == [837, 3_393, 13_689])
	}

	/// Each library type that the ring’s module calls leads to every town. The types beneath all of them are read once for a label
	/// received in two forms, not once for each.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForLabelsInTwoFormsInProportionToTheRing_whenEveryCalledLibraryTypeLeadsToEveryTown() async {
		var scopesRead = [Int]()
		for towns in [8, 16, 32] {
			let work = await workBeforeTheErrors(of: Self.appWhosePanesBuildTownAgain(towns: towns, panesOfEachTown: 1, panesReadNextLamp: true).modules(reversed: false))
			scopesRead.append(work.recorded.reduce(0) { $1.step == .findingLabelsNoParameterCanPass ? $0 + $1.elementCount : $0 })
		}
		#expect(scopesRead == [208, 416, 832])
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
			case .towns: [84, 168, 336]
			case .services: [84, 84, 84]
			case .both: [84, 168, 336]
			}
		}
	}

	/// Each fill reads what the one before it is not handed. SafeDI judges them in one go, so it reads the `Town` as often for a
	/// long chain as for a short one.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_settlesInOneGo_whenEachFillReadsWhatTheOneBeforeItIsNotHanded() async {
		var settlingSteps = [Int]()
		for panes in [8, 16, 32] {
			let work = await workBeforeTheErrors(of: Self.appWhosePanesBuildTownAgain(panesOfEachTown: panes, panesReadNextLamp: true).modules(reversed: false))
			settlingSteps.append(work.recorded.reduce(0) { $1.step == .settlingLoopsOfLibraryTypes ? $0 + $1.elementCount : $0 })
		}
		#expect(settlingSteps == [6, 6, 6])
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

	/// Each value a builder can't be handed is printed seven times to put it in source order, however many it is compared with.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_printsFindingsInProportionToPlaces_whenNoWindowCanBeFilled() async {
		var steps = [Int]()
		for windows in [8, 16, 32] {
			let work = await workBeforeTheErrors(of: Self.app(lampMadeBy: .house, windows: windows).modules(reversed: false))
			steps.append(work.recorded.reduce(0) { $1.step == .printingFillFindingsToOrder ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [56, 112, 224])
	}

	/// `Aide`, declared above `Pane`, reads one hidden value and `Pane` another.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFindingOfEachReader_whenFillsTreeReadsSeveralHiddenValues() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):8:2: error: `Aide` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or move `Pane` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):5:2: note: `House` declares `lamp: Lamp` here.
			\(fixtures["App"]!["App.swift"]):14:2: error: `Pane` receives `lamp1: Lamp1`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp1: Lamp1` on `Room`, so SafeDI hands it to the builder, or move `Pane` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):6:2: note: `House` declares `lamp1: Lamp1` here.
			\(fixtures["App"]!["App.swift"]):15:2: error: `Pane` receives `lamp2: Lamp2`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp2: Lamp2` on `Room`, so SafeDI hands it to the builder, or move `Pane` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):7:2: note: `House` declares `lamp2: Lamp2` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(lampMadeBy: .house, lamps: 3, aideReadsFirstLamp: true).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Pane` reads a hidden `Lamp`, and a `Tag` that `Room` receives in another form.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsBothFindings_whenLibraryTypeOfPlaceReceivesLabelInAnotherFormBesideHiddenValue(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):\(reversed ? 8 : 9):2: error: `Pane` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or move `Pane` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 5):2: note: `House` declares `lamp: Lamp` here.
			\(fixtures["Rooms"]!["Rooms.swift"]):2:1: error: SafeDI cannot generate the dependency tree of `Room`: its tree receives `tag` as `tag: LazilyInstantiated<Tag>?` on `Room` and `tag: Tag?` on `Pane`, and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Receive `tag` the same way in every type of the tree, or declare it on `Room` as the form that provides the others: `@Received let tag: LazilyInstantiated<Tag>`.
			\(fixtures["Rooms"]!["Rooms.swift"]):\(reversed ? 6 : 5):2: note: `Room` receives `tag: LazilyInstantiated<Tag>?` here.
			\(fixtures["App"]!["App.swift"]):\(reversed ? 9 : 8):2: note: `Pane` receives `tag: Tag?` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(lampMadeBy: .house, roomReceivesTag: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesBothFormsOfLabel_whenLibraryTypeOfPlaceReceivesAnotherFormThanTheFill(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Rooms"]!["Rooms.swift"]):2:1: error: SafeDI cannot generate the dependency tree of `Room`: its tree receives `tag` as `tag: LazilyInstantiated<Tag>?` on `Room` and `tag: Tag?` on `Pane`, and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Receive `tag` the same way in every type of the tree, or declare it on `Room` as the form that provides the others: `@Received let tag: LazilyInstantiated<Tag>`.
			\(fixtures["Rooms"]!["Rooms.swift"]):\(reversed ? 6 : 5):2: note: `Room` receives `tag: LazilyInstantiated<Tag>?` here.
			\(fixtures["App"]!["App.swift"]):8:2: note: `Pane` receives `tag: Tag?` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(lampMadeBy: .house, roomReceivesTag: true, paneReceivesLamp: false).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Frame`, a library type that `Pane` calls, receives two labels in another form than `Room`, or passes both to a `Bracket` that
	/// alone receives them, the first under a name of its own.
	@Test(arguments: [("candle", "lantern"), ("lantern", "candle")], [("Frame", false), ("Bracket", true)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFindingOfEachLabel_whenOneCallPassesTwoLabelsReceivedInAnotherForm(labels: (first: String, second: String), receiver: (name: String, renamesFirst: Bool)) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			if receiver.renamesFirst {
				"""
				\(fixtures["Rooms"]!["Rooms.swift"]):2:1: error: SafeDI cannot generate the dependency tree of `Room`: its tree receives `\(labels.first)` as `\(labels.first): LazilyInstantiated<Lamp>?` on `Room` and `\(labels.first): Lamp?` on `Frame`, and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Receive `\(labels.first)` the same way in every type of the tree, or declare it on `Room` as the form that provides the others: `@Received let \(labels.first): LazilyInstantiated<Lamp>`.
				\(fixtures["Rooms"]!["Rooms.swift"]):5:2: note: `Room` receives `\(labels.first): LazilyInstantiated<Lamp>?` here.
				\(fixtures["Frames"]!["Frames.swift"]):8:1: note: `Frame` receives `\(labels.first): Lamp?` here.
				\(fixtures["Rooms"]!["Rooms.swift"]):2:1: error: SafeDI cannot generate the dependency tree of `Room`: its tree receives `\(labels.second)` as `\(labels.second): LazilyInstantiated<Bulb>?` on `Room` and `\(labels.second): Bulb?` on `Frame`, and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Receive `\(labels.second)` the same way in every type of the tree, or declare it on `Room` as the form that provides the others: `@Received let \(labels.second): LazilyInstantiated<Bulb>`.
				\(fixtures["Rooms"]!["Rooms.swift"]):6:2: note: `Room` receives `\(labels.second): LazilyInstantiated<Bulb>?` here.
				\(fixtures["Frames"]!["Frames.swift"]):8:1: note: `Frame` receives `\(labels.second): Bulb?` here.
				"""
			} else {
				"""
				\(fixtures["Rooms"]!["Rooms.swift"]):2:1: error: SafeDI cannot generate the dependency tree of `Room`: its tree receives `\(labels.first)` as `\(labels.first): LazilyInstantiated<Lamp>?` on `Room` and `\(labels.first): Lamp?` on `Frame`, and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Receive `\(labels.first)` the same way in every type of the tree, or declare it on `Room` as the form that provides the others: `@Received let \(labels.first): LazilyInstantiated<Lamp>`.
				\(fixtures["Rooms"]!["Rooms.swift"]):5:2: note: `Room` receives `\(labels.first): LazilyInstantiated<Lamp>?` here.
				\(fixtures["Frames"]!["Frames.swift"]):5:2: note: `Frame` receives `\(labels.first): Lamp?` here.
				\(fixtures["Rooms"]!["Rooms.swift"]):2:1: error: SafeDI cannot generate the dependency tree of `Room`: its tree receives `\(labels.second)` as `\(labels.second): LazilyInstantiated<Bulb>?` on `Room` and `\(labels.second): Bulb?` on `Frame`, and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Receive `\(labels.second)` the same way in every type of the tree, or declare it on `Room` as the form that provides the others: `@Received let \(labels.second): LazilyInstantiated<Bulb>`.
				\(fixtures["Rooms"]!["Rooms.swift"]):6:2: note: `Room` receives `\(labels.second): LazilyInstantiated<Bulb>?` here.
				\(fixtures["Frames"]!["Frames.swift"]):6:2: note: `Frame` receives `\(labels.second): Bulb?` here.
				"""
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appWhoseFrameReceives(first: labels.first, second: labels.second, in: receiver.name, renamesFirst: receiver.renamesFirst).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Street` calls `Room` itself too, beside a `Lamp` and a `Bulb` of its own. The
	/// first look stops at one of the two in either order of the properties, and the run reports both.
	@Test(arguments: [false, true])
	mutating func generate_throwsFindingOfEveryValue_whenFillReadsSeveralHiddenValues(reversed: Bool) async {
		let modules = Self.app(lampMadeBy: .house, streetCallsRoom: true, streetMakesBulb: true).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			(reversed ? ["bulb: Bulb", "lamp: Lamp"] : ["lamp: Lamp", "bulb: Bulb"]).enumerated().map { index, value in
				"""
				\(fixtures["App"]!["App.swift"]):\(8 + index):2: error: `Pane` receives `\(value)`, which `Street` builds where it calls `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it `Street`’s values. Declare `@Received let \(value)` on `Room`, so SafeDI hands it to the builder, or move `Pane` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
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
		case bothBehindBuilders
		/// Nothing is wrong with the outer place’s own fill: only the inner place can’t be filled.
		case fillLeadsToPlaceInYard
		case fillLeadsToRequiredPlace
		case fillLeadsThroughAnotherFill
		/// The app, and not the library of the outer fill, declares the type that fills the inner place.
		case innermostFilledByApp
		case innermostFilledByAppAndRootHasLamp
		/// The same, and a `Sendable` builder of the outer fill makes the library type that leads to the inner place.
		case sendableBuilderMakesInnerStreet
		/// The same, and a `Sendable` builder of the innermost room makes the type that holds the inner place.
		case sendableBuilderMakesNestOfInnerRoom
		/// The same with an inner place that is required.
		case requiredInnermostFilledByApp
		case requiredInnermostFilledByAppAndRootHasLamp
		/// No type of the library or the app fills the inner place.
		case requiredInnermostFilledByNothing
		/// The type that fills the outer place holds the inner one itself, and no library type leads to it.
		case fillHoldsRequiredPlaceItself
		/// Both places stand behind builders, and the inner one is required.
		case requiredPlaceBehindBuilder
		/// The same, and only the app has a type for the inner place, which reads the `Lamp` it can't be handed.
		case requiredPlaceBehindBuilderFilledByApp
		/// The same, and that type reads nothing.
		case requiredPlaceBehindBuilderFilledSimplyByApp
		/// The same library type leads to the required place on two ways, one of them through a `Yard`.
		case requiredPlaceAlsoReachedInYard

		/// Those with a place that nothing can fill.
		static let allRefused = allCases.filter { $0 != .requiredPlaceBehindBuilderFilledSimplyByApp }

		/// The first module that is refused, which has a type for a place that nothing can fill.
		var refusedModule: String {
			switch self {
			case .bothBehindBuilders, .fillLeadsThroughAnotherFill, .fillLeadsToPlaceInYard, .fillLeadsToRequiredPlace, .requiredPlaceAlsoReachedInYard, .requiredPlaceBehindBuilder, .threeDeep, .tokenOnlyIfAvailable, .tokenOnlyIfAvailableAndRootHasLamp, .tokenRequired, .tokenRequiredAndRootHasLamp: "Towns"
			case .fillHoldsRequiredPlaceItself, .innermostFilledByApp, .innermostFilledByAppAndRootHasLamp, .requiredInnermostFilledByApp, .requiredInnermostFilledByAppAndRootHasLamp, .requiredInnermostFilledByNothing, .requiredPlaceBehindBuilderFilledByApp, .sendableBuilderMakesInnerStreet, .sendableBuilderMakesNestOfInnerRoom, .requiredPlaceBehindBuilderFilledSimplyByApp: "App"
			}
		}

		/// Whether each place, the outermost first, stands in the `Room` that `Yard` builds, and not in one that a builder makes
		/// further down.
		var standsInYard: [Bool] {
			switch self {
			case .tokenRequired, .tokenRequiredAndRootHasLamp, .tokenOnlyIfAvailable, .tokenOnlyIfAvailableAndRootHasLamp: [true, false]
			case .threeDeep: [true, true, false]
			case .bothBehindBuilders, .requiredPlaceBehindBuilder, .requiredPlaceBehindBuilderFilledByApp, .requiredPlaceBehindBuilderFilledSimplyByApp: [false, false]
			case .fillLeadsToPlaceInYard, .fillLeadsToRequiredPlace, .innermostFilledByApp, .innermostFilledByAppAndRootHasLamp, .sendableBuilderMakesInnerStreet, .sendableBuilderMakesNestOfInnerRoom, .requiredPlaceAlsoReachedInYard, .requiredInnermostFilledByApp, .requiredInnermostFilledByAppAndRootHasLamp, .requiredInnermostFilledByNothing, .fillHoldsRequiredPlaceItself: [false, true]
			case .fillLeadsThroughAnotherFill: [false, true, true]
			}
		}

		var rootHasLamp: Bool {
			switch self {
			case .tokenRequiredAndRootHasLamp, .tokenOnlyIfAvailableAndRootHasLamp, .innermostFilledByAppAndRootHasLamp, .requiredInnermostFilledByAppAndRootHasLamp: true
			case .tokenRequired, .tokenOnlyIfAvailable, .threeDeep, .bothBehindBuilders, .fillLeadsToPlaceInYard, .fillLeadsToRequiredPlace, .fillLeadsThroughAnotherFill, .innermostFilledByApp, .sendableBuilderMakesInnerStreet, .sendableBuilderMakesNestOfInnerRoom, .requiredPlaceBehindBuilder, .requiredPlaceBehindBuilderFilledByApp, .requiredPlaceBehindBuilderFilledSimplyByApp, .requiredPlaceAlsoReachedInYard, .requiredInnermostFilledByApp, .requiredInnermostFilledByNothing, .fillHoldsRequiredPlaceItself: false
			}
		}

		/// Whether only the library that leads to the innermost place makes a `Lamp`, so that no other place lacks one.
		var onlyInnermostLacksLamp: Bool {
			switch self {
			case .fillLeadsToPlaceInYard, .fillLeadsToRequiredPlace, .fillLeadsThroughAnotherFill, .innermostFilledByApp, .innermostFilledByAppAndRootHasLamp, .sendableBuilderMakesInnerStreet, .sendableBuilderMakesNestOfInnerRoom, .requiredPlaceBehindBuilder, .requiredPlaceBehindBuilderFilledByApp, .requiredPlaceBehindBuilderFilledSimplyByApp, .requiredPlaceAlsoReachedInYard, .requiredInnermostFilledByApp, .requiredInnermostFilledByAppAndRootHasLamp, .requiredInnermostFilledByNothing, .fillHoldsRequiredPlaceItself: true
			case .tokenRequired, .tokenRequiredAndRootHasLamp, .tokenOnlyIfAvailable, .tokenOnlyIfAvailableAndRootHasLamp, .threeDeep, .bothBehindBuilders: false
			}
		}

		var isInnermostRequired: Bool {
			switch self {
			case .fillLeadsToRequiredPlace, .requiredPlaceBehindBuilder, .requiredPlaceBehindBuilderFilledByApp, .requiredPlaceBehindBuilderFilledSimplyByApp, .requiredPlaceAlsoReachedInYard, .requiredInnermostFilledByApp, .requiredInnermostFilledByAppAndRootHasLamp, .requiredInnermostFilledByNothing, .fillHoldsRequiredPlaceItself: true
			case .tokenRequired, .tokenRequiredAndRootHasLamp, .tokenOnlyIfAvailable, .tokenOnlyIfAvailableAndRootHasLamp, .threeDeep, .bothBehindBuilders, .fillLeadsToPlaceInYard, .fillLeadsThroughAnotherFill, .innermostFilledByApp, .innermostFilledByAppAndRootHasLamp, .sendableBuilderMakesInnerStreet, .sendableBuilderMakesNestOfInnerRoom: false
			}
		}

		var isInnermostFilledByApp: Bool {
			switch self {
			case .innermostFilledByApp, .innermostFilledByAppAndRootHasLamp, .sendableBuilderMakesInnerStreet, .sendableBuilderMakesNestOfInnerRoom, .requiredInnermostFilledByApp, .requiredInnermostFilledByAppAndRootHasLamp, .requiredPlaceBehindBuilderFilledByApp, .requiredPlaceBehindBuilderFilledSimplyByApp: true
			case .tokenRequired, .tokenRequiredAndRootHasLamp, .tokenOnlyIfAvailable, .tokenOnlyIfAvailableAndRootHasLamp, .threeDeep, .bothBehindBuilders, .fillLeadsToPlaceInYard, .fillLeadsToRequiredPlace, .fillLeadsThroughAnotherFill, .requiredPlaceBehindBuilder, .requiredPlaceAlsoReachedInYard, .requiredInnermostFilledByNothing, .fillHoldsRequiredPlaceItself: false
			}
		}

		var isInnermostFilledByNothing: Bool {
			self == .requiredInnermostFilledByNothing || self == .fillHoldsRequiredPlaceItself
		}

		var isTokenRequired: Bool {
			switch self {
			case .tokenRequired, .tokenRequiredAndRootHasLamp, .threeDeep, .bothBehindBuilders, .fillLeadsToPlaceInYard, .fillLeadsToRequiredPlace, .fillLeadsThroughAnotherFill, .innermostFilledByApp, .innermostFilledByAppAndRootHasLamp, .sendableBuilderMakesInnerStreet, .sendableBuilderMakesNestOfInnerRoom, .requiredPlaceBehindBuilder, .requiredPlaceBehindBuilderFilledByApp, .requiredPlaceBehindBuilderFilledSimplyByApp, .requiredPlaceAlsoReachedInYard, .requiredInnermostFilledByApp, .requiredInnermostFilledByAppAndRootHasLamp, .requiredInnermostFilledByNothing, .fillHoldsRequiredPlaceItself: true
			case .tokenOnlyIfAvailable, .tokenOnlyIfAvailableAndRootHasLamp: false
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

	/// `Town` fills the place of `Room1` with `Pane1`, which leads to a place for a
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

	/// `standsInYard` says it of each place in place of `places`, and `townLeadsToInnermost` lets the
	/// `Town` build the library type that leads to the innermost place beside the one that leads to the outermost, which
	/// `isOutermostRequired` makes a required place.
	private static func app(_ places: NestedPlaces, standsInYard: [Bool]? = nil, townLeadsToInnermost: Bool = false, isOutermostRequired: Bool = false) -> LibraryOwnTreeApp {
		let standsInYard = standsInYard ?? places.standsInYard
		let imports = "import Houses\nimport Plans\nimport Rooms\nimport Streets"
		let token = places.isTokenRequired ? "@Received public let token: Token" : "@Received(onlyIfAvailable: true) public let token: Token?"
		var (plans, houses, rooms, streets, panes) = ([type("Lamp", []), type("Token", [])], ["import Plans"], ["import Plans"], ["import Houses\nimport Plans\nimport Rooms"], [String]())
		for (index, isInYard) in standsInYard.enumerated() {
			let number = index + 1
			let isInnermost = number == standsInYard.count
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
			let isAlsoReachedByFill = isInnermost && places == .requiredPlaceAlsoReachedInYard
			var libraryTypesOfStreet = [String]()
			if isInYard {
				// An ordinary type of the library leads to the place.
				streets.append(type("Yard\(number)", lamp + ["@Instantiated public let room: Room\(number)"]))
				libraryTypesOfStreet.append("@Instantiated public let yard: Yard\(number)")
			}
			if !isInYard || isAlsoReachedByFill {
				// A library type that fills the place of another one leads to it.
				plans.append(type("Block\(number)", isLibraryType: true, ["@Instantiated(fulfilledByType: \"House\(number)\") public let houseBuilder: ErasedInstantiator<(), any Home\(number)>"]))
				houses.append(type("House\(number)", isLibraryType: true, conformances: ", Home\(number)", fulfilling: "Home\(number)", lamp + ["@Instantiated public let den: any Den\(number)"]))
				libraryTypesOfStreet.append("@Instantiated public let block: Block\(number)")
			}
			streets.append(type("Street\(number)", isLibraryType: true, libraryTypesOfStreet))
			panes.append(type("Pane\(number)", conformances: ", Window\(number)", fulfilling: "Window\(number)", isInnermost ? (places == .requiredPlaceBehindBuilderFilledSimplyByApp ? [] : ["@Received public let lamp: Lamp"]) : [token, places == .sendableBuilderMakesInnerStreet ? "@Instantiated public let street\(number + 1)Builder: SendableInstantiator<Street\(number + 1)>" : (places == .fillHoldsRequiredPlaceItself ? "@Instantiated public let ownWindow: any Window\(number + 1)" : "@Instantiated public let street\(number + 1): Street\(number + 1)")]))
		}
		let innermost = standsInYard.count
		let town = type("Town", isLibraryType: true, ["@Instantiated public let street1: Street1"] + (townLeadsToInnermost ? ["@Instantiated public let street\(innermost): Street\(innermost)"] : []))
		let root = type("Root", isRoot: true, ["@Instantiated public let token: Token"] + (places.rootHasLamp ? ["@Instantiated public let lamp: Lamp"] : []) + ["@Instantiated public let town: Town"])
		let innermostPane = places.isInnermostFilledByApp || places.isInnermostFilledByNothing ? [panes.removeLast()] : []
		let panesOfApp = places.isInnermostFilledByApp ? innermostPane : []
		let modules = [("Plans", plans), ("Houses", houses), ("Rooms", rooms), ("Streets", streets), ("Towns", [imports] + panes + [town]), ("App", [imports, "import Towns"] + panesOfApp + [root])]
		let text = modules.flatMap { name, declarations in ["// module: \(name) package: Town"] + declarations }.joined(separator: "\n")
		return LibraryOwnTreeApp(name: "places-inside-fills-\(places.rawValue)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// `Street` fills the place of the library type `Block`, whose `Room` holds `windows` places. A `Pane` of the library `Town` fills each, and holds a required place that nothing fills.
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
