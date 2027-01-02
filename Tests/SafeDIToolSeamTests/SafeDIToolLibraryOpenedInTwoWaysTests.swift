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

/// A library type that another library type opens in two ways: through a `Sendable` builder, whose function can’t capture the plain
/// values of the library type around it, and through a type that builds it plainly. What a place of the opened type reads is the same
/// in both ways, in whichever order the properties that open it stand, or the app stops with an error that says how to change it.
struct SafeDIToolLibraryOpenedInTwoWaysTests: ~Copyable {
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

	/// `ClubPage` reads the partner page that `CourtTabs` may build before it or after it, so only the order of the two decides
	/// whether the club page has one.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsClubPageThePartnerPageBuiltBeforeIt_whenTabsBuildBothInEitherOrder(reversed: Bool) async throws {
		try await compareWithOneModule(Courts(name: "club page reads partner page", clubPage: [Self.receivedPartnerPage]).app, reversed: reversed)
	}

	/// `CourtMain` builds the button bar in a function of its own too. The bar inside the tabs’ slot table gets the app’s button in
	/// both ways to the table.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryButtonBarItsButton_whenLibraryThatCallsTheTabsBuildsOneInSendableFunction(reversed: Bool) async throws {
		try await compareWithOneModule(Courts(name: "button bar", hasButtonBar: true, isButtonBarBuiltByMain: true).app, reversed: reversed)
	}

	/// The partner page takes the club, under a name of its own, which a `@Sendable` function can’t read from the tabs.
	@Test(arguments: [false, true])
	mutating func generate_throwsValueOutsideSendableFunction_whenTypeBetweenReadsValueOfTabsUnderAnotherName(reversed: Bool) async {
		await expectSlotTableError(
			of: Courts(name: "partner page reads club", partnerPage: ["@Received(fulfilledByDependencyNamed: \"club\", ofType: Club.self) let partnerClub: Club"], tabs: ["@Instantiated let club: Club"]),
			reversed: reversed,
		)
	}

	/// The tabs have a slot table of their own beside the two club pages, which the partner page’s club page may be built after.
	@Test(arguments: [false, true])
	mutating func generate_throwsValueOutsideSendableFunction_whenTabsHoldTheTypeOfThePlaceToo(reversed: Bool) async {
		await expectSlotTableError(
			of: Courts(name: "tabs hold slot table", clubPage: [Self.receivedPartnerPage], tabs: ["@Instantiated let slotPicker: any SlotPicker"]),
			reversed: reversed,
		)
	}

	/// The button bar stands between the slot table and the button, and a list between the tabs and the partner page.
	@Test(arguments: [false, true])
	mutating func generate_throwsValueOutsideSendableFunction_whenTypesStandBetweenOnBothSides(reversed: Bool) async {
		await expectSlotTableError(
			of: Courts(name: "types between", hasPartnerList: true, hasButtonBar: true),
			reversed: reversed,
		)
	}

	/// The button reads the partner page, which only one of the two club pages is built with. Which error says so depends on which of
	/// them the tabs build first.
	@Test(arguments: [false, true])
	mutating func generate_throwsValueThatNotEveryWayHands_whenAppsButtonReadsPartnerPage(reversed: Bool) async {
		let modules = Courts(name: "button reads partner page", hasButtonBar: true, isButtonBarBuiltByMain: true, button: [Self.receivedPartnerPage]).app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			let button = "\(fixtures["App"]!["App.swift"]):6:2"
			return if reversed {
				"""
				\(button): error: `ReserveCourt` receives `partnerPage: PartnerPage?`, which `CourtTabs` builds where it calls `ClubPage`, but `CourtTabs` passes the builder for `ClubPage`’s `slotPicker: any SlotPicker` (`slotPicker` of `slotPickerBuilder`) on from its own caller, which cannot hand it `CourtTabs`’s values. Declare `@Received(onlyIfAvailable: true) let partnerPage: PartnerPage?` on `ClubPage`, so SafeDI hands it to the builder, or move the type that fulfills `SlotPicker`, and the types it instantiates, to module `Courts` or a module that `Courts` lists among its SafeDI dependencies, so `CourtTabs` fills the builder itself.
				\(fixtures["Courts"]!["Courts.swift"]):26:2: note: `CourtTabs` declares `partnerPage: PartnerPage` here.
				"""
			} else {
				"""
				\(button): error: SafeDI cannot hand `ReserveCourt` the `partnerPage: PartnerPage?` that `CourtTabs`, the nearest type above it that makes one, makes: on some way to `ReserveCourt` through a library type of another module, it would get `nil` instead. One way to fix this is to move `ReserveCourt` to module `Slots`, so that the code of that module builds it.
				"""
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same once the club page receives the partner page, as the error advises.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsButtonThePartnerPage_whenClubPageReceivesItAsTheErrorAdvises(reversed: Bool) async throws {
		try await compareWithOneModule(Courts(name: "button and club page read partner page", clubPage: [Self.receivedPartnerPage], hasButtonBar: true, isButtonBarBuiltByMain: true, button: [Self.receivedPartnerPage]).app, reversed: reversed)
	}

	/// `SlotTable` opens itself through a `Sendable` builder, and the club page opens one through another.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEverySlotTableItsButton_whenTableOpensItselfInLibrary(reversed: Bool) async throws {
		try await compareWithOneModule(Self.appOfTableThatOpensItself, reversed: reversed)
	}

	/// The function that builds the tabs’ own slot table and the one that builds each further one read the same value of the
	/// initializer’s, which the initializer therefore binds once.
	@Test
	mutating func generate_bindsValueOfInitializerOnce_whenTwoFunctionsReadIt() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.appOfTableThatOpensItself.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Courts"]?.generatedFiles == ["Courts.swift": generatedFileHeader + """
		extension CourtTabs {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ReserveButtonCarrier<__safeDI_Built> {
		        public let slotPicker: __safeDI_ReserveButtonCarrier_SlotTable<__safeDI_Built>

		        public init(slotPicker: __safeDI_ReserveButtonCarrier_SlotTable<__safeDI_Built>) {
		            self.slotPicker = slotPicker
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ReserveButtonCarrier_SlotTable<__safeDI_Built> {
		        public let reserveButton: (SendableErasedInstantiator<(), any SlotPicker>) -> __safeDI_Built

		        public init(reserveButton: @escaping (SendableErasedInstantiator<(), any SlotPicker>) -> __safeDI_Built) {
		            self.reserveButton = reserveButton
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ReserveButtonSendableCarrier<__safeDI_Built>: Sendable {
		        public let slotPicker_Sendable: __safeDI_ReserveButtonSendableCarrier_SlotTable<__safeDI_Built>
		        public let clubPage_Sendable: __safeDI_ReserveButtonSendableCarrier_ClubPage<__safeDI_Built>

		        public init(slotPicker_Sendable: __safeDI_ReserveButtonSendableCarrier_SlotTable<__safeDI_Built>, clubPage_Sendable: __safeDI_ReserveButtonSendableCarrier_ClubPage<__safeDI_Built>) {
		            self.slotPicker_Sendable = slotPicker_Sendable
		            self.clubPage_Sendable = clubPage_Sendable
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ReserveButtonSendableCarrier_SlotTable<__safeDI_Built>: Sendable {
		        public let slotPickerBuilder: @Sendable () -> __safeDI_ReserveButtonCarrier_SlotTable<__safeDI_Built>

		        public init(slotPickerBuilder: @escaping @Sendable () -> __safeDI_ReserveButtonCarrier_SlotTable<__safeDI_Built>) {
		            self.slotPickerBuilder = slotPickerBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ReserveButtonSendableCarrier_ClubPage<__safeDI_Built>: Sendable {
		        public let slotPickerBuilder: @Sendable () -> __safeDI_ReserveButtonCarrier_SlotTable<__safeDI_Built>

		        public init(slotPickerBuilder: @escaping @Sendable () -> __safeDI_ReserveButtonCarrier_SlotTable<__safeDI_Built>) {
		            self.slotPickerBuilder = slotPickerBuilder
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_reserveButtonBuilder: __safeDI_ReserveButtonCarrier<any ReserveButton>, __safeDI_reserveButtonSendableBuilder: __safeDI_ReserveButtonSendableCarrier<any ReserveButton>) {
		        let __safeDI_reserveButtonSendableBuilder_slotPicker_Sendable = __safeDI_reserveButtonSendableBuilder.slotPicker_Sendable
		        @inline(never) @Sendable nonisolated func __safeDI_slotPickerBuilder(up: __safeDI_ReserveButtonCarrier_SlotTable<any ReserveButton>) -> SlotTable {
		            let slotPickerBuilder = SendableErasedInstantiator<(), any SlotPicker> {
		                __safeDI_slotPickerBuilder(up: __safeDI_reserveButtonSendableBuilder_slotPicker_Sendable.slotPickerBuilder())
		            }
		            let reserveButton: any ReserveButton = up.reserveButton(slotPickerBuilder)
		            return SlotTable(slotPickerBuilder: slotPickerBuilder, reserveButton: reserveButton)
		        }
		        @inline(never) func __safeDI_slotPicker(up: __safeDI_ReserveButtonCarrier_SlotTable<any ReserveButton>) -> SlotTable {
		            let slotPickerBuilder = SendableErasedInstantiator<(), any SlotPicker> {
		                __safeDI_slotPickerBuilder(up: __safeDI_reserveButtonSendableBuilder_slotPicker_Sendable.slotPickerBuilder())
		            }
		            let reserveButton: any ReserveButton = up.reserveButton(slotPickerBuilder)
		            return SlotTable(slotPickerBuilder: slotPickerBuilder, reserveButton: reserveButton)
		        }
		        let slotPicker: any SlotPicker = __safeDI_slotPicker(up: __safeDI_reserveButtonBuilder.slotPicker)
		        @inline(never) func __safeDI_clubPage(up: __safeDI_ReserveButtonSendableCarrier_ClubPage<any ReserveButton>) -> ClubPage {
		            let slotPickerBuilder = SendableErasedInstantiator<(), any SlotPicker> {
		                __safeDI_slotPickerBuilder(up: up.slotPickerBuilder())
		            }
		            return ClubPage(slotPickerBuilder: slotPickerBuilder)
		        }
		        let clubPage: ClubPage = __safeDI_clubPage(up: __safeDI_reserveButtonSendableBuilder.clubPage_Sendable)
		        self.init(slotPicker: slotPicker, clubPage: clubPage)
		    }
		}

		public typealias __safeDI_Courts_CourtTabs = CourtTabs

		extension CourtTabs {
		    public enum __safeDI_CourtTabs_176EF81A7844C5E7 {}
		}
		"""])
	}

	/// An article opens the news again, whose articles have a header with a badge that only the app builds.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryHeaderItsBadge_whenTwoLibrariesOpenEachOther(reversed: Bool) async throws {
		try await compareWithOneModule(Self.appOfNews(badge: []), reversed: reversed)
	}

	/// The badge reads the byline that the author’s page builds on the way from one article to the next, and nothing hands it on.
	@Test(arguments: [false, true])
	mutating func generate_throwsValueOfEarlierRound_whenBadgeReadsBylineOfTheAuthorsPage(reversed: Bool) async {
		let modules = Self.appOfNews(badge: ["@Received(onlyIfAvailable: true) let byline: Byline?"]).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `BylineBadge` receives `byline: Byline?`, which `NewsTabs`’s tree builds where it instantiates `NewsTabs` again, but that call passes the builder `NewsTabs` takes for `ArticleHeader`’s `badge: (any Badge)?` on unchanged, so the caller that fills it cannot hand it those values. Instantiate `byline` outside `NewsTabs` and declare `@Received let byline: Byline` on `NewsTabs`, so the builder’s caller reads its own, or move `BylineBadge` to module `NewsPages` or a module that `NewsPages` lists among its SafeDI dependencies, so `NewsTabs` fills the builder itself.
			\(fixtures["NewsPages"]!["NewsPages.swift"]):\(reversed ? 5 : 6):2: note: `Author` declares `byline: Byline` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Each of the tabs’ two pages that build the club page takes the other where it’s built later, so in every order one of them takes
	/// nothing, and the slot table in the `@Sendable` function gets the app’s button through that one.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEverySlotTableItsButton_whenOneOfTwoPagesTakesNothingInEveryOrder(opensTabsAgain: Bool, reversed: Bool) async throws {
		try await compareWithOneModule(Self.appOfTwoPages(opensTabsAgain: opensTabsAgain), reversed: reversed)
	}

	/// A train hands its engine eight values, among them the mark of its yard or, outside one, of the depot’s caller. Its next stop gets
	/// the same eight and the engine.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryEngineTheMarkOfItsYard_whenTrainHandsOnMoreThanEightValues(reversed: Bool) async throws {
		try await compareWithOneModule(Self.appOfTrains, reversed: reversed)
	}

	// MARK: Apps

	/// `CourtTabs` opens `ClubPage`, a library type like itself, through a `Sendable` builder and through its partner page, which
	/// holds one. Another module fills the club page’s place with `SlotTable`, whose `reserveButton` only the app builds, and holds
	/// `CourtMain`, which builds the tabs.
	private struct Courts {
		let name: String
		var clubPage = [String]()
		var partnerPage = [String]()
		var tabs = [String]()
		var hasPartnerList = false
		var hasButtonBar = false
		var isButtonBarBuiltByMain = false
		var button = [String]()

		var app: LibraryOwnTreeApp {
			let reserveButton = "@Instantiated let reserveButton: any ReserveButton"
			return LibraryOwnTreeApp(
				name: name,
				text: """
				// module: Courts package: shop
				public protocol SlotPicker: AnyObject, Sendable {}
				\(type("Club", []))
				\(type("ClubPage", isLibraryType: true, clubPage + ["@Instantiated let slotPicker: any SlotPicker"]))
				\(type("PartnerPage", partnerPage + ["@Instantiated let clubPage: ClubPage"]))
				\(type("PartnerList", ["@Instantiated let partnerPage: PartnerPage"]))
				\(type("CourtTabs", isLibraryType: true, tabs + [
					hasPartnerList ? "@Instantiated let partnerList: PartnerList" : "@Instantiated let partnerPage: PartnerPage",
					"@Instantiated let clubPageBuilder: SendableInstantiator<ClubPage>",
				]))
				// module: Slots package: shop
				import Courts
				public protocol ReserveButton: AnyObject, Sendable {}
				\(type("ButtonBar", [reserveButton]))
				\(type("SlotTable", fulfilling: "SlotPicker", [hasButtonBar ? "@Instantiated let buttonBar: ButtonBar" : reserveButton]))
				\(type("CourtMain", isLibraryType: true, (isButtonBarBuiltByMain ? ["@Instantiated let buttonBarBuilder: SendableInstantiator<ButtonBar>"] : []) + ["@Instantiated let courtTabs: CourtTabs"]))
				// module: App package: shop
				import Courts
				import Slots
				\(type("ReserveCourt", fulfilling: "ReserveButton", button))
				\(type("Root", isRoot: true, ["@Instantiated let courtMain: CourtMain"]))
				""",
				openAsWrittenUntil: nil,
				openReversedUntil: nil,
				rejection: nil,
				reversedRejection: nil,
			)
		}
	}

	private static var appOfTableThatOpensItself: LibraryOwnTreeApp {
		let slotPickerBuilder = "@Instantiated(fulfilledByType: \"SlotTable\") let slotPickerBuilder: SendableErasedInstantiator<(), any SlotPicker>"
		return LibraryOwnTreeApp(
			name: "table that opens itself",
			text: """
			// module: Courts package: shop
			public protocol SlotPicker: AnyObject, Sendable {}
			public protocol ReserveButton: AnyObject, Sendable {}
			\(type("SlotTable", fulfilling: "SlotPicker", [slotPickerBuilder, "@Instantiated let reserveButton: any ReserveButton"]))
			\(type("ClubPage", [slotPickerBuilder]))
			\(type("CourtTabs", isLibraryType: true, ["@Instantiated let slotPicker: any SlotPicker", "@Instantiated let clubPage: ClubPage"]))
			// module: App package: shop
			import Courts
			\(type("ReserveCourt", fulfilling: "ReserveButton", []))
			\(type("Root", isRoot: true, ["@Instantiated let courtTabs: CourtTabs"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
	}

	/// `NewsTabs`, a library type, opens articles, and each `Article`, a library type of the module beneath, holds the news again and
	/// opens its author’s page, whose list opens further articles. The properties of the app’s badge are `badge`.
	private static func appOfNews(badge: [String]) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(
			name: "news",
			text: """
			// module: Articles package: shop
			public protocol ArticlePage: AnyObject, Sendable {}
			public protocol AuthorPage: AnyObject, Sendable {}
			public protocol ArticleList: AnyObject, Sendable {}
			public protocol News: AnyObject, Sendable {}
			public protocol Header: AnyObject, Sendable {}
			public protocol Badge: AnyObject, Sendable {}
			\(type("Byline", []))
			\(type("AuthorsArticles", fulfilling: "ArticleList", ["@Instantiated(fulfilledByType: \"Article\") let articleBuilder: ErasedInstantiator<(), any ArticlePage>"]))
			\(type("Article", isLibraryType: true, fulfilling: "ArticlePage", [
				"@Instantiated(onlyIfAvailable: true) let header: (any Header)?",
				"@Instantiated(fulfilledByType: \"Article\") let relatedArticleBuilder: SendableErasedInstantiator<(), any ArticlePage>",
				"@Instantiated let news: any News",
				"@Instantiated(fulfilledByType: \"Author\") let authorBuilder: ErasedInstantiator<(), any AuthorPage>",
			]))
			// module: NewsPages package: shop
			import Articles
			\(type("Author", fulfilling: "AuthorPage", [
				"@Instantiated(fulfilledByType: \"AuthorsArticles\") let articleListBuilder: ErasedInstantiator<(), any ArticleList>",
				"@Instantiated let byline: Byline",
			]))
			\(type("ArticleHeader", fulfilling: "Header", ["@Instantiated(onlyIfAvailable: true) let badge: (any Badge)?"]))
			\(type("FrontPage", ["@Instantiated(fulfilledByType: \"Article\") let articleBuilder: ErasedInstantiator<(), any ArticlePage>"]))
			\(type("NewsTabs", isLibraryType: true, fulfilling: "News", ["@Instantiated let frontPage: FrontPage"]))
			// module: App package: shop
			import Articles
			import NewsPages
			\(type("BylineBadge", fulfilling: "Badge", badge))
			\(type("Root", isRoot: true, ["@Instantiated let news: any News"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
	}

	/// `CourtTabs` builds the club page through its partner page and its member page, and the list, which needs both, opens it through
	/// a `Sendable` builder. With `opensTabsAgain`, the slot table that fills the club page’s place opens the tabs again.
	private static func appOfTwoPages(opensTabsAgain: Bool) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(
			name: opensTabsAgain ? "two pages and a table that opens the tabs again" : "two pages",
			text: """
			// module: Courts package: shop
			public protocol SlotPicker: AnyObject, Sendable {}
			\(type("ClubPage", isLibraryType: true, ["@Instantiated let slotPicker: any SlotPicker"]))
			\(type("PartnerPage", ["@Instantiated let clubPage: ClubPage"]))
			\(type("MemberPage", ["@Instantiated let clubPage: ClubPage"]))
			\(type("PageList", ["@Received let partnerPage: PartnerPage", "@Received let memberPage: MemberPage", "@Instantiated let clubPageBuilder: SendableInstantiator<ClubPage>"]))
			\(type("CourtTabs", isLibraryType: true, ["@Instantiated let partnerPage: PartnerPage", "@Instantiated let memberPage: MemberPage", "@Instantiated let pageList: PageList"]))
			// module: Slots package: shop
			import Courts
			public protocol ReserveButton: AnyObject, Sendable {}
			\(type("SlotTable", fulfilling: "SlotPicker", (opensTabsAgain ? ["@Instantiated let courtTabsBuilder: Instantiator<CourtTabs>"] : []) + ["@Instantiated let reserveButton: any ReserveButton"]))
			\(type("CourtMain", isLibraryType: true, ["@Instantiated let courtTabs: CourtTabs"]))
			// module: App package: shop
			import Courts
			import Slots
			\(type("ReserveCourt", fulfilling: "ReserveButton", []))
			\(type("Root", isRoot: true, ["@Instantiated let courtMain: CourtMain"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
	}

	/// `Depot`, a library type, opens trains itself and through a yard, and each train opens the next yard.
	private static var appOfTrains: LibraryOwnTreeApp {
		let cars = (1...7).map { "Car\($0)" }
		return LibraryOwnTreeApp(
			name: "trains",
			text: """
			// module: Rails package: shop
			public protocol Engine: AnyObject {}
			\(type("Mark", []))
			\(cars.map { type($0, []) }.joined(separator: "\n"))
			\(type("Train", ["@Received let mark: Mark"] + cars.map { "@Instantiated let \($0.lowercased()): \($0)" } + ["@Instantiated let engine: any Engine", "@Instantiated let stopBuilder: Instantiator<Stop>"]))
			\(type("Stop", ["@Instantiated let yardBuilder: Instantiator<Yard>"]))
			\(type("Yard", ["@Instantiated let trainBuilder: Instantiator<Train>", "@Instantiated let mark: Mark"]))
			\(type("Depot", isLibraryType: true, ["@Instantiated let yardBuilder: Instantiator<Yard>", "@Instantiated let trainBuilder: Instantiator<Train>"]))
			// module: App package: shop
			import Rails
			\(type("SteamEngine", fulfilling: "Engine", ["@Received let mark: Mark", "@Received let car7: Car7"]))
			\(type("Root", isRoot: true, ["@Instantiated let mark: Mark", "@Instantiated let depot: Depot"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
	}

	private static let receivedPartnerPage = "@Received(onlyIfAvailable: true) let partnerPage: PartnerPage?"

	private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, fulfilling place: String? = nil, _ properties: [String]) -> String {
		SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: place, fulfilling: place.map { "(any \($0))" }, properties)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects the error that the `Sendable` builder’s function can’t hand `reader` the button that the app builds.
	private mutating func expectSlotTableError(of courts: Courts, reversed: Bool) async {
		// The type that holds the button, and the line of its property.
		let (reader, line) = courts.hasButtonBar ? ("ButtonBar", 6) : ("SlotTable", 11)
		let modules = courts.app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Slots", diagnostics: { fixtures in
			"""
			\(fixtures["Slots"]!["Slots.swift"]):\(line):2: error: SafeDI cannot hand every `\(reader)` in `CourtMain`’s dependency tree what the caller of `CourtMain` builds for `reserveButton: any ReserveButton`: the tree builds `\(reader)` again inside a `@Sendable` function, which cannot read it. To fix this, declare an @Instantiable type that fulfills `ReserveButton` in module `Slots` or a module it lists among its SafeDI dependencies, so `CourtMain`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Compiles `app` in its modules and in one, and expects the same objects in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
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
}
