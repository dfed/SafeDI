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
import Testing
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// `Room` opens a `Hall` and the `Hall` opens a `Room` again, each a library type of a module that doesn’t see the other. The
/// library type `Town` starts at the `Room`, and the app’s `Pane` fills the `Window` of the `Hall`.
/// The `Hall` receives the `Lamp` only if available and the `Pane` requires it, so filling the place is an
/// error, however the loop is closed.
struct SafeDIToolLibraryLoopPlaceNothingCanFillTests: ~Copyable {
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

	@Test(arguments: Loop.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenPlaceThatCannotBeFilledStandsInLoop(loop: Loop, reversed: Bool) async {
		let modules = Self.app(loop).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "@Received public let lamp: Lamp", in: "App", of: modules)):2: error: `Pane` receives `lamp: Lamp`, which SafeDI hands the builder for `Hall`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) only as `lamp: Lamp?`, since `Hall`’s tree receives it only if available. Declare `@Received let lamp: Lamp` on `Hall`, or receive it on `Pane` with `@Received(onlyIfAvailable: true) let lamp: Lamp?`.
			\(fixtures["Halls"]!.compilerPath(of: "Halls.swift")):\(Self.line(of: "public let lamp: Lamp?", in: "Halls", of: modules)):2: note: `Hall` receives `lamp: Lamp?` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: AppOfFeatures.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenPlaceThatCannotBeFilledStandsInAppOfFeatures(app: AppOfFeatures, reversed: Bool) async {
		let modules = Self.app(named: app.rawValue, of: app.modules).modules(reversed: reversed)
		let (type, moduleName) = app.featureWithWindow
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			switch app {
			case .readerBesideRing:
				"""
				\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let lamp: Lamp?", in: "App", of: modules)):2: error: `Pane` receives `lamp: Lamp?`, which `Den` builds above `Porch`’s call of `Attic`, but `Porch` passes the builder for `Attic`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Attic`, so SafeDI hands it to the builder, or move `Pane` to module `Joined` or a module that `Joined` lists among its SafeDI dependencies, so `Porch` fills the builder itself.
				\(fixtures["Feature2"]!.compilerPath(of: "Feature2.swift")):\(Self.line(of: "public let lamp: Lamp", in: "Feature2", of: modules)):2: note: `Den` declares `lamp: Lamp` here.
				"""
			case .ringWithinRing, .ringsOpenedAtTwoFeatures, .ringWithPlacePassedUp, .featureOpeningItself, .ringEndingInFeatureWithoutLamp, .ringWithinRingOnWayRound, .ringOpenedInModuleBetween, .ringOpenedAtFiveFeatures, .ringOfNineWithinRingOnWayRound, .ringTwoLevelsDown, .homeWithTabs, .featureHeldAgainBeneathTypeMakingLamp:
				Self.lampOnlyIfAvailable(onTypeWithWindow: type, receivedBy: (type, moduleName), in: modules, fixtures: fixtures)
			case .ringInTreeOfCalledFeature, .ringsInTreeOfCalledFeature:
				// The first one that `Den` declares.
				Self.lampOnlyIfAvailable(onTypeWithWindow: type, receivedBy: (app == .ringsInTreeOfCalledFeature && reversed ? "Study3" : "Study1", "Feature1"), in: modules, fixtures: fixtures)
			case .typeMakingLampOnWayRound, .typeMakingLampBehindTypeMakingNone, .typeMakingLampOpenedFirst, .typeMakingLampOpenedFirstAndOpeningInSendableFunction:
				"""
				\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "@Received public let lamp: Lamp", in: "App", of: modules)):2: error: `Pane` receives `lamp: Lamp`, which SafeDI hands the builder for `Shelf`’s `window: (any Window)?` (`window` of `windowOptionalSendableBuilder`) only as `lamp: Lamp?`, since `\(type)`’s tree receives it only if available. Declare `@Received let lamp: Lamp` on `\(type)`, or receive it on `Pane` with `@Received(onlyIfAvailable: true) let lamp: Lamp?`.
				\(fixtures[moduleName]!.compilerPath(of: "\(moduleName).swift")):\(Self.line(of: "public let lamp: Lamp?", in: moduleName, of: modules)):2: note: `\(type)` receives `lamp: Lamp?` here.
				"""
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// - Returns: The error for a `Pane` that requires the lamp that `receiver`, whose tree the type with the window stands in, receives only
	/// if available.
	private static func lampOnlyIfAvailable(onTypeWithWindow type: String, receivedBy receiver: (type: String, moduleName: String), in modules: [ModuleFixture], fixtures: [String: FixturePaths]) -> String {
		"""
		\(fixtures["App"]!.compilerPath(of: "App.swift")):\(line(of: "@Received public let lamp: Lamp", in: "App", of: modules)):2: error: `Pane` receives `lamp: Lamp`, which SafeDI hands the builder for `\(type)`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) only as `lamp: Lamp?`, since `\(type)`’s tree receives it only if available. Declare `@Received let lamp: Lamp` on `\(receiver.type)`, or receive it on `Pane` with `@Received(onlyIfAvailable: true) let lamp: Lamp?`.
		\(fixtures[receiver.moduleName]!.compilerPath(of: "\(receiver.moduleName).swift")):\(line(of: "public let lamp: Lamp?", ofType: receiver.type, in: receiver.moduleName, of: modules)):2: note: `\(receiver.type)` receives `lamp: Lamp?` here.
		"""
	}

	/// `Attic` stands on a ring that comes back to `Study`, and makes a `lamp` in every round, which `Den` reads.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueBuiltAbovePassedUpPlace_whenLoopMakesValueOnWayRound(reversed: Bool) async {
		let modules = Self.app(named: "loop-making-lamp", of: Self.ringOpenedByOneName(makingLamp: true)).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let lamp: Lamp?", in: "App", of: modules)):2: error: `Pane` receives `lamp: Lamp?`, which `Attic` builds above `Porch`’s call of `Study`, but `Porch` passes the builder for `Study`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Study` and `outside` on `Lodge` as `SendableErasedInstantiator<(), any Stair>`, so SafeDI hands it to the builder, or move `Pane` to module `Joined` or a module that `Joined` lists among its SafeDI dependencies, so `Porch` fills the builder itself.
			\(fixtures["Feature3"]!.compilerPath(of: "Feature3.swift")):\(Self.line(of: "public let lamp: Lamp", in: "Feature3", of: modules)):2: note: `Attic` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Entry` stands outside the ring and opens its first feature, whose place for a `Study` it passes up. `Loft` stands on the ring
	/// and passes the same place up. Between the two stands the `Study` itself, with a lamp that the place doesn’t hand it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnreachableOpenPlace_whenTypeOutsideLoopPassesUpPlaceOfTypeOnIt(reversed: Bool) async {
		let modules = Self.app(named: "loop-entered-by-same-place", of: Self.ringEnteredBySamePlace(seenByEntry: ["Feature1", "Feature2"])).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "[(any Window).self]", in: "App", of: modules)):1: error: SafeDI cannot hand every `Attic` in `Porch`’s dependency tree what the caller of `Porch` builds for `window: (any Window)?`: the tree builds `Attic` again in a dependency loop, where nothing on the way round hands it on. To fix this, declare an @Instantiable type that fulfills `Window` in module `Joined` or a module it lists among its SafeDI dependencies, so `Porch`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same ring, where `Entry` doesn’t see the module of `Attic`, so it passes up the place that `Attic` fills and none of
	/// `Attic`’s own.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceInEveryRound_whenTypeOutsideLoopPassesUpOnlyPlacesOfTypeItOpens(reversed: Bool) async throws {
		let app = Self.app(named: "loop-entered-by-its-own-places", of: Self.ringEnteredBySamePlace(seenByEntry: ["Feature1"]))
		var files = [URL]()
		defer { filesToDelete += files }
		func atticExpression(inWorkshop workshop: String) -> String {
			"((\(workshop) as! Workshop).inside.instantiate() as! Attic)"
		}
		func atticOfNextRound(after attic: String) -> String {
			atticExpression(inWorkshop: "(((\(attic).ahead as! Study).down.instantiate() as! Loft).right.instantiate())")
		}
		let first = atticExpression(inWorkshop: "Root().porch.gate.outside.instantiate()")
		let second = atticOfNextRound(after: first)
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: "[true, true, true]",
			splitProbe: "[\([first, second, atticOfNextRound(after: second)].map { "\($0).window is Pane" }.joined(separator: ", "))]",
			filesToDelete: &files,
		)
	}

	/// `Porch` opens `Study` again inside the `@Sendable` function that opens `Attic`, by the name that `Lodge` opens it by in plain
	/// code.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceInEveryRound_whenSendableAndPlainCodeOpenLoopByOneName(reversed: Bool) async throws {
		let app = Self.app(named: "loop-opened-by-one-name", of: Self.ringOpenedByOneName(makingLamp: false))
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: "[true, true]",
			splitProbe: """
			{
				let study = Root().porch.gate.outside.instantiate() as! Study
				let studyAgain = ((study.ahead.instantiate() as! Den).down.instantiate() as! Attic).outside.instantiate() as! Study
				return [study.window is Pane, studyAgain.window is Pane]
			}()
			""",
			filesToDelete: &files,
		)
	}

	/// `Loft` fills the place of the `Study` for the `Den` that it opens, and `Entry`, which leads to the ring, does so too without a
	/// `Loft`. What `Entry` makes has another type than what the `Loft` needs in later rounds, whether or not the `Pane` reads what each
	/// round makes.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnreachableOpenPlace_whenLoopIsEnteredAheadOfTypeThatCarriesItsPlace(paneReadsLamp: Bool, reversed: Bool) async {
		let modules = Self.app(named: "loop-entered-ahead", of: Self.ringEnteredAheadOfCarrier(paneReadsLamp: paneReadsLamp)).modules(reversed: reversed)
		await expectUnreachableStudy(in: modules)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectUnreachableStudy(in modules: [ModuleFixture]) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "[(any Window).self]", in: "App", of: modules)):1: error: SafeDI cannot hand every `Study` in `Porch`’s dependency tree what the caller of `Porch` builds for `window: (any Window)?`: the tree builds `Study` again in a dependency loop, where nothing on the way round hands it on. To fix this, declare an @Instantiable type that fulfills `Window` in module `Joined` or a module it lists among its SafeDI dependencies, so `Porch`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Rings found among drawn apps.
	@Test(arguments: RingOfFeatures.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenPlaceThatCannotBeFilledStandsInRingOfFeatures(ring: RingOfFeatures, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			switch ring {
			case .ringHandingNumbers:
				"""
				\(fixtures["App"]!["App.swift"]):10:2: error: `Pane` receives `lamp: Lamp`, which `Den` builds above `Porch`’s call of `Workshop`, but `Porch` passes the builder for `Workshop`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Workshop`, so SafeDI hands it to the builder, or move `Pane` to module `Joined` or a module that `Joined` lists among its SafeDI dependencies, so `Porch` fills the builder itself.
				\(fixtures["Feature3"]!["Feature3.swift"]):\(reversed ? 7 : 5):2: note: `Den` declares `lamp: Lamp` here.
				"""
			case .ringHandingNumbersPartlySeen:
				"""
				\(fixtures["App"]!["App.swift"]):10:2: error: `Pane` receives `lamp: Lamp`, which `Den` builds above `Porch`’s call of `Workshop`, but `Porch` passes the builder for `Workshop`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Workshop`, so SafeDI hands it to the builder, or move `Pane` to module `Joined` or a module that `Joined` lists among its SafeDI dependencies, so `Porch` fills the builder itself.
				\(fixtures["Feature3"]!["Feature3.swift"]):\(reversed ? 8 : 6):2: note: `Den` declares `lamp: Lamp` here.
				"""
			case .featureHeldAgainBeneathTypeMakingLampNobodyReads:
				"""
				\(fixtures["App"]!["App.swift"]):10:2: error: `Pane` receives `lamp: Lamp`, which `Attic` declares between the builder for `Lodge`’s `outside: ErasedInstantiator<(), any Gate>` (`outside` of `attic_GateBuilder`) and the call by which `Attic` instantiates `Study` again (`back`), but that call passes the builder on as module `Joined` fills it, which cannot hand it `Attic`’s values. SafeDI hands the builder for `Study`’s `ahead: SendableErasedInstantiator<(), any Way>` (`ahead` of `den_WaySendableBuilder`) only what a `@Sendable` function binds, so no value `Study` receives reaches it: move the type that fulfills `Den`, and the types it instantiates, to module `Feature1` or a module that `Feature1` lists among its SafeDI dependencies.
				\(fixtures["Joined"]!["Joined.swift"]):\(reversed ? 10 : 9):2: note: `Attic` declares `lamp: Lamp` here.
				"""
			case .ringOpenedInModuleBetweenThatFillsPlace:
				"""
				\(fixtures["App"]!["App.swift"]):11:2: error: `Pane` receives `lamp: Lamp`, which `Den` builds above `Porch`’s call of `Attic`, but `Porch` passes the builder for `Attic`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Attic`, so SafeDI hands it to the builder, or move `Pane` to module `Joined` or a module that `Joined` lists among its SafeDI dependencies, so `Porch` fills the builder itself.
				\(fixtures["Feature2"]!["Feature2.swift"]):\(reversed ? 6 : 5):2: note: `Den` declares `lamp: Lamp` here.
				"""
			case .ringStandingInPlaces:
				"""
				\(fixtures["App"]!["App.swift"]):9:2: error: `Pane` receives `lamp: Lamp?`, which `Attic`’s tree builds where it instantiates `Attic` again, but that call passes the builder `Attic` takes for `Attic`’s `window: (any Window)?` on unchanged, so the caller that fills it cannot hand it those values. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Attic`, so SafeDI hands it to the builder, or move `Pane` to module `Feature3` or a module that `Feature3` lists among its SafeDI dependencies, so `Attic` fills the builder itself.
				\(fixtures["Feature1"]!["Feature1.swift"]):\(reversed ? 6 : 5):2: note: `Loft` declares `lamp: Lamp` here.
				"""
			case .ringOpenedInModuleBetween:
				"""
				\(fixtures["App"]!["App.swift"]):10:2: error: `Pane` receives `lamp: Lamp`, which SafeDI hands the builder for `Attic`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) only as `lamp: Lamp?`, since `Attic`’s tree receives it only if available. Declare `@Received let lamp: Lamp` on `Attic`, or receive it on `Pane` with `@Received(onlyIfAvailable: true) let lamp: Lamp?`.
				\(fixtures["Feature3"]!["Feature3.swift"]):\(reversed ? 7 : 5):2: note: `Attic` receives `lamp: Lamp?` here.
				"""
			case .ringBehindSendableInstantiator:
				"""
				\(fixtures["App"]!["App.swift"]):10:2: error: `Pane` receives `lamp: Lamp`, which `Study` builds above `Porch`’s call of `Den`, but `Porch` passes the builder for `Den`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Den` and `inside` on `Study` as `SendableErasedInstantiator<(), any Stair>`, so SafeDI hands it to the builder, or move `Pane` to module `Joined` or a module that `Joined` lists among its SafeDI dependencies, so `Porch` fills the builder itself.
				\(fixtures["Feature1"]!["Feature1.swift"]):6:2: note: `Study` declares `lamp: Lamp` here.
				"""
			case .innerRingLeadingBackToFirstFeature:
				"""
				\(fixtures["App"]!["App.swift"]):9:2: error: `Pane` receives `lamp: Lamp`, which SafeDI hands the builder for `Attic`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) only as `lamp: Lamp?`, since `Attic`’s tree receives it only if available. Declare `@Received let lamp: Lamp` on `Attic`, or receive it on `Pane` with `@Received(onlyIfAvailable: true) let lamp: Lamp?`.
				\(fixtures["Feature3"]!["Feature3.swift"]):\(reversed ? 7 : 5):2: note: `Attic` receives `lamp: Lamp?` here.
				"""
			case .ringStandingInPlacesPartlySeen:
				"""
				\(fixtures["App"]!["App.swift"]):9:2: error: `Pane` receives `lamp: Lamp?`, which `Loft` builds above `Porch`’s call of `Attic`, but `Porch` passes the builder for `Attic`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Attic`, so SafeDI hands it to the builder, or move `Pane` to module `Joined` or a module that `Joined` lists among its SafeDI dependencies, so `Porch` fills the builder itself.
				\(fixtures["Feature1"]!["Feature1.swift"]):\(reversed ? 6 : 5):2: note: `Loft` declares `lamp: Lamp` here.
				"""
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(named: ring.rawValue, of: ring.modules).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The lamp comes from above the ring, so every round is handed the same one.
	@Test(arguments: [1, 2], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceInEveryRound_whenPaneTakesLampOfRingInTreeOfCalledFeatureAsHandedOn(studyCount: Int, reversed: Bool) async throws {
		let app = Self.app(named: "loop-in-tree-of-called-feature", of: Self.ringInTreeOfCalledFeature(studyCount: studyCount, paneReadsLampIfAvailable: true))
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

	/// `Attic`, a type of the library that joins the features, makes a lamp and opens the `Study` again, beneath the `Pane` that opens
	/// an `Attic`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenTypeMakingValueAfterWayRoundOpensLoopBeneathPlace() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):8:2: error: `Pane` receives `lamp: Lamp`, which `Attic` declares between the builder for `Study`’s `ahead: ErasedInstantiator<(), any Way>` (`ahead` of `den_WayBuilder`) and the call by which `Attic` instantiates `Study` again (`back`), but that call passes the builder on as module `Joined` fills it, which cannot hand it `Attic`’s values. Declare `lamp` before `back` in `Attic`, so that call hands it to the builder; declare `@Received let lamp: Lamp` on `Study`, with `lamp` declared above every `Study`, so SafeDI hands it to the builder; receive it only if available on `Study` and `Pane`, with `@Received(onlyIfAvailable: true) let lamp: Lamp?`; or move the type that fulfills `Den`, and the types it instantiates, to module `Feature1` or a module that `Feature1` lists among its SafeDI dependencies.
			\(fixtures["Joined"]!["Joined.swift"]):13:2: note: `Attic` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(named: "type-making-lamp-beneath-place", of: Self.ringOpenedAgainBeneathPane()).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Attic` makes its lamp before it opens the `Study`, so each round hands on its own.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceInEveryRound_whenTypeMakingValueBeforeWayRoundOpensLoopBeneathPlace() async throws {
		let app = Self.app(named: "type-making-lamp-beneath-place", of: Self.ringOpenedAgainBeneathPane())
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: true),
			oneModule: app.oneModule(reversed: true),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	// MARK: Apps

	enum Loop: String, CaseIterable, CustomTestStringConvertible {
		case hallReceivingLamp
		/// `Room` opens a `Yard`, a library type that receives nothing, whose place takes the `Hall`.
		case hallBehindYard
		/// `Room`’s place takes a `Porch` of the module that closes the loop, which builds the `Hall`.
		case hallBeneathPorch
		/// `Room` receives the lamp too, and hands it to the `Hall` in each round.
		case roomReceivingLampToo
		/// The same, and each call that opens the `Hall` hands it a number, which the `Hall` doesn’t receive from above.
		case hallForwardingNumber
		/// The module of `Hall` sees `Room`, and fills the place itself.
		case hallSeeingRoom
		/// The same, and `Hall` opens `Room` through a `Sendable` instantiator.
		case hallOpeningRoomInSendableFunction
		/// The same, and so does `Room` open `Hall`.
		case bothOpenedInSendableFunction
		/// The module of `Hall` sees `Room`, and fills the place itself. Beside it `Room` opens a `Yard`, which opens a `Room` again.
		case roomLeadingBackToItself
		/// The same, and `Room` opens the `Yard` through a `Sendable` instantiator.
		case roomLeadingBackToItselfInSendableFunction
		/// The same as `roomLeadingBackToItself`, but the `Hall` opens nothing. So the `Room` stands only in the place of the `Gate`.
		case hallLeadingNowhereBesideYard

		var isRoomSeenByHall: Bool {
			switch self {
			case .hallSeeingRoom, .hallOpeningRoomInSendableFunction, .bothOpenedInSendableFunction, .roomLeadingBackToItself, .roomLeadingBackToItselfInSendableFunction, .hallLeadingNowhereBesideYard: true
			case .hallReceivingLamp, .hallBehindYard, .hallBeneathPorch, .roomReceivingLampToo, .hallForwardingNumber: false
			}
		}

		var instantiatorOfRoom: String {
			switch self {
			case .hallOpeningRoomInSendableFunction, .bothOpenedInSendableFunction: "SendableErasedInstantiator"
			case .hallReceivingLamp, .hallBehindYard, .hallBeneathPorch, .roomReceivingLampToo, .hallForwardingNumber, .hallSeeingRoom, .roomLeadingBackToItself, .roomLeadingBackToItselfInSendableFunction, .hallLeadingNowhereBesideYard: "ErasedInstantiator"
			}
		}

		/// The type that the `Yard` opens, or `nil` in an app without one.
		var typeOpenedByYard: (name: String, protocolName: String)? {
			switch self {
			case .hallBehindYard: ("Hall", "Salon")
			case .roomLeadingBackToItself, .roomLeadingBackToItselfInSendableFunction, .hallLeadingNowhereBesideYard: ("Room", "Den")
			case .hallReceivingLamp, .hallBeneathPorch, .roomReceivingLampToo, .hallForwardingNumber, .hallSeeingRoom, .hallOpeningRoomInSendableFunction, .bothOpenedInSendableFunction: nil
			}
		}

		/// What `Room` opens.
		var instantiatorsOfRoom: [String] {
			let hallBuilder = "@Instantiated(fulfilledByType: \"Hall\") public let hallBuilder: ErasedInstantiator<(), any Salon>"
			return switch self {
			case .hallBehindYard: ["@Instantiated(fulfilledByType: \"Yard\") public let courtBuilder: ErasedInstantiator<(), any Court>"]
			case .hallForwardingNumber: ["@Instantiated(fulfilledByType: \"Hall\") public let hallBuilder: ErasedInstantiator<Int, any Salon>"]
			case .hallBeneathPorch: ["@Instantiated(fulfilledByType: \"Porch\") public let courtBuilder: ErasedInstantiator<(), any Court>"]
			case .bothOpenedInSendableFunction: ["@Instantiated(fulfilledByType: \"Hall\") public let hallBuilder: SendableErasedInstantiator<(), any Salon>"]
			case .roomLeadingBackToItself, .hallLeadingNowhereBesideYard: ["@Instantiated(fulfilledByType: \"Yard\") public let courtBuilder: ErasedInstantiator<(), any Court>", hallBuilder]
			case .roomLeadingBackToItselfInSendableFunction: ["@Instantiated(fulfilledByType: \"Yard\") public let courtBuilder: SendableErasedInstantiator<(), any Court>", hallBuilder]
			case .hallReceivingLamp, .roomReceivingLampToo, .hallSeeingRoom, .hallOpeningRoomInSendableFunction: [hallBuilder]
			}
		}

		var testDescription: String {
			rawValue
		}
	}

	typealias Module = (name: String, imports: [String], declarations: [String])

	/// Apps whose features fill one another’s places, in several modules between a base and the module that joins them.
	enum RingOfFeatures: String, CaseIterable, CustomTestStringConvertible {
		/// Four features open one another in a ring, three of them with a number, and see none of the others.
		case ringHandingNumbers
		/// The same ring, where two features see the one before.
		case ringHandingNumbersPartlySeen
		/// A feature receives the lamp behind a `Sendable` instantiator, and another one opens the ring again with a number.
		case ringBehindSendableInstantiator
		/// The first feature is held lazily and stands only in the places of the others, each of which sees those before it.
		case ringStandingInPlaces
		/// The same, where the third feature sees none of the others.
		case ringStandingInPlacesPartlySeen
		/// A loop of two features within the loop of three. A `Sendable` instantiator leads from the inner loop back to the first
		/// feature, which opens the inner one with the builder it was first given.
		case innerRingLeadingBackToFirstFeature
		/// A library of a module that sees the first feature alone builds it, so the ring is entered at that one, whose place is
		/// filled further on. That feature makes the lamp that the last one reads, so its place lacks none.
		case ringOpenedInModuleBetween
		/// The library between sees one more feature, which reads a lamp that the second one makes, and fills a place of the first
		/// feature with it. The builder of that place is the library’s own, so the way back never hands it an older one.
		case ringOpenedInModuleBetweenThatFillsPlace
		/// A library type holds the first feature and opens a type that makes a lamp and opens the feature again. Nothing reads the lamp.
		case featureHeldAgainBeneathTypeMakingLampNobodyReads

		var modules: [Module] {
			let base = ["Base"]
			let features: [Module]
			let porch: String
			let paneReadsLampIfAvailable: Bool
			var declarationsOfBase = [String]()
			switch self {
			case .ringHandingNumbers, .ringHandingNumbersPartlySeen:
				let isPartlySeen = self == .ringHandingNumbersPartlySeen
				let number = "@Forwarded public let number: Int"
				features = [
					("Feature1", base, [feature("Study", "Stair", [opening("Loft", "inside", "ErasedInstantiator<Int, any Gate>")])]),
					("Feature2", base, [feature("Loft", "Gate", [number, opening("Den", "ahead", "ErasedInstantiator<Int, any Way>")])]),
					("Feature3", base + (isPartlySeen ? ["Feature2"] : []), [feature("Den", "Way", [lamp, number, opening("Workshop", "outside", "ErasedInstantiator<Int, any Arch>")])]),
					("Feature4", base + (isPartlySeen ? ["Feature3"] : []), [feature("Workshop", "Arch", [window, number, opening("Study", "right", "ErasedInstantiator<(), any Stair>")])]),
				]
				porch = "@Instantiated public let right: any Stair"
				paneReadsLampIfAvailable = false
			case .ringBehindSendableInstantiator:
				declarationsOfBase = [type("Lodge", "generateDependencyTree: true", holding: ["@Instantiated public let outside: any Way"])]
				features = [
					("Feature1", base, [feature("Study", "Way", ["@Instantiated(onlyIfAvailable: true) public let shade: (any Shade)?", lamp, opening("Den", "inside", "ErasedInstantiator<(), any Stair>")])]),
					("Feature2", base, [feature("Den", "Stair", [window, opening("Workshop", "ahead", "SendableErasedInstantiator<(), any Arch>"), opening("Attic", "down", "ErasedInstantiator<Int, any Gate>")])]),
					("Feature3", base, [
						type("Hall", holding: [opening("Attic", "down", "SendableErasedInstantiator<Int, any Gate>")]),
						feature("Workshop", "Arch", ["@Received(onlyIfAvailable: true) public let lamp: Lamp?", "@Instantiated public let hall: Hall"]),
					]),
					("Feature4", base, [feature("Attic", "Gate", ["@Forwarded public let number: Int", opening("Study", "outside", "ErasedInstantiator<(), any Way>")])]),
				]
				porch = "@Instantiated public let gate: Lodge"
				paneReadsLampIfAvailable = false
			case .ringStandingInPlaces, .ringStandingInPlacesPartlySeen:
				features = [
					("Feature1", base, [feature("Loft", "Way", [lamp, opening("Kitchen", "outside", "ErasedInstantiator<(), any Arch>")])]),
					("Feature2", base + ["Feature1"], [feature("Kitchen", "Arch", [opening("Attic", "inside", "ErasedInstantiator<(), any Gate>"), opening("Loft", "left", "ErasedInstantiator<(), any Way>")])]),
					("Feature3", base + (self == .ringStandingInPlaces ? ["Feature1", "Feature2"] : []), [feature("Attic", "Gate", [window, opening("Loft", "left", "ErasedInstantiator<(), any Way>")])]),
				]
				porch = "@Instantiated public let left: LazilyInstantiated<any Way>"
				paneReadsLampIfAvailable = true
			case .innerRingLeadingBackToFirstFeature:
				features = [
					("Feature1", base, [feature("Study", "Stair", [opening("Den", "ahead", "ErasedInstantiator<(), any Way>")])]),
					("Feature2", base, [feature("Den", "Way", [lampIfAvailable, opening("Study", "inside", "SendableErasedInstantiator<(), any Stair>"), opening("Attic", "down", "ErasedInstantiator<(), any Gate>")])]),
					("Feature3", base, [feature("Attic", "Gate", [lampIfAvailable, window, opening("Den", "back", "ErasedInstantiator<(), any Way>")])]),
				]
				porch = "@Instantiated public let gate: any Stair"
				paneReadsLampIfAvailable = false
			case .ringOpenedInModuleBetween:
				features = [
					("Feature1", base, [feature("Study", "Stair", [lamp, opening("Den", "ahead", "ErasedInstantiator<(), any Way>")])]),
					("Feature2", base, [feature("Den", "Way", [opening("Attic", "down", "ErasedInstantiator<(), any Gate>")])]),
					("Feature3", base, [feature("Attic", "Gate", [lampIfAvailable, window, opening("Study", "back", "ErasedInstantiator<(), any Stair>")])]),
					moduleBetween,
				]
				porch = "@Instantiated public let gate: Lodge"
				paneReadsLampIfAvailable = false
			case .ringOpenedInModuleBetweenThatFillsPlace:
				features = [
					("Feature1", base, [feature("Study", "Stair", [opening("Den", "ahead", "ErasedInstantiator<(), any Way>"), opening("Workshop", "outside", "ErasedInstantiator<(), any Arch>")])]),
					("Feature2", base, [feature("Den", "Way", [lamp, opening("Attic", "down", "ErasedInstantiator<(), any Gate>")])]),
					("Feature3", base, [feature("Attic", "Gate", [window, opening("Study", "back", "ErasedInstantiator<(), any Stair>")])]),
					("Feature4", base, [feature("Workshop", "Arch", [lampIfAvailable])]),
					(moduleBetween.name, moduleBetween.imports + ["Feature4"], moduleBetween.declarations),
				]
				porch = "@Instantiated public let gate: Lodge"
				paneReadsLampIfAvailable = false
			case .featureHeldAgainBeneathTypeMakingLampNobodyReads:
				return featureHeldAgain(isLampRead: false)
			}
			return appModules(joining: features, declarationsOfBase: declarationsOfBase, porch: porch, paneReadsLampIfAvailable: paneReadsLampIfAvailable)
		}

		var testDescription: String {
			rawValue
		}
	}

	/// Apps of three features that see none of the others, each with a loop whose way round hands on a lamp that a place on it
	/// doesn’t. The error for the `Window` names the feature that holds it.
	enum AppOfFeatures: String, CaseIterable, CustomTestStringConvertible {
		/// The feature that reads the lamp fills a place of the first one and opens nothing itself. The way round makes the lamp.
		case readerBesideRing
		/// The first feature opens the second, which leads round a ring with the third as well.
		case ringWithinRing
		/// The same rings, which the library that joins the features opens at two of them, and a fourth feature that reads the lamp.
		case ringsOpenedAtTwoFeatures
		/// Nothing on the way round lacks the lamp where it is read, but the feature that a library type builds itself also stands
		/// in a place of the ring, and the one after it passes a place up.
		case ringWithPlacePassedUp
		/// No ring, but the first feature opens itself again, and what fills its place passes a place up.
		case featureOpeningItself
		/// The second feature of a ring reads the lamp and hands it on, and the last one, which opens the first again, doesn’t.
		case ringEndingInFeatureWithoutLamp
		/// The same, and the last feature opens the second again too.
		case ringWithinRingOnWayRound
		/// The ring that ends in a feature without the lamp, whose first feature a library of a module that sees it alone builds.
		case ringOpenedInModuleBetween
		/// Seven features in a ring, which the library that joins them opens at five of them.
		case ringOpenedAtFiveFeatures
		/// Eleven features in a ring that is entered at the first. The last one opens the second and the third again too, so a ring
		/// of nine lies within the one of ten that is left without the first.
		case ringOfNineWithinRingOnWayRound
		/// Eight features in a ring that is entered at the first. The last one opens the second and the third again too, and the second
		/// makes a lamp. So only the ring of six that starts at the third, beneath both of them, lacks one.
		case ringTwoLevelsDown
		/// A home feature opens each of three tabs, and each of them opens the home again. The library that joins them opens the tabs
		/// and not the home.
		case homeWithTabs
		/// Two features, and a type of the library that joins them, which makes the lamp and opens the first feature again. The
		/// second one reads the lamp.
		case typeMakingLampOnWayRound
		/// The same, and the type opens another one of its library, which makes nothing and opens the first feature.
		case typeMakingLampBehindTypeMakingNone
		/// The same as the first of these, and the library opens its own type first.
		case typeMakingLampOpenedFirst
		/// The same as the last one, and the type opens the feature in a `@Sendable` function.
		case typeMakingLampOpenedFirstAndOpeningInSendableFunction
		/// No loop, but a library type holds the first feature and opens a type of the library that joins the features, which makes
		/// the lamp and opens the first feature again. The third feature reads the lamp.
		case featureHeldAgainBeneathTypeMakingLamp
		/// The second feature sees the first, so its own tree opens it, and comes back to itself through its place. The third one, which
		/// fills the second’s other place, sees both. That place is a `Sendable` builder, which each round hands on as it is.
		case ringInTreeOfCalledFeature
		/// Three such features, each on a ring of its own with the second one.
		case ringsInTreeOfCalledFeature

		var featureWithWindow: (type: String, moduleName: String) {
			switch self {
			case .readerBesideRing: ("Attic", "Feature1")
			case .ringWithinRing: ("Attic", "Feature3")
			case .ringInTreeOfCalledFeature, .ringsInTreeOfCalledFeature: ("Attic", "Feature3")
			case .ringsOpenedAtTwoFeatures: ("Loft", "Feature4")
			case .ringWithPlacePassedUp, .featureOpeningItself: ("Study", "Feature3")
			case .ringEndingInFeatureWithoutLamp, .ringWithinRingOnWayRound, .ringOpenedInModuleBetween, .typeMakingLampOnWayRound, .typeMakingLampBehindTypeMakingNone, .typeMakingLampOpenedFirst, .typeMakingLampOpenedFirstAndOpeningInSendableFunction: ("Den", "Feature2")
			case .ringOpenedAtFiveFeatures: ("Study2", "Feature2")
			case .featureHeldAgainBeneathTypeMakingLamp: ("Loft", "Feature3")
			case .ringOfNineWithinRingOnWayRound: ("Study6", "Feature6")
			case .ringTwoLevelsDown: ("Study4", "Feature4")
			case .homeWithTabs: ("Study2", "Feature2")
			}
		}

		var modules: [Module] {
			let base = ["Base"]
			return switch self {
			case .readerBesideRing: appModules(
					joining: [
						("Feature1", base, [feature("Attic", "Gate", [window, opening("Den", "down", "ErasedInstantiator<(), any Way>"), opening("Study", "left", "ErasedInstantiator<(), any Stair>")])]),
						("Feature2", base, [feature("Den", "Way", [lamp, opening("Attic", "back", "ErasedInstantiator<(), any Gate>")])]),
						("Feature3", base, [feature("Study", "Stair", [lampIfAvailable])]),
					],
					porch: opening("Attic", "gate", "ErasedInstantiator<(), any Gate>"),
					paneReadsLampIfAvailable: true,
				)
			case .ringWithinRing: appModules(
					joining: [
						("Feature1", base, [feature("Study", "Stair", [lampIfAvailable, opening("Den", "ahead", "ErasedInstantiator<(), any Way>")])]),
						("Feature2", base, [feature("Den", "Way", [opening("Study", "inside", "ErasedInstantiator<(), any Stair>"), opening("Attic", "down", "ErasedInstantiator<(), any Gate>")])]),
						("Feature3", base, [feature("Attic", "Gate", [lampIfAvailable, window, opening("Den", "back", "ErasedInstantiator<(), any Way>")])]),
					],
					porch: opening("Study", "gate", "ErasedInstantiator<(), any Stair>"),
					paneReadsLampIfAvailable: false,
				)
			case .ringsOpenedAtTwoFeatures: appModules(
					joining: [
						("Feature1", base, [feature("Study", "Stair", [lampIfAvailable, opening("Den", "ahead", "ErasedInstantiator<(), any Way>")])]),
						("Feature2", base, [feature("Den", "Way", [opening("Study", "inside", "ErasedInstantiator<(), any Stair>"), opening("Attic", "down", "ErasedInstantiator<(), any Gate>"), opening("Loft", "right", "ErasedInstantiator<(), any Arch>")])]),
						("Feature3", base, [feature("Attic", "Gate", [lampIfAvailable, opening("Den", "back", "ErasedInstantiator<(), any Way>")])]),
						("Feature4", base, [feature("Loft", "Arch", [lampIfAvailable, window])]),
					],
					porch: opening("Study", "gate", "ErasedInstantiator<(), any Stair>"), opening("Attic", "up", "ErasedInstantiator<(), any Gate>"),
					paneReadsLampIfAvailable: false,
				)
			case .ringWithPlacePassedUp: appModules(
					joining: [
						("Feature1", base, [feature("Den", "Way", [opening("Attic", "down", "ErasedInstantiator<(), any Gate>")])]),
						("Feature2", base, [feature("Attic", "Gate", ["@Instantiated(onlyIfAvailable: true) public let shade: (any Shade)?", opening("Study", "inside", "ErasedInstantiator<(), any Stair>")])]),
						("Feature3", base, [feature("Study", "Stair", [lampIfAvailable, window, opening("Den", "back", "SendableErasedInstantiator<(), any Way>")])]),
					],
					porch: opening("Den", "gate", "ErasedInstantiator<(), any Way>"),
					paneReadsLampIfAvailable: false,
				)
			case .featureOpeningItself: appModules(
					joining: [
						("Feature1", base, [feature("Den", "Way", [opening("Den", "again", "ErasedInstantiator<(), any Way>"), opening("Attic", "down", "ErasedInstantiator<(), any Gate>")])]),
						("Feature2", base, [feature("Attic", "Gate", ["@Instantiated(onlyIfAvailable: true) public let shade: (any Shade)?", opening("Study", "inside", "ErasedInstantiator<(), any Stair>")])]),
						("Feature3", base, [feature("Study", "Stair", [lampIfAvailable, window])]),
					],
					porch: opening("Den", "gate", "ErasedInstantiator<(), any Way>"),
					paneReadsLampIfAvailable: false,
				)
			case .ringEndingInFeatureWithoutLamp, .ringWithinRingOnWayRound, .ringOpenedInModuleBetween: appModules(
					joining: [
						("Feature1", base, [feature("Study", "Stair", [opening("Den", "ahead", "ErasedInstantiator<(), any Way>")])]),
						("Feature2", base, [feature("Den", "Way", [lampIfAvailable, window, opening("Attic", "down", "ErasedInstantiator<(), any Gate>")])]),
						("Feature3", base, [feature("Attic", "Gate", [opening("Study", "back", "ErasedInstantiator<(), any Stair>")] + (self == .ringWithinRingOnWayRound ? [opening("Den", "up", "ErasedInstantiator<(), any Way>")] : []))]),
					] + (self == .ringOpenedInModuleBetween ? [moduleBetween] : []),
					declarationsOfBase: self == .ringOpenedInModuleBetween ? [] : moduleBetween.declarations,
					porch: "@Instantiated public let gate: Lodge",
					paneReadsLampIfAvailable: false,
				)
			case .ringOpenedAtFiveFeatures: SafeDIToolLibraryLoopPlaceNothingCanFillTests.modulesOfManyFeatures(eachOpening: [[2], [3], [4], [5], [6], [7], [1]], openedAt: [1, 4, 5, 6, 7])
			case .ringOfNineWithinRingOnWayRound: SafeDIToolLibraryLoopPlaceNothingCanFillTests.modulesOfManyFeatures(eachOpening: (2...11).map { [$0] } + [[1, 2, 3]], openedAt: [1], featuresWithWindow: [6])
			case .ringTwoLevelsDown: SafeDIToolLibraryLoopPlaceNothingCanFillTests.modulesOfManyFeatures(eachOpening: (2...8).map { [$0] } + [[1, 2, 3]], openedAt: [1], featuresWithWindow: [4], featureMakingLamp: 2)
			case .homeWithTabs: SafeDIToolLibraryLoopPlaceNothingCanFillTests.modulesOfManyFeatures(eachOpening: [[2, 3, 4], [1], [1], [1]], openedAt: [2, 3, 4])
			case .typeMakingLampOnWayRound: SafeDIToolLibraryLoopPlaceNothingCanFillTests.ringThroughTypeMakingLamp()
			case .typeMakingLampBehindTypeMakingNone: SafeDIToolLibraryLoopPlaceNothingCanFillTests.ringThroughTypeMakingLamp(stageCount: 1, stagesMakeValues: false)
			case .typeMakingLampOpenedFirst: SafeDIToolLibraryLoopPlaceNothingCanFillTests.ringThroughTypeMakingLamp(isOpenedFirst: true)
			case .typeMakingLampOpenedFirstAndOpeningInSendableFunction: SafeDIToolLibraryLoopPlaceNothingCanFillTests.ringThroughTypeMakingLamp(isOpenedFirst: true, opensInSendableFunction: true)
			case .featureHeldAgainBeneathTypeMakingLamp: SafeDIToolLibraryLoopPlaceNothingCanFillTests.featureHeldAgain()
			case .ringInTreeOfCalledFeature: SafeDIToolLibraryLoopPlaceNothingCanFillTests.ringInTreeOfCalledFeature()
			case .ringsInTreeOfCalledFeature: SafeDIToolLibraryLoopPlaceNothingCanFillTests.ringInTreeOfCalledFeature(studyCount: 3)
			}
		}

		var testDescription: String {
			rawValue
		}
	}

	/// Three features that open one another in a ring, the last one by the name that the `Lodge` opens the first by. `Den` opens
	/// `Attic` through a `Sendable` instantiator, and reads the lamp that `Attic` makes.
	private static func ringOpenedByOneName(makingLamp: Bool) -> [Module] {
		appModules(
			joining: [
				("Feature1", ["Base"], [feature("Study", "Stair", [window, opening("Den", "ahead", "ErasedInstantiator<(), any Way>")])]),
				("Feature2", ["Base"], [feature("Den", "Way", (makingLamp ? [lampIfAvailable] : []) + [opening("Attic", "down", "SendableErasedInstantiator<(), any Gate>")])]),
				("Feature3", ["Base"], [feature("Attic", "Gate", (makingLamp ? [lamp] : []) + [opening("Study", "outside", "ErasedInstantiator<(), any Stair>")])]),
			],
			declarationsOfBase: moduleBetween.declarations,
			porch: "@Instantiated public let gate: Lodge",
			paneReadsLampIfAvailable: true,
		)
	}

	/// Two features and the `Attic` of the library that joins them in a ring: `Study` opens `Den`, `Den` opens `Attic`, and `Attic`,
	/// which makes a lamp, opens `Study` again, by way of `stageCount` stages that make a lamp too, unless `stagesMakeValues` is
	/// `false`. `Den` reads the lamp and holds the `Shelf`, another type of that library, which has the window.
	private static func ringThroughTypeMakingLamp(isOpenedFirst: Bool = false, opensInSendableFunction: Bool = false, stageCount: Int = 0, stagesMakeValues: Bool = true) -> [Module] {
		let instantiator = opensInSendableFunction ? "SendableErasedInstantiator" : "ErasedInstantiator"
		func openingAfterStage(_ index: Int) -> String {
			index == stageCount ? opening("Study", "back", "\(instantiator)<(), any Stair>") : opening("Stage\(index)", "next", "\(instantiator)<(), any Step\(index)>")
		}
		return appModules(
			joining: [
				("Feature1", ["Base"], [feature("Study", "Stair", [opening("Den", "ahead", "ErasedInstantiator<(), any Way>")])]),
				("Feature2", ["Base"], [feature("Den", "Way", [lampIfAvailable, "@Instantiated public let inside: any Shade", opening("Attic", "down", "SendableErasedInstantiator<(), any Gate>")])]),
			],
			declarationsOfBase: (0..<stageCount).map { "public protocol Step\($0): Sendable {}" },
			declarationsOfJoined: [
				type("Shelf", "fulfillingAdditionalTypes: [(any Shade).self]", conformingTo: "Shade", holding: [window]),
				type("Attic", "fulfillingAdditionalTypes: [(any Gate).self]", conformingTo: "Gate", holding: [lamp, openingAfterStage(0)]),
			] + (0..<stageCount).map { index in
				type("Stage\(index)", "fulfillingAdditionalTypes: [(any Step\(index)).self]", conformingTo: "Step\(index)", holding: (stagesMakeValues ? [lamp] : []) + [openingAfterStage(index + 1)])
			},
			porch: isOpenedFirst ? opening("Attic", "gate", "ErasedInstantiator<(), any Gate>") : opening("Study", "gate", "ErasedInstantiator<(), any Stair>"),
			paneReadsLampIfAvailable: false,
		)
	}

	/// Two features and the `Attic` of the library that joins them in a ring. `Den` has a place for a `Shelf` of that library, which
	/// has one for the `Pane`, and the `Pane` opens an `Attic` too.
	private static func ringOpenedAgainBeneathPane() -> [Module] {
		let atticOpened = opening("Attic", "down", "ErasedInstantiator<(), any Gate>")
		return appModules(
			joining: [
				("Feature1", ["Base"], [feature("Study", "Stair", [opening("Den", "ahead", "ErasedInstantiator<(), any Way>")])]),
				("Feature2", ["Base"], [feature("Den", "Way", [atticOpened, "@Instantiated(onlyIfAvailable: true) public let shade: (any Shade)?"])]),
			],
			declarationsOfJoined: [
				type("Shelf", "fulfillingAdditionalTypes: [(any Shade).self]", conformingTo: "Shade", holding: [window]),
				type("Attic", "fulfillingAdditionalTypes: [(any Gate).self]", conformingTo: "Gate", holding: [opening("Study", "back", "ErasedInstantiator<(), any Stair>"), lamp]),
			],
			porch: opening("Study", "gate", "ErasedInstantiator<(), any Stair>"),
			paneReadsLampIfAvailable: false,
			paneOpens: [atticOpened],
		)
	}

	/// The `Lodge` holds a `Study` and opens an `Attic` of the library that joins the features. The `Attic` makes a lamp and opens a
	/// `Study` again. `Study` opens `Den`, which holds a `Loft` with the window.
	private static func featureHeldAgain(isLampRead: Bool = true) -> [Module] {
		appModules(
			joining: [
				("Feature1", ["Base"], [feature("Study", "Stair", [opening("Den", "ahead", "SendableErasedInstantiator<(), any Way>")])]),
				("Feature2", ["Base"], [feature("Den", "Way", ["@Instantiated public let inside: any Arch"])]),
				("Feature3", ["Base"], [feature("Loft", "Arch", [window] + (isLampRead ? [lampIfAvailable] : []))]),
				("Middle", ["Base", "Feature1"], [
					type("Lodge", "generateDependencyTree: true", holding: ["@Instantiated public let study: any Stair", opening("Attic", "outside", "ErasedInstantiator<(), any Gate>")]),
				]),
			],
			declarationsOfJoined: [
				type("Attic", "fulfillingAdditionalTypes: [(any Gate).self]", conformingTo: "Gate", holding: [lamp, opening("Study", "back", "SendableErasedInstantiator<(), any Stair>")]),
			],

			porch: "@Instantiated public let gate: Lodge",
			paneReadsLampIfAvailable: false,
		)
	}

	/// Four features in a ring: `Workshop` opens `Attic` and `Study`, `Attic` holds a `Study`, `Study` receives the lamp and opens
	/// `Loft`, and `Loft`, which sees the first two, opens `Workshop` again. `Entry` opens `Workshop` from outside the ring.
	private static func ringEnteredBySamePlace(seenByEntry: [String]) -> [Module] {
		appModules(
			joining: [
				("Feature1", ["Base"], [feature("Workshop", "Way", [opening("Attic", "inside", "ErasedInstantiator<(), any Stair>"), opening("Study", "ahead", "ErasedInstantiator<(), any Arch>")])]),
				("Feature2", ["Base"], [feature("Attic", "Stair", [window, "@Instantiated public let ahead: any Arch"])]),
				("Feature3", ["Base"], [feature("Study", "Arch", ["@Received public let lamp: Lamp", opening("Loft", "down", "ErasedInstantiator<(), any Gate>")])]),
				("Feature4", ["Base", "Feature1", "Feature2"], [feature("Loft", "Gate", [opening("Workshop", "right", "ErasedInstantiator<(), any Way>")])]),
				("Middle", ["Base"] + seenByEntry, [type("Entry", "generateDependencyTree: true", holding: [opening("Workshop", "outside", "ErasedInstantiator<(), any Way>")])]),
			],
			porch: "@Instantiated public let gate: Entry",
			paneReadsLampIfAvailable: true,
		)
	}

	/// Four features in a ring: `Loft`, which sees the next two, opens a `Den`, the `Den` a `Study`, and both open an `Attic`, which
	/// makes a lamp and opens a `Loft` again. `Entry` opens the `Den` from outside the ring.
	private static func ringEnteredAheadOfCarrier(paneReadsLamp: Bool) -> [Module] {
		appModules(
			joining: [
				("Feature4", ["Base"], [feature("Attic", "Arch", [opening("Loft", "down", "ErasedInstantiator<(), any Gate>"), lamp])]),
				("Feature3", ["Base"], [feature("Study", "Stair", [window, opening("Attic", "ahead", "ErasedInstantiator<(), any Arch>"), lampIfAvailable])]),
				("Feature2", ["Base"], [feature("Den", "Way", [opening("Study", "inside", "ErasedInstantiator<(), any Stair>"), opening("Attic", "ahead", "ErasedInstantiator<(), any Arch>")])]),
				("Feature1", ["Base", "Feature2", "Feature3"], [feature("Loft", "Gate", ["@Instantiated public let right: Instantiator<Den>"])]),
				("Middle", ["Base", "Feature2", "Feature3"], [type("Entry", "generateDependencyTree: true", holding: [opening("Den", "outside", "ErasedInstantiator<(), any Way>")])]),
			],
			porch: "@Instantiated public let gate: Entry",
			paneReadsLampIfAvailable: true,
			paneReadsLamp: paneReadsLamp,
		)
	}

	/// `Den` opens `studyCount` types like `Study1` and an `Attic`, and each of them, which receives the lamp, opens a `Den` again. The
	/// module of `Den` sees all but the `Attic`, whose own module sees them all and holds a window.
	private static func ringInTreeOfCalledFeature(studyCount: Int = 1, paneReadsLampIfAvailable: Bool = false) -> [Module] {
		let studies = (1...studyCount).map { (name: "Study\($0)", protocolName: "Stair\($0)", label: "inside\($0)") }
		return appModules(
			joining: [
				("Feature1", ["Base"], studies.map { feature($0.name, $0.protocolName, [lampIfAvailable, opening("Den", "ahead", "ErasedInstantiator<(), any Way>")]) }),
				("Feature2", ["Base", "Feature1"], [feature("Den", "Way", studies.map { opening($0.name, $0.label, "SendableErasedInstantiator<(), any \($0.protocolName)>") } + [opening("Attic", "down", "SendableErasedInstantiator<(), any Gate>")])]),
				("Feature3", ["Base", "Feature1", "Feature2"], [feature("Attic", "Gate", [window, opening("Den", "back", "ErasedInstantiator<(), any Way>")])]),
			],
			declarationsOfBase: studies.map { "public protocol \($0.protocolName): Sendable {}" },
			porch: opening("Study1", "gate", "ErasedInstantiator<(), any Stair1>"),
			paneReadsLampIfAvailable: paneReadsLampIfAvailable,
		)
	}

	private static let window = "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"
	private static let lamp = "@Instantiated public let lamp: Lamp"
	private static let lampIfAvailable = "@Received(onlyIfAvailable: true) public let lamp: Lamp?"

	/// The module of a `Lodge` that opens the first feature of a ring and sees none of the others.
	private static let moduleBetween: Module = ("Middle", ["Base", "Feature1"], [
		type("Lodge", "generateDependencyTree: true", holding: [opening("Study", "outside", "ErasedInstantiator<(), any Stair>")]),
	])

	private static func feature(_ name: String, _ protocolName: String, _ declarations: [String]) -> String {
		type(name, "generateDependencyTree: true, fulfillingAdditionalTypes: [(any \(protocolName)).self]", conformingTo: protocolName, holding: declarations)
	}

	private static func opening(_ name: String, _ label: String, _ instantiator: String) -> String {
		"@Instantiated(fulfilledByType: \"\(name)\") public let \(label): \(instantiator)"
	}

	/// The modules of features that open one another by number. Those that hold a window read the lamp
	/// unless told otherwise.
	private static func modulesOfManyFeatures(eachOpening featuresOpened: [[Int]], openedAt firstFeatures: [Int], featuresWithWindow: Set<Int> = [2], featuresReadingLamp: Set<Int>? = nil, featureMakingLamp: Int? = nil, paneReadsLampIfAvailable: Bool = false) -> [Module] {
		func opening(_ feature: Int) -> String {
			Self.opening("Study\(feature)", "study\(feature)Builder", "ErasedInstantiator<(), any Stair\(feature)>")
		}
		let features: [Module] = featuresOpened.enumerated().map { index, featuresOpened in
			let declarations = ((featuresReadingLamp ?? featuresWithWindow).contains(index + 1) ? [lampIfAvailable] : []) + (featuresWithWindow.contains(index + 1) ? [window] : []) + (index + 1 == featureMakingLamp ? [lamp] : []) + featuresOpened.map(opening)
			return ("Feature\(index + 1)", ["Base"], [feature("Study\(index + 1)", "Stair\(index + 1)", declarations)])
		}
		return appModules(
			joining: features,
			declarationsOfBase: features.indices.map { "public protocol Stair\($0 + 1): Sendable {}" } + [
				type("Lodge", "generateDependencyTree: true", holding: firstFeatures.map(opening)),
			],
			porch: "@Instantiated public let gate: Lodge",
			paneReadsLampIfAvailable: paneReadsLampIfAvailable,
		)
	}

	/// The modules of features, with a base beneath them, a library that joins them in its `Porch`, and an app that fills the
	/// `Window` with a `Pane` that reads the lamp, or nothing.
	private static func appModules(joining features: [Module], declarationsOfBase: [String] = [], declarationsOfJoined: [String] = [], porch: String..., paneReadsLampIfAvailable: Bool, paneReadsLamp: Bool = true, paneOpens: [String] = []) -> [Module] {
		let seenByJoined = ["Base"] + features.map(\.name)
		let porch = type("Porch", "generateDependencyTree: true", holding: porch)
		let valueReadByPane = paneReadsLampIfAvailable ? lampIfAvailable : "@Received public let lamp: Lamp"
		let pane = type("Pane", "fulfillingAdditionalTypes: [(any Window).self]", conformingTo: "Window", holding: paneReadsLamp ? [valueReadByPane] + paneOpens : [])
		let protocols = ["Window", "Shade", "Way", "Gate", "Arch", "Stair"].map { "public protocol \($0): Sendable {}" }.joined(separator: "\n")
		let base: Module = ("Base", [], [protocols, type("Lamp", holding: [])] + declarationsOfBase)
		let joined: Module = ("Joined", seenByJoined, declarationsOfJoined + [porch])
		let app: Module = ("App", seenByJoined + ["Joined"], [pane, type("Root", "isRoot: true", holding: [lamp, "@Instantiated public let porch: Porch"])])
		return [base] + features + [joined, app]
	}

	private static func app(_ loop: Loop) -> LibraryOwnTreeApp {
		let lampIfAvailable = "@Received(onlyIfAvailable: true) public let lamp: Lamp?"
		let hall = type("Hall", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Salon).self]", conformingTo: "Salon", holding: [
			"@Instantiated(onlyIfAvailable: true) public let window: (any Window)?",
			lampIfAvailable,
		] + (loop == .hallForwardingNumber ? ["@Forwarded public let number: Int"] : []) + (loop == .hallLeadingNowhereBesideYard ? [] : [
			"@Instantiated(fulfilledByType: \"Room\") public let roomBuilder: \(loop.instantiatorOfRoom)<(), any Den>",
		]))
		let yards = loop.typeOpenedByYard == nil ? [] : ["Yards"]
		let yardsSeenByRoom = loop.isRoomSeenByHall ? yards : []
		var modules: [Module] = [
			("Plans", [], [
				["Window", "Den", "Salon", "Court"].map { "public protocol \($0): Sendable {}" }.joined(separator: "\n"),
				type("Lamp", holding: []),
				type("Gate", "generateDependencyTree: true", holding: ["@Instantiated(fulfilledByType: \"Room\") public let roomBuilder: ErasedInstantiator<(), any Den>"]),
			]),
			("Rooms", yardsSeenByRoom + ["Plans"], [
				type("Room", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Den).self]", conformingTo: "Den", holding: ([.roomReceivingLampToo, .hallForwardingNumber].contains(loop) ? [lampIfAvailable] : []) + loop.instantiatorsOfRoom),
			]),
			("Halls", yardsSeenByRoom + ["Plans"] + (loop.isRoomSeenByHall ? ["Rooms"] : []), [hall]),
			("Towns", yards + ["Plans", "Rooms", "Halls"], (loop == .hallBeneathPorch ? [
				type("Porch", "fulfillingAdditionalTypes: [(any Court).self]", conformingTo: "Court", holding: ["@Instantiated public let hall: Hall"]),
			] : []) + [
				type("Town", "generateDependencyTree: true", holding: ["@Instantiated public let gate: Gate"]),
			]),
			("App", yards + ["Plans", "Rooms", "Halls", "Towns"], [
				type("Pane", "fulfillingAdditionalTypes: [(any Window).self]", conformingTo: "Window", holding: ["@Received public let lamp: Lamp"]),
				type("Root", "isRoot: true", holding: ["@Instantiated public let lamp: Lamp", "@Instantiated public let town: Town"]),
			]),
		]
		if let typeOpenedByYard = loop.typeOpenedByYard {
			let yard = type("Yard", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Court).self]", conformingTo: "Court", holding: [
				"@Instantiated(fulfilledByType: \"\(typeOpenedByYard.name)\") public let \(typeOpenedByYard.name.lowercased())Builder: ErasedInstantiator<(), any \(typeOpenedByYard.protocolName)>",
			])
			modules.insert(("Yards", ["Plans"], [yard]), at: 1)
		}
		return app(named: loop.rawValue, of: modules)
	}

	private static func app(named name: String, of modules: [Module]) -> LibraryOwnTreeApp {
		let text = modules.flatMap { module in
			["// module: \(module.name) package: Town"] + module.imports.map { "import \($0)" } + module.declarations
		}.joined(separator: "\n")
		var app = LibraryOwnTreeApp(name: "loop-refused-before-\(name)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		app.dependsOnlyOnImports = true
		return app
	}

	private static func type(_ name: String, _ arguments: String = "", conformingTo protocols: String = "", holding declarations: [String]) -> String {
		let properties = declarations.map { $0.split(separator: " let ", maxSplits: 1)[1].split(separator: ": ", maxSplits: 1) }
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
		public final class \(name): Instantiable\(protocols.isEmpty ? "" : ", \(protocols)"), @unchecked Sendable {
			public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
		\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
		}
		"""
	}

	/// The number of the first line of `moduleName`’s file, or of `type` in it, that holds `declaration`.
	private static func line(of declaration: String, ofType type: String = "", in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		let lines = content.split(separator: "\n", omittingEmptySubsequences: false)
		let start = type.isEmpty ? 0 : lines.firstIndex { $0.contains("class \(type):") }!
		return lines[start...].firstIndex { $0.contains(declaration) }! + 1
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
