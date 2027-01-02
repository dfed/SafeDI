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

/// SafeDI follows every value of an app through the libraries that it calls (`LoopValueWalk`) and stops the app where a type would get another
/// value than the nearest type above it makes, or none.
struct SafeDIToolLibraryWrongValuesTests: ~Copyable {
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

	/// The welcome banner makes a theme. The list beneath it opens rows whose lists open rows again, and their badges would find no theme.
	@Test(arguments: [false, true], MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenTypeWouldGetNothingThoughNearestTypeMakesValue(reversed: Bool, integration: MultiModuleIntegration) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(of: "App", in: fixtures, integration)):6:2: error: SafeDI cannot hand `ThemedBadge` the `theme: Theme?` that `WelcomeBanner`, the nearest type above it that makes one, makes: on some way to `ThemedBadge` through a library type of another module, it would get `nil` instead. One way to fix this is to move `ThemedBadge` to module `Feed`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.feedWithWelcomeBanner(badgeModule: "App").modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The party makes a queue of its own, but the caption of an album that is opened from the party can’t be handed it: a `@Sendable`
	/// function builds the album’s label, and only `Captions` knows that the caption in it reads the queue.
	@Test(arguments: [false, true], MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenSendableFunctionCannotHandCaptionTheQueueOfItsParty(reversed: Bool, integration: MultiModuleIntegration) async {
		await assertThrowsMultiModuleError(inModule: "Captions", diagnostics: { fixtures in
			"""
			\(Self.path(of: "Captions", in: fixtures, integration)):14:2: error: `QueueLine` receives `queue: Queue`, which `PartyScreen` declares outside the `@Sendable` function that builds `labelBuilder: SendableErasedInstantiator<(), any Label>`, and SafeDI hands the builder for `AlbumLabel`’s `captionBuilder: ErasedInstantiator<(), any Caption>` (`captionBuilder` of `albumCaption_CaptionSendableBuilder`) only what that function binds. Move `AlbumCaption` and the types it instantiates to module `Labels` or a module that `Labels` lists among its SafeDI dependencies.
			\(Self.path(of: "Albums", in: fixtures, integration)):\(reversed ? 6 : 5):2: note: `PartyScreen` declares `queue: Queue` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.albumsWithCaptions.modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The app has an icon for the header, but in the screens that open one another with a number the header would have none.
	@Test(arguments: [false, true], MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenPlaceWouldStayEmptyInScreenOpenedWithValue(reversed: Bool, integration: MultiModuleIntegration) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(of: "Shop", in: fixtures, integration)):12:2: error: SafeDI cannot build `icon: (any Icon)?` of `ShopHeader` everywhere: on some way to `ShopHeader` through a library type of another module, it would be `nil`, although `ThemedIcon` fulfills it. One way to fix this is to move `ThemedIcon` to module `Shop`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.accountsOpenedByNumber.modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The lamp that `Den` is opened with in each round is the nearest one above the app’s `VentFill`, which would get the root’s.
	@Test(arguments: [false, true], MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenTypeWouldGetValueOfRootInPlaceOfForwardedOne(reversed: Bool, integration: MultiModuleIntegration) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(of: "App", in: fixtures, integration)):7:2: error: SafeDI cannot hand `VentFill` the `lamp: Lamp` that `Den`, the nearest type above it that makes one, makes: on some way to `VentFill` through a library type of another module, it would get another one instead. One way to fix this is to move `VentFill` to module `Up`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.towerOfRoomsWithLamps(ventModule: "App").modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same apps, each beneath a library type of its own module that an app opens which lists no other module. Bazel tells the app’s run what
	/// the others declare and do, but doesn’t list them.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenTypeWouldGetNothingInAppThatListsTopLibraryAlone(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Top"]!["Top.swift"]):6:2: error: SafeDI cannot hand `ThemedBadge` the `theme: Theme?` that `WelcomeBanner`, the nearest type above it that makes one, makes: on some way to `ThemedBadge` through a library type of another module, it would get `nil` instead. One way to fix this is to move `ThemedBadge` to module `Feed`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.beneathTopLibrary(Self.feedWithWelcomeBanner(badgeModule: "App")).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, modulesBeneath: { $0 }, filesToDelete: &filesToDelete)
		}
	}

	/// The feed makes a tint for the badge in its panel, but the panel’s library is in another package, whose code can’t name the tint.
	/// Moving the feed to another library wouldn’t change that.
	@Test(arguments: [false, true], MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatSaysToMakeTypePublic_whenLibraryOfAnotherPackageCannotNameIt(reversed: Bool, integration: MultiModuleIntegration) async {
		await assertThrowsMultiModuleError(inModule: "Shell", diagnostics: { fixtures in
			"""
			\(Self.path(of: "BadgeKit", in: fixtures, integration)):8:2: error: SafeDI cannot hand `Mark` the `tint: Tint?` that `LiveFeed`, the nearest type above it that makes one, makes: on some way to `Mark` through a library type of another module, it would get `nil` instead. The way leads through module `PanelKit`, whose code can’t name `Tint`, since it isn’t `public`. Make `Tint` `public` to fix.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.feedWithPanel(tintAccess: "package").modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same, where the tint is asked for by two protocols that the panel’s library can’t name, and by `Sendable`, which it can.
	@Test(arguments: [false, true], MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatSaysToMakeTypesPublic_whenLibraryOfAnotherPackageCannotNameTwo(reversed: Bool, integration: MultiModuleIntegration) async {
		await assertThrowsMultiModuleError(inModule: "Shell", diagnostics: { fixtures in
			"""
			\(Self.path(of: "BadgeKit", in: fixtures, integration)):10:2: error: SafeDI cannot hand `Mark` the `tint: (any (Shade & Tone & Sendable))?` that `LiveFeed`, the nearest type above it that makes one, makes: on some way to `Mark` through a library type of another module, it would get `nil` instead. The way leads through module `PanelKit`, whose code can’t name `Shade` and `Tone`, since they aren’t `public`. Make `Shade` and `Tone` `public` to fix.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.feedWithPanelOfTintOfTwoProtocols.modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// One of the two is `public` on some platforms alone. SafeDI writes one code for all of them, so the library’s code can’t name it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatSaysToMakeTypesPublic_whenOneIsPublicOnSomePlatformsAlone(reversed: Bool) async {
		let feed = Self.feedWithPanelOfTintOfTwoProtocols
		let app = Self.app("\(feed.name), one `public` on Linux alone", feed.text.replacingOccurrences(of: "package protocol Tone: Sendable {}\n", with: "#if os(Linux)\npublic protocol Tone: Sendable {}\n#else\npackage protocol Tone: Sendable {}\n#endif\n"))
		await assertThrowsMultiModuleError(inModule: "Shell", diagnostics: { fixtures in
			"""
			\(fixtures["BadgeKit"]!["BadgeKit.swift"]):14:2: error: SafeDI cannot hand `Mark` the `tint: (any (Shade & Tone & Sendable))?` that `LiveFeed`, the nearest type above it that makes one, makes: on some way to `Mark` through a library type of another module, it would get `nil` instead. The way leads through module `PanelKit`, whose code can’t name `Shade` and `Tone`, since they aren’t `public`. Make `Shade` and `Tone` `public` to fix.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The theme isn’t `public`, but every library on the way is in its package and can name it, so the error keeps the way out that helps.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatSaysToMoveBadge_whenEveryLibraryOnTheWayCanNamePackageType(reversed: Bool) async {
		let feed = Self.feedWithWelcomeBanner(badgeModule: "App")
		let app = Self.app("\(feed.name), a `package` theme", Self.withPackageTheme(feed.text))
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: SafeDI cannot hand `ThemedBadge` the `theme: Theme?` that `WelcomeBanner`, the nearest type above it that makes one, makes: on some way to `ThemedBadge` through a library type of another module, it would get `nil` instead. One way to fix this is to move `ThemedBadge` to module `Feed`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// A library of another package shows a badge as well, but not beneath the banner, which makes the theme. It can’t name the theme, and has no
	/// part in losing it, whether it sees the library of the rows or not.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatSaysToMoveBadgeToFeed_whenLibraryOfAnotherPackageShowsBadgeElsewhere(panelSeesFeed: Bool, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:2: error: SafeDI cannot hand `ThemedBadge` the `theme: Theme?` that `WelcomeBanner`, the nearest type above it that makes one, makes: on some way to `ThemedBadge` through a library type of another module, it would get `nil` instead. One way to fix this is to move `ThemedBadge` to module `Feed`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.feedBesideAdPanel(themeAccess: "package", badgeModule: "App", panelSeesFeed: panelSeesFeed).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The badge moved as that error says. A panel whose module sees the feed’s builds the badge itself then, and has to be able to name the theme.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsBadgeTheThemeOfTheBanner_whenBadgeIsMovedToFeedAsErrorSays(panelSeesFeed: Bool, reversed: Bool) async throws {
		try await compareWithOneModule(Self.feedBesideAdPanel(themeAccess: panelSeesFeed ? "public" : "package", badgeModule: "Feed", panelSeesFeed: panelSeesFeed), reversed: reversed)
	}

	/// A library that the shop’s module doesn’t see has a place for the icon as well. An icon there wouldn’t reach the shop’s header.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatSaysToMoveIconToShop_whenLibraryThatShopDoesNotSeeHasPlaceForIconToo(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Shop"]!["Shop.swift"]):12:2: error: SafeDI cannot build `icon: (any Icon)?` of `ShopHeader` everywhere: on some way to `ShopHeader` through a library type of another module, it would be `nil`, although `ThemedIcon` fulfills it. One way to fix this is to move `ThemedIcon` to module `Shop`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.accountsBesideAdPanel(iconModule: "App").modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfShopHeader_whenIconIsMovedToShopAsErrorSays(reversed: Bool) async throws {
		try await compareWithOneModule(Self.accountsBesideAdPanel(iconModule: "Shop"), reversed: reversed)
	}

	/// The same, where SafeDI isn’t told the package of the panel’s library, which may be the one of the tint.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatNamesPackageToo_whenLibraryThatCannotNameTypeHasNoPackageName(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Shell", diagnostics: { fixtures in
			"""
			\(fixtures["BadgeKit"]!["BadgeKit.swift"]):8:2: error: SafeDI cannot hand `Mark` the `tint: Tint?` that `LiveFeed`, the nearest type above it that makes one, makes: on some way to `Mark` through a library type of another module, it would get `nil` instead. The way leads through module `PanelKit`, whose code can’t name `Tint`, since it isn’t `public`. Give module `PanelKit` the package name of module `BadgeKit` (`SWIFT_PACKAGE_NAME` under Tuist, `package_name` on `safedi_swift_library` under Bazel, `--package-name` in a custom build) if the two are in one package, or make `Tint` `public` to fix.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.feedWithPanel(tintAccess: "package").modules(reversed: reversed).map { module in
				ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContentByFilePath: module.swiftFileContentByFilePath, dependencies: module.dependencies, omitsPackageName: module.name == "PanelKit")
			}, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The first of them as its error asks for it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsBadgeTheTintOfTheFeed_whenTypeIsPublicAsErrorSays(reversed: Bool) async throws {
		try await compareWithOneModule(Self.feedWithPanel(tintAccess: "public"), reversed: reversed)
	}

	/// The app’s root makes the tint itself, which the initializer of the other package’s panel can’t take. That module can’t name the tint, so
	/// the library beneath it says what keeps the tint from being `public`, also through a second library in between.
	@Test(arguments: [(false, false), (false, true), (true, false), (true, true)], MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatSaysToMakeTypePublic_whenRootMakesValueThatLibraryOfAnotherPackageCannotName(_ shape: (hasPanelInBetween: Bool, reversed: Bool), integration: MultiModuleIntegration) async {
		let hasPanelInBetween = shape.hasPanelInBetween
		let top = hasPanelInBetween ? "Wall" : "Panel"
		await assertThrowsMultiModuleError(inModule: "Shell", diagnostics: { fixtures in
			"""
			\(Self.path(of: "Shell", in: fixtures, integration)):\(shape.reversed ? 8 : 7):2: error: `Root` provides `tint: Tint`, but no initializer SafeDI generated for `\(top)` takes it: `\(top)`’s dependency tree calls the `public` initializer SafeDI generated for `\(hasPanelInBetween ? "Panel" : "Badge")` in module `\(hasPanelInBetween ? "PanelKit" : "BadgeKit")`, the narrowest one module `\(top)Kit` can call, which takes `tint` \(hasPanelInBetween ? "on none of its initializers" : "only on its `package` initializer"), so calling it would pass `nil` to `Mark`, which the tree would hand `tint` were it built inline. `Tint`’s own `@Instantiable` declaration is `package`. Declare `Tint` `public`, or stop providing `tint` on this path.
			\(Self.path(of: "BadgeKit", in: fixtures, integration)):8:2: note: `Mark` receives `tint: Tint?` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.rootWithPanel(tintAccess: "package", hasPanelInBetween: hasPanelInBetween).modules(reversed: shape.reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsBadgeTheTintOfTheRoot_whenTypeIsPublicAsErrorSays(hasPanelInBetween: Bool, reversed: Bool) async throws {
		try await compareWithOneModule(Self.rootWithPanel(tintAccess: "public", hasPanelInBetween: hasPanelInBetween), reversed: reversed)
	}

	/// The badge’s library takes the tint as a protocol, whose declaration the error names and offers to change.
	@Test(arguments: [false, true], MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorWithPublicFixItAtProtocol_whenRootMakesValueThatLibraryOfAnotherPackageCannotName(reversed: Bool, integration: MultiModuleIntegration) async {
		await assertThrowsMultiModuleError(inModule: "Shell", diagnostics: { fixtures in
			"""
			\(Self.path(of: "Shell", in: fixtures, integration)):\(reversed ? 7 : 6):2: error: `Root` provides `tint: any Shade`, but no initializer SafeDI generated for `Panel` takes it: `Panel`’s dependency tree calls the `public` initializer SafeDI generated for `Badge` in module `BadgeKit`, the narrowest one module `PanelKit` can call, which takes `tint` only on its `package` initializer, so calling it would pass `nil` to `Mark`, which the tree would hand `tint` were it built inline. `Shade` is declared `package`. Declare `Shade` `public`, or stop providing `tint` on this path.
			\(Self.path(of: "BadgeKit", in: fixtures, integration)):1:1: note: `Shade` is declared `package` here.
			\(Self.path(of: "BadgeKit", in: fixtures, integration)):1:1-1:8: fixit: public
			\(Self.path(of: "BadgeKit", in: fixtures, integration)):9:2: note: `Mark` receives `tint: (any Shade)?` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.rootWithShade(shadeAccess: "package").modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsBadgeTheShadeOfTheRoot_whenProtocolIsPublicAsFixItSays(reversed: Bool) async throws {
		try await compareWithOneModule(Self.rootWithShade(shadeAccess: "public"), reversed: reversed)
	}

	/// SafeDI finds an error about a value beneath the app’s other root, and takes it back once following the values shows that every one there is
	/// right. That says nothing of the feed, whose badges would find no theme.
	@Test(arguments: [false, true], MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenTypeWouldGetNothingBesideRootWhoseValuesAreAllRight(reversed: Bool, integration: MultiModuleIntegration) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(of: "App", in: fixtures, integration)):8:2: error: SafeDI cannot hand `ThemedBadge` the `theme: Theme?` that `WelcomeBanner`, the nearest type above it that makes one, makes: on some way to `ThemedBadge` through a library type of another module, it would get `nil` instead. One way to fix this is to move `ThemedBadge` to module `Feed`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.feedBesideHouse.modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The one value that could be lost is received only if it’s available, and no type of the app leads to a loop.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenNoValueButOneTakenOnlyIfAvailableCouldBeLost(appListsEveryModule: Bool, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):\(appListsEveryModule ? 9 : 8):2: error: SafeDI cannot hand `ReserveCourt` the `club: Club?` that `ClubPage`, the nearest type above it that makes one, makes: on some way to `ReserveCourt` through a library type of another module, it would get `nil` instead. One way to fix this is to move `ReserveCourt` to module `Slots`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.clubWithCourts(appListsEveryModule: appListsEveryModule).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, modulesBeneath: { $0 }, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatNamesModule_whenPlaceOfUnlistedLibraryWouldStayEmpty(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { _ in
			"""
			error: SafeDI cannot build `icon: (any Icon)?` of `ShopHeader` of module `Shop` everywhere: on some way to `ShopHeader` through a library type of another module, it would be `nil`, although `ThemedIcon` fulfills it. One way to fix this is to move `ThemedIcon` to module `Shop`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.beneathTopLibrary(Self.accountsOpenedByNumber).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, modulesBeneath: { $0 }, filesToDelete: &filesToDelete)
		}
	}

	/// Two libraries beneath the app that have nothing to do with the place, and that no run lists together, each declare a `Stamp`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatNamesModule_whenPlaceWouldStayEmptyBesideTwoTypesOfOneNameInUnlistedLibraries(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { _ in
			"""
			error: SafeDI cannot build `icon: (any Icon)?` of `ShopHeader` of module `Shop` everywhere: on some way to `ShopHeader` through a library type of another module, it would be `nil`, although `ThemedIcon` fulfills it. One way to fix this is to move `ThemedIcon` to module `Shop`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.besideTwoTypesOfOneName(Self.beneathTopLibrary(Self.beneathTopLibrary(Self.accountsOpenedByNumber), named: "Lobby"), type: "Stamp").modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, modulesBeneath: { $0 }, filesToDelete: &filesToDelete)
		}
	}

	/// Each of the two has an icon that the place would take, as the app has, and nothing says which one is meant.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_warnsThatPlaceStaysEmpty_whenTypesOfSeveralUnlistedLibrariesFulfillIt(reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.besideTwoTypesOfOneName(Self.beneathTopLibrary(Self.beneathTopLibrary(Self.accountsOpenedByNumber), named: "Lobby"), type: "Stamp", conformance: "Icon", fulfilling: "(any Icon)").modules(reversed: reversed), integration: .moduleInfo, modulesBeneath: { $0 }, viewsReferToModules: true, writesModuleProjections: true, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.warnings.map(\.message) == ["SafeDI didn’t check every value that `Root` hands to library types of other modules, because a place for `Icon` stays empty, and several modules each have something that fulfills it. A type beneath `Root` could get `nil`, or another value than the one that the nearest type above it has. To make sure, write a test that builds `Root` and compares the optional values beneath it with the ones you expect."])
	}

	/// The app lists the library that has the first of the three icons, so that one is meant.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenPlaceWouldStayEmptyAndOneOfSeveralTypesThatFulfillItIsInListedLibrary(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { _ in
			"""
			error: SafeDI cannot build `icon: (any Icon)?` of `ShopHeader` of module `Shop` everywhere: on some way to `ShopHeader` through a library type of another module, it would be `nil`, although `ThemedIcon` fulfills it. One way to fix this is to move `ThemedIcon` to module `Shop`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.besideTwoTypesOfOneName(Self.beneathTopLibrary(Self.accountsOpenedByNumber), type: "Stamp", conformance: "Icon", fulfilling: "(any Icon)").modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, modulesBeneath: { $0 }, filesToDelete: &filesToDelete)
		}
	}

	/// The way out that the error names gives every badge its theme.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryBadgeItsTheme_whenAppListsTopLibraryAloneAndBadgeIsMovedAsErrorSays(reversed: Bool) async throws {
		try await compareWithOneModule(Self.beneathTopLibrary(Self.feedWithWelcomeBanner(badgeModule: "Feed")), reversed: reversed)
	}

	/// Whether SafeDI can build this app right depends on the order of its properties: `generate` stops the order in which the window would be
	/// `nil`. SafeDI 2.4.6 wrote code for it that doesn’t compile, in either order.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenPlaceWouldStayEmptyInOnePropertyOrder() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Houses"]!["Houses.swift"]):15:2: error: SafeDI cannot build `window: (any Window)?` of `Attic` everywhere: on some way to `Attic` through a library type of another module, it would be `nil`, although `Glass` fulfills it. One way to fix this is to move `Glass` to module `Houses`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.houseWithGates.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOnEveryWay_whenPropertiesStandInOtherOrder() async throws {
		try await compareWithOneModule(Self.houseWithGates, reversed: true)
	}

	/// The badge’s package keeps the tint to itself, so the panel of another package can’t hand it on. Nothing that leads to the badge can move:
	/// the feed’s module doesn’t see the screen’s, whose place the feed fills. Making the tint `public` helps all the same.
	@Test(arguments: [false, true], MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatSaysToMakeValuePublic_whenModuleOfFillingTypeDoesNotSeeModuleOfPlace(reversed: Bool, integration: MultiModuleIntegration) async {
		await assertThrowsMultiModuleError(inModule: "Shell", diagnostics: { fixtures in
			"""
			\(Self.path(of: "BadgeKit", in: fixtures, integration)):8:2: error: SafeDI cannot hand `Mark` the `tint: Tint?` that `Root`, the nearest type above it that makes one, makes: on some way to `Mark` through a library type of another module, it would get `nil` instead. The way leads through module `PanelKit`, whose code can’t name `Tint`, since it isn’t `public`. Make `Tint` `public` to fix.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.feedOfModuleThatDoesNotSeeScreen(tintAccess: "package").modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same app is right with the one change that its error asks for. Every other declaration keeps its access.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsMarkTheTintOfTheRoot_whenTintIsMadePublicAsErrorSays(reversed: Bool) async throws {
		try await compareWithOneModule(Self.feedOfModuleThatDoesNotSeeScreen(tintAccess: "public"), reversed: reversed)
	}

	/// The lamp is `public`, and no module that fills a place on the way to `VentFill` sees the module of that place, so nothing can move there.
	@Test(arguments: [false, true], MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatNamesNoWayOut_whenEveryModuleCanNameValueAndNothingCanMove(reversed: Bool, integration: MultiModuleIntegration) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(of: "Grilles", in: fixtures, integration)):5:2: error: SafeDI cannot hand `VentFill` the `lamp: Lamp` that `Den`, the nearest type above it that makes one, makes: on some way to `VentFill` through a library type of another module, it would get another one instead.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.towerWhoseFillsSeeNoPlace.modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Both libraries have a hat of their own for the shelf, and neither sees the shelf’s module, so neither asks it for the place that its own
	/// code would fill.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenPlaceWouldStayEmptyThoughEachLibraryHasTypeOfItsOwnForIt(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Shelves"]!["Shelves.swift"]):5:2: error: SafeDI cannot build `hat: (any Hat)?` of `Shelf` everywhere: on some way to `Shelf` through a library type of another module, it would be `nil`, although `SummerHat` fulfills it. One way to fix this is to add module `Shelves` to the dependencies of module `Summer`, and to import it there, so that the code of module `Summer` builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.wardrobesWithHatsOfTheirOwn(importShelves: false).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEachLibraryHatOfItsOwn_whenLibrariesImportModuleOfPlaceAsErrorSays(reversed: Bool) async throws {
		let app = Self.wardrobesWithHatsOfTheirOwn(importShelves: true)
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			// Two hats for one place can’t stand in one module.
			oneModule: Self.app("a hat on a shelf", """
			// module: App package: shop
			public protocol Hat: Sendable {}
			\(Self.type("SummerHat", conformance: "Hat", fulfilling: "(any Hat)", []))
			\(Self.type("Shelf", isRoot: true, ["@Instantiated(onlyIfAvailable: true) let hat: (any Hat)?"]))
			""").modules(reversed: reversed),
			probe: "[\"SummerHat\", \"WinterHat\"]",
			splitProbe: "{ let root = Root(); return [root.summerWardrobe.door.shelf, root.winterWardrobe.door.shelf].map { $0.hat.map { String(describing: type(of: $0)) } ?? \"nothing\" } }()",
			filesToDelete: &filesToDelete,
		)
	}

	/// The app’s `Den` is the library’s `Den` by its name alone, without `fulfillingAdditionalTypes`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLibraryTheDenOfTheApp_whenItsTypeIsNamedLikeLibraryProtocol(reversed: Bool) async throws {
		let app = Self.app("a den named like the library’s protocol", """
		// module: Plans package: shop
		public protocol Den: Sendable {}
		public protocol Badge: Sendable {}
		\(Self.type("Door", ["@Received let den: any Den"]))
		\(Self.type("Screen", isLibraryType: true, ["@Instantiated let door: Door", "@Instantiated let badge: any Badge"]))
		// module: App package: shop
		import Plans
		\(Self.type("Den", conformance: "Plans.Den", []))
		\(Self.type("Sticker", conformance: "Badge", fulfilling: "(any Badge)", ["@Received let den: Den"]))
		\(Self.type("Root", isRoot: true, ["@Instantiated let den: Den", "@Instantiated let screen: Screen"]))
		""")
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			// The library’s `Den` and the app’s can’t stand in one module, so the protocol has another name there.
			oneModule: Self.app("a den beneath a screen", """
			// module: App package: shop
			public protocol AnyDen: Sendable {}
			public protocol Badge: Sendable {}
			\(Self.type("Den", conformance: "AnyDen", []))
			\(Self.type("Door", ["@Received let den: Den"]))
			\(Self.type("Sticker", conformance: "Badge", fulfilling: "(any Badge)", ["@Received let den: Den"]))
			\(Self.type("Screen", ["@Instantiated let door: Door", "@Instantiated let badge: any Badge"]))
			\(Self.type("Root", isRoot: true, ["@Instantiated let den: Den", "@Instantiated let screen: Screen"]))
			""").modules(reversed: reversed),
			probe: "[true, true]",
			splitProbe: "{ let root = Root(); return [(root.screen.door.den as? App.Den) === root.den, (root.screen.badge as? Sticker)?.den === root.den] }()",
			filesToDelete: &filesToDelete,
		)
	}

	/// The app lists the library between alone, as Bazel’s rule does, so nothing stops it for having a type of the name of the lowest
	/// library’s one. Each `Tower` is another type, and the lowest library’s one gets the banner that the library between fills its place with.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfLibraryType_whenAppHasLibraryTypeOfItsName(ownTypeLeadsToLibrary: Bool, reversed: Bool) async throws {
		func text(nameOfOwnType: String) -> String {
			"""
			// module: Yard package: shop
			public protocol Banner: Sendable {}
			\(Self.type("Loft", ["@Instantiated let banner: any Banner"]))
			\(Self.type("Tower", isLibraryType: true, ["@Instantiated let loft: Loft"]))
			// module: Shop package: shop
			import Yard
			\(Self.type("SaleBanner", conformance: "Banner", fulfilling: "(any Banner)", []))
			\(Self.type("Porch", ["@Instantiated let towerBuilder: Instantiator<Tower>"]))
			\(Self.type("Mall", isLibraryType: true, ["@Instantiated let porch: Porch"]))
			// module: App package: shop
			import Shop
			\(Self.type("Session", []))
			\(Self.type(nameOfOwnType, isLibraryType: true, ["@Instantiated let session: Session"] + (ownTypeLeadsToLibrary ? ["@Instantiated let mall: Mall"] : [])))
			\(Self.type("Root", isRoot: true, ["@Instantiated let own: \(nameOfOwnType)"] + (ownTypeLeadsToLibrary ? [] : ["@Instantiated let mall: Mall"])))
			"""
		}
		var app = Self.app("a tower of the app beside a library’s tower", text(nameOfOwnType: "Tower"))
		app.dependsOnlyOnImports = true
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			// Two towers can’t stand in one module.
			oneModule: Self.app("two towers of two names", text(nameOfOwnType: "AppTower")).oneModule(reversed: reversed),
			probe: "String(describing: type(of: Root()\(ownTypeLeadsToLibrary ? ".own" : "").mall.porch.towerBuilder.instantiate().loft.banner))",
			modulesBeneath: { $0 },
			filesToDelete: &filesToDelete,
		)
	}

	/// `SafeDITool` takes the two towers for one while it fills the app’s own, and the code it would write hands the library’s `nil`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatSaysToRename_whenPlaceWouldStayEmptySinceAppHasLibraryTypeOfSameName(reversed: Bool) async {
		var app = Self.app("a tower of the app above a library’s tower", """
		// module: Base package: shop
		public protocol Banner: Sendable {}
		// module: Yard package: shop
		import Base
		\(Self.type("Tower", isLibraryType: true, ["@Instantiated(onlyIfAvailable: true) let banner: (any Banner)?"]))
		// module: Porches package: shop
		import Yard
		\(Self.type("Porch", ["@Instantiated let towerBuilder: SendableInstantiator<Tower>"]))
		// module: Shop package: shop
		import Base
		import Porches
		\(Self.type("Mall", isLibraryType: true, ["@Instantiated let porch: Porch"]))
		// module: App package: shop
		import Base
		import Shop
		\(Self.type("SaleBanner", conformance: "Banner", fulfilling: "(any Banner)", []))
		\(Self.type("Tower", isLibraryType: true, ["@Instantiated let mall: Mall"]))
		\(Self.type("Root", isRoot: true, ["@Instantiated let tower: Tower"]))
		""")
		app.dependsOnlyOnImports = true
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { _ in
			"""
			error: SafeDI cannot build `banner` of `Tower` everywhere: on some way to `Tower` through a library type of another module, it would be `nil`, although `SaleBanner` fulfills it. This `Tower` isn’t the one that module `App` declares, but another type of that name, and SafeDI doesn’t tell the two apart everywhere. First rename one of them.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, modulesBeneath: { $0 }, viewsReferToModules: true, writesModuleProjections: true, filesToDelete: &filesToDelete)
		}
	}

	/// The app lists only the library whose own `Tower` has no place, and so sees nothing of the place that the other one has.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatNamesBothTypes_whenTypeOfNameOfUnlistedLibrarysTypeHasNoPlace(reversed: Bool) async {
		var app = Self.app("two towers, one with a banner", """
		\(Self.yardWithTowerAndShop)
		// module: Top package: shop
		import Feature
		import Kit
		\(Self.type("Hall", isLibraryType: true, ["@Instantiated let shop: Shop"]))
		\(Self.type("Tower", isLibraryType: true, []))
		// module: App package: shop
		import Kit
		import Top
		\(Self.type("SaleBanner", conformance: "Banner", fulfilling: "(any Banner)", []))
		\(Self.type("Root", isRoot: true, ["@Instantiated let hall: Hall", "@Instantiated let tower: Tower"]))
		""")
		app.dependsOnlyOnImports = true
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { _ in
			"""
			error: SafeDI cannot build `banner` of `Tower` everywhere: on some way to `Tower` through a library type of another module, it would be `nil`, although `SaleBanner` fulfills it. This `Tower` isn’t the one that module `Top` declares, but another type of that name, and SafeDI doesn’t tell the two apart everywhere. First rename one of them.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Every place is filled, but Swift finds the name `Tower` ambiguous in the app’s code, which imports both modules.
	///
	/// Bazel’s lists refer to the modules, whose own files hold what each library’s code does. Tuist’s hold copies, which leave that out for two
	/// library types of one name, so `generate` computes everything again.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_warnsThatRootIsNotChecked_whenAppCallsOneOfTwoLibraryTypesOfOneName(listsReferToModules: Bool, reversed: Bool) async throws {
		var app = Self.app("two towers whose banners the library fills", """
		\(Self.yardWithTowerAndShop)
		// module: Top package: shop
		import Feature
		import Kit
		\(Self.type("SaleBanner", conformance: "Banner", fulfilling: "(any Banner)", []))
		\(Self.type("Hall", isLibraryType: true, ["@Instantiated let shop: Shop"]))
		\(Self.type("Tower", isLibraryType: true, ["@Instantiated let hall: Hall", "@Instantiated(onlyIfAvailable: true) let banner: (any Banner)?"]))
		// module: App package: shop
		import Top
		\(Self.type("Root", isRoot: true, ["@Instantiated let tower: Tower"]))
		""")
		app.dependsOnlyOnImports = true
		let modules = app.modules(reversed: reversed)
		var files = [URL]()
		defer { filesToDelete += files }
		var output: MultiModuleTestOutput?
		try await withKnownIssue("the run that reads copies without the steps of a library throws") {
			output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, modulesBeneath: listsReferToModules ? { $0 } : nil, viewsReferToModules: listsReferToModules, writesModuleProjections: listsReferToModules, filesToDelete: &files)
		} when: {
			!listsReferToModules
		} matching: { issue in
			issue.comments.contains { $0.rawValue.hasSuffix("MissingBodySteps()") }
		}
		#expect(output?.modules["App"]?.warnings.map(\.message) == ["SafeDI didn’t check every value that `Root` hands to library types of other modules, because the code that builds them does something that SafeDI can’t follow. A type beneath `Root` could get `nil`, or another value than the one that the nearest type above it has. To make sure, write a test that builds `Root` and compares the optional values beneath it with the ones you expect."])
	}

	/// A library type `Tower` with a place, which the library type of the module above builds again and again.
	private static var yardWithTowerAndShop: String {
		"""
		// module: Kit package: shop
		public protocol Banner: AnyObject {}
		// module: Yard package: shop
		import Kit
		\(type("Tower", isLibraryType: true, ["@Instantiated(onlyIfAvailable: true) let banner: (any Banner)?"]))
		// module: Feature package: shop
		import Yard
		\(type("Shop", isLibraryType: true, ["@Instantiated let towerBuilder: Instantiator<Tower>"]))
		"""
	}

	/// The table’s cards stand in more ways than SafeDI follows. No app is left unchecked without a word.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_warnsThatRootIsNotChecked_whenFollowingValuesTakesTooManySteps() async throws {
		let cards = ["ace", "king", "queen", "jack", "ten", "nine", "eight", "seven"]
		let app = Self.app("a feed beside a table of cards", """
		\(Self.feedWithWelcomeBanner(badgeModule: "Feed").text.components(separatedBy: "@Instantiable(isRoot: true)")[0])\(SafeDIToolLibraryLoopValuesFollowedTests.table(holding: cards))
		\(Self.type("Root", isRoot: true, ["@Instantiated let feedFeature: FeedFeature"] + cards.map { "@Instantiated let \($0): Card" } + ["@Instantiated let table: Table"]))
		""")
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.warnings.map(\.message) == ["SafeDI didn’t check every value that `Root` hands to library types of other modules, because the types beneath `Root` lead through more library places than SafeDI follows. A type beneath `Root` could get `nil`, or another value than the one that the nearest type above it has. To make sure, write a test that builds `Root` and compares the optional values beneath it with the ones you expect."])
	}

	/// The user’s own avatar opens the feed again. No type may find a user within that user’s own tree, and a single module gives the card there
	/// none, but it would get the user of the root.
	@Test(arguments: [false, true], MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenTypeInTreeOfValueWouldGetAnotherOneFromFurtherOut(reversed: Bool, integration: MultiModuleIntegration) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(of: "App", in: fixtures, integration)):\(reversed ? 8 : 7):2: error: SafeDI cannot build `UserCard` as the types above it say: on some way to `UserCard` through a library type of another module, none of them makes `user: User?` for it, but it would get one from further out. One way to fix this is to move `UserCard` to module `Feeds`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.feedInAvatarOfUser(cardModule: "App").modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The two roots share nothing but libraries. SafeDI can’t follow the cards beneath `TableRoot`, which takes nothing away from what it says of `Root`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_warnsOfOneRootAlone_whenItsValuesTakeTooManyStepsToFollow(reversed: Bool) async throws {
		let app = Self.feedBesideRootWithTable(badgeModule: "Feed")
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.warnings.map(\.message) == ["SafeDI didn’t check every value that `TableRoot` hands to library types of other modules, because the types beneath `TableRoot` lead through more library places than SafeDI follows. A type beneath `TableRoot` could get `nil`, or another value than the one that the nearest type above it has. To make sure, write a test that builds `TableRoot` and compares the optional values beneath it with the ones you expect."])
		try await compareWithOneModule(app, reversed: reversed)
	}

	/// A root that SafeDI can’t follow to the end hides no wrong value of another one.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorOfOneRoot_whenValuesOfAnotherTakeTooManyStepsToFollow(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: SafeDI cannot hand `ThemedBadge` the `theme: Theme?` that `WelcomeBanner`, the nearest type above it that makes one, makes: on some way to `ThemedBadge` through a library type of another module, it would get `nil` instead. One way to fix this is to move `ThemedBadge` to module `Feed`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.feedBesideRootWithTable(badgeModule: "App").modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The first of the apps above as its error asks for it, and a feed whose cards get a badge of the app’s on every way.
	@Test(arguments: [feedWithWelcomeBanner(badgeModule: "Feed"), feedWithCards(badgeModule: "Profiles"), feedWithCards(badgeModule: "App"), towerOfRoomsWithLamps(ventModule: "Up"), feedInAvatarOfUser(cardModule: "Feeds")], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEveryTypeNearestValue_whenTypeIsMovedAsErrorSays(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await compareWithOneModule(app, reversed: reversed)
	}

	/// Apps in which nothing is wrong, though a value that a type receives only if available, or a place, is `nil` in them.
	@Test(arguments: [serviceForMocksAlone, rowBesideLazyOptionalLeaf, badgeNamedAfterMissingType, shopWithShelfOfGlowers, mailWithPressAndQuill], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEveryTypeWhatOneModuleGives_whenNilIsRight(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await compareWithOneModule(app, reversed: reversed)
	}

	/// Values of one library screen that would each like another of them: whichever is built first gets `nil` for the others, in one module too.
	/// The store starts last, since it holds a place that the app fills, and the value before it was refused for the `nil` that it has to get.
	@Test(arguments: [["Logger", "Store"], ["Logger", "Store", "Cache"], ["Logger", "Store", "Cache", "Router"]], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEveryTypeWhatOneModuleGives_whenValuesOfOneScreenWouldLikeEachOther(values: [String], reversed: Bool) async throws {
		try await compareWithOneModule(Self.screenOfValues(values, likes: { value in values.filter { $0 != value } }), reversed: reversed)
	}

	/// The twins of the apps above: nothing has to wait for the logger, so the store gets it.
	@Test(arguments: [["Logger", "Store"], ["Logger", "Store", "Cache"], ["Logger", "Store", "Cache", "Router"]], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsStoreItsLogger_whenLoggerWouldNotLikeStore(values: [String], reversed: Bool) async throws {
		let app = Self.screenOfValues(values, likes: { value in value == "Logger" ? [] : Array(values.prefix { $0 != value }) })
		try await compareWithOneModule(app, reversed: reversed)
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: "[true, true]",
			splitProbe: "{ let screen = Root().screen; return [screen.store.logger != nil, screen.store.logger === screen.logger] }()",
			filesToDelete: &filesToDelete,
		)
	}

	/// The footer is handed the first of `count` builders, whose page is handed the next, and so on. Each page is opened with the builders
	/// that are left, so the steps grow like the pages times the builders.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsValuesInProportionToPagesTimesBuilders_whenBuildersAreHandedToBuilders() async throws {
		var totals = [Int]()
		for count in [8, 16, 32] {
			try await totals.append(stepsFollowed(in: Self.feedWithPagesOpeningPages(count)))
		}
		#expect(totals == [1_058, 2_274, 5_858])
	}

	/// Each library fills the place of the one beneath with a type that opens that one again and has a place itself. So the levels stand within
	/// one another as deep as there are libraries, and each round hands on a place for each library.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsValuesInProportionToLibrariesTimesPlaces_whenLibrariesOpenOneAnotherAgain() async throws {
		var totals = [Int]()
		for count in [4, 8, 16] {
			try await totals.append(stepsFollowed(in: Self.librariesOpeningOneAnotherAgain(count)))
		}
		#expect(totals == [533, 1_963, 7_463])
	}

	/// The list’s row opens the first of `count` screens, each of which opens the next, and the last one opens the list again.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsValuesInProportionToTypesOfLoop_whenLoopGrowsLonger() async throws {
		var totals = [Int]()
		for count in [8, 16, 32] {
			try await totals.append(stepsFollowed(in: Self.listOpenedAgainByLast(of: count)))
		}
		#expect(totals == [184, 304, 544])
	}

	/// The app of `generate_throwsError_whenTypeWouldGetNothingThoughNearestTypeMakesValue` with `count` badges, each of which would find no
	/// theme. The steps hold the search for a way out too, which has a limit of its own.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsValuesInProportionToWrongValues_whenMoreTypesWouldGetNothing() async throws {
		var totals = [Int]()
		for count in [4, 8, 16] {
			let app = Self.feedWithWelcomeBanner(badgeCount: count)
			await #expect(throws: SafeDIToolMultiModuleTestError.self) {
				try await stepsFollowed(in: app) { totals.append($0) }
			}
		}
		#expect(totals == [5_571, 10_905, 22_005])
	}

	/// Where a library's type stands in no loop and one type alone makes each value, nothing can be wrong.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsNoValue_whenEveryValueIsMadeOnOneWay() async throws {
		let app = Self.app("a list whose row makes its theme", """
		// module: Lists package: shop
		public protocol Row: Sendable {}
		\(Self.type("ListScreen", isLibraryType: true, ["@Instantiated let row: any Row"]))
		// module: App package: shop
		import Lists
		\(Self.type("Theme", []))
		\(Self.type("Badge", ["@Received let theme: Theme"]))
		\(Self.type("PostRow", conformance: "Row", fulfilling: "(any Row)", ["@Instantiated let theme: Theme", "@Instantiated let badge: Badge"]))
		\(Self.type("Root", isRoot: true, ["@Instantiated let listScreen: ListScreen"]))
		""")
		let stepCount = try await stepsFollowed(in: app)
		#expect(stepCount == 0)
	}

	// MARK: Apps

	private static func feedWithWelcomeBanner(badgeModule: String) -> LibraryOwnTreeApp {
		let badge = type("ThemedBadge", conformance: "Badge", fulfilling: "(any Badge)", ["@Received(onlyIfAvailable: true) let theme: Theme?"])
		return app("a banner makes a theme for rows that open lists again, the badge in \(badgeModule)", """
		// module: Lists package: shop
		public protocol Banner: Sendable {}
		public protocol Row: Sendable {}
		\(type("Theme", []))
		\(type("ListScreen", isLibraryType: true, ["@Instantiated let row: any Row"]))
		\(type("HomeScreen", isLibraryType: true, ["@Instantiated let banner: any Banner", "@Instantiated let listScreen: ListScreen"]))
		// module: Feed package: shop
		import Lists
		public protocol Badge: Sendable {}
		\(type("WelcomeBanner", conformance: "Banner", fulfilling: "(any Banner)", ["@Instantiated let theme: Theme", "@Instantiated let listScreen: ListScreen"]))
		\(type("PostRow", conformance: "Row", fulfilling: "(any Row)", ["@Instantiated let badge: any Badge", "@Instantiated let listScreenBuilder: SendableInstantiator<ListScreen>"]))
		\(type("FeedFeature", isLibraryType: true, ["@Instantiated let homeScreen: HomeScreen"]))
		\(badgeModule == "Feed" ? badge : "")
		// module: App package: shop
		import Feed
		import Lists
		\(badgeModule == "App" ? badge : "")
		\(type("Root", isRoot: true, ["@Instantiated let feedFeature: FeedFeature"]))
		""")
	}

	/// The feed without its table of cards, and a second root with a table whose cards stand in more ways than SafeDI follows.
	private static func feedBesideRootWithTable(badgeModule: String) -> LibraryOwnTreeApp {
		let cards = ["ace", "king", "queen", "jack", "ten", "nine", "eight", "seven"]
		let feed = feedWithWelcomeBanner(badgeModule: badgeModule)
		return app("\(feed.name), beside a root with a table of cards", """
		\(feed.text)
		\(SafeDIToolLibraryLoopValuesFollowedTests.table(holding: cards))
		\(type("TableRoot", isRoot: true, cards.map { "@Instantiated let \($0): Card" } + ["@Instantiated let table: Table"]))
		""")
	}

	/// The card of a feed shows a user if there is one, and opens a page with a user of its own, whose avatar opens the feed again.
	private static func feedInAvatarOfUser(cardModule: String) -> LibraryOwnTreeApp {
		let card = type("UserCard", conformance: "Card", fulfilling: "(any Card)", ["@Received(onlyIfAvailable: true) let user: User?", "@Instantiated let profilePageBuilder: SendableInstantiator<ProfilePage>"])
		return app("a user’s avatar opens the feed again, the card in \(cardModule)", """
		// module: Users package: shop
		public protocol Avatar: Sendable {}
		\(type("User", isLibraryType: true, ["@Instantiated let avatar: any Avatar"]))
		// module: Feeds package: shop
		import Users
		public protocol Card: Sendable {}
		\(type("Feed", isLibraryType: true, ["@Instantiated let card: any Card"]))
		\(type("ProfilePage", isLibraryType: true, ["@Instantiated let user: User"]))
		\(cardModule == "Feeds" ? card : "")
		// module: Avatars package: shop
		import Users
		import Feeds
		\(type("FeedAvatar", conformance: "Avatar", fulfilling: "(any Avatar)", ["@Instantiated let feedBuilder: SendableInstantiator<Feed>"]))
		\(type("Home", isLibraryType: true, ["@Instantiated let feed: Feed", "@Instantiated let profilePageBuilder: Instantiator<ProfilePage>"]))
		// module: App package: shop
		import Users
		import Feeds
		import Avatars
		\(cardModule == "App" ? card : "")
		\(type("Root", isRoot: true, ["@Instantiated let user: User", "@Instantiated let home: Home"]))
		""")
	}

	/// `feedWithWelcomeBanner` beside a second root, whose lamps each receive the desk that they stand on. Judged by its signature alone, `House`
	/// can’t hand a lamp its desk, but `Desk` itself does.
	private static let feedBesideHouse: LibraryOwnTreeApp = {
		let feed = feedWithWelcomeBanner(badgeModule: "App")
		let parts = feed.text.components(separatedBy: "// module: App package: shop\n")
		return app("\(feed.name), beside a house", """
		\(parts[0])// module: Desks package: shop
		public protocol Lamp: Sendable {}
		\(type("Desk", isLibraryType: true, ["@Instantiated(onlyIfAvailable: true) let lamp: (any Lamp)?"]))
		\(type("Study", isLibraryType: true, ["@Instantiated let desk: Desk"]))
		// module: Houses package: shop
		import Desks
		\(type("House", isLibraryType: true, ["@Instantiated let desk: Desk", "@Instantiated let studyBuilder: Instantiator<Study>"]))
		// module: App package: shop
		import Desks
		import Houses
		\(parts[1])
		\(type("DeskLamp", conformance: "Lamp", fulfilling: "(any Lamp)", ["@Received(onlyIfAvailable: true) let desk: Desk?"]))
		\(type("HouseRoot", isRoot: true, ["@Instantiated let house: House"]))
		""")
	}()

	/// `text` with a theme that isn’t `public`.
	private static func withPackageTheme(_ text: String) -> String {
		text.components(separatedBy: "\n").map { line in
			line.contains(": Theme") || line.contains("class Theme:") ? line.replacingOccurrences(of: "public ", with: "package ") : line
		}.joined(separator: "\n")
	}

	/// `feedWithWelcomeBanner` beside a panel of another package that shows a badge as well. The root alone holds it.
	private static func feedBesideAdPanel(themeAccess: String, badgeModule: String, panelSeesFeed: Bool) -> LibraryOwnTreeApp {
		let badgeProtocol = "public protocol Badge: Sendable {}\n"
		let text = feedWithWelcomeBanner(badgeModule: badgeModule).text
			.replacingOccurrences(of: badgeProtocol, with: "")
			.replacingOccurrences(of: "public protocol Banner", with: "\(badgeProtocol)public protocol Banner")
			.replacingOccurrences(of: type("Root", isRoot: true, ["@Instantiated let feedFeature: FeedFeature"]), with: type("Root", isRoot: true, ["@Instantiated let adPanel: AdPanel", "@Instantiated let feedFeature: FeedFeature"]))
			.replacingOccurrences(of: "// module: App package: shop", with: """
			// module: AdKit package: ads
			\(panelSeesFeed ? "import Feed\n" : "")import Lists
			\(type("AdPanel", isLibraryType: true, ["@Instantiated let badge: any Badge"]))
			// module: App package: shop
			import AdKit
			""")
		var app = app("a panel of another package \(panelSeesFeed ? "that sees the feed " : "")shows a badge beside the feed, a `\(themeAccess)` theme, the badge in \(badgeModule)", themeAccess == "package" ? withPackageTheme(text) : text)
		app.dependsOnlyOnImports = true
		return app
	}

	/// `accountsOpenedByNumber` beside a panel of another package, which has a place for an icon as well. The root alone holds it.
	private static func accountsBesideAdPanel(iconModule: String) -> LibraryOwnTreeApp {
		let icon = type("ThemedIcon", conformance: "Icon", fulfilling: "(any Icon)", ["@Received(onlyIfAvailable: true) let theme: Theme?"])
		let parts = accountsOpenedByNumber.text
			.replacingOccurrences(of: "\(icon)\n", with: "")
			.replacingOccurrences(of: type("Root", isRoot: true, ["@Instantiated let shopFeature: ShopFeature"]), with: type("Root", isRoot: true, ["@Instantiated let adPanel: AdPanel", "@Instantiated let shopFeature: ShopFeature"]))
			.components(separatedBy: "// module: App package: shop\n")
		var app = app("a panel of another package has a place for an icon beside the shop, the icon in \(iconModule)", """
		\(parts[0])\(iconModule == "Shop" ? "\(icon)\n" : "")// module: AdKit package: ads
		import Base
		\(type("AdPanel", isLibraryType: true, ["@Instantiated(onlyIfAvailable: true) let icon: (any Icon)?"]))
		// module: App package: shop
		import AdKit
		\(parts[1])\(iconModule == "App" ? "\n\(icon)" : "")
		""")
		app.dependsOnlyOnImports = true
		return app
	}

	/// The same library of badges in an app whose root makes the tint and holds the panel, or a wall with the panel on it, without a place.
	private static func rootWithPanel(tintAccess: String, hasPanelInBetween: Bool) -> LibraryOwnTreeApp {
		let top = hasPanelInBetween ? "Wall" : "Panel"
		return app("a root makes a \(tintAccess) tint for the badge in another package’s \(top)", """
		// module: BadgeKit package: kit
		@Instantiable
		\(tintAccess) final class Tint: Instantiable, Sendable {
			\(tintAccess) init() {}
		}
		@Instantiable
		public final class Mark: Instantiable, Sendable {
			\(tintAccess) init(tint: Tint?) { self.tint = tint }
			@Received(onlyIfAvailable: true) \(tintAccess) let tint: Tint?
		}
		\(type("Badge", isLibraryType: true, ["@Instantiated let mark: Mark"]))
		// module: PanelKit package: other
		import BadgeKit
		\(type("Panel", isLibraryType: true, ["@Instantiated let badge: Badge"]))
		\(hasPanelInBetween ? "// module: WallKit package: other\nimport PanelKit\n\(type("Wall", isLibraryType: true, ["@Instantiated let panel: Panel"]))" : "")
		// module: Shell package: kit
		import BadgeKit
		import PanelKit
		\(hasPanelInBetween ? "import WallKit" : "")
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			\(tintAccess) init(tint: Tint, panel: \(top)) { self.tint = tint; self.panel = panel }
			@Instantiated \(tintAccess) let tint: Tint
			@Instantiated public let panel: \(top)
		}
		""")
	}

	/// The same app, whose badge takes the tint as a protocol.
	private static func rootWithShade(shadeAccess: String) -> LibraryOwnTreeApp {
		app("a root makes a tint for the badge in another package’s panel, which takes it as a \(shadeAccess) protocol", """
		// module: BadgeKit package: kit
		\(shadeAccess) protocol Shade: AnyObject, Sendable {}
		@Instantiable(fulfillingAdditionalTypes: [Shade.self])
		public final class Tint: Shade, Instantiable, Sendable {
			public init() {}
		}
		@Instantiable
		public final class Mark: Instantiable, Sendable {
			\(shadeAccess) init(tint: (any Shade)?) { self.tint = tint }
			@Received(onlyIfAvailable: true) \(shadeAccess) let tint: (any Shade)?
		}
		\(type("Badge", isLibraryType: true, ["@Instantiated let mark: Mark"]))
		// module: PanelKit package: other
		import BadgeKit
		\(type("Panel", isLibraryType: true, ["@Instantiated let badge: Badge"]))
		// module: Shell package: kit
		import BadgeKit
		import PanelKit
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			\(shadeAccess) init(tint: any Shade, panel: Panel) { self.tint = tint; self.panel = panel }
			@Instantiated \(shadeAccess) let tint: any Shade
			@Instantiated public let panel: Panel
		}
		""")
	}

	/// An app and its badges in one package, with the panels and screens of another package between them.
	private static func feedWithPanel(tintAccess: String) -> LibraryOwnTreeApp {
		app("a feed makes a \(tintAccess) tint for the badge in another package’s panel", """
		// module: BadgeKit package: kit
		@Instantiable
		\(tintAccess) final class Tint: Instantiable, Sendable {
			\(tintAccess) init() {}
		}
		@Instantiable
		public final class Mark: Instantiable, Sendable {
			\(tintAccess) init(tint: Tint?) { self.tint = tint }
			@Received(onlyIfAvailable: true) \(tintAccess) let tint: Tint?
		}
		\(type("Badge", isLibraryType: true, ["@Instantiated let mark: Mark"]))
		\(panelAndScreen)
		// module: Shell package: kit
		import BadgeKit
		import PanelKit
		import ScreenKit
		@Instantiable(fulfillingAdditionalTypes: [(any Feed).self])
		public final class LiveFeed: Feed, Instantiable, Sendable {
			\(tintAccess) init(tint: Tint, panel: Panel) { self.tint = tint; self.panel = panel }
			@Instantiated \(tintAccess) let tint: Tint
			@Instantiated public let panel: Panel
		}
		\(type("Root", isRoot: true, ["@Instantiated let screen: Screen"]))
		""")
	}

	/// The same app with a tint that the badge knows by two protocols.
	private static let feedWithPanelOfTintOfTwoProtocols = app("a feed makes a tint of two protocols for the badge in another package’s panel", """
	// module: BadgeKit package: kit
	package protocol Shade: Sendable {}
	package protocol Tone: Sendable {}
	@Instantiable(fulfillingAdditionalTypes: [(any Shade & Tone & Sendable).self])
	public final class Tint: Shade, Tone, Instantiable {
		public init() {}
	}
	@Instantiable
	public final class Mark: Instantiable, Sendable {
		package init(tint: (any Shade & Tone & Sendable)?) { self.tint = tint }
		@Received(onlyIfAvailable: true) package let tint: (any Shade & Tone & Sendable)?
	}
	\(type("Badge", isLibraryType: true, ["@Instantiated let mark: Mark"]))
	\(panelAndScreen)
	// module: Shell package: kit
	import BadgeKit
	import PanelKit
	import ScreenKit
	@Instantiable(fulfillingAdditionalTypes: [(any Feed).self])
	public final class LiveFeed: Feed, Instantiable, Sendable {
		package init(tint: any Shade & Tone & Sendable, panel: Panel) { self.tint = tint; self.panel = panel }
		@Instantiated package let tint: any Shade & Tone & Sendable
		@Instantiated public let panel: Panel
	}
	\(type("Root", isRoot: true, ["@Instantiated let screen: Screen"]))
	""")

	private static let panelAndScreen = """
	// module: PanelKit package: other
	import BadgeKit
	\(type("Panel", isLibraryType: true, ["@Instantiated let badge: Badge"]))
	// module: ScreenKit package: other
	public protocol Feed: Sendable {}
	\(type("Screen", isLibraryType: true, ["@Instantiated let feed: any Feed"]))
	"""

	/// A page makes a club, and the page’s slots offer a button that only the app has. `CourtTabs` opens the page through a `Sendable` builder,
	/// which can’t hand the club to the button.
	private static func clubWithCourts(appListsEveryModule: Bool) -> LibraryOwnTreeApp {
		var app = app("a page makes a club for a button that the app adds\(appListsEveryModule ? "" : ", and the app lists few modules")", """
		// module: Courts package: shop
		public protocol SlotPicker: Sendable {}
		\(type("Club", []))
		\(type("ClubPage", isLibraryType: true, ["@Instantiated let club: Club", "@Instantiated let slotPicker: any SlotPicker"]))
		// module: Partners package: shop
		import Courts
		\(type("PartnerPage", ["@Instantiated let clubPageBuilder: Instantiator<ClubPage>", "@Instantiated let slotPickerBuilder: SendableErasedInstantiator<(), any SlotPicker>"]))
		// module: Slots package: shop
		import Courts
		public protocol ReserveButton: Sendable {}
		\(type("SlotTable", conformance: "SlotPicker", fulfilling: "(any SlotPicker)", ["@Instantiated let reserveButton: any ReserveButton"]))
		// module: Tabs package: shop
		import Courts
		import Partners
		\(type("CourtTabs", isLibraryType: true, ["@Instantiated let partnerPage: PartnerPage", "@Instantiated let clubPageBuilder: SendableInstantiator<ClubPage>"]))
		// module: Shell package: shop
		import Courts
		import Slots
		import Tabs
		\(type("CourtMain", isLibraryType: true, ["@Instantiated let courtTabs: CourtTabs"]))
		// module: App package: shop
		import Courts
		import Shell
		import Slots
		\(appListsEveryModule ? "import Partners\nimport Tabs" : "")
		\(type("ReserveCourt", conformance: "ReserveButton", fulfilling: "(any ReserveButton)", ["@Received(onlyIfAvailable: true) let club: Club?"]))
		\(type("Root", isRoot: true, ["@Instantiated let courtMain: CourtMain"]))
		""")
		app.dependsOnlyOnImports = true
		return app
	}

	/// `feedWithWelcomeBanner` with `badgeCount` places for a badge, all filled by the app.
	private static func feedWithWelcomeBanner(badgeCount: Int) -> LibraryOwnTreeApp {
		let numbers = 1...badgeCount
		return app("a banner makes a theme for rows with \(badgeCount) badges", """
		// module: Lists package: shop
		public protocol Banner: Sendable {}
		public protocol Row: Sendable {}
		\(type("Theme", []))
		\(type("ListScreen", isLibraryType: true, ["@Instantiated let row: any Row"]))
		\(type("HomeScreen", isLibraryType: true, ["@Instantiated let banner: any Banner", "@Instantiated let listScreen: ListScreen"]))
		// module: Feed package: shop
		import Lists
		\(numbers.map { "public protocol Badge\($0): Sendable {}" }.joined(separator: "\n"))
		\(type("WelcomeBanner", conformance: "Banner", fulfilling: "(any Banner)", ["@Instantiated let theme: Theme", "@Instantiated let listScreen: ListScreen"]))
		\(type("PostRow", conformance: "Row", fulfilling: "(any Row)", numbers.map { "@Instantiated let badge\($0): any Badge\($0)" } + ["@Instantiated let listScreenBuilder: SendableInstantiator<ListScreen>"]))
		\(type("FeedFeature", isLibraryType: true, ["@Instantiated let homeScreen: HomeScreen"]))
		// module: App package: shop
		import Feed
		import Lists
		\(numbers.map { type("ThemedBadge\($0)", conformance: "Badge\($0)", fulfilling: "(any Badge\($0))", ["@Received(onlyIfAvailable: true) let theme: Theme?"]) }.joined(separator: "\n"))
		\(type("Root", isRoot: true, ["@Instantiated let feedFeature: FeedFeature"]))
		""")
	}

	/// A list whose row opens the first of `count` screens of the app, each of which opens the next. The last one opens the list again.
	private static func listOpenedAgainByLast(of count: Int) -> LibraryOwnTreeApp {
		let steps = (1...count).map { number in
			type("Step\(number)", number < count ? ["@Instantiated let step\(number + 1)Builder: Instantiator<Step\(number + 1)>"] : ["@Received let theme: Theme", "@Instantiated let screenBuilder: Instantiator<Screen>"])
		}
		return app("a list that \(count) screens lead back to", """
		// module: Lists package: shop
		public protocol Row: Sendable {}
		\(type("Theme", []))
		\(type("Screen", isLibraryType: true, ["@Instantiated let theme: Theme", "@Instantiated let row: any Row"]))
		// module: App package: shop
		import Lists
		\(steps.joined(separator: "\n"))
		\(type("StepRow", conformance: "Row", fulfilling: "(any Row)", ["@Instantiated let step1Builder: Instantiator<Step1>"]))
		\(type("Root", isRoot: true, ["@Instantiated let screen: Screen"]))
		""")
	}

	/// A screen of one module whose feed is of another one, which holds a panel with the badge. Only the app sees both modules.
	private static func feedOfModuleThatDoesNotSeeScreen(tintAccess: String) -> LibraryOwnTreeApp {
		var app = app("a feed of a module that doesn’t see the screen’s, with a \(tintAccess) tint", """
		// module: Base package: kit
		public protocol Feed: AnyObject {}
		// module: BadgeKit package: kit
		@Instantiable
		\(tintAccess) final class Tint: Instantiable, Sendable {
			package init() {}
		}
		@Instantiable
		public final class Mark: Instantiable, Sendable {
			package init(tint: Tint?) { self.tint = tint }
			@Received(onlyIfAvailable: true) package let tint: Tint?
		}
		\(type("Badge", isLibraryType: true, ["@Instantiated let mark: Mark"]))
		// module: PanelKit package: other
		import BadgeKit
		\(type("Panel", isLibraryType: true, ["@Instantiated let badge: Badge"]))
		// module: FeedKit package: kit
		import Base
		import PanelKit
		\(type("LiveFeed", conformance: "Feed", fulfilling: "(any Feed)", ["@Instantiated let panel: Panel"]))
		// module: ScreenKit package: other
		import Base
		\(type("Screen", isLibraryType: true, ["@Instantiated let feed: any Feed"]))
		// module: Shell package: kit
		import BadgeKit
		import FeedKit
		import PanelKit
		import ScreenKit
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			package init(tint: Tint, screen: Screen) { self.tint = tint; self.screen = screen }
			@Instantiated package let tint: Tint
			@Instantiated public let screen: Screen
		}
		""")
		app.dependsOnlyOnImports = true
		return app
	}

	/// `towerOfRoomsWithLamps` with each protocol in a module of its own beneath all the others, and each filling type in one that sees that alone.
	/// The libraries above them see them, so `Dens` fills the hat’s place, and `Up` the vent’s.
	private static let towerWhoseFillsSeeNoPlace: LibraryOwnTreeApp = {
		var tower = app("a den is opened with a lamp and opens the room again, and no filling type’s module sees its place", """
		// module: Base package: shop
		public protocol Hat: Sendable {}
		public protocol Vent: Sendable {}
		public protocol Grille: Sendable {}
		public protocol Door: Sendable {}
		\(type("Lamp", []))
		// module: Kit package: shop
		import Base
		\(type("Room", isLibraryType: true, ["@Instantiated let shelfBuilder: Instantiator<Shelf>"]))
		\(type("Shelf", ["@Received let lamp: Lamp", "@Instantiated let hat: any Hat"]))
		// module: Hats package: shop
		import Base
		\(type("HatFill", conformance: "Hat", fulfilling: "(any Hat)", ["@Instantiated(onlyIfAvailable: true) let vent: (any Vent)?", "@Instantiated(fulfilledByType: \"Den\") let denBuilder: SendableErasedInstantiator<Lamp, any Door>"]))
		// module: Dens package: shop
		import Base
		import Hats
		import Kit
		\(type("Den", conformance: "Door", fulfilling: "(any Door)", ["@Forwarded let lamp: Lamp", "@Instantiated let roomBuilder: SendableInstantiator<Room>"]))
		\(type("House", isLibraryType: true, ["@Instantiated let roomBuilder: Instantiator<Room>"]))
		// module: Vents package: shop
		import Base
		\(type("UpVent", conformance: "Vent", fulfilling: "(any Vent)", ["@Instantiated(fulfilledByType: \"VentFill\") let grilleBuilder: SendableErasedInstantiator<(), any Grille>"]))
		// module: Up package: shop
		import Base
		import Dens
		import Hats
		import Kit
		import Vents
		\(type("Tower", isLibraryType: true, ["@Instantiated let houseBuilder: Instantiator<House>"]))
		// module: Grilles package: shop
		import Base
		\(type("VentFill", conformance: "Grille", fulfilling: "(any Grille)", ["@Received let lamp: Lamp"]))
		// module: App package: shop
		import Base
		import Dens
		import Grilles
		import Hats
		import Kit
		import Up
		import Vents
		\(type("Root", isRoot: true, ["@Instantiated let lamp: Lamp", "@Instantiated let towerBuilder: Instantiator<Tower>"]))
		""")
		tower.dependsOnlyOnImports = true
		return tower
	}()

	private static func towerOfRoomsWithLamps(ventModule: String) -> LibraryOwnTreeApp {
		let vent = type("VentFill", conformance: "Grille", fulfilling: "(any Grille)", ["@Received let lamp: Lamp"])
		return app("a den is opened with a lamp and opens the room again, the vent in \(ventModule)", """
		// module: Kit package: shop
		public protocol Hat: Sendable {}
		public protocol Vent: Sendable {}
		\(type("Lamp", []))
		\(type("Room", isLibraryType: true, ["@Instantiated let shelfBuilder: Instantiator<Shelf>"]))
		\(type("Shelf", ["@Received let lamp: Lamp", "@Instantiated let hat: any Hat"]))
		// module: Mid package: shop
		import Kit
		\(type("HatFill", conformance: "Hat", fulfilling: "(any Hat)", ["@Instantiated(onlyIfAvailable: true) let vent: (any Vent)?", "@Instantiated let denBuilder: SendableInstantiator<Den>"]))
		\(type("Den", ["@Forwarded let lamp: Lamp", "@Instantiated let roomBuilder: SendableInstantiator<Room>"]))
		\(type("House", isLibraryType: true, ["@Instantiated let roomBuilder: Instantiator<Room>"]))
		// module: Up package: shop
		import Kit
		import Mid
		public protocol Grille: Sendable {}
		\(type("UpVent", conformance: "Vent", fulfilling: "(any Vent)", ["@Instantiated(fulfilledByType: \"VentFill\") let grilleBuilder: SendableErasedInstantiator<(), any Grille>"]))
		\(type("Tower", isLibraryType: true, ["@Instantiated let houseBuilder: Instantiator<House>"]))
		\(ventModule == "Up" ? vent : "")
		// module: App package: shop
		import Kit
		import Mid
		import Up
		\(ventModule == "App" ? vent : "")
		\(type("Root", isRoot: true, ["@Instantiated let lamp: Lamp", "@Instantiated let towerBuilder: Instantiator<Tower>"]))
		""")
	}

	private static let houseWithGates = app("a house whose gates lead to sheds whose post opens the house’s rooms", """
	// module: Porches package: shop
	public protocol Post: Sendable {}
	public protocol Bolt: Sendable {}
	\(type("Shed", isLibraryType: true, ["@Instantiated(fulfilledByType: \"Pole\") let postBuilder: ErasedInstantiator<(), any Post>"]))
	\(type("SideGate", isLibraryType: true, ["@Instantiated let shed: LazilyInstantiated<Shed>", "@Instantiated let bolt: any Bolt"]))
	\(type("FrontGate", isLibraryType: true, ["@Instantiated let shedBuilder: Instantiator<Shed>"]))
	\(type("BackGate", isLibraryType: true, ["@Instantiated let shedBuilder: Instantiator<Shed>"]))
	// module: Houses package: shop
	import Porches
	public protocol Window: Sendable {}
	\(type("Room", ["@Instantiated let sideGateBuilder: SendableInstantiator<SideGate>", "@Instantiated let frontGateBuilder: SendableInstantiator<FrontGate>", "@Instantiated let backGateBuilder: Instantiator<BackGate>", "@Instantiated let atticBuilder: SendableInstantiator<Attic>"]))
	\(type("Attic", isLibraryType: true, ["@Instantiated let frontGate: FrontGate", "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]))
	\(type("Pole", conformance: "Post", fulfilling: "(any Post)", ["@Instantiated let atticBuilder: Instantiator<Attic>", "@Instantiated let roomBuilder: Instantiator<Room>"]))
	\(type("Rod", conformance: "Bolt", fulfilling: "(any Bolt)", ["@Instantiated let roomBuilder: Instantiator<Room>"]))
	\(type("House", isLibraryType: true, ["@Instantiated let frontGateBuilder: SendableInstantiator<FrontGate>", "@Instantiated let sideGateBuilder: SendableInstantiator<SideGate>", "@Instantiated let backGateBuilder: Instantiator<BackGate>"]))
	\(type("Manor", isLibraryType: true, ["@Instantiated let houseBuilder: SendableInstantiator<House>", "@Instantiated let frontGateBuilder: SendableInstantiator<FrontGate>"]))
	// module: App package: shop
	import Porches
	import Houses
	\(type("Glass", conformance: "Window", fulfilling: "(any Window)", ["@Instantiated let houseBuilder: Instantiator<House>"]))
	\(type("Root", isRoot: true, ["@Instantiated let manor: Manor"]))
	""")

	private static let albumsWithCaptions = app("an album opened from a party shows a caption with the party's queue", """
	// module: Player package: shop
	public protocol RowMenu: Sendable {}
	public protocol QueueBadge: Sendable {}
	public protocol PartyTab: Sendable {}
	\(type("Queue", []))
	\(type("PlayerScreen", isLibraryType: true, ["@Instantiated(fulfilledByType: \"PartyScreen\") let partyTabBuilder: ErasedInstantiator<(), any PartyTab>", "@Instantiated let queueListBuilder: Instantiator<QueueList>"]))
	\(type("QueueList", ["@Received let queue: Queue", "@Instantiated let rowMenu: any RowMenu"]))
	// module: Albums package: shop
	import Player
	\(type("PartyScreen", conformance: "PartyTab", fulfilling: "(any PartyTab)", ["@Instantiated let queue: Queue", "@Instantiated let playerScreenBuilder: Instantiator<PlayerScreen>"]))
	\(type("AlbumMenu", conformance: "RowMenu", fulfilling: "(any RowMenu)", ["@Instantiated let queueBadge: any QueueBadge", "@Instantiated let albumBuilder: SendableInstantiator<Album>"]))
	\(type("Album", ["@Instantiated let playerScreen: PlayerScreen"]))
	\(type("AlbumsFeature", isLibraryType: true, ["@Instantiated let albumBuilder: Instantiator<Album>"]))
	// module: Badges package: shop
	import Player
	import Albums
	public protocol Label: Sendable {}
	\(type("AlbumBadge", conformance: "QueueBadge", fulfilling: "(any QueueBadge)", ["@Instantiated(fulfilledByType: \"AlbumLabel\") let labelBuilder: SendableErasedInstantiator<(), any Label>"]))
	\(type("BadgesFeature", isLibraryType: true, ["@Instantiated let albumsFeatureBuilder: Instantiator<AlbumsFeature>"]))
	// module: Labels package: shop
	import Player
	import Albums
	import Badges
	public protocol Caption: Sendable {}
	\(type("AlbumLabel", conformance: "Label", fulfilling: "(any Label)", ["@Instantiated(fulfilledByType: \"AlbumCaption\") let captionBuilder: ErasedInstantiator<(), any Caption>"]))
	\(type("LabelsFeature", isLibraryType: true, ["@Instantiated let badgesFeatureBuilder: Instantiator<BadgesFeature>"]))
	// module: Captions package: shop
	import Player
	import Albums
	import Badges
	import Labels
	public protocol Line: Sendable {}
	\(type("AlbumCaption", conformance: "Caption", fulfilling: "(any Caption)", ["@Instantiated let line: any Line"]))
	\(type("QueueLine", conformance: "Line", fulfilling: "(any Line)", ["@Received let queue: Queue"]))
	\(type("CaptionsFeature", isLibraryType: true, ["@Instantiated let labelsFeatureBuilder: Instantiator<LabelsFeature>"]))
	// module: App package: shop
	import Player
	import Albums
	import Badges
	import Labels
	import Captions
	\(type("Root", isRoot: true, ["@Instantiated let queue: Queue", "@Instantiated let captionsFeatureBuilder: Instantiator<CaptionsFeature>"]))
	""")

	/// A library’s screen builds `values`, each of which receives only if available what `likes` lists. The store holds a place that the app fills.
	private static func screenOfValues(_ values: [String], likes: (String) -> [String]) -> LibraryOwnTreeApp {
		app("a screen of values that would like each other", """
		// module: Kit package: shop
		public protocol Slot: Sendable {}
		\(values.map { value in
			type(value, likes(value).map { "@Received(onlyIfAvailable: true) let \($0.lowercased()): \($0)?" } + (value == "Store" ? ["@Instantiated let slot: any Slot"] : []))
		}.joined(separator: "\n"))
		\(type("Screen", isLibraryType: true, values.map { "@Instantiated let \($0.lowercased()): \($0)" }))
		// module: App package: shop
		import Kit
		\(type("Fill", conformance: "Slot", fulfilling: "(any Slot)", []))
		\(type("Root", isRoot: true, ["@Instantiated let screen: Screen"]))
		""")
	}

	private static func feedWithCards(badgeModule: String) -> LibraryOwnTreeApp {
		let badge = type("ThemedBadge", conformance: "Badge", fulfilling: "(any Badge)", ["@Received(onlyIfAvailable: true) let theme: Theme?"])
		return app("a profile opens the feed, whose cards have a badge, again, the badge in \(badgeModule)", """
		// module: Base package: shop
		public protocol Feed: Sendable {}
		public protocol Post: Sendable {}
		public protocol Profile: Sendable {}
		public protocol Badge: Sendable {}
		public protocol Card: Sendable {}
		\(type("Theme", []))
		// module: Feeds package: shop
		import Base
		\(type("FeedScreen", isLibraryType: true, conformance: "Feed", fulfilling: "(any Feed)", ["@Instantiated(fulfilledByType: \"PostScreen\") let postBuilder: ErasedInstantiator<(), any Post>"]))
		// module: Posts package: shop
		import Base
		\(type("PostScreen", isLibraryType: true, conformance: "Post", fulfilling: "(any Post)", ["@Received(onlyIfAvailable: true) let theme: Theme?", "@Instantiated let card: any Card", "@Instantiated(fulfilledByType: \"ProfileScreen\") let authorBuilder: SendableErasedInstantiator<(), any Profile>"]))
		// module: Profiles package: shop
		import Base
		import Feeds
		import Posts
		\(type("CardView", conformance: "Card", fulfilling: "(any Card)", ["@Instantiated(onlyIfAvailable: true) let badge: (any Badge)?"]))
		\(type("ProfileScreen", conformance: "Profile", fulfilling: "(any Profile)", ["@Instantiated let theme: Theme", "@Instantiated(fulfilledByType: \"FeedScreen\") let feedBuilder: ErasedInstantiator<(), any Feed>"]))
		\(type("Home", isLibraryType: true, ["@Instantiated(fulfilledByType: \"FeedScreen\") let startBuilder: ErasedInstantiator<(), any Feed>"]))
		\(badgeModule == "Profiles" ? badge : "")
		// module: App package: shop
		import Base
		import Feeds
		import Posts
		import Profiles
		\(badgeModule == "App" ? badge : "")
		\(type("Root", isRoot: true, ["@Instantiated let theme: Theme", "@Instantiated let home: Home"]))
		""")
	}

	/// `SampleWeather` stands in for the weather in mocks and is no part of the app.
	private static let serviceForMocksAlone = app("a service that only mocks have", """
	// module: Weather package: shop
	public protocol WeatherService: Sendable {}
	// module: Samples package: shop
	import Weather
	#if DEBUG
	@Instantiable(fulfillingAdditionalTypes: [(any WeatherService).self], mockOnly: true)
	public final class SampleWeather: WeatherService, @unchecked Sendable {
		public init() {}
		public static func mock() -> SampleWeather { SampleWeather() }
	}
	#endif
	// module: Forecast package: shop
	import Weather
	import Samples
	\(type("ForecastRow", ["@Received(onlyIfAvailable: true) let weather: (any WeatherService)?"]))
	\(type("ForecastScreen", isLibraryType: true, ["@Instantiated(onlyIfAvailable: true) let weather: (any WeatherService)?", "@Instantiated let forecastRow: ForecastRow"]))
	// module: App package: shop
	import Weather
	import Samples
	import Forecast
	\(type("Root", isRoot: true, ["@Instantiated let forecastScreen: ForecastScreen"]))
	""")

	/// A `LazilyInstantiated<Cover?>` can hold nothing, so it gives `CoverRow` no `Cover`.
	private static let rowBesideLazyOptionalLeaf = app("a panel is handed a lazy cover that can be missing", """
	// module: Books package: shop
	public protocol Shelf: Sendable {}
	\(type("Cover", []))
	\(type("BookPanel", ["@Forwarded let cover: LazilyInstantiated<Cover?>", "@Instantiated let shelf: any Shelf"]))
	\(type("BookScreen", isLibraryType: true, ["@Instantiated let bookPanelBuilder: Instantiator<BookPanel>"]))
	// module: App package: shop
	import Books
	\(type("CoverRow", ["@Received(onlyIfAvailable: true) let cover: Cover?"]))
	\(type("BookShelf", conformance: "Shelf", fulfilling: "(any Shelf)", ["@Instantiated let coverRow: CoverRow", "@Instantiated let bookScreenBuilder: Instantiator<BookScreen>"]))
	\(type("Root", isRoot: true, ["@Instantiated let bookScreen: BookScreen"]))
	""")

	/// `HomeScreen` names the type for its badge, which no module of the app has, so `StarBadge` isn't it.
	private static let badgeNamedAfterMissingType = app("a place names a type that the app doesn't have", """
	// module: Home package: shop
	public protocol Badge: Sendable {}
	\(type("HomeScreen", isLibraryType: true, ["@Instantiated(fulfilledByType: \"HolidayBadge\", onlyIfAvailable: true) let badge: (any Badge)?"]))
	// module: App package: shop
	import Home
	\(type("StarBadge", conformance: "Badge", fulfilling: "(any Badge)", []))
	\(type("Root", isRoot: true, ["@Instantiated let homeScreen: HomeScreen", "@Instantiated let starBadge: StarBadge"]))
	""")

	/// The list of a message screen leads to the next message screen, whose reply button gets the list’s account. Beside it stand two values
	/// that would like each other: which of them gets `nil` follows the order of the properties in one module too, and is no reason to refuse the app.
	private static let mailWithPressAndQuill = app("a message screen beside two values that would like each other", """
	// module: Lists package: shop
	public protocol MessagePage: Sendable {}
	\(type("Account", []))
	\(type("MessageRow", ["@Instantiated(fulfilledByType: \"MessageScreen\") let messagePageBuilder: ErasedInstantiator<(), any MessagePage>"]))
	\(type("MessageList", isLibraryType: true, ["@Instantiated let account: Account", "@Instantiated let messageRow: MessageRow"]))
	\(type("Press", ["@Received(onlyIfAvailable: true) let quill: Quill?"]))
	\(type("Quill", ["@Received(onlyIfAvailable: true) let press: Press?"]))
	\(type("MailTab", isLibraryType: true, ["@Instantiated let account: Account", "@Instantiated let messageList: MessageList", "@Received(onlyIfAvailable: true) let quill: Quill?", "@Received(onlyIfAvailable: true) let press: Press?"]))
	// module: Pages package: shop
	import Lists
	public protocol ReplyButton: Sendable {}
	\(type("MessageScreen", conformance: "MessagePage", fulfilling: "(any MessagePage)", ["@Instantiated let replyButton: any ReplyButton", "@Instantiated let messageListBuilder: Instantiator<MessageList>"]))
	\(type("MailScreen", isLibraryType: true, ["@Instantiated let press: Press", "@Instantiated let quill: Quill", "@Instantiated let mailTab: MailTab", "@Instantiated let messageScreenBuilder: SendableInstantiator<MessageScreen>"]))
	// module: App package: shop
	import Lists
	import Pages
	\(type("ReplyFromAccount", conformance: "ReplyButton", fulfilling: "(any ReplyButton)", ["@Received let account: Account"]))
	\(type("Root", isRoot: true, ["@Instantiated let account: Account", "@Instantiated let mailScreen: MailScreen"]))
	""")

	/// `Shop` fills every place of the kit but the shade of a lamp, which the app fills. A lamp opens a hall, whose barn opens a house with the
	/// next lamp, and `Cellar`’s lamp stands beneath no lock.
	private static let shopWithShelfOfGlowers = app("a lamp opens a hall that leads to the next lamp", """
	// module: Kit package: shop
	public protocol Light: Sendable {}
	public protocol Glow: Sendable {}
	\(type("Lock", []))
	\(type("Shelf", ["@Instantiated(fulfilledByType: \"Lamp\") let lightBuilder: ErasedInstantiator<(), any Light>"]))
	\(type("Attic", ["@Instantiated let lock: Lock", "@Instantiated let shelf: Shelf"]))
	\(type("Cellar", ["@Instantiated let shelf: Shelf"]))
	\(type("House", isLibraryType: true, ["@Instantiated let attic: Attic", "@Instantiated let cellar: Cellar"]))
	\(type("Nook", ["@Received(onlyIfAvailable: true) let lock: Lock?", "@Instantiated let glow: any Glow"]))
	\(type("Barn", isLibraryType: true, ["@Instantiated let nook: Nook"]))
	// module: Feature package: shop
	import Kit
	public protocol Shading: Sendable {}
	\(type("Lamp", conformance: "Light", fulfilling: "(any Light)", ["@Instantiated let hallBuilder: SendableInstantiator<Hall>", "@Instantiated let shade: any Shading"]))
	\(type("Hall", ["@Instantiated let lock: Lock", "@Instantiated let barnBuilder: SendableInstantiator<Barn>"]))
	\(type("Glower", conformance: "Glow", fulfilling: "(any Glow)", ["@Instantiated let houseBuilder: Instantiator<House>"]))
	\(type("Shop", isLibraryType: true, ["@Instantiated let house: House"]))
	// module: App package: shop
	import Feature
	import Kit
	\(type("Shade", conformance: "Shading", fulfilling: "(any Shading)", ["@Received(onlyIfAvailable: true) let lock: Lock?"]))
	\(type("Root", isRoot: true, ["@Instantiated let shop: Shop"]))
	""")

	/// Two libraries that each have an internal hat for the shelf behind a door. The app lists every module beneath its root, as Tuist does.
	private static func wardrobesWithHatsOfTheirOwn(importShelves: Bool) -> LibraryOwnTreeApp {
		let wardrobes = ["Summer", "Winter"].map { season in
			"""
			// module: \(season) package: shop
			import Protocols
			import Doors
			\(importShelves ? "import Shelves" : "")
			\(type("\(season)Hat", conformance: "Hat", fulfilling: "(any Hat)", []).replacingOccurrences(of: "public final class", with: "final class"))
			\(type("\(season)Wardrobe", isLibraryType: true, ["@Instantiated let door: Door"]))
			"""
		}
		var app = app("two wardrobes with a hat of their own", """
		// module: Protocols package: shop
		public protocol Hat: Sendable {}
		// module: Shelves package: shop
		import Protocols
		\(type("Shelf", isLibraryType: true, ["@Instantiated(onlyIfAvailable: true) let hat: (any Hat)?"]))
		// module: Doors package: shop
		import Shelves
		\(type("Door", isLibraryType: true, ["@Instantiated let shelf: Shelf"]))
		\(wardrobes.joined(separator: "\n"))
		// module: App package: shop
		import Protocols
		import Shelves
		import Doors
		import Summer
		import Winter
		\(type("Root", isRoot: true, ["@Instantiated let summerWardrobe: SummerWardrobe", "@Instantiated let winterWardrobe: WinterWardrobe"]))
		""")
		app.dependsOnlyOnImports = true
		return app
	}

	/// Two libraries open each other with a number, and a third fills the header of both, whose icon the app has.
	private static let accountsOpenedByNumber = app("two screens open each other by number", """
	// module: Base package: shop
	public protocol AccountPage: Sendable {}
	public protocol OrderPage: Sendable {}
	public protocol Header: Sendable {}
	public protocol Icon: Sendable {}
	\(type("Theme", []))
	\(type("Tabs", isLibraryType: true, ["@Instantiated(fulfilledByType: \"AccountScreen\") let accountPageBuilder: ErasedInstantiator<Int, any AccountPage>", "@Instantiated(fulfilledByType: \"OrderScreen\") let orderPageBuilder: ErasedInstantiator<Int, any OrderPage>"]))
	// module: Accounts package: shop
	import Base
	\(type("AccountScreen", isLibraryType: true, conformance: "AccountPage", fulfilling: "(any AccountPage)", ["@Forwarded let accountNumber: Int", "@Instantiated let theme: Theme", "@Instantiated let header: any Header", "@Instantiated(fulfilledByType: \"OrderScreen\") let orderPageBuilder: ErasedInstantiator<Int, any OrderPage>"]))
	// module: Orders package: shop
	import Base
	import Accounts
	\(type("OrderScreen", isLibraryType: true, conformance: "OrderPage", fulfilling: "(any OrderPage)", ["@Forwarded let orderNumber: Int", "@Instantiated let header: any Header", "@Instantiated(fulfilledByType: \"AccountScreen\") let accountPageBuilder: ErasedInstantiator<Int, any AccountPage>"]))
	// module: Shop package: shop
	import Base
	import Accounts
	import Orders
	\(type("ShopFeature", isLibraryType: true, ["@Instantiated let tabs: Tabs"]))
	\(type("ShopHeader", conformance: "Header", fulfilling: "(any Header)", ["@Instantiated(onlyIfAvailable: true) let icon: (any Icon)?"]))
	// module: App package: shop
	import Base
	import Accounts
	import Orders
	import Shop
	\(type("ThemedIcon", conformance: "Icon", fulfilling: "(any Icon)", ["@Received(onlyIfAvailable: true) let theme: Theme?"]))
	\(type("Root", isRoot: true, ["@Instantiated let shopFeature: ShopFeature"]))
	""")

	/// `feedWithWelcomeBanner` with a footer that opens the first of `count` pages, each of which opens the next.
	private static func feedWithPagesOpeningPages(_ count: Int) -> LibraryOwnTreeApp {
		let feed = feedWithWelcomeBanner(badgeModule: "Feed").text.components(separatedBy: "// module: App")[0]
			.replacingOccurrences(of: "public protocol Badge", with: "public protocol Footer: Sendable {}\npublic protocol Badge")
			.replacingOccurrences(
				of: type("WelcomeBanner", conformance: "Banner", fulfilling: "(any Banner)", ["@Instantiated let theme: Theme", "@Instantiated let listScreen: ListScreen"]),
				with: type("WelcomeBanner", conformance: "Banner", fulfilling: "(any Banner)", ["@Instantiated let theme: Theme", "@Instantiated let listScreen: ListScreen", "@Instantiated let footer: any Footer"]),
			)
		let pages = (1...count).map { number in
			type("Page\(number)", number < count ? ["@Received let page\(number + 1)Builder: Instantiator<Page\(number + 1)>"] : [])
		}
		return app("\(count) pages, each opened by the one before", """
		\(feed)// module: App package: shop
		import Feed
		import Lists
		\(pages.joined(separator: "\n"))
		\(type("PageFooter", conformance: "Footer", fulfilling: "(any Footer)", ["@Received let page1Builder: Instantiator<Page1>"]))
		\(type("Root", isRoot: true, (1...count).map { "@Instantiated let page\($0)Builder: Instantiator<Page\($0)>" } + ["@Instantiated let feedFeature: FeedFeature"]))
		""")
	}

	/// The first library has a place, the next one fills it with a type that opens the first again and has a place itself, and so on. `App` fills
	/// the last place.
	private static func librariesOpeningOneAnotherAgain(_ count: Int) -> LibraryOwnTreeApp {
		let libraries = (1...count).map { number in
			"""
			// module: Library\(number) package: shop
			\((1..<number).map { "import Library\($0)\n" }.joined())public protocol Place\(number): Sendable {}
			\(number == 1 ? """
			\(type("Lamp", []))
			\(type("Screen1", isLibraryType: true, ["@Instantiated let place1: any Place1"]))
			""" : """
			\(type("Pane\(number - 1)", conformance: "Place\(number - 1)", fulfilling: "(any Place\(number - 1))", ["@Instantiated let place\(number): any Place\(number)", "@Instantiated let screen\(number - 1)Builder: Instantiator<Screen\(number - 1)>"]))
			\(type("Screen\(number)", isLibraryType: true, ["@Instantiated let screen\(number - 1): Screen\(number - 1)"]))
			""")
			"""
		}
		return app("\(count) libraries that open one another again", """
		\(libraries.joined(separator: "\n"))
		// module: App package: shop
		\((1...count).map { "import Library\($0)" }.joined(separator: "\n"))
		\(type("Pane\(count)", conformance: "Place\(count)", fulfilling: "(any Place\(count))", ["@Received let lamp: Lamp"]))
		\(type("Root", isRoot: true, ["@Instantiated let lamp: Lamp", "@Instantiated let screen\(count): Screen\(count)"]))
		""")
	}

	/// The path that an error prints for `moduleName`’s file.
	private static func path(of moduleName: String, in fixtures: [String: FixturePaths], _ integration: MultiModuleIntegration) -> String {
		let path = fixtures[moduleName]!.compilerPath(of: "\(moduleName).swift")
		return switch integration {
		case .moduleInfo: path
		case .swiftPackagePlugin: NormalizedFilePath(path).path
		}
	}

	/// `app` with its root as a library type of a module `module`, which a new app opens that imports nothing else.
	private static func beneathTopLibrary(_ app: LibraryOwnTreeApp, named module: String = "Top") -> LibraryOwnTreeApp {
		var text = app.text
		for (old, new) in [("// module: App ", "// module: \(module) "), ("isRoot: true", "generateDependencyTree: true"), (" class Root:", " class \(module)0:")] {
			text = text.replacingOccurrences(of: old, with: new)
		}
		var app = Self.app("\(app.name), beneath a library", """
		\(text)
		// module: App package: shop
		import \(module)
		\(type("Root", isRoot: true, ["@Instantiated let top: \(module)0"]))
		""")
		app.dependsOnlyOnImports = true
		return app
	}

	/// `app` beside two library types, each of which makes a type `type` of a module of its own.
	private static func besideTwoTypesOfOneName(_ app: LibraryOwnTreeApp, type name: String, conformance: String? = nil, fulfilling: String? = nil) -> LibraryOwnTreeApp {
		let parts = app.text.components(separatedBy: "// module: App package: shop\n")
		let libraries = ["One", "Two"].map { suffix in
			"""
			// module: Deep\(suffix) package: shop
			\(conformance == nil ? "" : "import Base")
			\(type(name, conformance: conformance, fulfilling: fulfilling, []))
			// module: Side\(suffix) package: shop
			import Deep\(suffix)
			\(type("Side\(suffix)", isLibraryType: true, ["@Instantiated let stamp: \(name)"]))

			"""
		}
		var beside = Self.app("\(app.name), beside two types of one name", "\(parts[0])\(libraries.joined())// module: App package: shop\nimport SideOne\nimport SideTwo\n\(parts[1])")
		beside.dependsOnlyOnImports = true
		return beside
	}

	private static func app(_ name: String, _ text: String) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformance: String? = nil, fulfilling: String? = nil, _ declarations: [String]) -> String {
		SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: conformance, fulfilling: fulfilling, declarations)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &filesToDelete,
		)
	}

	/// How many steps the generator takes to follow the values of `app`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsFollowed(in app: LibraryOwnTreeApp) async throws -> Int {
		var steps = 0
		try await stepsFollowed(in: app) { steps = $0 }
		return steps
	}

	/// Hands `report` the steps also where the app is refused.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsFollowed(in app: LibraryOwnTreeApp, report: (Int) -> Void) async throws {
		let work = GenerationWorkTotals()
		defer {
			report(work.recorded.reduce(0) { $1.step == .followingValuesThroughLoops ? $0 + $1.elementCount : $0 })
		}
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}
}
