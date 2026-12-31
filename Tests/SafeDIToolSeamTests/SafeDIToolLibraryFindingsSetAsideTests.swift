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
@testable import SafeDIToolTestSupport

/// A library’s loop hides a lamp that it makes from the app’s `VentFill`, and a step of the generator has a reason to leave that out:
/// another lamp is declared nearer on one way, or a level hands this one on. Where some way has neither, `VentFill` would silently get
/// the lamp of an earlier round or none, so `generate` asks of the settled levels whether such a way is left.
struct SafeDIToolLibraryFindingsSetAsideTests: ~Copyable {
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

	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBeforeReenteringCall_whenOneWayBackToTheRoomLacksItsLamp(reversed: Bool) async {
		let modules = Loop.callBuildsTheRoomAgain.app().modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `VentFill` receives `lamp: Lamp?`, which `CapFill` declares between the builder for `Den`’s `cap: ErasedInstantiator<(), any Cap>` (`cap` of `capFill_CapBuilder`) and the call by which `CapFill` instantiates `Room` again (`room`), but that call passes the builder on as module `Mid` fills it, which cannot hand it `CapFill`’s values. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Room`, so SafeDI hands it to the builder, or move the type that fulfills `Hat`, and the types it instantiates, to module `Kit` or a module that `Kit` lists among its SafeDI dependencies.
			\(fixtures["Mid"]!["Mid.swift"]):\(reversed ? 7 : 6):2: note: `CapFill` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationAbovePassingUpCall_whenOneWayToThatCallLacksItsLamp(reversed: Bool) async {
		let modules = Loop.callPassesThePlaceUp.app().modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):8:2: error: `VentFill` receives `lamp: Lamp`, which `CapFill` builds above `House`’s call of `Shelf`, but `House` passes the builder for `Shelf`’s `vent: ErasedInstantiator<(), any Vent>` (`vent` of `ventFill_VentBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Shelf`, so SafeDI hands it to the builder, or move `VentFill` to module `Hall` or a module that `Hall` lists among its SafeDI dependencies, so `House` fills the builder itself.
			\(fixtures["Mid"]!["Mid.swift"]):\(reversed ? 5 : 6):2: note: `CapFill` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationOutsideSendableFunction_whenAnotherWayDeclaresTheLampInside(reversed: Bool) async {
		let modules = Loop.placeIsSendableBuilder.app().modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `VentFill` receives `lamp: Lamp`, which `Den` declares outside the `@Sendable` function that builds `vent: SendableErasedInstantiator<(), any Vent>`, and SafeDI hands the builder for `HatFill`’s `vent: SendableErasedInstantiator<(), any Vent>` (`vent` of `ventFill_VentSendableBuilder`) only what that function binds. Move `VentFill` to module `Mid` or a module that `Mid` lists among its SafeDI dependencies.
			\(fixtures["Kit"]!["Kit.swift"]):\(reversed ? 21 : 22):2: note: `Den` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsFieldOfReenteringPlace_whenNoLevelTakesTheLampThatThePlaceCarries(reversed: Bool) async {
		let modules = Loop.placeCarriesTheLamp.app().modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):8:2: error: `VentFill` receives `lamp: Lamp?`, which the builder for `CapFill`’s `hat: ErasedInstantiator<(), any Hat>` (`hat` of `hatFill_HatSendableBuilder`) carries from `CapFill`, and that builder’s fill instantiates `Room` again (`room`). Inline, `VentFill` would read `CapFill`’s `lamp` inside that `Room`, but the call passes the builder on as module `Hall` fills it, whose scope there does not carry `lamp`, so `VentFill` would get `nil` or another value. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Room`, so SafeDI hands it to the builder, or move the type that fulfills `Shade`, and the types it instantiates, to module `Mid` or a module that `Mid` lists among its SafeDI dependencies.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBeforeReenteringCall_whenThatCallHandsNoLevelToSendableFunction(reversed: Bool) async {
		let modules = Loop.shelfHasNoSendableLevel.app().modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `VentFill` receives `lamp: Lamp?`, which `CapFill` declares between the builder for `Room`’s `cap: ErasedInstantiator<(), any Cap>` (`cap` of `capFill_CapBuilder`) and the call by which `Shelf` instantiates `Room` again (`room`), but that call passes the builder on as module `Mid` fills it, which cannot hand it `CapFill`’s values. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Room`, so SafeDI hands it to the builder, or move the type that fulfills `Hat`, and the types it instantiates, to module `Kit` or a module that `Kit` lists among its SafeDI dependencies.
			\(fixtures["Mid"]!["Mid.swift"]):\(reversed ? 11 : 12):2: note: `CapFill` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The apps whose every way hands the lamp on, and those of the errors above once they follow the advice.
	@Test(arguments: Loop.allCases.filter { !$0.isRefused }.map { ($0, false) } + Loop.allCases.filter(\.isRefused).map { ($0, true) }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenEveryWayHandsItOn(form: (loop: Loop, followsAdvice: Bool), reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let app = form.loop.app(followsAdvice: form.followsAdvice)
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	// MARK: Growth

	/// Each `CapFill` makes a lamp and leads back to the `Room`. The levels of `capFillHasPlainLevel` hold a step for each pair of them, as
	/// the code written for them does, and those of `callBuildsTheRoomAgain` one for each `CapFill`.
	@Test(arguments: [(Loop.callBuildsTheRoomAgain, 2), (.capFillHasPlainLevel, 4)])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_asksOfFindingsInProportionToTheStepsOfTheLevels_whenManyTypesLeadBack(loop: Loop, growthOfStepsWhenTypesDouble: Int) async {
		var steps = [Int]()
		for capCount in [4, 8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = loop.app(capCount: capCount).modules(reversed: false)
			_ = await GenerationWork.$observer.withValue(work.observer) {
				try? await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .askingFindingsSetAside ? $0 + $1.elementCount : $0 })
		}
		#expect(steps[0] > 0)
		#expect((steps[3] - steps[2]) * 10 <= (steps[2] - steps[1]) * growthOfStepsWhenTypesDouble * 11, "\(steps)")
	}

	enum Loop: CaseIterable {
		/// `CapFill` makes a lamp and calls `Room` again, whose `HatFill` leads back without a level that knows the lamp.
		case callBuildsTheRoomAgain
		/// `House` passes the place of `Shelf` up, and stands beneath the `CapFill` that makes a lamp.
		case callPassesThePlaceUp
		/// The place is a `Sendable` builder, so it is handed only what is made inside its function.
		case placeIsSendableBuilder
		/// `CapFill` hands its lamp to the fill of its own place, a library type that opens `Room` again.
		case placeCarriesTheLamp
		/// `Shelf` calls `Room` again with a plain level alone, and `Room` builds the place in a `Sendable` builder’s function too.
		case shelfHasNoSendableLevel
		/// As `placeCarriesTheLamp`, but the fill is no library type, so `House` has a level for it that is handed the lamp.
		case fillOfThePlaceHasLevel
		/// `CapFill` has a level, which hands its lamp on though no field of the place names it.
		case capFillHasPlainLevel
		/// As `capFillHasPlainLevel`, with the place of `HatFill` before `CapFill`’s.
		case hatIsBuilder
		/// The `Sendable` level of `CapFill` leads only back into the loop.
		case capFillIsBehindSendableLazyValue
		/// `CapFill` and what leads on from it are library types, each of which hands the lamp to what fills its place.
		case libraryTypesHandTheLampOn

		var isRefused: Bool {
			switch self {
			case .callBuildsTheRoomAgain, .callPassesThePlaceUp, .placeIsSendableBuilder, .placeCarriesTheLamp, .shelfHasNoSendableLevel: true
			case .fillOfThePlaceHasLevel, .capFillHasPlainLevel, .hatIsBuilder, .capFillIsBehindSendableLazyValue, .libraryTypesHandTheLampOn: false
			}
		}

		/// - Parameter capCount: How many types like `CapFill` the first two loops that hand no field on have, each with a lamp.
		func app(followsAdvice: Bool = false, capCount: Int = 1) -> LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: "\(self)", text: text(followsAdvice: followsAdvice, capCount: capCount), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
		}

		private func text(followsAdvice: Bool, capCount: Int) -> String {
			let caps = (0..<capCount).map { $0 == 0 ? "" : "\($0)" }
			func capBuilder(_ cap: String) -> String {
				#"@Instantiated(fulfilledByType: "CapFill\#(cap)") let cap\#(cap): ErasedInstantiator<(), any Cap\#(cap)>"#
			}
			let optionalLamp = "@Received(onlyIfAvailable: true) let lamp: Lamp?"
			switch self {
			case .callBuildsTheRoomAgain:
				return """
				// module: Kit package: shop
				public protocol Hat: AnyObject, Sendable {}
				\(caps.map { "public protocol Cap\($0): AnyObject, Sendable {}" }.joined(separator: "\n"))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Lamp", []))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Room", isLibraryType: true, ["@Instantiated let hat: any Hat"] + (followsAdvice ? [optionalLamp] : [])))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Den", isLibraryType: true, caps.map(capBuilder) + ["@Instantiated let room: Room"]))
				// module: Mid package: shop
				import Kit
				public protocol Vent: AnyObject, Sendable {}
				\(caps.map { SafeDIToolLibraryLoopInsideLoopTests.Loops.type("CapFill\($0)", conformance: "Cap\($0)", fulfilling: "(any Cap\($0))", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Room"]) }.joined(separator: "\n"))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("HatFill", conformance: "Hat", fulfilling: "(any Hat)", ["@Instantiated let vent: any Vent", "@Instantiated let room: SendableInstantiator<Room>"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("House", isLibraryType: true, ["@Instantiated let den: Den"]))
				// module: App package: shop
				import Kit
				import Mid
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("VentFill", conformance: "Vent", fulfilling: "(any Vent)", [optionalLamp]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Root", isRoot: true, ["@Instantiated let house: House"]))
				"""
			case .callPassesThePlaceUp:
				return """
				// module: Kit package: shop
				public protocol Entry: AnyObject, Sendable {}
				public protocol Cap: AnyObject, Sendable {}
				public protocol Hat: AnyObject, Sendable {}
				public protocol Shade: AnyObject, Sendable {}
				public protocol Vent: AnyObject, Sendable {}
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Lamp", []))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Den", isLibraryType: true, [#"@Instantiated(fulfilledByType: "Room") let room: ErasedInstantiator<(), any Entry>"#]))
				// module: Attic package: shop
				import Kit
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("HatFill", isLibraryType: true, conformance: "Hat", fulfilling: "(any Hat)", [#"@Instantiated(fulfilledByType: "Room") let room: ErasedInstantiator<(), any Entry>"#]))
				// module: Mid package: shop
				import Kit
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("CapFill", conformance: "Cap", fulfilling: "(any Cap)", [#"@Instantiated(fulfilledByType: "HatFill") let hat: ErasedInstantiator<(), any Hat>"#, "@Instantiated let lamp: Lamp"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Room", isLibraryType: true, conformance: "Entry", fulfilling: "(any Entry)", [#"@Instantiated(fulfilledByType: "CapFill") let cap: ErasedInstantiator<(), any Cap>"#, "@Instantiated(onlyIfAvailable: true) let shade: (any Shade)?", followsAdvice ? "@Received let lamp: Lamp" : optionalLamp]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Shelf", isLibraryType: true, [#"@Instantiated(fulfilledByType: "VentFill") let vent: ErasedInstantiator<(), any Vent>"#] + (followsAdvice ? ["@Received let lamp: Lamp"] : [])))
				// module: Hall package: shop
				import Kit
				import Attic
				import Mid
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("ShadeFill", conformance: "Shade", fulfilling: "(any Shade)", ["@Instantiated let shelf: Shelf"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("House", isLibraryType: true, ["@Instantiated let den: Den"]))
				// module: App package: shop
				import Kit
				import Attic
				import Mid
				import Hall
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("VentFill", conformance: "Vent", fulfilling: "(any Vent)", ["@Received let lamp: Lamp"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Root", isRoot: true, ["@Instantiated let lamp: Lamp", "@Instantiated let house: House"]))
				"""
			case .placeIsSendableBuilder:
				let ventFill = SafeDIToolLibraryLoopInsideLoopTests.Loops.type("VentFill", conformance: "Vent", fulfilling: "(any Vent)", ["@Received let lamp: Lamp"])
				return """
				// module: Kit package: shop
				public protocol Hat: AnyObject, Sendable {}
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Lamp", []))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Room", isLibraryType: true, ["@Instantiated let hat: any Hat", "@Received let lamp: Lamp"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Shelf", ["@Instantiated let room: Room"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Den", isLibraryType: true, ["@Instantiated let shelf: Shelf", "@Instantiated let lamp: Lamp"]))
				// module: Mid package: shop
				import Kit
				public protocol Vent: AnyObject, Sendable {}
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("HatFill", conformance: "Hat", fulfilling: "(any Hat)", ["@Instantiated let den: Instantiator<Den>", #"@Instantiated(fulfilledByType: "VentFill") let vent: SendableErasedInstantiator<(), any Vent>"#]))
				\(followsAdvice ? ventFill : "")
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("House", isLibraryType: true, ["@Instantiated let shelf: Shelf"]))
				// module: App package: shop
				import Kit
				import Mid
				\(followsAdvice ? "" : ventFill)
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Root", isRoot: true, ["@Instantiated let lamp: Lamp", "@Instantiated let house: House"]))
				"""
			case .placeCarriesTheLamp, .fillOfThePlaceHasLevel:
				return """
				// module: Kit package: shop
				public protocol Entry: AnyObject, Sendable {}
				public protocol Cap: AnyObject, Sendable {}
				public protocol Hat: AnyObject, Sendable {}
				public protocol Shade: AnyObject, Sendable {}
				public protocol Vent: AnyObject, Sendable {}
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Lamp", []))
				// module: Attic package: shop
				import Kit
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("HatFill", isLibraryType: self == .placeCarriesTheLamp, conformance: "Hat", fulfilling: "(any Hat)", [#"@Instantiated(fulfilledByType: "Room") let room: ErasedInstantiator<(), any Entry>"#]))
				// module: Mid package: shop
				import Kit
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("CapFill", conformance: "Cap", fulfilling: "(any Cap)", [#"@Instantiated(fulfilledByType: "HatFill") let hat: ErasedInstantiator<(), any Hat>"#, "@Instantiated let lamp: Lamp"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Room", isLibraryType: true, conformance: "Entry", fulfilling: "(any Entry)", [#"@Instantiated(fulfilledByType: "CapFill") let cap: SendableErasedInstantiator<(), any Cap>"#, "@Instantiated let shade: any Shade"] + (followsAdvice ? [optionalLamp] : [])))
				// module: Hall package: shop
				import Kit
				import Attic
				import Mid
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("ShadeFill", conformance: "Shade", fulfilling: "(any Shade)", ["@Instantiated(onlyIfAvailable: true) let vent: (any Vent)?"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Den", [#"@Instantiated(fulfilledByType: "Room") let room: ErasedInstantiator<(), any Entry>"#]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("House", isLibraryType: true, ["@Instantiated let den: Den"]))
				// module: App package: shop
				import Kit
				import Attic
				import Mid
				import Hall
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("VentFill", conformance: "Vent", fulfilling: "(any Vent)", [optionalLamp]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Root", isRoot: true, ["@Instantiated let house: House"]))
				"""
			case .shelfHasNoSendableLevel:
				return """
				// module: Kit package: shop
				public protocol Hat: AnyObject, Sendable {}
				public protocol Cap: AnyObject, Sendable {}
				public protocol Vent: AnyObject, Sendable {}
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Lamp", []))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Room", isLibraryType: true, ["@Instantiated let next: SendableInstantiator<Room>", "@Instantiated(onlyIfAvailable: true) let hat: (any Hat)?", #"@Instantiated(fulfilledByType: "CapFill") let cap: ErasedInstantiator<(), any Cap>"#] + (followsAdvice ? [optionalLamp] : [])))
				// module: Mid package: shop
				import Kit
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Shelf", ["@Instantiated let room: Room"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("CapFill", conformance: "Cap", fulfilling: "(any Cap)", ["@Instantiated let lamp: Lamp", "@Instantiated let shelf: Instantiator<Shelf>"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("HatFill", conformance: "Hat", fulfilling: "(any Hat)", ["@Instantiated(onlyIfAvailable: true) let vent: (any Vent)?"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Den", ["@Instantiated let room: Instantiator<Room>"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("House", isLibraryType: true, ["@Instantiated let den: Den"]))
				// module: App package: shop
				import Kit
				import Mid
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("VentFill", conformance: "Vent", fulfilling: "(any Vent)", [optionalLamp]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Root", isRoot: true, ["@Instantiated let house: House"]))
				"""
			case .capFillHasPlainLevel:
				return """
				// module: Kit package: shop
				public protocol Vent: AnyObject, Sendable {}
				public protocol Hat: AnyObject, Sendable {}
				\(caps.map { "public protocol Cap\($0): AnyObject, Sendable {}" }.joined(separator: "\n"))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Lamp", []))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Room", isLibraryType: true, ["@Instantiated let hat: any Hat"] + caps.map(capBuilder)))
				// module: Mid package: shop
				import Kit
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("HatFill", conformance: "Hat", fulfilling: "(any Hat)", ["@Instantiated(onlyIfAvailable: true) let vent: (any Vent)?"]))
				\(caps.map { SafeDIToolLibraryLoopInsideLoopTests.Loops.type("CapFill\($0)", conformance: "Cap\($0)", fulfilling: "(any Cap\($0))", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Instantiator<Room>"]) }.joined(separator: "\n"))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Den", ["@Instantiated let room: Room"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("House", isLibraryType: true, ["@Instantiated let den: Den"]))
				// module: App package: shop
				import Kit
				import Mid
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("VentFill", conformance: "Vent", fulfilling: "(any Vent)", [optionalLamp]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Root", isRoot: true, ["@Instantiated let house: House"]))
				"""
			case .hatIsBuilder:
				return """
				// module: Kit package: shop
				public protocol Vent: AnyObject, Sendable {}
				public protocol Cap: AnyObject, Sendable {}
				public protocol Hat: AnyObject, Sendable {}
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Lamp", []))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Room", isLibraryType: true, [#"@Instantiated(fulfilledByType: "HatFill") let hat: ErasedInstantiator<(), any Hat>"#, #"@Instantiated(fulfilledByType: "CapFill") let cap: ErasedInstantiator<(), any Cap>"#]))
				// module: Mid package: shop
				import Kit
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("CapFill", conformance: "Cap", fulfilling: "(any Cap)", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let lamp: Lamp"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("HatFill", conformance: "Hat", fulfilling: "(any Hat)", ["@Instantiated(onlyIfAvailable: true) let vent: (any Vent)?"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Den", ["@Instantiated let room: Room"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("House", isLibraryType: true, ["@Instantiated let den: Den"]))
				// module: App package: shop
				import Kit
				import Mid
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("VentFill", conformance: "Vent", fulfilling: "(any Vent)", [optionalLamp]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Root", isRoot: true, ["@Instantiated let house: House"]))
				"""
			case .capFillIsBehindSendableLazyValue:
				return """
				// module: Kit package: shop
				public protocol Hat: AnyObject, Sendable {}
				public protocol Vent: AnyObject, Sendable {}
				public protocol Cap: AnyObject, Sendable {}
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Lamp", []))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Room", isLibraryType: true, ["@Instantiated let cap: SendableLazilyInstantiated<any Cap>", "@Instantiated let shelf: SendableLazilyInstantiated<Shelf>"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Shelf", ["@Instantiated let hat: any Hat"]))
				// module: Mid package: shop
				import Kit
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("CapFill", conformance: "Cap", fulfilling: "(any Cap)", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let lamp: Lamp"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("HatFill", conformance: "Hat", fulfilling: "(any Hat)", ["@Instantiated let den: Den"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Den", ["@Instantiated let vent: any Vent"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("House", isLibraryType: true, ["@Instantiated let room: Room"]))
				// module: App package: shop
				import Kit
				import Mid
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("VentFill", conformance: "Vent", fulfilling: "(any Vent)", [optionalLamp]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Root", isRoot: true, ["@Instantiated let house: House"]))
				"""
			case .libraryTypesHandTheLampOn:
				return """
				// module: Kit package: shop
				public protocol Entry: AnyObject, Sendable {}
				public protocol Cap: AnyObject, Sendable {}
				public protocol Hat: AnyObject, Sendable {}
				public protocol Shade: AnyObject, Sendable {}
				public protocol Vent: AnyObject, Sendable {}
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Lamp", []))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Den", isLibraryType: true, [#"@Instantiated(fulfilledByType: "Room") let room: ErasedInstantiator<(), any Entry>"#]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Door", isLibraryType: true, [#"@Instantiated(fulfilledByType: "CapFill") let cap: SendableErasedInstantiator<(), any Cap>"#]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Shelf", isLibraryType: true, [#"@Instantiated(fulfilledByType: "VentFill") let vent: ErasedInstantiator<(), any Vent>"#]))
				// module: Attic package: shop
				import Kit
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("CapFill", isLibraryType: true, conformance: "Cap", fulfilling: "(any Cap)", ["@Instantiated let lamp: Lamp", #"@Instantiated(fulfilledByType: "ShadeFill") let shade: ErasedInstantiator<(), any Shade>"#]))
				// module: Cellar package: shop
				import Kit
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("ShadeFill", isLibraryType: true, conformance: "Shade", fulfilling: "(any Shade)", [#"@Instantiated(fulfilledByType: "Room") let room: ErasedInstantiator<(), any Entry>"#]))
				// module: Mid package: shop
				import Kit
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Room", isLibraryType: true, conformance: "Entry", fulfilling: "(any Entry)", [optionalLamp, "@Instantiated(onlyIfAvailable: true) let hat: (any Hat)?", #"@Instantiated(fulfilledByType: "CapFill") let cap: ErasedInstantiator<(), any Cap>"#]))
				// module: Hall package: shop
				import Kit
				import Attic
				import Cellar
				import Mid
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("HatFill", conformance: "Hat", fulfilling: "(any Hat)", ["@Instantiated let door: Door", "@Instantiated let shelf: Shelf"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("House", isLibraryType: true, ["@Instantiated let den: Den"]))
				// module: App package: shop
				import Kit
				import Attic
				import Cellar
				import Mid
				import Hall
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("VentFill", conformance: "Vent", fulfilling: "(any Vent)", ["@Received let lamp: Lamp"]))
				\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Root", isRoot: true, ["@Instantiated let house: House", "@Instantiated let lamp: Lamp"]))
				"""
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
