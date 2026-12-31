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

/// A library type's own tree, written in the module that declares the library, against the same types in one module: what
/// `Root()` builds, and which instances it keeps alive, with the library's places filled by the app, its loops, the libraries
/// it builds, and the values it declares or receives. Each app is judged with its properties as written and with every type's
/// properties in reverse, since a value must never depend on which property a type declares first. A shape that should work
/// compiles the generated code and runs it, in a process of its own, so that an app that traps fails its test alone.
struct SafeDIToolLibraryOwnTreeAgainstOneModuleTests: ~Copyable {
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

	@Test(arguments: fillsThatBuildTheLibraryAgain, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheReadBeneathTheValueBeingBuiltNothing_whenFillBuildsTheLibraryAgainBeneathThatValue(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: levelsInHand, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachBuilderItsOwnLevel_whenLibraryHoldsBuilderBesideLoop(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: loopsEnteredTwice, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsLoopAsOneModuleDoes_whenTwoWaysLeadIntoLoopWithOpenPlace(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundItsOwnBuilders_whenFillsBuildTheLibraryAgainPlainlyAndBeneathSendableBuilder(reversed: Bool) async throws {
		// `Top` opens the loop outside every `@Sendable` function, and its own function reads the plain builder it is handed,
		// although a way around the loop leads through a `Sendable` one.
		try await expectSameValuesAsOneModule(Self.app("loop-entered-plainly-with-sendable-way-around"), reversed: reversed)
	}

	@Test(arguments: valuesOfOneRoute, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsRoute_whenOnlyOneRouteToThePlaceHoldsTheValueReadOnlyIfAvailable(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: labelsLikeGeneratedNames, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheLibrarysValue_whenItsLabelReadsLikeGeneratedName(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsBuilderBuiltWhereItIsCalled_whenLibraryBuildsNearerBuilderOfTheFill(reversed: Bool) async throws {
		// Not claimed by the rewrite: where `Panel`’s builder is not built, it keeps 2.4.6's error. `DefaultWidget` asks for a
		// builder of another type, which one module hands it `nil` for, so no message names it as the reader.
		let error = try #require(await messages(ofRunning: Self.nearerBuilder.modules(reversed: reversed)))
		#expect(error == Self.nearerBuilderRejection)
	}

	@Test(arguments: librariesThatBuildLibraries, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheOuterLibrarysValue_whenLibraryBuildsLibraryOfItsModule(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachLibraryItsOwnValue_whenTwoLibrariesOfOneModuleBuildOneType(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app("two-libraries-build-one-type"), reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueBuiltAfterPlace_whenLibraryDeclaresTheValueAfterThePlaceThatReadsIt(reversed: Bool) async throws {
		// A deliberate limit: one module reads the value where it stands, and a library cannot know that a fill reads it.
		let error = try #require(await messages(ofRunning: Self.app("declared-not-handed").modules(reversed: reversed)))
		#expect(error == (reversed ? Self.declaredNotHandedReversedRejection : Self.declaredNotHandedRejection))
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsPath_whenLibraryReachesOnePlaceOverTwoPaths(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app("plain"), reversed: reversed)
	}

	@Test(arguments: shapesRefusedWhenSplit, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillWhatOneModuleHands_whenOneModuleBuildsTheShape(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: eagerForms, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsDependencyCycle_whenShapeIsBuiltEagerly(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		let error = try #require(await messages(ofRunning: app.modules(reversed: reversed)))
		#expect(error.first == app.rejection(reversed: reversed))
	}

	@Test(arguments: loopsAbovePlace, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillWhatOneModuleHands_whenLoopFunctionTakesOtherParametersAtEachPlace(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	/// A builder must never hold the level that holds the builder: whatever it keeps goes once the last builder is dropped,
	/// with a builder kept from each of two rounds and dropped one after the other.
	@Test(arguments: loopsWhoseFillAloneReadsTheirValue, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_letsGoOfEachRoundsValue_whenLastBuilderThatHoldsItIsDropped(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var app = app
		app.openedValues = """
		{ () -> [String] in
			final class Weak {
				weak var tag: Tag?
				init(_ tag: Tag) { self.tag = tag }
			}
			var tags = [Weak]()
			var firstBuilder: Instantiator<B>?
			var secondBuilder: Instantiator<B>?
			do {
				let hub = Root().hub
				tags.append(Weak(hub.tag))
				firstBuilder = hub.a.bBuilder
				let first = hub.a.bBuilder.instantiate()
				tags.append(Weak(first.tag))
				secondBuilder = first.aBuilder.instantiate().bBuilder
				let second = secondBuilder!.instantiate()
				tags.append(Weak(second.tag))
			}
			firstBuilder = nil
			let hubsTag = tags[0].tag == nil ? "gone" : "kept"
			secondBuilder = nil
			return [hubsTag] + tags.map { $0.tag == nil ? "gone" : "kept" }
		}()
		"""
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges only what compiles"), arguments: sendableFamilyWithValueNotSendable, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNothingThatRuns_whenOneModuleCannotCaptureTheValueInSendableFunction(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		// One module captures the value in the `@Sendable` function and doesn't compile; the split app may be refused or
		// generate code that fails alike, but never builds.
		let oneModule = try await executeSafeDIToolMultiModuleTest(modules: app.oneModule(reversed: reversed), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		#expect(try #require(oneModule.compilation).failure != nil)
		do {
			let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
			#expect(try #require(output.compilation).failure != nil)
		} catch is SafeDIToolMultiModuleTestError {}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsInternalType_whenFillBuildsLibraryTypeThatBuildsInternalType(reversed: Bool) async throws {
		// A deliberate limit: the app can't name the library's internal type, which one module builds.
		let error = try #require(await messages(ofRunning: Self.app("internal-type-beneath-fill").modules(reversed: reversed)))
		#expect(error.filter { $0.hasPrefix("error: ") || $0.hasPrefix("note: ") } == Self.internalTypeRejection)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesCodeThatCompiles_whenLibraryNestsFunctionsPerPathAndRootIsIsolatedToGlobalActor(reversed: Bool) async throws {
		// 200102's root is isolated to a global actor, which the comparator's probes, run on the main actor, cannot build, so
		// this app is judged by its generated code compiling alone.
		_ = try await executeSafeDIToolMultiModuleTest(modules: FrozenApp(seed: "200102").modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
	}

	@Test(arguments: ["200116", "200740"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLibraryNestsFunctionsPerPathTextRewriteCannotMerge(seed: String, reversed: Bool) async throws {
		let app = FrozenApp(seed: seed)
		var files = [URL]()
		defer { filesToDelete += files }
		try await Self.compareWithOneModule(name: seed, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: seed == "200740" ? Self.limitsOfManyLoops : .loopsOfBuildersFuzzerGraph.tellingContextsApart(byCalls: 3), filesToDelete: &files)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenFillInSendableBuilderReadsLibrarysValueInstantiatedPlainly() async throws {
		// 101071 is refused with its properties in reverse, as one module too.
		let app = FrozenApp(seed: "101071", from: libraryOwnTreeFrozenBlockers)
		try await Self.compareWithOneModule(name: app.seed, modules: app.modules(reversed: false), oneModule: app.oneModule(reversed: false), probe: app.probe, limits: .loopsOfBuildersFuzzerGraph, filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlacesOfFillToSendableBuilders_whenCalledLibrarysLoopGoesThroughSendableBuilder() async throws {
		// `App` fills a place of `Billing` with a type that has places of its own, which `Top` fills, and `Billing`’s own loop
		// goes through a `Sendable` builder. The last release passes `nil` for that builder’s places and doesn’t compile. With
		// its properties in reverse the app is refused, as the last release refuses it.
		let app = FrozenApp(seed: "200786", from: libraryOwnTreeFrozenBlockers)
		try await Self.compareWithOneModule(name: app.seed, modules: app.modules(reversed: false), oneModule: app.oneModule(reversed: false), probe: app.probe, limits: Self.limitsOfManyLoops, filesToDelete: &filesToDelete)
	}

	// MARK: Apps

	private static let refusedAsByLastRelease = "The last release refuses this app with an error that says what to change, and this version still does; one module builds it."

	/// filled-1-739 and filled-1-686 of the fuzzer's matrix: a fill of `Top`'s `x` builds the library `S`, which reads `x`
	/// only if available; one module hands it `nil`, since `x` is still being built there. `Main` calls `Top`.
	private static let fillsThatBuildTheLibraryAgain = ["filled-1-739", "filled-1-686"].map { app($0) }

	/// A fill of one place of a library binds `mark` and builds another library of that library again, whose own fill builds a
	/// lamp that reads `mark` only if available: the lamp gets it there and nothing where the first library builds the other
	/// one itself. In the second app the library that holds them all binds a `mark` too, which reaches both.
	private static let valuesOfOneRoute = [
		app("value-of-one-route-read-only-if-available"),
		app("value-of-one-route-read-only-if-available-bound-above-too"),
	]

	/// The two apps of "levels in hand": a library type holds a builder beside a loop. They work today and guard the rewrite.
	private static let levelsInHand = [
		app("levels-in-hand-plain-builder-beside-loop"),
		app("levels-in-hand-sendable-builder-beside-plain-loop"),
	]

	/// Screens that lead to one another, with an open place on one of them: a list whose detail and editor both open a
	/// summary that leads back to the list under another name, and a list and a detail that lead to each other, which the
	/// library enters at both. In the last, a gallery fills a place of another library, and the loop it is on holds a
	/// `Sendable` builder: the library enters the loop at the album too. In the one after it, two libraries build each other
	/// behind `Sendable` builders, and the type that fills a place of one builds that one again.
	private static let loopsEnteredTwice = [
		app("loop-closed-under-other-name"),
		app("loop-with-two-entrances"),
		app("loop-with-sendable-builder-entered-through-another-library"),
		app("loop-of-sendable-library-builders-whose-fill-builds-one-again"),
	]

	/// A library declares a value and builds a holder, whose place the app fills with a type that receives the value beside
	/// one the holder hands: the value’s label is, or starts, a name the app’s code takes the holder’s values under.
	private static let labelsLikeGeneratedNames = [
		app("library-value-label-starts-a-generated-name"),
		app("library-value-label-is-a-generated-name"),
	]

	/// A fill of a library reached through a library of another module reads a builder the library is building where it calls
	/// the fill's builder. 2.4.6 refuses it in both orders.
	private static let nearerBuilder = app("nearer-builder-erased_panelpass_othertype_decl_mid")

	/// What `generate` refuses `nearerBuilder` with, in both orders.
	private static let nearerBuilderRejection = [
		"error: SafeDI cannot generate the dependency tree of `Panel`: its tree receives `detailBuilder` as `detailBuilder: ErasedInstantiator<(), any Detail>` on `Panel` and `detailBuilder: Instantiator<Other>?` on `DefaultWidget`, and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Rename one of the properties, or @Instantiated one of them inside the tree.",
		"note: `Panel` receives `detailBuilder: ErasedInstantiator<(), any Detail>` here.",
		"note: `DefaultWidget` receives `detailBuilder: Instantiator<Other>?` here.",
		"error: `Panel` receives `detailBuilder: ErasedInstantiator<(), any Detail>`, which `Screen`’s tree is building where it calls the builder for `Screen`’s `detailBuilder: ErasedInstantiator<(), any Detail>` (`detailBuilder` of `defaultDetail_DetailBuilder`). Inline, `Panel` can get an instantiator of its own, made from the function `Screen`’s initializer declares for `detailBuilder`, which code generated outside module `Feature` cannot refer to. Move `DefaultDetail` and the types it instantiates to module `Feature` or a module that `Feature` lists among its SafeDI dependencies.",
		"note: `Screen` instantiates `detailBuilder: ErasedInstantiator<(), any Detail>` here.",
	]

	/// A library declares a value and builds another library of its module whose place the app fills with a type that reads
	/// it; in `inner-library-value-declared` the app builds the inner library itself too, beneath a type of its own.
	private static let librariesThatBuildLibraries = [
		app("inner-library-value-declared", openUntil: refusedAsByLastRelease, rejection: "error: `DefaultDetail` receives `session: Session?`, which `Screen` builds where it calls `Section`, but `Screen` passes the builder for `Section`’s `detail: any Detail` (`detail` of `defaultDetail_DetailBuilder`) on from its own caller, which cannot hand it `Screen`’s values. Declare `@Received(onlyIfAvailable: true) let session: Session?` on `Section`, so SafeDI hands it to the builder, or move `DefaultDetail` to module `Lib` or a module that `Lib` lists among its SafeDI dependencies, so `Screen` fills the builder itself."),
		app("library-builds-library-of-its-module", openUntil: refusedAsByLastRelease, rejection: "error: `Fill` receives `token: Token?`, which `Lib1` builds where it calls `Lib2`, but `Lib1` passes the builder for `Shared`’s `hole: any V` (`hole` of `fill_VBuilder`) on from its own caller, which cannot hand it `Lib1`’s values. Declare `@Received(onlyIfAvailable: true) let token: Token?` on `Lib2`, so SafeDI hands it to the builder, or move `Fill` to module `Lib` or a module that `Lib` lists among its SafeDI dependencies, so `Lib1` fills the builder itself."),
	]

	/// What `generate` refuses `declared-not-handed` with, as written.
	private static let declaredNotHandedRejection = [
		"error: `Fill` receives `token: Token?`, which `A` builds only after `Lib`’s tree calls the builder for `Shared`’s `hole: any V` (`hole` of `fill_VBuilder`), so SafeDI does not hand it to that builder. Move `Fill` to module `Lib` or a module that `Lib` lists among its SafeDI dependencies.",
		"note: `A` declares `token: Token` here.",
		"error: `Fill` receives `token: Token?`, which `Lib`’s tree builds only after it calls the builder for `Shared`’s `hole: any V` (`hole` of `fill_VBuilder`), so SafeDI does not hand it to that builder. Move `Fill` to module `Lib` or a module that `Lib` lists among its SafeDI dependencies.",
		"note: `Lib` declares `token: Token` here.",
	]

	/// What `generate` refuses `declared-not-handed` with, every type's properties in reverse.
	private static let declaredNotHandedReversedRejection = [
		"error: `Fill` receives `token: Token?`, which `A` builds only after `Lib`’s tree calls the builder for `Shared`’s `hole: any V` (`hole` of `fill_VBuilder`), so SafeDI does not hand it to that builder. Move `Fill` to module `Lib` or a module that `Lib` lists among its SafeDI dependencies.",
		"note: `A` declares `token: Token` here.",
		"error: `Fill` receives `token: Token?`, which `Lib`’s dependency tree builds after `b`, since `Token` requires `shared`, which carries another builder, so SafeDI does not hand it to the builder for `Shared`’s `hole: any V` (`hole` of `fill_VBuilder`). Declare `token` before `b` in `Lib`, or move `Fill` to module `Lib` or a module that `Lib` lists among its SafeDI dependencies.",
		"note: `Lib` declares `token: Token` here.",
		"error: `Fill` receives `token: Token?`, which `Lib`’s tree builds only after it calls the builder for `Shared`’s `hole: any V` (`hole` of `fill_VBuilder`), so SafeDI does not hand it to that builder. Move `Fill` to module `Lib` or a module that `Lib` lists among its SafeDI dependencies.",
		"note: `Lib` declares `token: Token` here.",
	]

	/// Shapes 2.4.6 refuses when split and builds in one module: a loop reopened beneath the place's type (`loop`), a fill that
	/// builds a type being built above it (`closes`), a fill that builds the library again (`again`, which works today), a value
	/// declared outside a `Sendable` builder's function (`sendable`).
	private static let shapesRefusedWhenSplit = [
		app("loop", openUntil: refusedAsByLastRelease, rejection: "error: `Fill` receives `token: Token?`, which `A` declares between where `B` instantiates `shared: Shared` and where `A` instantiates it again. Inline, the `Shared` built again receives `A`’s `token`, but SafeDI can hand the builder for `Shared`’s `hole: any V` (`hole` of `fill_VBuilder`) the `token` of an earlier level of that cycle. Declare `@Received(onlyIfAvailable: true) let token: Token?` on `Shared`, so each `Shared` receives the `token` of its own level and hands it on, or move `Fill` to module `Lib` or a module that `Lib` lists among its SafeDI dependencies."),
		app("closes", openUntil: refusedAsByLastRelease, rejection: "error: SafeDI cannot fill the builder for `Shared`’s `hole: any V` (`hole` of `fill_VBuilder`) in `Lib`’s dependency tree: `A`, beneath `Fill`, which fills it, instantiates `shared: Shared`, which `Lib`’s tree is building where it builds `hole` (Lib -> a -> A -> shared -> Shared -> hole -> Fill -> aBuilder -> A -> shared, and other ways to the same place). Code generated outside module `Lib` cannot refer to the function `Lib`’s initializer builds `Shared` with, and building it again would hand it other values than `Lib`’s tree holds. Instantiate `Lib` where `A` builds `Shared` (`@Instantiated let libBuilder: Instantiator<Lib>`), so the cycle re-enters through the initializer SafeDI generates for `Lib`; move `Fill` and the types it instantiates to module `Lib` or a module that `Lib` lists among its SafeDI dependencies; or give `shared` on `A` another label, so the cycle closes at `hole` itself.", reversedRejection: "error: SafeDI cannot fill the builder for `Shared`’s `hole: any V` (`hole` of `fill_VBuilder`) in `Lib`’s dependency tree: `A`, beneath `Fill`, which fills it, instantiates `shared: Shared`, which `Lib`’s tree is building where it builds `hole` (Lib -> b -> B -> shared -> Shared -> hole -> Fill -> aBuilder -> A -> shared, and other ways to the same place). Code generated outside module `Lib` cannot refer to the function `Lib`’s initializer builds `Shared` with, and building it again would hand it other values than `Lib`’s tree holds. Instantiate `Lib` where `A` builds `Shared` (`@Instantiated let libBuilder: Instantiator<Lib>`), so the cycle re-enters through the initializer SafeDI generates for `Lib`; move `Fill` and the types it instantiates to module `Lib` or a module that `Lib` lists among its SafeDI dependencies; or give `shared` on `A` another label, so the cycle closes at `hole` itself."),
		app("again"),
		app("sendable", openUntil: refusedAsByLastRelease, rejection: "error: `Fill` receives `token: Token`, which `B` declares outside the `@Sendable` function that builds `sharedBuilder: SendableInstantiator<Shared>`, and SafeDI hands the builder for `Shared`’s `hole: any V` (`hole` of `fill_VSendableBuilder`) only what that function binds. Move `Fill` to module `Lib` or a module that `Lib` lists among its SafeDI dependencies."),
	]

	/// The eager forms of `loop`, `closes` and `again`, which the ordinary cycle check refuses.
	private static let eagerForms = [
		app("loop-eager", rejection: "error: Dependency cycle: `Shared` -> `A` -> `Shared`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change one of `shared: Shared`, `aBuilder: A` to an instantiator."),
		app("closes-eager", rejection: "error: Dependency cycle: `Shared` -> `any V` -> `A` -> `Shared`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change one of `shared: Shared`, `hole: any V`, `aBuilder: A` to an instantiator."),
		app("again-eager", rejection: "error: Dependency cycle: `A` -> `Shared` -> `any V` -> `Lib` -> `A`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change one of `a: A`, `shared: Shared`, `hole: any V`, `libBuilder: Lib` to an instantiator.", reversedRejection: "error: Dependency cycle: `B` -> `Shared` -> `any V` -> `Lib` -> `B`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change one of `b: B`, `shared: Shared`, `hole: any V`, `libBuilder: Lib` to an instantiator."),
	]

	/// A loop `A` -> `B` -> `A` through builders inside the library `Hub`, which builds `A` itself and through `C`'s builder,
	/// so `A`'s loop function takes `tag`, which `B` declares, at the place inside the loop and nothing at the places outside
	/// it, since `Reader`, a library type beneath `A`, reads `tag`. The app fills `A`'s `api`; its fill reads `token` and `mark`
	/// from outside the loop, and in `fillReadsTag` `tag` too. In `twoEntries` `Hub` builds `B` as well. In `noReader` no library type
	/// reads `tag`, only the fill.
	private static let loopsAbovePlace = [
		app("loop-innerReader"),
		app("loop-innerReader-twoEntries"),
		app("loop-fillReadsTag"),
		app("loop-fillReadsTag-twoEntries"),
	] + loopsWhoseFillAloneReadsTheirValue

	/// Those of `loopsAbovePlace` whose `tag` no library type reads.
	private static let loopsWhoseFillAloneReadsTheirValue = [
		app("loop-noReader-plain"),
		app("loop-noReader-markInLoop"),
		app("loop-noReader-deep"),
	]

	/// The `sendable` shape with a `Token` that is not `Sendable`, read as required and only if available.
	private static let sendableFamilyWithValueNotSendable = [
		app("sendable-nonSendableValue-required"),
		app("sendable-nonSendableValue-onlyIfAvailable"),
	]

	/// The errors and notes `internal-type-beneath-fill` is refused with, in both orders.
	private static let internalTypeRejection = [
		"error: `Hidden` is `internal`, so module `App`, in another package, cannot construct it in the code SafeDI generates. Make `Hidden` `public` to fix, or declare `Box` with `generateDependencyTree: true`, so that module `Lib` generates its tree and this module calls the initializer it generates.",
		"error: `Hidden`’s initializer is `internal`, so module `App`, in another package, cannot call it in the code SafeDI generates. Make the initializer `public` to fix, or declare `Box` with `generateDependencyTree: true`, so that module `Lib` generates its tree and this module calls the initializer it generates.",
	]

	private static func app(_ name: String, openUntil: String? = nil, rejection: String? = nil, reversedRejection: String? = nil) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(
			name: name,
			text: libraryOwnTreeAppSources[name]!,
			openAsWrittenUntil: openUntil,
			openReversedUntil: openUntil,
			rejection: rejection,
			reversedRejection: reversedRejection,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `app`, each module generated on its own, to build for `Root()` what the same types build in one module, and to
	/// keep no more of it alive. An app open in this order is expected to be refused with its `rejection`, so the test fails
	/// once it no longer is.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		if let reason = app.openUntil(reversed: reversed) {
			try await withKnownIssue(Comment(rawValue: reason)) {
				try await Self.compareWithOneModule(app, reversed: reversed, filesToDelete: &files)
			} matching: { issue in
				guard let error = issue.error as? SafeDIToolMultiModuleTestError else { return false }
				return Self.messages(of: error).first == app.rejection(reversed: reversed)
			}
		} else {
			try await Self.compareWithOneModule(app, reversed: reversed, filesToDelete: &files)
		}
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool, filesToDelete: inout [URL]) async throws {
		try await compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &filesToDelete)
	}

	/// The limits of an app whose many loops of builders each lead into the others: a probe that tells five calls apart, as
	/// `loopsOfBuildersFuzzerGraph` does, walks it for minutes. Two calls still tell a loop's second round from its first.
	static let limitsOfManyLoops = DifferentialValueLimits.loopsOfBuildersFuzzerGraph.tellingContextsApart(byCalls: 2)

	/// Expects `probe`, or `splitProbe` in `modules`, to build the same values in `modules` as in `oneModule`, and to keep no
	/// more of them alive if `judgesRetention`. An app whose loops of builders branch passes `limits` that end its probe.
	/// `modulesBeneath` is what `executeSafeDIToolMultiModuleTest` takes, for modules that list only what they import.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func compareWithOneModule(name: String, modules: [ModuleFixture], integration: MultiModuleIntegration = .moduleInfo, oneModule: [ModuleFixture], probe: String, splitProbe: String? = nil, limits: DifferentialValueLimits = DifferentialValueLimits(), judgesRetention: Bool = true, modulesBeneath: ((_ moduleNames: [String]) -> [String])? = nil, filesToDelete: inout [URL]) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, modulesBeneath: modulesBeneath, filesToDelete: &filesToDelete)
		// A run that compiles nothing, as CI's repeated passes, checks that the app is generated.
		guard compileVerificationIsEnabled else { return }
		let oneModuleOutput = try await executeSafeDIToolMultiModuleTest(modules: oneModule, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let graph = try DifferentialValueGraph(
			name: name,
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: oneModuleOutput, modules: oneModule),
			probes: [DifferentialValueProbe(name: probe, expression: splitProbe ?? probe, knownRightExpression: probe)],
			judgesRetention: judgesRetention,
		)
		let comparison = try #require(try await DifferentialValueOracle.compare(graphs: [graph], limits: limits, filesToDelete: &filesToDelete)?.first?.result.get())
		#expect(comparison.differences == [])
		// An issue for each, whose comment names it: what an expectation’s issue says of its operands differs between versions of
		// Swift Testing (Swift 6.2’s spells them, Swift 6.4’s doesn’t), so a known issue can’t be matched by them.
		for retentionDifference in comparison.retentionDifferences {
			Issue.record("\(retentionDifference)")
		}
	}

	/// The messages `generate` fails with for `modules`, each without the place it points at, or `nil` where it succeeds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func messages(ofRunning modules: [ModuleFixture]) async throws -> [String]? {
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			return nil
		} catch let error as SafeDIToolMultiModuleTestError {
			return Self.messages(of: error)
		}
	}

	/// The messages of `error`, each without the place it points at.
	private static func messages(of error: SafeDIToolMultiModuleTestError) -> [String] {
		"\(error.underlyingError)".split(separator: "\n").map { line in
			["error: ", "note: "].lazy.compactMap { line.range(of: $0) }.first.map { String(line[$0.lowerBound...]) } ?? String(line)
		}
	}
}

/// An app whose modules are written as one text, each module after a `// module: Name package: Package` line, in the order
/// the modules depend on one another; each module depends on every module before it.
struct LibraryOwnTreeApp: CustomTestStringConvertible {
	let name: String
	var text: String
	/// Why the app fails today with its properties as written, and what makes it work: the entry goes with the change that
	/// repairs it.
	let openAsWrittenUntil: String?
	/// Why the app fails today with every type's properties in reverse.
	let openReversedUntil: String?
	/// The first message `generate` rejects the app with, where it does.
	let rejection: String?
	/// The first message with every type's properties in reverse, where it differs from `rejection`.
	let reversedRejection: String?
	/// The type the app starts from: the type `isRoot: true` marks or, in an app without one, the library type that one
	/// module makes its root.
	var root = "Root"
	/// Where the app’s classes are stamped as they are created, so that a lazy value made early is seen
	/// (`DifferentialValueCreationStamp`).
	var stampsCreation = false
	/// What the app builds, compared with what one module builds, or `nil` for the root alone. An app whose builders
	/// forward values opens them here, each time with values of its own.
	var openedValues: String?

	/// What the split app evaluates in place of `probe`, where its library type’s initializer takes values that the same type
	/// in one module takes from nowhere.
	var splitProbe: String?

	/// The `-swift-version` both sides compile in, where a test names none.
	var swiftLanguageMode = "6"

	/// Whether each module depends only on the modules it imports, as a Bazel target lists its direct `deps`, and not on every
	/// module before it.
	var dependsOnlyOnImports = false

	/// The modules that a Bazel or Tuist project builds without SafeDI (`ModuleFixture.runsSafeDI`).
	var moduleNamesNotRunningSafeDI = Set<String>()

	/// The expression both sides evaluate.
	var probe: String {
		openedValues ?? "\(root)()"
	}

	var testDescription: String {
		name
	}

	func openUntil(reversed: Bool) -> String? {
		reversed ? openReversedUntil : openAsWrittenUntil
	}

	func rejection(reversed: Bool) -> String? {
		reversed ? reversedRejection ?? rejection : rejection
	}

	/// The app with a library type in the place of each root, which code that a person writes opens. `generate` follows the values of
	/// roots alone, so this app is built with a place that stays `nil`, where the root gets an error.
	var withLibraryTypesForRoots: Self {
		var app = self
		app.text = text.replacingOccurrences(of: "@Instantiable(isRoot: true", with: "@Instantiable(generateDependencyTree: true")
		return app
	}

	/// Each module of the app, generated on its own, compiled in `swiftLanguageMode` or else the app’s own.
	func modules(reversed: Bool, swiftLanguageMode: String? = nil) -> [ModuleFixture] {
		let sections = sections(reversed: reversed)
		return sections.enumerated().map { index, section in
			ModuleFixture(
				name: section.name,
				packageName: section.packageName,
				swiftFileContentByFilePath: ["\(section.name).swift": section.source],
				dependencies: sections.prefix(index).map(\.name).filter { !dependsOnlyOnImports || section.source.contains("import \($0)\n") },
				runsSafeDI: !moduleNamesNotRunningSafeDI.contains(section.name),
				compilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode ?? self.swiftLanguageMode),
			)
		}
	}

	/// Every type in one module, with no library type, so `Root`'s tree is built inline.
	func oneModule(reversed: Bool, swiftLanguageMode: String? = nil) -> [ModuleFixture] {
		let sections = sections(reversed: reversed)
		let moduleNames = Set(sections.map(\.name))
		let source = sections.map(\.source).joined(separator: "\n")
			.split(separator: "\n", omittingEmptySubsequences: false)
			.filter { line in
				!(line.hasPrefix("import ") && moduleNames.contains(String(line.dropFirst("import ".count))))
			}
			.joined(separator: "\n")
			.replacingOccurrences(of: "@Instantiable(generateDependencyTree: true)\npublic final class \(root):", with: "@Instantiable(isRoot: true)\npublic final class \(root):")
			.replacingOccurrences(of: "@Instantiable(generateDependencyTree: true)", with: "@Instantiable")
			.replacingOccurrences(of: ", generateDependencyTree: true", with: "")
			.replacingOccurrences(of: "generateDependencyTree: true, ", with: "")
		return [ModuleFixture(name: "App", packageName: sections.last!.packageName, swiftFileContentByFilePath: ["App.swift": source], compilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode ?? self.swiftLanguageMode))]
	}

	private struct Section {
		let name: String
		let packageName: String
		let source: String
	}

	/// The app's modules, each with every run of property declarations in reverse where `reversed`.
	private func sections(reversed: Bool) -> [Section] {
		var sections = [Section]()
		var name: String?
		var packageName = ""
		var lines = [String]()
		func close() {
			if let name {
				sections.append(Section(name: name, packageName: packageName, source: source(of: reversed ? Self.reversingProperties(of: lines) : lines, declaresCounter: sections.isEmpty)))
			}
		}
		for line in text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
			if line.hasPrefix("// module: ") {
				close()
				let words = line.split(separator: " ")
				name = String(words[2])
				packageName = String(words[4])
				lines = []
			} else {
				lines.append(line)
			}
		}
		close()
		return sections
	}

	/// `lines` as one file, each class with a creation stamp where the app’s classes are stamped.
	private func source(of lines: [String], declaresCounter: Bool) -> String {
		guard stampsCreation else { return lines.joined(separator: "\n") }
		let counterName = "CreationCounter"
		let stampedLines = lines.flatMap { line in
			line.hasPrefix("public final class ") ? [line, DifferentialValueCreationStamp.property(counterNamed: counterName)] : [line]
		}
		return (stampedLines + (declaresCounter ? [DifferentialValueCreationStamp.counterDeclaration(named: counterName)] : [])).joined(separator: "\n")
	}

	/// `lines` with the property declarations of each run of declarations and empty lines in reverse.
	static func reversingProperties(of lines: [String]) -> [String] {
		func isProperty(_ line: String) -> Bool {
			let trimmed = line.trimmingCharacters(in: .whitespaces)
			return ["@Instantiated", "@Received", "@Forwarded", "@SafeDI.Instantiated", "@SafeDI.Received", "@SafeDI.Forwarded"].contains { trimmed.hasPrefix($0) } && trimmed.contains(" let ")
		}
		var result = lines
		var start = 0
		while start < lines.count {
			guard isProperty(lines[start]) else {
				start += 1
				continue
			}
			var end = start
			while end < lines.count, isProperty(lines[end]) || lines[end].trimmingCharacters(in: .whitespaces).isEmpty {
				end += 1
			}
			let positions = (start..<end).filter { isProperty(lines[$0]) }
			for (position, line) in zip(positions, positions.reversed().map { lines[$0] }) {
				result[position] = line
			}
			start = end
		}
		return result
	}
}

/// A module of a frozen app of the closing run: its files by path inside the module.
struct FrozenAppModule {
	let name: String
	let packageName: String
	let runsSafeDI: Bool
	let dependencies: [String]
	let files: [String: String]
}

/// A frozen app of the closing run (`libraryOwnTreeFrozenApps`), each module generated as SwiftPM's plugin generates it,
/// with `DEBUG` active, and judged against its SafeDI types in one module.
struct FrozenApp {
	init(seed: String, from apps: [String: [FrozenAppModule]] = libraryOwnTreeFrozenApps) {
		self.seed = seed
		frozenModules = apps[seed]!
	}

	let seed: String

	/// What `Root()` is in this app: the type `isRoot: true` marks.
	var probe: String {
		for module in frozenModules {
			for text in module.files.values {
				guard let range = text.range(of: "@Instantiable(isRoot: true)") else { continue }
				let declaration = text[range.upperBound...].split(separator: "{")[0]
				let words = declaration.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == ":" })
				if let index = words.firstIndex(where: { ["class", "struct", "actor"].contains($0) }) {
					return "\(words[index + 1])()"
				}
			}
		}
		return "Root()"
	}

	/// Each module, depending on every module its own dependencies reach, as SwiftPM hands the plugin, with the files
	/// `addedFiles` gives for the name of each module SafeDI runs for.
	func modules(reversed: Bool, addedFiles: (_ moduleName: String) -> [String: String] = { _ in [:] }) -> [ModuleFixture] {
		let byName = Dictionary(uniqueKeysWithValues: frozenModules.map { ($0.name, $0) })
		func reached(from name: String, into reachedNames: inout [String]) {
			for dependency in byName[name]!.dependencies where !reachedNames.contains(dependency) {
				reachedNames.append(dependency)
				reached(from: dependency, into: &reachedNames)
			}
		}
		return frozenModules.map { module in
			var reachedNames = [String]()
			reached(from: module.name, into: &reachedNames)
			return ModuleFixture(
				name: module.name,
				packageName: module.packageName,
				swiftFileContentByFilePath: files(of: module, reversed: reversed).merging(module.runsSafeDI ? addedFiles(module.name) : [:]) { _, added in added },
				dependencies: frozenModules.map(\.name).filter { reachedNames.contains($0) },
				activeCompilationConditions: ["DEBUG"],
				runsSafeDI: module.runsSafeDI,
			)
		}
	}

	/// The modules SafeDI runs for as one module `App`, beside the modules it doesn't run for.
	func oneModule(reversed: Bool) -> [ModuleFixture] {
		let safeDIModules = frozenModules.filter(\.runsSafeDI)
		let names = Set(safeDIModules.map(\.name))
		var files = [String: String]()
		for module in safeDIModules {
			for (path, text) in self.files(of: module, reversed: reversed) {
				files["\(module.name)_\(path)"] = text.split(separator: "\n", omittingEmptySubsequences: false)
					.filter { line in
						!["import ", "public import "].contains { line.hasPrefix($0) && names.contains(String(line.dropFirst($0.count))) }
					}
					.joined(separator: "\n")
			}
		}
		let plainModules = frozenModules.filter { !$0.runsSafeDI }
		return plainModules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContentByFilePath: $0.files, runsSafeDI: false) }
			+ [ModuleFixture(name: "App", packageName: safeDIModules.last!.packageName, swiftFileContentByFilePath: files, dependencies: plainModules.map(\.name), activeCompilationConditions: ["DEBUG"])]
	}

	private let frozenModules: [FrozenAppModule]

	/// The module's files, each at the top of the module's directory, since the comparator compiles a module's files from there.
	private func files(of module: FrozenAppModule, reversed: Bool) -> [String: String] {
		let files = Dictionary(uniqueKeysWithValues: module.files.map { ($0.key.replacingOccurrences(of: "/", with: "_"), $0.value) })
		guard reversed, module.runsSafeDI else { return files }
		return files.mapValues { LibraryOwnTreeApp.reversingProperties(of: $0.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)).joined(separator: "\n") }
	}
}
