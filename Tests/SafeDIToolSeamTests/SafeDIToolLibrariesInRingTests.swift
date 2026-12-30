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

/// `House` opens `C1`, which opens `C2`, and so on until the last one opens `C1` again, each through an `ErasedInstantiator`.
/// Every one of them is a library type of a module of its own that sees none of the others: `Top`, which builds `House`, is the
/// first that sees them all. So `Top` alone can lead from one round of the ring to the next, through what each module’s
/// builder returns. It handed on the builder itself where the level that the builder makes was needed, which didn’t compile.
/// The app’s module lists every module beneath it, as one that declares a root has to.
struct SafeDIToolLibrariesInRingTests: ~Copyable {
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

	@Test(arguments: [2, 3], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceOutInEveryRound_whenAppFillsNoPlaceOfRing(moduleCount: Int, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Ring(moduleCount: moduleCount, lampModule: 1, isFilled: false), reversed: reversed)
	}

	@Test(arguments: [2, 3], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceOutInEveryRound_whenAppFillsNoPlaceOfRingEnteredInModuleBeneathIt(moduleCount: Int, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Ring(moduleCount: moduleCount, lampModule: 1, isFilled: false, isEntryBeneath: true), reversed: reversed)
	}

	@Test(arguments: [2, 3], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsRound_whenModuleOfThePlaceMakesIt(moduleCount: Int, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Ring(moduleCount: moduleCount, lampModule: 1), reversed: reversed)
	}

	@Test(arguments: [2, 3], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsRound_whenModuleOfRequiredPlaceMakesIt(moduleCount: Int, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Ring(moduleCount: moduleCount, lampModule: 1, isRequired: true), reversed: reversed)
	}

