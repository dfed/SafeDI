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

/// Two ways through a library type’s tree lead to one place the app fills, and one thing differs between them. A library
/// that names the place once has to hand each way its own value all the same, and to report what only one of the ways gets
/// wrong. Each app is judged with its properties as written and with every type’s properties in reverse, so that neither
/// way is always the first one met.
struct SafeDIToolSeamPlaceReachedOverSeveralWaysTests: ~Copyable {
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

	@Test(arguments: ["values-made-in-two-orders", "value-made-after-the-place-on-one-way", "value-built-from-another-on-one-way"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesValuesInTheOrderOfEachWay_whenWaysToOnePlaceMakeThemInDifferentOrders(name: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(name, stampsCreation: true), reversed: reversed)
	}

	@Test(arguments: ["value-received-only-if-available-on-one-way", "value-received-only-if-available-on-every-way-but-declared-on-one"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsWay_whenOneWayReceivesItOnlyIfAvailable(name: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(name), reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsWay_whenOneWayForwardsItAsOptional(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app("optional-value-on-one-way", opening: """
		{
			let screen = Root().screen
			let homes = [screen.homeBuilder.instantiate(Session()), screen.homeBuilder.instantiate(nil)]
			return (homes, screen.settingsBuilder.instantiate(Session()))
		}()
		"""), reversed: reversed)
	}

	@Test(arguments: placeReachedOverSeveralWaysAppSources.keys.filter { $0.hasPrefix("internal-type-") }.sorted(), [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsWay_whenOneWayLeadsThroughInternalType(name: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(name), reversed: reversed)
	}

	@Test(arguments: ["sendable-builder-on-one-way-above-the-value", "sendable-builder-on-one-way-and-value-held-on-the-other"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsWay_whenOneWayLeadsThroughSendableBuilder(name: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(name), reversed: reversed)
	}

	@Test(arguments: ["value-declared-again-on-one-way", "value-declared-again-two-types-above-the-place", "value-declared-again-beneath-builder"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheNearestValueOfItsWay_whenOneWayDeclaresTheValueAgain(name: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(name), reversed: reversed)
	}

	@Test(arguments: ["value-missing-on-one-way", "value-missing-two-types-above-the-place", "value-missing-on-one-way-and-declared-by-the-app", "each-way-declares-another-value"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillWhatItsWayDeclares_whenOneWayLacksTheValue(name: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(name), reversed: reversed)
	}

	@Test(arguments: ["sendable-builder-on-one-way", "sendable-builder-beside-plain-value-on-one-way"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenOnlyOneWayLeadsThroughSendableBuilder(name: String, reversed: Bool) async throws {
		let diagnostics = try await diagnostics(of: Self.app(name), reversed: reversed)
		#expect(diagnostics == """
		App.swift:9:2: error: `LiveApi` receives `session: Session`, which `Settings` declares outside the `@Sendable` function that builds `avatarBuilder: SendableInstantiator<Avatar>`, and SafeDI hands the builder for `Avatar`’s `api: any Api` (`api` of `liveApi_ApiSendableBuilder`) only what that function binds. Declare `@Forwarded let session: Session` on `Avatar`, so that function binds it, or declare an @Instantiable type that fulfills `LiveApi` in module `Library` or a module it lists among its SafeDI dependencies.
		Library.swift:\(reversed ? 39 : 37):2: note: `Settings` declares `session: Session` here.
		""")
	}

	/// `Album` and `Photo` build each other. `Settings` enters their loop at `Photo`, whose first way, through `Album`, closes
	/// the loop there, so only the way through `Settings` builds an `Album` in a `@Sendable` function. `Widget` builds the
	/// `Avatar` such a function builds too, beside the loop.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenOnlyALaterWayIntoTheLoopDeclaresIt(reversed: Bool) async throws {
		let diagnostics = try await diagnostics(of: Self.app("value-declared-outside-sendable-builder-on-the-way-that-meets-the-loop-last"), reversed: reversed)
		#expect(diagnostics == """
		App.swift:9:2: error: `LiveApi` receives `session: Session?`, which `Settings` declares outside the `@Sendable` function that builds `photoBuilder: SendableInstantiator<Photo>`, and SafeDI hands the builder for `Avatar`’s `api: any Api` (`api` of `liveApi_ApiSendableBuilder`) only what that function binds. Declare `@Forwarded let session: Session` on `Photo`, so that function binds it, or declare an @Instantiable type that fulfills `LiveApi` in module `Library` or a module it lists among its SafeDI dependencies.
		Library.swift:\(reversed ? 48 : 46):2: note: `Settings` declares `session: Session` here.
		""")
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFieldFormsDiffer_whenOneWayDeclaresValueLazilyAndTheOtherLazilyAsSendable(reversed: Bool) async throws {
		let diagnostics = try await diagnostics(of: Self.app("lazy-value-beside-sendable-lazy-value"), reversed: reversed)
		#expect(diagnostics == """
		Feature.swift:\(reversed ? 25 : 24):5: error: SafeDI fills every place of the builder for `Avatar`’s `userService: any UserService` (`userService` of `userServiceBuilder`) with one function, which reads `session`, but the types above those places declare it in forms one value cannot carry: `session: LazilyInstantiated<Session>` (`Home`) and `session: SendableLazilyInstantiated<Session>` (`Settings`). Declare `session: LazilyInstantiated<Session>` on each, or declare an @Instantiable type that fulfills `UserService` in module `Feature` or a module it lists among its SafeDI dependencies.
		Feature.swift:\(reversed ? 36 : 35):5: note: `Settings` declares `session: SendableLazilyInstantiated<Session>` here.
		""")
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFieldFormsDiffer_whenFillReadsOnlyIfAvailableTheValueWaysDeclareLazilyAndPlainly(reversed: Bool) async throws {
		let diagnostics = try await diagnostics(of: Self.app("lazy-value-beside-plain-value-read-only-if-available"), reversed: reversed)
		#expect(diagnostics == """
		Feature.swift:\(reversed ? 25 : 24):5: error: SafeDI fills every place of the builder for `Avatar`’s `userService: any UserService` (`userService` of `userServiceBuilder`) with one function, which reads `session`, but the types above those places declare it in forms one value cannot carry: `session: LazilyInstantiated<Session>` (`Home`) and `session: Session` (`Settings`). Declare `session: LazilyInstantiated<Session>` on each, or declare an @Instantiable type that fulfills `UserService` in module `Feature` or a module it lists among its SafeDI dependencies.
		Feature.swift:\(reversed ? 36 : 35):5: note: `Settings` declares `session: Session` here.
		""")
	}

	@Test(arguments: ["two-libraries-read-value-in-forms-that-do-not-fit", "two-libraries-read-value-in-forms-that-do-not-fit-beside-sendable-builder"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsForEachLibrary_whenTwoLibrariesOfOneModuleReadValueInFormsThatDoNotFit(name: String, reversed: Bool) async throws {
		let diagnostics = try await diagnostics(of: Self.app(name), reversed: reversed)
		#expect(diagnostics == """
		Feature.swift:3:1: error: SafeDI cannot generate the dependency tree of `Seam`: its tree receives `chainToken` as `chainToken: ChainToken` on `ChainLeaf` and `chainToken: ChainToken` on `ThingImpl` and `chainToken: SendableLazilyInstantiated<ChainToken>?` on `WrapperReader`, and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Receive `chainToken` the same way in every type of the tree, or declare it on `Seam` as the form that provides the others: `@Received let chainToken: SendableLazilyInstantiated<ChainToken>`.
		Core.swift:10:2: note: `ChainLeaf` receives `chainToken: ChainToken` here.
		Top.swift:\(reversed ? 12 : 11):2: note: `ThingImpl` receives `chainToken: ChainToken` here.
		Top.swift:18:2: note: `WrapperReader` receives `chainToken: SendableLazilyInstantiated<ChainToken>?` here.
		Feature.swift:20:1: error: SafeDI cannot generate the dependency tree of `SeamB`: its tree receives `chainToken` as `chainToken: ChainToken` on `ChainLeaf` and `chainToken: ChainToken` on `ThingImpl` and `chainToken: SendableLazilyInstantiated<ChainToken>?` on `WrapperReader`, and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Receive `chainToken` the same way in every type of the tree, or declare it on `SeamB` as the form that provides the others: `@Received let chainToken: SendableLazilyInstantiated<ChainToken>`.
		Core.swift:10:2: note: `ChainLeaf` receives `chainToken: ChainToken` here.
		Top.swift:\(reversed ? 12 : 11):2: note: `ThingImpl` receives `chainToken: ChainToken` here.
		Top.swift:18:2: note: `WrapperReader` receives `chainToken: SendableLazilyInstantiated<ChainToken>?` here.
		""")
	}

	/// The value built after the place builds the place again. The fill of both takes nothing but the value, so the value
	/// can move above the place.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsAdviceToDeclareValueBeforePlace_whenValueBuiltAfterPlaceBuildsPlaceAgain() async throws {
		let diagnostics = try await diagnostics(of: Self.app("value-built-after-the-place-leads-back-to-it"), reversed: false)
		#expect(diagnostics == """
		App.swift:9:2: error: `LiveUploader` receives `clock: Clock`, which `Menu` builds only after `Feature`’s tree calls the builder for `Menu`’s `uploader: any Uploader` (`uploader` of `uploaderBuilder`), so SafeDI does not hand it to that builder. Declare an @Instantiable type that fulfills `Uploader` in module `Library` or a module it lists among its SafeDI dependencies, or declare `clock` before `uploader` in `Menu`.
		Library.swift:21:2: note: `Menu` declares `clock: Clock` here.
		""")
	}

	/// Two properties lead to the place before the builder is made. The advice names the first of them, before which the
	/// builder stands before both.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsAdviceToDeclareBuilderBeforeTheFirstWay_whenTwoWaysLeadToThePlaceBeforeTheBuilderIsMade() async throws {
		let diagnostics = try await diagnostics(of: Self.app("builder-declared-after-the-first-two-ways"), reversed: false)
		#expect(diagnostics == """
		App.swift:9:2: error: `LiveLogger` receives `menuBuilder: Instantiator<Menu>`, which `Screen`’s tree builds only after it calls the builder for `Badge`’s `logger: any Logger` (`logger` of `loggerBuilder`), so SafeDI does not hand it to that builder. Instantiate `menuBuilder` on a type above `Screen`, and receive it on `Screen` in place of its @Instantiated declaration, so that the caller’s tree builds it; declare an @Instantiable type that fulfills `Logger` in module `Library` or a module it lists among its SafeDI dependencies; or declare `menuBuilder` before `header` in `Screen`.
		Library.swift:15:2: note: `Screen` declares `menuBuilder: Instantiator<Menu>` here.
		App.swift:9:2: error: `LiveLogger` receives `menuBuilder: Instantiator<Menu>`, which `Screen`’s tree is building where it calls the builder for `Badge`’s `logger: any Logger` (`logger` of `loggerBuilder`). Inline, `LiveLogger` can get an instantiator of its own, made from the function `Screen`’s initializer declares for `menuBuilder`, which code generated outside module `Library` cannot refer to. Instantiate `menuBuilder` on a type above `Screen`, and receive it on `Screen` in place of its @Instantiated declaration, so that the caller’s tree builds it, or declare an @Instantiable type that fulfills `Logger` in module `Library` or a module it lists among its SafeDI dependencies.
		Library.swift:15:2: note: `Screen` instantiates `menuBuilder: Instantiator<Menu>` here.
		""")
	}

	/// Two or more properties lead to the place, and a builder that only the library can make is made after some of them. The
	/// app gets one error for the place, whose advice names every one of them, up to 20, and the rest by their count.
	@Test(arguments: [
		(tabCount: 2, builderPosition: 2, unnamed: nil),
		(tabCount: 2, builderPosition: 1, unnamed: nil),
		(tabCount: 20, builderPosition: 20, unnamed: nil),
		(tabCount: 21, builderPosition: 20, unnamed: "1 more property of `Screen` that leads to the same place"),
		(tabCount: 22, builderPosition: 3, unnamed: "2 more properties of `Screen` that lead to the same place"),
	] as [(tabCount: Int, builderPosition: Int, unnamed: String?)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesEverySiblingInTheOneErrorOnTheBuildersOrder_whenSeveralLeadToThePlaceBeforeTheBuilderIsMade(screen: (tabCount: Int, builderPosition: Int, unnamed: String?), namesReversed: Bool) async throws {
		// The order of the names chooses nothing: with them turned around, the tabs are still named as they are declared.
		let numbers = namesReversed ? (0..<screen.tabCount).reversed() : Array(0..<screen.tabCount)
		let named = numbers.prefix(20).map { "`tab\($0)`" } + (screen.unnamed.map { [$0] } ?? [])
		let siblings = named.dropLast().joined(separator: ", ") + ", and " + named[named.count - 1]
		let app = LibraryOwnTreeApp(
			name: "builder-only-the-library-can-make",
			text: Self.builderAmongTabsText(tabs: numbers, builderPosition: screen.builderPosition),
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
		let errors = try await diagnostics(of: app, reversed: false)?.split(separator: "\n").filter { $0.contains(" builds only after ") }
		#expect(errors == ["""
		App.swift:8:5: error: `LiveLogger` receives `menuBuilder: Instantiator<Menu>`, which `Screen`’s tree builds only after it calls the builder for `Badge`’s `logger: any Logger` (`logger` of `loggerBuilder`), so SafeDI does not hand it to that builder. Declare `menuBuilder`, \(siblings) on one type of module `App` instead, and have `Screen` instantiate a protocol that type fulfills in their place, so that type’s tree builds them all, or declare an @Instantiable type that fulfills `Logger` in module `Library` or a module it lists among its SafeDI dependencies.
		"""])
	}

	/// What that advice asks for: one type of the app builds the tabs and the builder, in one place of the library.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheBuilder_whenOneTypeOfTheAppBuildsItAndEverySiblingAsTheErrorSays(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app("builder-and-its-siblings-built-by-the-app"), reversed: reversed)
	}

	/// The menu follows both the header and the footer, since it receives each only if available, and each leads to the place.
	/// Receiving one of them alone some other way would change nothing, so the one error names both.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesEverySiblingTheValuesTypeReceivesOnlyIfAvailable_whenSeveralLeadToThePlaceBeforeTheValueIsMade(reversed: Bool) async throws {
		let diagnostics = try await diagnostics(of: Self.menuAmongWaysApp(menuReceives: ["header", "footer"]), reversed: reversed)
		let named = reversed ? "`footer` and `header`" : "`header` and `footer`"
		#expect(diagnostics == """
		App.swift:9:5: error: `LiveLogger` receives `menu: Menu`, which `Screen`’s dependency tree builds after \(named), since `Menu` receives \(named) only if available, so SafeDI does not hand it to the builder for `Badge`’s `logger: any Logger` (`logger` of `loggerBuilder`). Receive \(named) on `Menu` some other way, or declare an @Instantiable type that fulfills `Logger` in module `Library` or a module it lists among its SafeDI dependencies.
		Library.swift:\(reversed ? 13 : 11):5: note: `Screen` declares `menu: Menu` here.
		""")
	}

	/// The header leads to the place too, but the menu does not receive it, so the advice leaves it out.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesOutSiblingTheValuesTypeDoesNotReceive_whenItLeadsToThePlaceToo() async throws {
		let diagnostics = try await diagnostics(of: Self.menuAmongWaysApp(menuReceives: ["footer"]), reversed: false)
		#expect(diagnostics == """
		App.swift:9:5: error: `LiveLogger` receives `menu: Menu`, which `Screen`’s dependency tree builds after `footer`, since `Menu` receives `footer` only if available, so SafeDI does not hand it to the builder for `Badge`’s `logger: any Logger` (`logger` of `loggerBuilder`). Receive `footer` on `Menu` some other way, or declare an @Instantiable type that fulfills `Logger` in module `Library` or a module it lists among its SafeDI dependencies.
		Library.swift:11:5: note: `Screen` declares `menu: Menu` here.
		""")
	}

	/// What that advice asks for: the menu receives neither the header nor the footer.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValue_whenItsTypeReceivesNoneOfTheSiblingsTheErrorNames(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.menuAmongWaysApp(menuReceives: []), reversed: reversed)
	}

	/// A way that builds the library again calls its initializer, whose places have ways of their own, and a place’s fill
	/// closes no cycle on the place it fills: neither is a way to the place that the fill could repeat.
	@Test(arguments: ["library-built-again-beneath-itself-and-by-the-fill", "owner-of-the-place-built-again-by-the-fill"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenItsFillBuildsWhatLeadsBackToThePlace(name: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(name, opening: """
		{
			let root = Root()
			return (root, root.l.xBuilder.instantiate())
		}()
		"""), reversed: reversed)
	}

	/// `Garage` builds a `Rack` itself, which its `public` initializer takes no builder for, and `Car` leads to one through the
	/// library type that fills its place, where such a place is left `nil`. Whichever way the walk of `Garage` comes to
	/// `Rack` first, the place is asked for.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsInitializerCannotTakeBuilder_whenAPlaceOfNarrowerAccessIsAlsoReachedThroughACalledLibrary(carLeadsThereTwice: Bool, reversed: Bool) async throws {
		let diagnostics = try await diagnostics(of: Self.garageApp(sparkAccess: "package", carLeadsThereTwice: carLeadsThereTwice), reversed: reversed)
		#expect(diagnostics == """
		Garages.swift:\(carLeadsThereTwice ? 36 : 33):1: error: SafeDI cannot generate the dependency tree of `Garage`: its generated `public` initializer, which `Garage`’s `public` access requires, cannot take `sparkOptionalBuilder: @escaping () -> (any Spark)?`, the builder for `Rack`’s `spark: (any Spark)?`, which no @Instantiable declaration that module `Garages` can see fulfills. `Spark` is declared `package`. Declare `Spark` `public`; declare `Garage` `package`; declare an @Instantiable type that fulfills `Spark` in module `Garages` or a module it lists among its SafeDI dependencies, so `Garage`’s tree builds it; or declare the dependency tree on a `package` type that instantiates `Garage`.
		Garages.swift:4:1: note: `Spark` is declared `package` here.
		Garages.swift:4:1-4:8: fixit: public
		""")
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOnEveryWay_whenOneWayLeadsThroughACalledLibrary(carLeadsThereTwice: Bool, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.garageApp(sparkAccess: "public", carLeadsThereTwice: carLeadsThereTwice), reversed: reversed)
	}

	/// The same with the garage’s own rack behind a `Sendable` builder, whose place takes a builder of its own.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsInitializerCannotTakeBuilder_whenAPlaceBehindASendableBuilderIsAlsoReachedThroughACalledLibrary(reversed: Bool) async throws {
		let diagnostics = try await diagnostics(of: Self.garageApp(sparkAccess: "package", carLeadsThereTwice: false, holdsRackBehindSendableBuilder: true), reversed: reversed)
		#expect(diagnostics == """
		Garages.swift:33:1: error: SafeDI cannot generate the dependency tree of `Garage`: its generated `public` initializer, which `Garage`’s `public` access requires, cannot take `sparkOptionalSendableBuilder: @escaping @Sendable () -> (any Spark)?`, the builder for `Rack`’s `spark: (any Spark)?`, which no @Instantiable declaration that module `Garages` can see fulfills. `Spark` is declared `package`. Declare `Spark` `public`; declare `Garage` `package`; declare an @Instantiable type that fulfills `Spark` in module `Garages` or a module it lists among its SafeDI dependencies, so `Garage`’s tree builds it; or declare the dependency tree on a `package` type that instantiates `Garage`.
		Garages.swift:4:1: note: `Spark` is declared `package` here.
		Garages.swift:4:1-4:8: fixit: public
		""")
	}

	@Test(arguments: [(holdsRackBehindSendableBuilder: true, isBeneathLibrary: false), (false, true), (true, true)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOnEveryWay_whenTheOwnWayIsBehindASendableBuilderOrALibraryStandsAbove(app: (holdsRackBehindSendableBuilder: Bool, isBeneathLibrary: Bool), reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.garageApp(sparkAccess: "public", carLeadsThereTwice: false, holdsRackBehindSendableBuilder: app.holdsRackBehindSendableBuilder, isBeneathLibrary: app.isBeneathLibrary), reversed: reversed)
	}

	/// The library above the garage is refused no app of its own: the error is the garage’s, in the garage’s module.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsForTheLibraryThatHoldsThePlace_whenAnotherLibraryStandsAbove(reversed: Bool) async throws {
		let beneath = try await diagnostics(of: Self.garageApp(sparkAccess: "package", carLeadsThereTwice: false, isBeneathLibrary: true), reversed: reversed)
		#expect(beneath?.hasPrefix("Garages.swift:33:1: error: ") == true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesBuilderOfTheOnePlaceInOneInitializer_whenThePlaceIsReachedThroughACalledLibraryFirst() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.garageApp(sparkAccess: "public", carLeadsThereTwice: false).modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Garages"]?.generatedFiles == ["Garages.swift": generatedFileHeader + """
		#if canImport(Cars)
		import Cars
		#endif
		#if canImport(Motors)
		import Motors
		#endif

		extension Garage {
		    nonisolated public enum SafeDIScope_SparkOptional {
		        nonisolated public struct car_driveBuilder_Values {}

		        nonisolated public struct rack_Values {
		            public let car: Car
		        }

		        nonisolated public enum Motor_Scope {
		            nonisolated public struct drive_engineBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let drive_engineBuilder: (drive_engineBuilder_Values) -> Motor.__safeDI_EngineCarrier<SafeDIScope_SparkOptional.Piston_Scope.__safeDI_Builder<__safeDI_Built>>

		                public init(drive_engineBuilder: @escaping (drive_engineBuilder_Values) -> Motor.__safeDI_EngineCarrier<SafeDIScope_SparkOptional.Piston_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                    self.drive_engineBuilder = drive_engineBuilder
		                }
		            }
		        }

		        nonisolated public enum Rack_Scope {
		            nonisolated public struct spark_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let spark: (spark_Values) -> __safeDI_Built

		                public init(spark: @escaping (spark_Values) -> __safeDI_Built) {
		                    self.spark = spark
		                }
		            }
		        }

		        nonisolated public enum Piston_Scope {
		            nonisolated public struct rack_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let rack: (rack_Values) -> SafeDIScope_SparkOptional.Rack_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(rack: @escaping (rack_Values) -> SafeDIScope_SparkOptional.Rack_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.rack = rack
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let car_driveBuilder: (car_driveBuilder_Values) -> Car.__safeDI_DriveCarrier<SafeDIScope_SparkOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built>>
		            public let rack: (rack_Values) -> SafeDIScope_SparkOptional.Rack_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(car_driveBuilder: @escaping (car_driveBuilder_Values) -> Car.__safeDI_DriveCarrier<SafeDIScope_SparkOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built>>, rack: @escaping (rack_Values) -> SafeDIScope_SparkOptional.Rack_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.car_driveBuilder = car_driveBuilder
		                self.rack = rack
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_sparkOptionalBuilder: SafeDIScope_SparkOptional.__safeDI_Builder<(any Spark)?>) {
		        @inline(never) func __safeDI_driveBuilder(up: Car.__safeDI_DriveCarrier<SafeDIScope_SparkOptional.Motor_Scope.__safeDI_Builder<(any Spark)?>>) -> Car.__safeDI_DriveCarrier<any Drive> {
		            .init(drive: { __safeDI_drive(up: up.drive().drive_engineBuilder(SafeDIScope_SparkOptional.Motor_Scope.drive_engineBuilder_Values())) })
		        }
		        @inline(never) func __safeDI_drive(up: Motor.__safeDI_EngineCarrier<SafeDIScope_SparkOptional.Piston_Scope.__safeDI_Builder<(any Spark)?>>) -> Motor {
		            _ = Motor.__safeDI_Motor_0817A2442E3AC5C0.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Motor", declaringModule: "Motors"))
		            return Motor(__safeDI_engineBuilder: __safeDI_engineBuilder(up: up))
		        }
		        @inline(never) func __safeDI_engineBuilder(up: Motor.__safeDI_EngineCarrier<SafeDIScope_SparkOptional.Piston_Scope.__safeDI_Builder<(any Spark)?>>) -> Motor.__safeDI_EngineCarrier<any Engine> {
		            .init(engine: { __safeDI_engine(up: up.engine()) })
		        }
		        @inline(never) func __safeDI_engine(up: SafeDIScope_SparkOptional.Piston_Scope.__safeDI_Builder<(any Spark)?>) -> Piston {
		            let rack: Rack = __safeDI_rack(up: up.rack(SafeDIScope_SparkOptional.Piston_Scope.rack_Values()))
		            return Piston(rack: rack)
		        }
		        @inline(never) func __safeDI_rack(up: SafeDIScope_SparkOptional.Rack_Scope.__safeDI_Builder<(any Spark)?>) -> Rack {
		            let spark: (any Spark)? = up.spark(SafeDIScope_SparkOptional.Rack_Scope.spark_Values())
		            return Rack(spark: spark)
		        }
		        @inline(never) func __safeDI_car(up: Car.__safeDI_DriveCarrier<SafeDIScope_SparkOptional.Motor_Scope.__safeDI_Builder<(any Spark)?>>) -> Car {
		            _ = Car.__safeDI_Car_F4A6D0BBB9A45049.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Car", declaringModule: "Cars"))
		            return Car(__safeDI_driveBuilder: __safeDI_driveBuilder(up: up))
		        }
		        let car: Car = __safeDI_car(up: __safeDI_sparkOptionalBuilder.car_driveBuilder(SafeDIScope_SparkOptional.car_driveBuilder_Values()))
		        let rack: Rack = __safeDI_rack(up: __safeDI_sparkOptionalBuilder.rack(SafeDIScope_SparkOptional.rack_Values(car: car)))
		        self.init(car: car, rack: rack)
		    }
		}

		extension Garage {
		    public enum __safeDI_Garage_286835034AF71393 {}
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesBuilderOfTheOnePlaceInOneInitializer_whenThePlaceIsReachedThroughACalledLibraryLast() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.garageApp(sparkAccess: "public", carLeadsThereTwice: false).modules(reversed: true), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Garages"]?.generatedFiles == ["Garages.swift": generatedFileHeader + """
		#if canImport(Cars)
		import Cars
		#endif
		#if canImport(Motors)
		import Motors
		#endif

		extension Garage {
		    nonisolated public enum SafeDIScope_SparkOptional {
		        nonisolated public struct rack_Values {}

		        nonisolated public struct car_driveBuilder_Values {
		            public let rack: Rack
		        }

		        nonisolated public enum Rack_Scope {
		            nonisolated public struct spark_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let spark: (spark_Values) -> __safeDI_Built

		                public init(spark: @escaping (spark_Values) -> __safeDI_Built) {
		                    self.spark = spark
		                }
		            }
		        }

		        nonisolated public enum Motor_Scope {
		            nonisolated public struct drive_engineBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let drive_engineBuilder: (drive_engineBuilder_Values) -> Motor.__safeDI_EngineCarrier<SafeDIScope_SparkOptional.Piston_Scope.__safeDI_Builder<__safeDI_Built>>

		                public init(drive_engineBuilder: @escaping (drive_engineBuilder_Values) -> Motor.__safeDI_EngineCarrier<SafeDIScope_SparkOptional.Piston_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                    self.drive_engineBuilder = drive_engineBuilder
		                }
		            }
		        }

		        nonisolated public enum Piston_Scope {
		            nonisolated public struct rack_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let rack: (rack_Values) -> SafeDIScope_SparkOptional.Rack_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(rack: @escaping (rack_Values) -> SafeDIScope_SparkOptional.Rack_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.rack = rack
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let rack: (rack_Values) -> SafeDIScope_SparkOptional.Rack_Scope.__safeDI_Builder<__safeDI_Built>
		            public let car_driveBuilder: (car_driveBuilder_Values) -> Car.__safeDI_DriveCarrier<SafeDIScope_SparkOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(rack: @escaping (rack_Values) -> SafeDIScope_SparkOptional.Rack_Scope.__safeDI_Builder<__safeDI_Built>, car_driveBuilder: @escaping (car_driveBuilder_Values) -> Car.__safeDI_DriveCarrier<SafeDIScope_SparkOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.rack = rack
		                self.car_driveBuilder = car_driveBuilder
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_sparkOptionalBuilder: SafeDIScope_SparkOptional.__safeDI_Builder<(any Spark)?>) {
		        @inline(never) func __safeDI_rack(up: SafeDIScope_SparkOptional.Rack_Scope.__safeDI_Builder<(any Spark)?>) -> Rack {
		            let spark: (any Spark)? = up.spark(SafeDIScope_SparkOptional.Rack_Scope.spark_Values())
		            return Rack(spark: spark)
		        }
		        let rack: Rack = __safeDI_rack(up: __safeDI_sparkOptionalBuilder.rack(SafeDIScope_SparkOptional.rack_Values()))
		        @inline(never) func __safeDI_driveBuilder(up: Car.__safeDI_DriveCarrier<SafeDIScope_SparkOptional.Motor_Scope.__safeDI_Builder<(any Spark)?>>) -> Car.__safeDI_DriveCarrier<any Drive> {
		            .init(drive: { __safeDI_drive(up: up.drive().drive_engineBuilder(SafeDIScope_SparkOptional.Motor_Scope.drive_engineBuilder_Values())) })
		        }
		        @inline(never) func __safeDI_drive(up: Motor.__safeDI_EngineCarrier<SafeDIScope_SparkOptional.Piston_Scope.__safeDI_Builder<(any Spark)?>>) -> Motor {
		            _ = Motor.__safeDI_Motor_0817A2442E3AC5C0.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Motor", declaringModule: "Motors"))
		            return Motor(__safeDI_engineBuilder: __safeDI_engineBuilder(up: up))
		        }
		        @inline(never) func __safeDI_engineBuilder(up: Motor.__safeDI_EngineCarrier<SafeDIScope_SparkOptional.Piston_Scope.__safeDI_Builder<(any Spark)?>>) -> Motor.__safeDI_EngineCarrier<any Engine> {
		            .init(engine: { __safeDI_engine(up: up.engine()) })
		        }
		        @inline(never) func __safeDI_engine(up: SafeDIScope_SparkOptional.Piston_Scope.__safeDI_Builder<(any Spark)?>) -> Piston {
		            let rack: Rack = __safeDI_rack(up: up.rack(SafeDIScope_SparkOptional.Piston_Scope.rack_Values()))
		            return Piston(rack: rack)
		        }
		        @inline(never) func __safeDI_car(up: Car.__safeDI_DriveCarrier<SafeDIScope_SparkOptional.Motor_Scope.__safeDI_Builder<(any Spark)?>>) -> Car {
		            _ = Car.__safeDI_Car_F4A6D0BBB9A45049.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Car", declaringModule: "Cars"))
		            return Car(__safeDI_driveBuilder: __safeDI_driveBuilder(up: up))
		        }
		        let car: Car = __safeDI_car(up: __safeDI_sparkOptionalBuilder.car_driveBuilder(SafeDIScope_SparkOptional.car_driveBuilder_Values(rack: rack)))
		        self.init(car: car, rack: rack)
		    }
		}

		extension Garage {
		    public enum __safeDI_Garage_B5F2ACD0B1DF704B {}
		}
		"""])
	}

	/// Two tests take their apps by the start of the name, so an app renamed would leave its test unnoticed.
	@Test
	func placeReachedOverSeveralWaysAppSources_holdEveryAppTestsTakeByTheStartOfItsName() {
		#expect(["internal-type-", "middle-library-"].map { prefix in placeReachedOverSeveralWaysAppSources.keys.count { $0.hasPrefix(prefix) } } == [4, 18])
	}

	/// The place the app fills stands in the type that a library between the two fills the place of the first library with:
	/// each way to the first place is a way to the second.
	@Test(arguments: placeReachedOverSeveralWaysAppSources.keys.filter { $0.hasPrefix("middle-library-") }.sorted(), [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsWay_whenThePlaceStandsInTheFillOfAnotherLibrarysPlace(name: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(name), reversed: reversed)
	}

	/// More values than a level takes one by one travel in one struct for each library type, whichever way leads to the place.
	@Test(arguments: ["value8", "value0"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsWay_whenLibraryIsForwardedManyValuesOnEveryWay(declaredAgain: String, reversed: Bool) async throws {
		let app = LibraryOwnTreeApp(
			name: "many-forwarded-values-on-every-way",
			text: Self.manyForwardedValuesText(declaringAgain: declaredAgain),
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: """
			[Root().panel.screenBuilder, Root().panel.corner.screenBuilder].flatMap { screenBuilder in
				let values = (\(Self.valueIndices.map { "value\($0): Value\($0)()" }.joined(separator: ", ")))
				let screen = screenBuilder.instantiate(values)
				let badge = screen.headerBuilder.instantiate().badge as! Badge
				let footer = screen.footerBuilder.instantiate()
				let footerBadge = footer.header.badge as! Badge
				return [badge.\(declaredAgain) === values.\(declaredAgain), badge.value4 === values.value4, footerBadge.\(declaredAgain) === footer.\(declaredAgain), footerBadge.value4 === values.value4]
			}
			""",
		)
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	/// `Screen` calls the library whose place it fills, so that fill is built beneath nothing that `Screen`’s tree builds
	/// down to the call: what the app fills the fill’s own place with can build those types again. Where a library between
	/// them passes the place up, its own types are none of those either.
	@Test(arguments: ["called-library-built-again-beneath-its-fill", "caller-of-the-library-built-again-beneath-its-fill", "library-called-by-a-middle-one-built-again-beneath-its-fill", "caller-in-a-middle-library-built-again-beneath-the-fill"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTypeAgainBeneathFill_whenTheTreeBuildsItAboveItsCallOfTheLibraryWhosePlaceItFills(name: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(name), reversed: reversed)
	}

	/// Only one of the called library’s two ways to its place leads through `Rack`, a type of its own tree, so the fill is
	/// built beneath a `Rack` there.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsTypeIsBeingBuilt_whenOneWayOfTheCalledLibraryBuildsItAboveThePlaceThatTheTreeFills(reversed: Bool) async throws {
		let diagnostics = try await diagnostics(of: Self.app("called-library-type-on-another-way-built-again-beneath-its-fill"), reversed: reversed)
		#expect(diagnostics == """
		App.swift:10:2: error: SafeDI cannot fill the builder for `LiveApi`’s `tokens: any Tokens` (`tokens` of `tokensBuilder`) in `Screen`’s dependency tree: `LiveTokens`, which fills it, instantiates `rackBuilder: Instantiator<Rack>`, which `Screen`’s tree is building where it builds `tokens` (Screen -> panelBuilder -> Panel -> storeBuilder -> Store -> rackBuilder -> Rack -> shelfBuilder -> Shelf -> api -> LiveApi -> tokens -> LiveTokens -> rackBuilder, and other ways to the same place). Code generated outside module `Feature` cannot refer to the function `Screen`’s initializer builds `Rack` with, and building it again would hand it other values than `Screen`’s tree holds. Instantiate `Screen` where `LiveTokens` builds `Rack` (`@Instantiated let screenBuilder: Instantiator<Screen>`), so the cycle re-enters through the initializer SafeDI generates for `Screen`, or declare an @Instantiable type that fulfills `Tokens` in module `Feature` or a module it lists among its SafeDI dependencies.
		Library.swift:\(reversed ? 13 : 15):2: note: `Store` instantiates `rackBuilder: Instantiator<Rack>` here.
		""")
	}

	/// One way from `Panel` to `LiveApi` leads through the call of the library, and one through types of `Screen`’s own tree
	/// alone, on which `LiveApi` is built beneath `Panel`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsTypeIsBeingBuilt_whenOnlyAWayWithoutTheCalledLibraryBuildsItAboveTheFill(reversed: Bool) async throws {
		let diagnostics = try await diagnostics(of: Self.app("caller-built-again-beneath-a-fill-one-way-builds-in-its-own-tree"), reversed: reversed)
		#expect(diagnostics == """
		App.swift:10:2: error: SafeDI cannot fill the builder for `LiveApi`’s `tokens: any Tokens` (`tokens` of `tokensBuilder`) in `Screen`’s dependency tree: `LiveTokens`, which fills it, instantiates `panelBuilder: Instantiator<Panel>`, which `Screen`’s tree is building where it builds `tokens` (Screen -> panelBuilder -> Panel -> cornerBuilder -> Corner -> hallBuilder -> Hall -> ledgeBuilder -> Ledge -> api -> LiveApi -> tokens -> LiveTokens -> panelBuilder, and other ways to the same place). Code generated outside module `Feature` cannot refer to the function `Screen`’s initializer builds `Panel` with, and building it again would hand it other values than `Screen`’s tree holds. Instantiate `Screen` where `LiveTokens` builds `Panel` (`@Instantiated let screenBuilder: Instantiator<Screen>`), so the cycle re-enters through the initializer SafeDI generates for `Screen`, or declare an @Instantiable type that fulfills `Tokens` in module `Feature` or a module it lists among its SafeDI dependencies.
		Feature.swift:9:2: note: `Screen` instantiates `panelBuilder: Instantiator<Panel>` here.
		""")
	}

	/// The graph draws a place once for each way there, however often the library names it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_drawsPlaceOncePerWay_whenTwoWaysLeadToIt(reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app("each-way-declares-another-value").modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, writesDOTTrees: true, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.dotTree == """
		graph SafeDI {
		    ranksep=2
		    Root -- "screen: Screen"
		    "screen: Screen" -- "api: any Api"
		    "screen: Screen" -- "api: any Api"
		}
		""")
	}

	/// `Base` reaches its place over two properties, and what `Middle` fills it with has a place of its own, which the graph
	/// draws once for each of the two ways.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_drawsPlaceOfAFillOncePerWay_whenTwoWaysLeadToThePlaceItFills() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Service: AnyObject {}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable {
			    public init(header: Header, menu: Menu) {
			        self.header = header
			        self.menu = menu
			    }

			    @Instantiated public let header: Header
			    @Instantiated public let menu: Menu
			}

			@Instantiable
			public final class Header: Instantiable {
			    public init(service: any Service) {
			        self.service = service
			    }

			    @Instantiated public let service: any Service
			}

			@Instantiable
			public final class Menu: Instantiable {
			    public init(header: Header) {
			        self.header = header
			    }

			    @Instantiated public let header: Header
			}
			"""]),
			ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: ["""
			import SafeDI
			import Base

			public protocol Api: AnyObject {}

			@Instantiable(generateDependencyTree: true)
			public final class Host: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated public let screen: Screen
			}

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class LiveService: Instantiable, Service {
			    public init(api: any Api) {
			        self.api = api
			    }

			    @Instantiated public let api: any Api
			}
			"""], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import SafeDI
			import Base
			import Middle

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(host: Host) {
			        self.host = host
			    }

			    @Instantiated public let host: Host
			}

			@Instantiable(fulfillingAdditionalTypes: [Api.self])
			public final class LiveApi: Instantiable, Api {
			    public init() {}
			}
			"""], dependencies: ["Middle", "Base"]),
		], integration: .moduleInfo, writesDOTTrees: true, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.dotTree == """
		graph SafeDI {
		    ranksep=2
		    Root -- "host: Host"
		    "host: Host" -- "api: any Api"
		    "host: Host" -- "api: any Api"
		}
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let valueIndices = 0..<9

	/// A screen whose tabs each lead to the badge’s place, and a menu that does too and that receives the title the screen
	/// builds, so that no type above the screen could build it.
	private static func builderAmongTabsText(tabs: [Int], builderPosition: Int) -> String {
		var declarations = ["@Instantiated public let title: Title"] + tabs.map { "@Instantiated public let tab\($0): Tab\($0)" }
		declarations.insert("@Instantiated public let menuBuilder: Instantiator<Menu>", at: builderPosition + 1)
		func type(_ name: String, attributes: String = "@Instantiable", _ declarations: [String]) -> String {
			let properties = declarations.map { String($0.split(separator: " let ")[1]) }
			return """
			\(attributes)
			public final class \(name): Instantiable {
			    public init(\(properties.joined(separator: ", "))) {
			\(properties.map { $0.prefix { $0 != ":" } }.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
			    }
			\(declarations.map { "    \($0)" }.joined(separator: "\n"))
			}
			"""
		}
		return """
		// module: Library package: shop
		public protocol Logger: AnyObject {}

		\(type("Screen", attributes: "@Instantiable(generateDependencyTree: true)", declarations))

		\(tabs.map { type("Tab\($0)", ["@Instantiated public let badge: Badge"]) }.joined(separator: "\n\n"))

		\(type("Title", []))

		\(type("Menu", ["@Received public let title: Title", "@Instantiated public let badge: Badge"]))

		\(type("Badge", ["@Instantiated public let logger: any Logger"]))

		// module: App package: shop
		import Library

		@Instantiable(fulfillingAdditionalTypes: [Logger.self])
		public final class LiveLogger: Instantiable, Logger {
		    public init(menuBuilder: Instantiator<Menu>) {
		        self.menuBuilder = menuBuilder
		    }
		    @Received public let menuBuilder: Instantiator<Menu>
		}

		\(type("Root", attributes: "@Instantiable(isRoot: true)", ["@Instantiated public let screen: Screen"]))
		"""
	}

	/// A screen whose header and footer each lead to the badge’s place, and a menu that receives those of `menuReceives` only
	/// if available, which the app’s logger receives.
	private static func menuAmongWaysApp(menuReceives siblings: [String]) -> LibraryOwnTreeApp {
		func way(_ name: String) -> String {
			"""
			@Instantiable
			public final class \(name): Instantiable {
			    public init(badge: Badge) {
			        self.badge = badge
			    }

			    @Instantiated public let badge: Badge
			}
			"""
		}
		return LibraryOwnTreeApp(
			name: "menu-among-ways",
			text: """
			// module: Library package: shop
			public protocol Logger: AnyObject {}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable {
			    public init(menu: Menu, header: Header, footer: Footer) {
			        self.menu = menu
			        self.header = header
			        self.footer = footer
			    }

			    @Instantiated public let menu: Menu
			    @Instantiated public let header: Header
			    @Instantiated public let footer: Footer
			}

			\(way("Header"))

			\(way("Footer"))

			@Instantiable
			public final class Menu: Instantiable {
			    public init(\(siblings.map { "\($0): \($0.capitalized)?" }.joined(separator: ", "))) {
			\(siblings.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
			    }

			\(siblings.map { "    @Received(onlyIfAvailable: true) let \($0): \($0.capitalized)?" }.joined(separator: "\n"))
			}

			@Instantiable
			public final class Badge: Instantiable {
			    public init(logger: any Logger) {
			        self.logger = logger
			    }

			    @Instantiated public let logger: any Logger
			}

			// module: App package: shop
			import Library

			@Instantiable(fulfillingAdditionalTypes: [Logger.self])
			public final class LiveLogger: Instantiable, Logger {
			    public init(menu: Menu) {
			        self.menu = menu
			    }

			    @Received public let menu: Menu
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated public let screen: Screen
			}
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
	}

	/// A garage builds a car and a rack. The library of motors fills the car’s place and leaves one of its own open, which the
	/// garage’s module fills with a piston that builds a rack too, and a second one on a shelf where `carLeadsThereTwice`.
	private static func garageApp(sparkAccess: String, carLeadsThereTwice: Bool, holdsRackBehindSendableBuilder: Bool = false, isBeneathLibrary: Bool = false) -> LibraryOwnTreeApp {
		let sendable = holdsRackBehindSendableBuilder ? ", Sendable" : ""
		let rackLabel = holdsRackBehindSendableBuilder ? "rackBuilder" : "rack"
		let rack = holdsRackBehindSendableBuilder ? "rackBuilder: SendableInstantiator<Rack>" : "rack: Rack"
		let top = isBeneathLibrary ? "estate: Estate" : "garage: Garage"
		return LibraryOwnTreeApp(
			name: "place-reached-through-a-called-library",
			text: """
			// module: Cars package: shop
			public protocol Drive {}

			@Instantiable(generateDependencyTree: true)
			public final class Car: Instantiable {
			    public init(drive: any Drive) {
			        self.drive = drive
			    }

			    @Instantiated public let drive: any Drive
			}

			// module: Motors package: shop
			import Cars

			public protocol Engine {}

			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Drive).self])
			public final class Motor: Instantiable, Drive {
			    public init(engine: any Engine) {
			        self.engine = engine
			    }

			    @Instantiated public let engine: any Engine
			}

			// module: Garages package: shop
			import Cars
			import Motors

			\(sparkAccess) protocol Spark\(holdsRackBehindSendableBuilder ? ": Sendable" : "") {}

			@Instantiable
			public final class Rack: Instantiable\(sendable) {
			    \(sparkAccess) init(spark: (any Spark)?) {
			        self.spark = spark
			    }

			    @Instantiated(onlyIfAvailable: true) \(sparkAccess) let spark: (any Spark)?
			}

			@Instantiable
			public final class Shelf: Instantiable {
			    public init(rack: Rack) {
			        self.rack = rack
			    }

			    @Instantiated public let rack: Rack
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Engine).self])
			public final class Piston: Instantiable, Engine {
			    public init(rack: Rack\(carLeadsThereTwice ? ", shelf: Shelf" : "")) {
			        self.rack = rack\(carLeadsThereTwice ? "\n        self.shelf = shelf" : "")
			    }

			    @Instantiated public let rack: Rack\(carLeadsThereTwice ? "\n\n    @Instantiated public let shelf: Shelf" : "")
			}

			@Instantiable(generateDependencyTree: true)
			public final class Garage: Instantiable {
			    public init(car: Car, \(rack)) {
			        self.car = car
			        self.\(rackLabel) = \(rackLabel)
			    }

			    @Instantiated public let car: Car

			    @Instantiated public let \(rack)
			}

			\(isBeneathLibrary ? """
			// module: Estates package: shop
			import Cars
			import Garages
			import Motors

			@Instantiable(generateDependencyTree: true)
			public final class Estate: Instantiable {
			    public init(garage: Garage) {
			        self.garage = garage
			    }

			    @Instantiated public let garage: Garage
			}

			""" : "")
			// module: App package: shop
			import Cars\(isBeneathLibrary ? "\nimport Estates" : "")
			import Garages
			import Motors

			@Instantiable(fulfillingAdditionalTypes: [(any Spark).self])
			public final class Plug: Instantiable, Spark {
			    public init() {}
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(\(top)) {
			        self.\(isBeneathLibrary ? "estate = estate" : "garage = garage")
			    }

			    @Instantiated public let \(top)
			}
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: holdsRackBehindSendableBuilder ? """
			{
				let root = Root()
				return (root, root.\(isBeneathLibrary ? "estate." : "")garage.rackBuilder.instantiate())
			}()
			""" : nil,
		)
	}

	/// A panel opens a screen from two places, and the screen leads to the header’s badge straight and through a footer, which
	/// declares `label` again.
	private static func manyForwardedValuesText(declaringAgain label: String) -> String {
		"""
		// module: Base package: shop

		\(valueIndices.map { index in
			"""
			@Instantiable
			public final class Value\(index): Instantiable, Sendable {
			    public init() {}
			}
			"""
		}.joined(separator: "\n\n"))

		public protocol Badging: Sendable {}

		@Instantiable
		public final class Header: Instantiable, @unchecked Sendable {
		    public init(badge: any Badging) {
		        self.badge = badge
		    }

		    @Instantiated(fulfilledByType: "Badge") public let badge: any Badging
		}

		@Instantiable
		public final class Footer: Instantiable, @unchecked Sendable {
		    public init(\(label): \(label.capitalized), header: Header) {
		        self.\(label) = \(label)
		        self.header = header
		    }

		    @Instantiated public let \(label): \(label.capitalized)
		    @Instantiated public let header: Header
		}

		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable, @unchecked Sendable {
		    public init(\(valueIndices.map { "value\($0): Value\($0)" }.joined(separator: ", ")), headerBuilder: SendableInstantiator<Header>, footerBuilder: SendableInstantiator<Footer>) {
		\(valueIndices.map { "        self.value\($0) = value\($0)" }.joined(separator: "\n"))
		        self.headerBuilder = headerBuilder
		        self.footerBuilder = footerBuilder
		    }

		\(valueIndices.map { "    @Forwarded public let value\($0): Value\($0)" }.joined(separator: "\n"))
		    @Instantiated public let headerBuilder: SendableInstantiator<Header>
		    @Instantiated public let footerBuilder: SendableInstantiator<Footer>
		}

		// module: Middle package: shop
		import Base

		@Instantiable
		public final class Corner: Instantiable, @unchecked Sendable {
		    public init(screenBuilder: SendableInstantiator<Screen>) {
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
		}

		@Instantiable(generateDependencyTree: true)
		public final class Panel: Instantiable, @unchecked Sendable {
		    public init(screenBuilder: SendableInstantiator<Screen>, corner: Corner) {
		        self.screenBuilder = screenBuilder
		        self.corner = corner
		    }

		    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
		    @Instantiated public let corner: Corner
		}

		// module: App package: shop
		import Base
		import Middle

		@Instantiable(fulfillingAdditionalTypes: [(any Badging).self])
		public final class Badge: Instantiable, Badging {
		    public init(\(label): \(label.capitalized), value4: Value4) {
		        self.\(label) = \(label)
		        self.value4 = value4
		    }

		    @Received public let \(label): \(label.capitalized)
		    @Received public let value4: Value4
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(panel: Panel) {
		        self.panel = panel
		    }

		    @Instantiated public let panel: Panel
		}
		"""
	}

	private static func app(_ name: String, stampsCreation: Bool = false, opening openedValues: String? = nil) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(
			name: name,
			text: placeReachedOverSeveralWaysAppSources[name]!,
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			stampsCreation: stampsCreation,
			openedValues: openedValues,
		)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &filesToDelete)
	}

	/// Everything `generate` reports for `app`, each file by its name alone, or `nil` where it succeeds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func diagnostics(of app: LibraryOwnTreeApp, reversed: Bool) async throws -> String? {
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			return nil
		} catch let error as SafeDIToolMultiModuleTestError {
			return "\(error.underlyingError)".split(separator: "\n").map { line -> String in
				guard line.hasPrefix("/") else { return String(line) }
				let endOfPath = line.range(of: ".swift:")?.lowerBound ?? line.endIndex
				let lastSeparator = line[..<endOfPath].lastIndex(of: "/") ?? line.startIndex
				return String(line[line.index(after: lastSeparator)...])
			}.joined(separator: "\n")
		}
	}
}
