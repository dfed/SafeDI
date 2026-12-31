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
			\(fixtures["App"]!["App.swift"]):6:2: error: SafeDI cannot hand `ThemedBadge` the `theme: Theme?` that `WelcomeBanner`, the nearest type above it that makes one, makes: on some way to `ThemedBadge` through a library type of another module, it would get `nil` instead. One way to fix this is to move `ThemedBadge` to module `Feed`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.feedWithWelcomeBanner(badgeModule: "App").modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The party makes a queue of its own, but the caption of an album that is opened from the party would read the queue of the round before.
	///
	/// `CaptionsFeature` fills every place that is left, so it leads to none itself: only the loop beneath it can be wrong.
	@Test(arguments: [false, true], MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenTypeWouldGetValueOfEarlierRound(reversed: Bool, integration: MultiModuleIntegration) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Captions"]!["Captions.swift"]):14:2: error: SafeDI cannot hand `QueueLine` the `queue: Queue` that `PartyScreen`, the nearest type above it that makes one, makes: on some way to `QueueLine` through a library type of another module, it would get another one instead. One way to fix this is to move `AlbumCaption`, `Line`, and `QueueLine` to module `Labels`, so that the code of that module builds them.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.albumsWithCaptions.modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The app has a badge for the card, but in the feed that a profile opens the card would have none.
	@Test(arguments: [false, true], MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenPlaceWouldStayEmptyThoughAppFillsIt(reversed: Bool, integration: MultiModuleIntegration) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Profiles"]!["Profiles.swift"]):7:2: error: SafeDI cannot build `badge: (any Badge)?` of `CardView` everywhere: on some way to `CardView` through a library type of another module, it would be `nil`, although `ThemedBadge` fulfills it. One way to fix this is to move `ThemedBadge` to module `Profiles`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.feedWithCards(badgeModule: "App").modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same, where the screens that open one another are opened with a number.
	@Test(arguments: [false, true], MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenPlaceWouldStayEmptyInScreenOpenedWithValue(reversed: Bool, integration: MultiModuleIntegration) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Shop"]!["Shop.swift"]):12:2: error: SafeDI cannot build `icon: (any Icon)?` of `ShopHeader` everywhere: on some way to `ShopHeader` through a library type of another module, it would be `nil`, although `ThemedIcon` fulfills it. One way to fix this is to move `ThemedIcon` to module `Shop`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.accountsOpenedByNumber.modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The first and the third of the apps above as their errors ask for them.
	@Test(arguments: [feedWithWelcomeBanner(badgeModule: "Feed"), feedWithCards(badgeModule: "Profiles")], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEveryTypeNearestValue_whenTypeIsMovedAsErrorSays(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await compareWithOneModule(app, reversed: reversed)
	}

	/// Apps in which nothing is wrong, though a value that a type receives only if available, or a place, is `nil` in them.
	@Test(arguments: [serviceForMocksAlone, rowBesideLazyOptionalLeaf, badgeNamedAfterMissingType], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEveryTypeWhatOneModuleGives_whenNilIsRight(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await compareWithOneModule(app, reversed: reversed)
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
		#expect(totals == [1_145, 2_781, 8_165])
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
		#expect(totals == [])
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
		let work = GenerationWorkTotals()
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
		return work.recorded.reduce(0) { $1.step == .followingValuesThroughLoops ? $0 + $1.elementCount : $0 }
	}
}