	@Test(arguments: [(3, [1]), (2, [1, 2]), (3, [1, 2, 3])], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsRound_whenBuildersOfRingForwardValues(ring: (moduleCount: Int, forwardingModules: [Int]), reversed: Bool) async throws {
		// The level of a later round is what the builder of the round before returns for the value it is called with.
		try await expectSameValuesAsOneModule(Ring(moduleCount: ring.moduleCount, lampModule: 1, forwardingModules: ring.forwardingModules), reversed: reversed)
	}

	/// One module hands `Window` the `Lamp` from the second round on. The place’s builder, which `Top` passes up, takes none, and
	/// SafeDI 2.4.6 refuses the app alike.
	@Test(arguments: [(2, true, "Erased"), (2, false, "Erased"), (2, true, "Lazily"), (2, false, "Lazily"), (2, false, "SendableErased"), (3, true, "Erased"), (3, false, "Erased")], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueBuiltAbovePassedUpPlace_whenLastModuleOfRingMakesIt(ring: (moduleCount: Int, isRequired: Bool, firstBuilder: String), reversed: Bool) async {
		let count = ring.moduleCount
		let modules = Ring(moduleCount: count, lampModule: count, isRequired: ring.isRequired, firstBuilder: ring.firstBuilder).app.modules(reversed: reversed)
		let type = ring.isRequired ? "any V" : "(any V)?"
		let builder = ring.isRequired ? "vBuilder" : "vOptionalBuilder"
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let lamp: Lamp?", in: "App", of: modules)):2: error: `Window` receives `lamp: Lamp?`, which `C\(count)` builds above `Street`’s call of `C1`, but `Street` passes the builder for `C1`’s `value: \(type)` (`value` of `\(builder)`) on from its own caller, which cannot hand it that value. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `C1`, so SafeDI hands it to the builder, or move `Window` to module `Top` or a module that `Top` lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["M\(count)"]!.compilerPath(of: "M\(count).swift")):\(Self.line(of: "public let lamp: Lamp", in: "M\(count)", of: modules)):2: note: `C\(count)` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [2, 3], [false, true])
	mutating func generate_throwsValueBuiltAbovePassedUpPlace_whenLastModuleOfRingEnteredInModuleBeneathItMakesIt(moduleCount: Int, reversed: Bool) async {
		await assertRefusesLampOfLastModule(moduleCount: moduleCount, isEntryBeneath: true, reversed: reversed)
	}

	@Test(arguments: [(2, false), (2, true), (3, true)], [false, true])
	mutating func generate_throwsValueBuiltAbovePassedUpPlace_whenFillReadsValueThatLastScreenOfRingIsForwarded(ring: (moduleCount: Int, isEntryBeneath: Bool), reversed: Bool) async {
		// One module hands `Window` the value from the second round on, as it does a value that the last screen makes.
		let app = Ring(moduleCount: ring.moduleCount, lampModule: 1, isEntryBeneath: ring.isEntryBeneath, forwardingModules: [ring.moduleCount], forwardedValueRead: ring.moduleCount).app
		await assertRefuses("id\(ring.moduleCount): Int", ofLastOf: ring.moduleCount, modules: app.modules(reversed: reversed), reversed: reversed)
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsValueBuiltAbovePassedUpPlace_whenFillReadsValueThatSecondScreenOfOneModuleIsForwarded(reversed: Bool) async {
		// `C2` isn’t the type that `M3` opens again. A `Sendable` builder’s function leaves the value out of what its own place is handed.
		let app = Ring(moduleCount: 3, lampModule: 1, isRequired: true, isEntryBeneath: true, forwardingModules: [2], forwardedValueRead: 2, isSecondTypeInFirstModule: true, isSendable: true).app
		await assertRefuses("id2: Int", of: 2, declaredAt: ("M1", reversed ? 16 : 17), place: ("any V", "vBuilder"), modules: app.modules(reversed: reversed), windowLine: 8)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheForwardedValueOfItsRound_whenScreenOfThePlaceReceivesIt(reversed: Bool) async throws {
		// What the error above says to declare.
		try await expectSameValuesAsOneModule(Ring(moduleCount: 2, lampModule: 1, isEntryBeneath: true, forwardingModules: [2], forwardedValueRead: 2, isForwardedValueReceived: true), reversed: reversed)
	}

	/// `C1` opens `C2` in a `@Sendable` function, which opens `C1` again and can hand it no builder but a `@Sendable` one. `House`
	/// leads to the first `C1` through a plain builder, so the error names that one too.
	@Test(arguments: [2, 3], [false, true])
	mutating func generate_throwsErrorNamingBuilderThatOpensRing_whenRingEnteredInModuleBeneathItHasSendableBuilder(moduleCount: Int, reversed: Bool) async {
		let modules = Ring(moduleCount: moduleCount, lampModule: moduleCount, isEntryBeneath: true, firstBuilder: "SendableErased").app.modules(reversed: reversed)
		await assertRefuses("lamp: Lamp", ofLastOf: moduleCount, modules: modules, reversed: reversed, builderToChange: " and `p1Builder` on `House` as `SendableErasedInstantiator<(), any P1>`")
	}

	@Test(arguments: [2, 3], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsRound_whenScreenOfThePlaceReceivesItAndBuilderThatOpensRingIsSendable(moduleCount: Int, reversed: Bool) async throws {
		// What the error above says to declare.
		try await expectSameValuesAsOneModule(Ring(moduleCount: moduleCount, lampModule: moduleCount, isEntryBeneath: true, entryBuilder: "SendableErased", firstBuilder: "SendableErased", isLampReceived: true), reversed: reversed)
	}

	/// Where `House` is no library type, `Street` builds its tree and hands the place’s builder on as it is.
	@Test(arguments: [2, 3], [false, true])
	mutating func generate_throwsErrorThatNamesNoBuilderToChange_whenTypeThatOpensRingInModuleBeneathItIsNoLibraryType(moduleCount: Int, reversed: Bool) async {
		let modules = Ring(moduleCount: moduleCount, lampModule: moduleCount, isEntryBeneath: true, isEntryALibraryType: false, firstBuilder: "SendableErased").app.modules(reversed: reversed)
		await assertRefuses("lamp: Lamp", ofLastOf: moduleCount, modules: modules, reversed: reversed)
	}

	@Test(arguments: [2, 3], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsRound_whenScreenOfThePlaceReceivesItAndTypeThatOpensRingIsNoLibraryType(moduleCount: Int, reversed: Bool) async throws {
		// What the error above says to declare.
		try await expectSameValuesAsOneModule(Ring(moduleCount: moduleCount, lampModule: moduleCount, isEntryBeneath: true, isEntryALibraryType: false, firstBuilder: "SendableErased", isLampReceived: true), reversed: reversed)
	}

	/// `House`’s `LazilyInstantiated` hands the place’s builder on as it is.
	@Test(arguments: [2, 3], [false, true])
	mutating func generate_throwsErrorThatNamesNoBuilderToChange_whenRingEnteredInModuleBeneathItIsOpenedLazily(moduleCount: Int, reversed: Bool) async {
		let modules = Ring(moduleCount: moduleCount, lampModule: moduleCount, isEntryBeneath: true, entryBuilder: "Lazily", firstBuilder: "SendableErased").app.modules(reversed: reversed)
		await assertRefuses("lamp: Lamp", ofLastOf: moduleCount, modules: modules, reversed: reversed)
	}

	@Test(arguments: [2, 3], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsRound_whenScreenOfThePlaceReceivesItAndRingIsOpenedLazily(moduleCount: Int, reversed: Bool) async throws {
		// What the error above says to declare.
		try await expectSameValuesAsOneModule(Ring(moduleCount: moduleCount, lampModule: moduleCount, isEntryBeneath: true, entryBuilder: "Lazily", firstBuilder: "SendableErased", isLampReceived: true), reversed: reversed)
	}

	/// `Attic` stands on the ring, and `Frame`’s builder leads from it to the place, so that builder opens no ring.
	@Test(arguments: [false, true])
	mutating func generate_throwsErrorThatNamesNoBuilderToChange_whenBuilderLeadsFromRingToThePlace(reversed: Bool) async {
		let modules = Self.placeBesideRing(isLampReceived: false).modules(reversed: reversed)
		let paneLine = Self.line(of: "class Pane", in: "App", of: modules) + 2
		let lampLine = Self.line(of: "let lamp: Lamp", in: "Mids", of: modules)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: {
			"""
			\($0["App"]!["App.swift"]):\(paneLine):2: error: `Pane` receives `lamp: Lamp?`, which `Attic` builds where it calls `Sash`, but `Attic` passes the builder for `Sash`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it `Attic`’s values. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Sash`, so SafeDI hands it to the builder, or move `Pane` to module `Mids` or a module that `Mids` lists among its SafeDI dependencies, so `Attic` fills the builder itself.
			\($0["Mids"]!["Mids.swift"]):\(lampLine):2: note: `Attic` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsRound_whenBuilderLeadsFromRingToThePlaceWhoseTypeReceivesIt(reversed: Bool) async throws {
		// What the error above says to declare.
		try await expectSameValuesAsOneModule(Self.placeBesideRing(isLampReceived: true), reversed: reversed)
	}

	/// `C3` leads back to `C1` through a builder that is handed what `C3` receives. The `Lamp` that `House` receives says nothing
	/// of the one that `C2` makes.
	@Test(arguments: ["Erased", "SendableErased"], [false, true])
	mutating func generate_throwsValueBuiltAbovePassedUpPlace_whenTypeThatOpensRingReceivesWhatMiddleModuleMakes(firstBuilder: String, reversed: Bool) async {
		let modules = Ring(moduleCount: 3, lampModule: 2, isEntryBeneath: true, firstBuilder: firstBuilder, isLampReceivedByEntry: true).app.modules(reversed: reversed)
		await assertRefuses("lamp: Lamp", of: 2, declaredAt: ("M2", reversed ? 5 : 6), place: ("(any V)?", "vOptionalBuilder"), modules: modules, windowLine: 9, builderToChange: firstBuilder == "Erased" ? "" : " and `p1Builder` on `House` as `SendableErasedInstantiator<(), any P1>`")
	}

	@Test(arguments: ["Erased", "SendableErased"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsRound_whenScreenOfThePlaceReceivesWhatMiddleModuleMakes(firstBuilder: String, reversed: Bool) async throws {
		// What the error above says to declare.
		try await expectSameValuesAsOneModule(Ring(moduleCount: 3, lampModule: 2, isEntryBeneath: true, entryBuilder: firstBuilder, firstBuilder: firstBuilder, isLampReceived: true, isLampReceivedByEntry: true), reversed: reversed)
	}

	/// `C1` opens `C2` in a `@Sendable` function, which can’t read the level that `House`’s plain call of `C1` was handed. `House`
	/// and the last module call `C1` by the same name, so nothing but that function tells the two calls apart.
	@Test(arguments: [(2, false), (2, true), (3, false), (3, true)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceInEveryRound_whenPlainAndSendableCodeOpenRingByOneName(ring: (moduleCount: Int, isRequired: Bool), reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Ring(moduleCount: ring.moduleCount, lampModule: 1, isRequired: ring.isRequired, isEntryBeneath: true, firstBuilder: "SendableErased"), reversed: reversed)
	}

	@Test(arguments: ["past", "other"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceInEveryRound_whenTypeBesideSendableRingOpensItAgain(nameInStudy: String, reversed: Bool) async throws {
		// What `Study` calls its builder decides nothing: SafeDI takes two calls of one name for one.
		try await expectSameValuesAsOneModule(Self.ringOpenedAgainBesideIt(nameInStudy: nameInStudy), reversed: reversed)
	}

	/// `Attic` leads to itself through a `Sendable` builder and `Library`, in modules that don’t see each other. An error for its
	/// place would refuse an app that builds the same objects as one module.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceInEveryRound_whenModulesOfSendableRingDoNotSeeEachOther(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.ringOfModulesBesideEachOther(), reversed: reversed)
	}

	/// Finding what plain code and what `@Sendable` functions build reads each declaration and each edge once.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsDeclarationsInProportionToRing_whenPlainAndSendableCodeOpenItByOneName() async throws {
		var steps = [Int]()
		for moduleCount in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let app = Ring(moduleCount: moduleCount, lampModule: 1, isEntryBeneath: true, firstBuilder: "SendableErased").app
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .readingPlacesOfEveryHoleType ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [212, 332, 572])
	}

	/// `Library` receives the `Lamp`, and no type on the ring makes one: the caller of `Lobby`’s own builder reads the one that
	/// `Lobby`’s caller handed `Library`.
	@Test(arguments: ["@Received let lamp: Lamp", "@Received(onlyIfAvailable: true) let lamp: Lamp?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundTheRootsValue_whenLibraryTypeOnSendableRingReceivesIt(lamp: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.ringThatReceivesLamp(lamp), reversed: reversed)
	}

	/// The `Lamp` that `Library` is forwarded is one that each round makes anew.
	@Test(arguments: [false, true])
	mutating func generate_throwsValueBuiltAbovePassedUpPlace_whenLibraryTypeOnSendableRingIsForwardedIt(reversed: Bool) async {
		let modules = Self.ringThatReceivesLamp("@Forwarded let lamp: Lamp", libraryArgument: "Lamp", shed: ["@Received let lamp: Lamp"]).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: {
			"""
			\($0["Sheds"]!["Sheds.swift"]):\(Self.line(of: "let lamp: Lamp", in: "Sheds", of: modules)):2: error: `Shed` receives `lamp: Lamp`, which `Lobby`’s tree builds where it instantiates `Lobby` again, but that call passes the builder `Lobby` takes for `Lobby`’s `around: SendableErasedInstantiator<(), any Bridge>` on unchanged, so the caller that fills it cannot hand it those values. Instantiate `lamp` outside `Lobby` and declare `@Received let lamp: Lamp` on `Lobby`, so the builder’s caller reads its own, or move `Shed` and the types it instantiates to module `Lobbies` or a module that `Lobbies` lists among its SafeDI dependencies, so `Lobby` fills the builder itself.
			\($0["Libraries"]!["Libraries.swift"]):\(Self.line(of: "let lamp: Lamp", in: "Libraries", of: modules)):2: note: `Library` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Window` stands in `Top` and has a place of its own, which the app’s `Pane` fills. A library type opens `C1` again, so
	/// `Top` passes `Window`’s builder on, and with it the level that `Pane`’s builder was handed before the ring.
	@Test(arguments: [RingWithPane(moduleCount: 2, lampModule: 2), RingWithPane(moduleCount: 3, lampModule: 2), RingWithPane(moduleCount: 3, lampModule: 3, isRequired: true), RingWithPane(moduleCount: 3, lampModule: 2, screenOfTop: 2), RingWithPane(moduleCount: 4, lampModule: 3, screenOfTop: 2), RingWithPane(moduleCount: 3, lampModule: 2, receivingModule: 3), RingWithPane(moduleCount: 2, lampModule: 2, secondScreenWithPlace: 2)], [false, true])
	mutating func generate_throwsValueDeclaredOnWayRound_whenLibraryTypeOpensRingAgainWhosePlaceHoldsPlace(ring: RingWithPane, reversed: Bool) async {
		let modules = Self.ring(ring).app.modules(reversed: reversed)
		let moduleOfLamp = ring.screenOfTop == ring.lampModule ? "Top" : "M\(ring.lampModule)"
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: {
			"""
			\($0["App"]!["App.swift"]):\(Self.line(of: "let lamp: Lamp?", in: "App", of: modules)):2: error: `Pane` receives `lamp: Lamp?`, which `C\(ring.lampModule)` declares between the builder for `C1`’s `p2Builder: ErasedInstantiator<(), any P2>` (`p2Builder` of `c2_P2Builder`) and the call by which `C\(ring.moduleCount)` instantiates `C1` again (`p1Builder`), but that call passes the builder on as module `Top` fills it, which cannot hand it `C\(ring.lampModule)`’s values. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `C1`, so SafeDI hands it to the builder, or move the type that fulfills `V`, and the types it instantiates, to module `M1` or a module that `M1` lists among its SafeDI dependencies.
			\($0[moduleOfLamp]!["\(moduleOfLamp).swift"]):\(Self.line(of: "let lamp: Lamp", in: moduleOfLamp, of: modules)):2: note: `C\(ring.lampModule)` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [RingWithPane(moduleCount: 3, lampModule: 2), RingWithPane(moduleCount: 3, lampModule: 2, screenOfTop: 2)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceInsideFillTheValueOfItsRound_whenScreenOfTheOuterPlaceReceivesIt(ring: RingWithPane, reversed: Bool) async throws {
		// What the error above says to declare.
		try await expectSameValuesAsOneModule(Self.ring(ring, isLampReceived: true), reversed: reversed)
	}

	/// `Top`’s own code opens `C1` again, and hands `Pane`’s builder what its round makes.
	@Test(arguments: [RingWithPane(moduleCount: 3, lampModule: 2, screenOfTop: 3), RingWithPane(moduleCount: 3, lampModule: 3, screenOfTop: 3)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceInsideFillTheValueOfItsRound_whenOwnCodeOpensRingAgain(ring: RingWithPane, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.ring(ring), reversed: reversed)
	}

	/// `House` opens the ring at another screen too. A way to `Pane` then leads through the last screen’s call of `C1` with the
	/// `Lamp` of its round, so `Top` opens a level for it there in every round.
	@Test(arguments: [RingWithPane(moduleCount: 3, lampModule: 2, secondEntry: 2), RingWithPane(moduleCount: 3, lampModule: 3, secondEntry: 3), RingWithPane(moduleCount: 3, lampModule: 2, secondEntry: 3, receivingModule: 3)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceInsideFillTheValueOfItsRound_whenRingIsEnteredAtScreenThatHasIt(ring: RingWithPane, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.ring(ring), reversed: reversed)
	}

	/// A fill opens `C1`, whose level is its own then, so the last screen’s call of `C1` opens it anew with the `Lamp` of its round. An
	/// error would refuse a right app, and a `nil` in every round would lose the `Lamp`.
	@Test(arguments: [RingWithPane(moduleCount: 2, lampModule: 2, secondScreenWithPlace: 2, isEntryBeneath: true), RingWithPane(moduleCount: 3, lampModule: 3, secondScreenWithPlace: 3, isEntryBeneath: true), RingWithPane(moduleCount: 3, lampModule: 3, secondScreenWithPlace: 3, isEntryBeneath: true, isRequired: true)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceInsideFillTheValueOfItsRound_whenFillOpensRingWithSecondScreenThatHasPlace(ring: RingWithPane, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.ring(ring), reversed: reversed)
	}

	/// Each round’s call is asked once what the ways through its place hand on: in line with the ring, as what every place is told is.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_ordersWhatFillsPassOnInLineWithTheRing_whenRingIsEnteredAtScreenThatHasIt() async throws {
		var steps = [Int]()
		for moduleCount in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			try await GenerationWork.$observer.withValue(work.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: Self.ring(RingWithPane(moduleCount: moduleCount, lampModule: 2, secondEntry: 2)).app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .orderingHiddenValuesOfOwnPlaces ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [30, 54, 102])
	}

	/// A ring whose `Window` holds a place.
	struct RingWithPane {
		var moduleCount: Int
		var lampModule: Int
		var screenOfTop: Int?
		/// The screen that `House` opens beside `C1`.
		var secondEntry: Int?
		/// The screen that receives the `Lamp` where its round has one.
		var receivingModule: Int?
		/// The screen besides `C1` that `Window` stands in, whose place hands `Pane` what the screen makes.
		var secondScreenWithPlace: Int?
		/// Whether `House` is a library type of the module beneath the ring, so a fill opens `C1`.
		var isEntryBeneath = false
		var isRequired = false
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func ring(_ ring: RingWithPane, isLampReceived: Bool = false) -> Ring {
		Ring(moduleCount: ring.moduleCount, lampModule: ring.lampModule, isRequired: ring.isRequired, isPaneInsideWindow: true, isEntryBeneath: ring.isEntryBeneath, isLampReceived: isLampReceived, receivingModule: ring.receivingModule, secondScreenWithPlace: ring.secondScreenWithPlace, secondEntry: ring.secondEntry, screenOfTop: ring.screenOfTop)
	}

	/// One module hands `Window` the `Lamp` from the second round on. The place’s builder, which `Street` passes up, takes none.
	private mutating func assertRefusesLampOfLastModule(moduleCount: Int, isEntryBeneath: Bool, reversed: Bool) async {
		let modules = Ring(moduleCount: moduleCount, lampModule: moduleCount, isEntryBeneath: isEntryBeneath).app.modules(reversed: reversed)
		await assertRefuses("lamp: Lamp", ofLastOf: moduleCount, modules: modules, reversed: reversed)
	}

	/// Expects the error that `Window` can’t be handed `value`, which the last screen of the ring declares.
	private mutating func assertRefuses(_ value: String, ofLastOf moduleCount: Int, modules: [ModuleFixture], reversed: Bool, builderToChange: String = "") async {
		await assertRefuses(value, of: moduleCount, declaredAt: ("M\(moduleCount)", reversed ? 5 : 6), place: ("(any V)?", "vOptionalBuilder"), modules: modules, windowLine: moduleCount + 6, builderToChange: builderToChange)
	}

	/// Expects the error that `Window` can’t be handed `value`, which `C` with `number` declares.
	private mutating func assertRefuses(_ value: String, of number: Int, declaredAt note: (module: String, line: Int), place: (type: String, builder: String), modules: [ModuleFixture], windowLine: Int, builderToChange: String = "") async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: {
			"""
			\($0["App"]!["App.swift"]):\(windowLine):2: error: `Window` receives `\(value)?`, which `C\(number)` builds above `Street`’s call of `C1`, but `Street` passes the builder for `C1`’s `value: \(place.type)` (`value` of `\(place.builder)`) on from its own caller, which cannot hand it that value. Declare `@Received(onlyIfAvailable: true) let \(value)?` on `C1`\(builderToChange), so SafeDI hands it to the builder, or move `Window` to module `Top` or a module that `Top` lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\($0[note.module]!["\(note.module).swift"]):\(note.line):2: note: `C\(number)` declares `\(value)` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	private static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	/// Compiles `ring` in its modules and in one, and expects the same objects in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(_ ring: Ring, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(ring.app, reversed: reversed)
	}

	/// Compiles `app` in its modules and in one, and expects the same objects in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			filesToDelete: &files,
		)
	}

	/// `Room` opens `Attic`, which opens `Room` again behind `Door`’s `Sendable` builder. `Attic` makes the `Lamp`, and opens the
	/// `Sash` that has the place through `Frame`.
	private static func placeBesideRing(isLampReceived: Bool) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		return LibraryOwnTreeApp(name: "place-beside-ring", text: """
		// module: Doors package: shop
		public protocol Hall: AnyObject, Sendable {}
		\(type.type("Door", isLibraryType: true, ["@Instantiated let hall: any Hall"]))
		// module: Sashes package: shop
		import Doors
		public protocol Window: AnyObject, Sendable {}
		\(type.type("Lamp", []))
		\(type.type("Sash", isLibraryType: true, ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?"] + (isLampReceived ? ["@Received(onlyIfAvailable: true) let lamp: Lamp?"] : [])))
		\(type.type("Frame", isLibraryType: true, ["@Instantiated let sash: Instantiator<Sash>"]))
		// module: Mids package: shop
		import Doors
		import Sashes
		\(type.type("Room", isLibraryType: true, conformance: "Hall", fulfilling: "Hall", ["@Instantiated let atticBuilder: Instantiator<Attic>"]))
		\(type.type("Attic", isLibraryType: true, ["@Instantiated let doorBuilder: SendableInstantiator<Door>", "@Instantiated let frameBuilder: Instantiator<Frame>", "@Instantiated let lamp: Lamp"]))
		\(type.type("House", isLibraryType: true, ["@Instantiated let room: Room"]))
		// module: App package: shop
		import Doors
		import Sashes
		import Mids
		\(type.type("Pane", conformance: "Window", fulfilling: "Window", ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// `Entry` opens a `Terrace`, which opens the `Attic` that has the place. Its `Hall` opens `Library` behind a `Sendable` builder,
	/// and `Library` makes a lamp and opens `Attic` again. `Attic` also opens a `Parlor`, which reads the lamp.
	private static func ringOfModulesBesideEachOther() -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let place = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
		let attic = "@Instantiated(fulfilledByType: \"Attic\") let down: ErasedInstantiator<(), any Lane>"
		let readLamp = "@Received(onlyIfAvailable: true) let lamp: Lamp?"
		return LibraryOwnTreeApp(name: "ring-of-modules-beside-each-other", text: """
		// module: Base package: shop
		\(["Bridge", "Lane", "Ramp", "Step", "Window"].map { "public protocol \($0): AnyObject, Sendable {}" }.joined(separator: "\n"))
		\(type.type("Lamp", []))
		\(type.type("Entry", isLibraryType: true, ["@Instantiated let within: any Step"]))
		// module: Attics package: shop
		import Base
		\(type.type("Hall", ["@Instantiated(fulfilledByType: \"Library\") let across: SendableErasedInstantiator<(), any Bridge>"]))
		\(type.type("Attic", isLibraryType: true, conformance: "Lane", fulfilling: "Lane", ["@Instantiated(fulfilledByType: \"Parlor\") let beneath: ErasedInstantiator<(), any Ramp>", "@Instantiated let hall: Hall", place]))
		// module: Libraries package: shop
		import Base
		\(type.type("Library", isLibraryType: true, conformance: "Bridge", fulfilling: "Bridge", [attic, "@Instantiated let lamp: Lamp", place]))
		// module: Parlors package: shop
		import Base
		\(type.type("Parlor", isLibraryType: true, conformance: "Ramp", fulfilling: "Ramp", [readLamp]))
		\(type.type("Terrace", isLibraryType: true, conformance: "Step", fulfilling: "Step", [attic, readLamp]))
		// module: Joined package: shop
		import Base
		import Attics
		import Libraries
		import Parlors
		\(type.type("House", isLibraryType: true, ["@Instantiated let entry: Entry"]))
		// module: App package: shop
		import Base
		import Attics
		import Libraries
		import Parlors
		import Joined
		\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
	}

	/// `Study` opens the `Vault` that has the place, `Vault` opens `Kitchen`, and `Kitchen` opens `Garage`, which opens `Kitchen`
	/// again through a `Sendable` builder. `Garage`’s `Salon` opens `Vault` again too, by the name `past`.
	private static func ringOpenedAgainBesideIt(nameInStudy: String) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		return LibraryOwnTreeApp(name: "ring-opened-again-beside-it", text: """
		// module: Base package: shop
		public protocol Aisle: AnyObject, Sendable { var up: ErasedInstantiator<(), any Threshold> { get } }
		public protocol Threshold: AnyObject, Sendable { var beyond: ErasedInstantiator<(), any Portal> { get } }
		public protocol Portal: AnyObject, Sendable { var aside: any Door { get }; var again: SendableErasedInstantiator<(), any Threshold> { get } }
		public protocol Door: AnyObject, Sendable { var past: ErasedInstantiator<(), any Aisle> { get } }
		public protocol Window: AnyObject, Sendable {}
		\(type.type("Lamp", []))
		// module: Salons package: shop
		import Base
		\(type.type("Salon", isLibraryType: true, conformance: "Door", fulfilling: "(any Door)", ["@Instantiated(fulfilledByType: \"Vault\") let past: ErasedInstantiator<(), any Aisle>"]))
		// module: Vaults package: shop
		import Base
		\(type.type("Vault", isLibraryType: true, conformance: "Aisle", fulfilling: "(any Aisle)", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?", "@Instantiated let lamp: Lamp", "@Instantiated(fulfilledByType: \"Kitchen\") let up: ErasedInstantiator<(), any Threshold>"]))
		// module: Garages package: shop
		import Base
		\(type.type("Garage", isLibraryType: true, conformance: "Portal", fulfilling: "(any Portal)", ["@Instantiated let aside: any Door", "@Instantiated(fulfilledByType: \"Kitchen\") let again: SendableErasedInstantiator<(), any Threshold>"]))
		// module: Kitchens package: shop
		import Base
		\(type.type("Kitchen", isLibraryType: true, conformance: "Threshold", fulfilling: "(any Threshold)", ["@Instantiated(fulfilledByType: \"Garage\") let beyond: ErasedInstantiator<(), any Portal>"]))
		// module: Studies package: shop
		import Base
		\(type.type("Study", isLibraryType: true, ["@Instantiated(fulfilledByType: \"Vault\") let \(nameInStudy): ErasedInstantiator<(), any Aisle>"]))
		// module: Top package: shop
		import Base
		import Salons
		import Vaults
		import Garages
		import Kitchens
		import Studies
		\(type.type("House", isLibraryType: true, ["@Instantiated let study: Study"]))
		// module: App package: shop
		import Base
		import Salons
		import Vaults
		import Garages
		import Kitchens
		import Studies
		import Top
		\(type.type("Pane", conformance: "Window", fulfilling: "(any Window)", ["@Received let lamp: Lamp"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, openedValues: """
		{
			let first = Root().house.study.\(nameInStudy).instantiate()
			let behindSendable = first.up.instantiate().beyond.instantiate().again.instantiate().beyond.instantiate().aside.past.instantiate()
			let later = behindSendable.up.instantiate().beyond.instantiate().aside.past.instantiate()
			return [first, behindSendable, later, later.up.instantiate().beyond.instantiate().again.instantiate().beyond.instantiate().aside.past.instantiate()] as [any Sendable]
		}()
		""", dependsOnlyOnImports: true)
	}

	/// `Shed` opens `Library`, which holds `Lobby`, which opens `Shed` and `Library` again through `Sendable` builders. `Library`
	/// declares `lamp`, and `Root` makes the only `Lamp`.
	private static func ringThatReceivesLamp(_ lamp: String, libraryArgument: String = "()", shed: [String] = []) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		return LibraryOwnTreeApp(name: "ring-that-receives-lamp", text: """
		// module: Base package: shop
		public protocol Bridge: AnyObject, Sendable {}
		public protocol Way: AnyObject, Sendable {}
		public protocol Path: AnyObject, Sendable {}
		\(type.type("Lamp", []))
		// module: Libraries package: shop
		import Base
		\(type.type("Library", isLibraryType: true, conformance: "Way", fulfilling: "(any Way)", [lamp, "@Instantiated let left: any Path"]))
		// module: Lobbies package: shop
		import Base
		import Libraries
		\(type.type("Lobby", isLibraryType: true, conformance: "Path", fulfilling: "(any Path)", ["@Instantiated(fulfilledByType: \"Shed\") let around: SendableErasedInstantiator<(), any Bridge>", "@Instantiated(fulfilledByType: \"Library\") let west: SendableErasedInstantiator<\(libraryArgument), any Way>"]))
		// module: Sheds package: shop
		import Base
		\(type.type("Shed", isLibraryType: true, conformance: "Bridge", fulfilling: "(any Bridge)", shed + ["@Instantiated(fulfilledByType: \"Library\") let west: ErasedInstantiator<\(libraryArgument), any Way>"]))
		// module: App package: shop
		import Base
		import Libraries
		import Lobbies
		import Sheds
		\(type.type("Entry", ["@Instantiated let around: any Bridge"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let lamp: Lamp", "@Instantiated let entry: Entry"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
	}

	private struct Ring {
		/// How many modules open one another. `C1` declares the place, `value`.
		let moduleCount: Int
		/// Which of them makes a `Lamp`, which the app’s `Window` reads if it’s handed one.
		let lampModule: Int
		var isRequired = false
		var isFilled = true
		/// Whether `Window` stands in `Top` and leaves a place to the app’s `Pane`, which reads the `Lamp` in its stead.
		var isPaneInsideWindow = false
		/// Whether `House` is a type of the module beneath the ring, and not of `Top`.
		var isEntryBeneath = false
		/// Whether `House` is a library type where it is beneath the ring.
		var isEntryALibraryType = true
		/// What `House` opens `C1` through.
		var entryBuilder = "Erased"
		/// What `C1` opens the next one through: an `ErasedInstantiator`, a `SendableErasedInstantiator` or a `LazilyInstantiated`.
		var firstBuilder = "Erased"
		/// Whether `C1` receives the `Lamp`.
		var isLampReceived = false
		/// The screen besides `C1` that receives the `Lamp`.
		var receivingModule: Int?
		/// The screen besides `C1` that declares a `value` too.
		var secondScreenWithPlace: Int?
		/// The screen that `House` opens beside `C1`.
		var secondEntry: Int?
		/// Whether `House` receives the `Lamp`.
		var isLampReceivedByEntry = false
		/// Which of them are forwarded an `Int`, by which the test tells the rounds apart.
		var forwardingModules = [Int]()
		/// The type whose forwarded value `Window` reads instead of the `Lamp`.
		var forwardedValueRead: Int?
		/// Whether `C1` receives that value.
		var isForwardedValueReceived = false
		/// Whether `C2` stands in `C1`’s module.
		var isSecondTypeInFirstModule = false
		/// The screen that is no library type but one of `Top`’s own.
		var screenOfTop: Int?
		var isSendable = false

		var app: LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: "libraries-in-ring", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, openedValues: forwardingModules.isEmpty ? nil : stages, dependsOnlyOnImports: true)
		}

		/// What two rounds of the ring and a half build, each opened with a value of its own.
		private var stages: String {
			let count = moduleCount * 5 / 2
			let first = "let stage1 = Root().street.house.p1Builder.instantiate(\(forwardingModules.contains(1) ? "1" : "()"))"
			let later = (2...count).map { "let stage\($0) = stage\($0 - 1).opened(with: \($0))" }
			return "{ \(([first] + later).joined(separator: "; ")); return [\((1...count).map { "stage\($0)" }.joined(separator: ", "))] as [any Sendable] }()"
		}

		private var text: String {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let house = type.type("House", isLibraryType: isEntryBeneath && isEntryALibraryType, [opening(1, through: entryBuilder)] + (secondEntry.map { [opening($0)] } ?? []) + (isLampReceivedByEntry ? [receivedLamp] : []))
			let screens = (1...moduleCount).map { number in
				let next = number % moduleCount + 1
				return """
				\(number == 2 && isSecondTypeInFirstModule || number == screenOfTop ? "" : "// module: M\(number) package: shop\nimport Base")
				\(type.type("C\(number)", isLibraryType: number != screenOfTop, conformance: "P\(number)", fulfilling: "P\(number)", [opening(next, through: number == 1 ? firstBuilder : "Erased")]
						+ (number == lampModule ? ["@Instantiated let lamp: Lamp"] : [])
						+ (number == 1 || number == secondScreenWithPlace ? [isRequired ? "@Instantiated let value: any V" : "@Instantiated(onlyIfAvailable: true) let value: (any V)?"] : [])
						+ (forwardingModules.contains(number) ? ["@Forwarded let id\(number): Int"] : [])
						+ (number == 1 && isLampReceived || number == receivingModule ? [receivedLamp] : [])
						+ (number == 1 && isForwardedValueReceived ? [receivedForwardedValue] : [])))
				extension C\(number) {
					public func opened(with value: Int) -> any P\(next) { p\(next)Builder\(number == 1 && firstBuilder == "Lazily" ? ".instance" : ".instantiate(\(forwardingModules.contains(next) ? "value" : "()"))") }
				}
				"""
			}
			let modules = screens.enumerated().filter { $0.offset + 1 != screenOfTop }.map(\.element)
			let place = "@Instantiated\(isRequired ? "" : "(onlyIfAvailable: true)") let pane: \(isRequired ? "any W" : "(any W)?")"
			let window = type.type("Window", conformance: "V", fulfilling: "V", [isPaneInsideWindow ? place : forwardedValueRead != nil ? receivedForwardedValue : receivedLamp])
			let pane = type.type("Pane", conformance: "W", fulfilling: "W", [receivedLamp])
			return """
			// module: Base package: shop
			\((1...moduleCount).map { "public protocol P\($0): Sendable { func opened(with value: Int) -> any P\($0 % moduleCount + 1) }" }.joined(separator: "\n"))
			public protocol V: Sendable {}
			\(isPaneInsideWindow ? "public protocol W: Sendable {}" : "")
			\(type.type("Lamp", []))
			\(isEntryBeneath ? house : "")
			\(modules.joined(separator: "\n"))
			// module: Top package: shop
			import Base
			\(importsOfRing)
			\(isEntryBeneath ? "" : house)
			\(type.type("Street", isLibraryType: true, ["@Instantiated let house: House"]))
			\(screenOfTop.map { screens[$0 - 1] } ?? "")
			\(isPaneInsideWindow ? window : "")
			// module: App package: shop
			import Base
			\(importsOfRing)
			import Top
			\(isPaneInsideWindow ? pane : isFilled ? window : "")
			\(type.type("Root", isRoot: true, ["@Instantiated let street: Street"]))
			"""
		}

		private var importsOfRing: String {
			(1...moduleCount).filter { ($0 != 2 || !isSecondTypeInFirstModule) && $0 != screenOfTop }.map { "import M\($0)" }.joined(separator: "\n")
		}

		private let receivedLamp = "@Received(onlyIfAvailable: true) let lamp: Lamp?"

		private var receivedForwardedValue: String {
			"@Received(onlyIfAvailable: true) let id\(forwardedValueRead ?? moduleCount): Int?"
		}

		/// The builder by which a type opens the ring’s type `number`, which the module that declares the builder can’t name.
		private func opening(_ number: Int, through builder: String = "Erased") -> String {
			if builder == "Lazily" {
				"@Instantiated let p\(number)Builder: LazilyInstantiated<any P\(number)>"
			} else {
				"@Instantiated(fulfilledByType: \"C\(number)\") let p\(number)Builder: \(isSendable && builder == "Erased" ? "SendableErased" : builder)Instantiator<\(forwardingModules.contains(number) ? "Int" : "()"), any P\(number)>"
			}
		}
	}
}
