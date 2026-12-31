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

/// `Tabs`, a library type, leads to one place through `News`, which makes a badge, and through `Chat`, which doesn’t. What fills
/// the place opens a `Page`, which makes a badge of its own and builds `Tabs` again. The thread-safe builder that opens `Page`
/// makes every function on the loop `@Sendable`, though only that builder stands around one that can take nothing.
struct SafeDIToolLibraryValueTakenIntoLoopTests: ~Copyable {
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

	/// Each `Page` hands its badge to the way through `Chat`, and `News` hands its own. Around the first `Tabs` nothing makes one.
	@Test(arguments: ["Instantiator", "SendableInstantiator"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLabelTheNearestBadge_whenOnlyTheLoopMakesOne(builder: String, reversed: Bool) async throws {
		let app = Self.app(builder: builder, reversed: reversed)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}

	/// The way through `Chat` can’t hand on the badge that `Pages` makes around the first `Tabs`. Where `News` stands behind a
	/// `Sendable` builder too, its badge is the one that the error names.
	@Test(arguments: ["Instantiator", "SendableInstantiator"], [false, true])
	mutating func generate_throwsValueOutsideSendableFunction_whenTheLibraryAroundTheLoopMakesABadgeToo(builder: String, reversed: Bool) async {
		let modules = Self.app(builder: builder, pagesMakeBadge: true, reversed: reversed).modules(reversed: reversed)
		let maker = builder == "Instantiator" ? "Pages" : "News"
		let remedy = builder == "Instantiator" ? "Instantiate `badge` outside `Pages` and declare `@Received let badge: Badge` on `Pages`, so the builder’s caller reads its own, or move" : "Move"
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `BadgeLabel` receives `badge: Badge?`, which `\(maker)` declares outside the `@Sendable` function that builds `service: any Service`, and SafeDI hands the builder for `LiveService`’s `label: any Label` (`label` of `labelSendableBuilder`) only what that function binds. \(remedy) `BadgeLabel` to module `Pages` or a module that `Pages` lists among its SafeDI dependencies.
			\(maker == "Pages" ? "\(fixtures["Pages"]!["Pages.swift"]):18" : "\(fixtures["Tabs"]!["Tabs.swift"]):\(reversed ? 16 : 15)"):2: note: `\(maker)` declares `badge: Badge` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The thread-safe builder of `Porch` in `Pole`, which fills the place of `Porch`, builds `Pole` once more. The function that
	/// it runs can’t reach the key that `House` makes around the loop, so the builder for `window` would hand on none there.
	@Test(arguments: ["Key", "Key?"], [false, true])
	mutating func generate_throwsValueOutsideSendableFunction_whenLibrarysFillOpensItsCallerAgainInSendableBuilder(keyType: String, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `key: \(keyType)`, which `House` declares outside the `@Sendable` function that builds `passage: Instantiator<Passage>`, and SafeDI hands the builder for `Passage`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) only what that function binds. Instantiate `key` outside `House` and declare `@Received let key: Key` on `House`, so the builder’s caller reads its own, or move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):23:2: note: `House` declares `key: Key` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appOpeningItsCallerAgain(keyType: keyType, reversed: reversed).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The thread-safe builder of `News` can’t reach the badge that `Page` makes on the way round, so what it opens would hand
	/// `BadgeLabel` none. Where each `Row` makes a badge, that is so in one property order alone, and SafeDI refuses both.
	@Test(arguments: [(rowMakesBadge: false, badgeType: "Badge?"), (rowMakesBadge: true, badgeType: "Badge"), (rowMakesBadge: true, badgeType: "Badge?")], [false, true])
	mutating func generate_throwsUnfulfillable_whenSendableBuilderOnTheLoopHandsOnWhatCameBeforeIt(app: (rowMakesBadge: Bool, badgeType: String), reversed: Bool) async {
		await assertThrowsLibrarysError(in: Self.appHandingOnWhatCameBefore(rowMakesBadge: app.rowMakesBadge, badgeType: app.badgeType, newsReceivesChat: false), reversed: reversed)
	}

	/// The thread-safe builder of `News` stands before the one that `News` opens its `Row` with, and `Page` opens `Tabs` with a
	/// plain one, so the level that `Tabs` is handed there never reaches the `Row` of `News`.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenSendableBuildersFollowEachOtherOnTheLoop(reversed: Bool) async {
		await assertThrowsLibrarysError(in: Self.appWithSendableBuildersInARow(newsReceivesChat: false), reversed: reversed)
	}

	/// `News` receives the `Chat`, so no property order of `Tabs` loses the way to the label, and `Pages` builds. The badge that
	/// `Page` makes on the way round still doesn’t reach the label behind the thread-safe builder of `News`.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenNewsWithSendableBuilderReceivesTheChat(reversed: Bool) async {
		await assertThrowsAppsError(in: Self.appHandingOnWhatCameBefore(rowMakesBadge: false, badgeType: "Badge?", newsReceivesChat: true), reversed: reversed)
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenNewsBehindOneOfTwoSendableBuildersReceivesTheChat(reversed: Bool) async {
		await assertThrowsAppsError(in: Self.appWithSendableBuildersInARow(newsReceivesChat: true), reversed: reversed)
	}

	/// The same loop, with a badge that each `Row` makes: it is nearer than the one of `Page`, and every way to the place hands it.
	@Test(arguments: ["Badge", "Badge?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLabelTheBadgeOfItsRow_whenSendableBuilderOnTheLoopHandsOnWhatCameBeforeIt(badgeType: String, reversed: Bool) async throws {
		let app = Self.appHandingOnWhatCameBefore(rowMakesBadge: true, badgeType: badgeType, newsReceivesChat: true)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}

	/// `News` stands behind a thread-safe builder and opens its `Row` with a plain one, so the function for `Row` captures what
	/// `Tabs` handed `News`: the badge of `Root` at first, and from then on the one that `Chat` made on the way round.
	@Test(arguments: ["Badge", "Badge?"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLabelTheBadgeFromBeforeTheLoop_whenPlainBuilderStandsBeneathSendableBuilder(badgeType: String) async throws {
		let app = Self.appCapturingWhatCameBefore(badgeType: badgeType)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: false), oneModule: app.oneModule(reversed: false), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}

	/// `Chat` makes a badge before its `Row` and `News` makes none. The builder that opens `Tabs` again is thread-safe, so the function
	/// that builds the label for both of them has no badge to hand the `News` of a later round, whichever of the two comes first.
	@Test(arguments: ["@Instantiated public let row: Row", "@Instantiated public let rowBuilder: Instantiator<Row>"], [false, true])
	mutating func generate_throwsUnfulfillable_whenOnlyOneWayToThePlaceMakesTheBadgeThatASendableBuilderDropsOnTheLoop(rowOfNews: String, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `BadgeLabel` receives `badge: Badge?`, which the builder for `Row`’s `service: any Service` (`service` of `serviceSendableBuilder`) carries from `Chat`, and that builder’s fill instantiates `Tabs` again (`tabsBuilder`). Inline, `BadgeLabel` would read `Chat`’s `badge` inside that `Tabs`, but the call passes the builder on as module `Pages` fills it, whose scope there does not carry `badge`, so `BadgeLabel` would get `nil` or another value. SafeDI hands the builder for `Row`’s `service: any Service` (`service` of `serviceSendableBuilder`) only what a `@Sendable` function binds, so no value `Tabs` receives reaches it: move the type that fulfills `Service`, and the types it instantiates, to module `Tabs` or a module that `Tabs` lists among its SafeDI dependencies.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appMakingTheBadgeOnOneWay(rowOfNews: rowOfNews, chatBuilder: "SendableInstantiator", newsBuilder: "SendableInstantiator", tabsBuilder: "SendableInstantiator").modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same loop of plain builders, which hand the badge of their own round on, in both orders.
	@Test(arguments: ["@Instantiated public let row: Row", "@Instantiated public let rowBuilder: Instantiator<Row>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLabelTheBadgeOfTheChatBefore_whenPlainBuildersMakeTheLoopThatOneWayMakesTheBadgeOn(rowOfNews: String, reversed: Bool) async throws {
		let app = Self.appMakingTheBadgeOnOneWay(rowOfNews: rowOfNews, chatBuilder: "Instantiator", newsBuilder: "Instantiator")
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}

	/// `Row` takes a badge only if available, and `News` hands it the one that `Pages` was given, which the thread-safe builder of
	/// `Tabs` on the loop takes along. So `Pages` holds it in a `SendableLazilyInstantiated`, also where `Chat`, which makes one
	/// itself, comes first.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesBadgeIntoSendableBuilder_whenOnlyTheSecondWayToThePlaceReadsTheCallers(isNewsFirst: Bool) async throws {
		let app = Self.appMakingTheBadgeOnOneWay(rowOfNews: "@Instantiated public let row: Row", chatBuilder: "Instantiator", newsBuilder: "Instantiator", tabsBuilder: "SendableInstantiator", rowReceivesBadge: true, isNewsFirst: isNewsFirst)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: false), oneModule: app.oneModule(reversed: false), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}

	/// `Tabs` opens one of `Chat` and `News` with a thread-safe builder and the other with a plain one. One function builds the label
	/// for both, and in a `@Sendable` one it can take none of the badges that `Chat` made before. The library’s own run refuses
	/// every order. SafeDI once built the app where `News` comes first with the plain builder, and handed that label none.
	@Test(arguments: [
		(chatBuilder: "SendableInstantiator", newsBuilder: "Instantiator", isNewsFirst: true),
		(chatBuilder: "SendableInstantiator", newsBuilder: "Instantiator", isNewsFirst: false),
		(chatBuilder: "Instantiator", newsBuilder: "SendableInstantiator", isNewsFirst: false),
		(chatBuilder: "Instantiator", newsBuilder: "SendableInstantiator", isNewsFirst: true),
	])
	mutating func generate_throwsPlaceNoSendableFunctionReads_whenPlainAndSendableBuildersOpenTheWaysToOnePlace(form: (chatBuilder: String, newsBuilder: String, isNewsFirst: Bool)) async {
		await assertThrowsMultiModuleError(inModule: "Pages", diagnostics: { fixtures in
			"""
			\(fixtures["Pages"]!["Pages.swift"]):6:2: error: SafeDI cannot hand every `LiveService` in `Pages`’s dependency tree what the caller of `Pages` builds for `label: any Label`: the tree builds `LiveService` again inside a `@Sendable` function, which cannot read it. To fix this, declare an @Instantiable type that fulfills `Label` in module `Pages` or a module it lists among its SafeDI dependencies, so `Pages`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appMakingTheBadgeOnOneWay(rowOfNews: "@Instantiated public let row: Row", chatBuilder: form.chatBuilder, newsBuilder: form.newsBuilder, isNewsFirst: form.isNewsFirst).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Tabs` opens `Chat`, which makes a badge, and `News`, which doesn’t, with a thread-safe builder each.
	private static func appCapturingWhatCameBefore(badgeType: String) -> LibraryOwnTreeApp {
		let badge = "@Instantiated public let badge: Badge"
		return LibraryOwnTreeApp(name: "captures-what-came-before", text: """
		// module: Tabs package: Port
		public protocol Service: AnyObject, Sendable {}
		\(type("Badge", "", []))
		\(type("Row", "", ["@Instantiated public let service: any Service"]))
		\(type("Chat", "", [badge, "@Instantiated public let row: Row"]))
		\(type("News", "", ["@Instantiated public let rowBuilder: Instantiator<Row>"]))
		\(type("Tabs", "generateDependencyTree: true", ["@Instantiated public let chatBuilder: SendableInstantiator<Chat>", "@Instantiated public let newsBuilder: SendableInstantiator<News>"]))
		// module: Pages package: Port
		import Tabs
		public protocol Label: AnyObject, Sendable {}
		\(type("Page", "", ["@Instantiated public let tabs: Tabs"]))
		\(type("LiveService", "fulfillingAdditionalTypes: [Service.self]", conformance: "Service", ["@Instantiated public let pageBuilder: Instantiator<Page>", "@Instantiated public let label: any Label"]))
		\(type("Pages", "generateDependencyTree: true", ["@Instantiated public let tabsBuilder: SendableInstantiator<Tabs>"]))
		// module: App package: Port
		import Pages
		import Tabs
		\(type("BadgeLabel", "fulfillingAdditionalTypes: [Label.self]", conformance: "Label", ["@Received\(badgeType == "Badge" ? "" : "(onlyIfAvailable: true)") public let badge: \(badgeType)"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let pagesBuilder: Instantiator<Pages>", badge]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// The library refuses itself: a level that its `@Sendable` function makes anew lacks the way to the label.
	private mutating func assertThrowsLibrarysError(in app: LibraryOwnTreeApp, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Pages", diagnostics: { fixtures in
			"""
			\(fixtures["Pages"]!["Pages.swift"]):\(reversed ? 12 : 13):2: error: SafeDI cannot hand every `LiveService` in `Pages`’s dependency tree what the caller of `Pages` builds for `label: any Label`: the tree builds `LiveService` again inside a `@Sendable` function, which cannot read it. To fix this, declare an @Instantiable type that fulfills `Label` in module `Pages` or a module it lists among its SafeDI dependencies, so `Pages`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The library builds, and the app is refused: the label would get an older badge, or none.
	private mutating func assertThrowsAppsError(in app: LibraryOwnTreeApp, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `BadgeLabel` receives `badge: Badge?`, which `Page` declares between where `Row` instantiates `service: any Service` and where `Tabs` instantiates it again. Inline, the `LiveService` built again receives `Page`’s `badge`, but SafeDI can hand the builder for `LiveService`’s `label: any Label` (`label` of `labelSendableBuilder`) the `badge` of an earlier level of that cycle. Move `BadgeLabel` to module `Pages` or a module that `Pages` lists among its SafeDI dependencies.
			\(fixtures["Pages"]!["Pages.swift"]):\(reversed ? 7 : 6):2: note: `Page` declares `badge: Badge` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Tabs` builds a `Row` for `Chat`, and `News` opens one with a thread-safe builder. Where `News` receives the `Chat`, that is
	/// built first in every property order. With `News` first SafeDI refuses `Pages`, and so it does wherever the order is free.
	private static func appHandingOnWhatCameBefore(rowMakesBadge: Bool, badgeType: String, newsReceivesChat: Bool) -> LibraryOwnTreeApp {
		let badge = "@Instantiated public let badge: Badge"
		let service = "@Instantiated public let service: any Service"
		return LibraryOwnTreeApp(name: "hands-on-what-came-before", text: """
		// module: Tabs package: Port
		public protocol Service: AnyObject, Sendable {}
		\(type("Badge", "", []))
		\(type("Row", "", rowMakesBadge ? [badge, service] : [service]))
		\(type("Chat", "", ["@Instantiated public let row: Row"]))
		\(type("News", "", ["@Instantiated public let rowBuilder: SendableInstantiator<Row>"] + (newsReceivesChat ? ["@Received public let chat: Chat"] : [])))
		\(type("Tabs", "generateDependencyTree: true", ["@Instantiated public let chat: Chat", "@Instantiated public let news: News"]))
		// module: Pages package: Port
		import Tabs
		public protocol Label: AnyObject, Sendable {}
		\(type("Page", "", [badge, "@Instantiated public let tabs: Tabs"]))
		\(type("LiveService", "fulfillingAdditionalTypes: [Service.self]", conformance: "Service", ["@Instantiated public let pageBuilder: Instantiator<Page>", "@Instantiated public let label: any Label"]))
		\(type("Pages", "generateDependencyTree: true", ["@Instantiated public let tabsBuilder: SendableInstantiator<Tabs>"]))
		// module: App package: Port
		import Pages
		import Tabs
		\(type("BadgeLabel", "fulfillingAdditionalTypes: [Label.self]", conformance: "Label", ["@Received\(badgeType == "Badge" ? "" : "(onlyIfAvailable: true)") public let badge: \(badgeType)"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let pages: Pages"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// `Tabs` opens `Chat`, which makes a badge, with a `chatBuilder` and `News`, which doesn’t, with a `newsBuilder`, and
	/// `LiveService` opens `Tabs` again with a `tabsBuilder`. Where `rowReceivesBadge`, `Row` takes the badge too, if available.
	private static func appMakingTheBadgeOnOneWay(rowOfNews: String, chatBuilder: String, newsBuilder: String, tabsBuilder: String = "Instantiator", rowReceivesBadge: Bool = false, isNewsFirst: Bool = false) -> LibraryOwnTreeApp {
		let builders = ["@Instantiated public let chatBuilder: \(chatBuilder)<Chat>", "@Instantiated public let newsBuilder: \(newsBuilder)<News>"]
		return LibraryOwnTreeApp(name: "makes-the-badge-on-one-way", text: """
		// module: Tabs package: Port
		public protocol Service: AnyObject, Sendable {}
		\(type("Badge", "", []))
		\(type("Row", "", ["@Instantiated public let service: any Service"] + (rowReceivesBadge ? ["@Received(onlyIfAvailable: true) public let badge: Badge?"] : [])))
		\(type("Chat", "", ["@Instantiated public let badge: Badge", "@Instantiated public let row: Row"]))
		\(type("News", "", [rowOfNews]))
		\(type("Tabs", "generateDependencyTree: true", isNewsFirst ? builders.reversed() : builders))
		// module: Pages package: Port
		import Tabs
		public protocol Label: AnyObject, Sendable {}
		\(type("LiveService", "fulfillingAdditionalTypes: [Service.self]", conformance: "Service", ["@Instantiated public let label: any Label", "@Instantiated public let tabsBuilder: \(tabsBuilder)<Tabs>"]))
		\(type("Pages", "generateDependencyTree: true", ["@Instantiated public let tabs: Tabs"]))
		// module: App package: Port
		import Pages
		import Tabs
		\(type("BadgeLabel", "fulfillingAdditionalTypes: [Label.self]", conformance: "Label", ["@Received(onlyIfAvailable: true) public let badge: Badge?"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let pages: Pages"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// `Tabs` opens `News` and `Chat` with a `builder` each. The declarations that make a badge before `tabs` are written so that
	/// they still do once `reversed`, since a badge made later never reaches what `tabs` builds.
	private static func app(builder: String, pagesMakeBadge: Bool = false, reversed: Bool) -> LibraryOwnTreeApp {
		let badge = "@Instantiated public let badge: Badge"
		let row = "@Instantiated public let row: Row"
		let tabs = "@Instantiated public let tabs: Tabs"
		return LibraryOwnTreeApp(name: "taken-into-loop", text: """
		// module: Tabs package: Port
		public protocol Service: AnyObject, Sendable {}
		\(type("Badge", "", []))
		\(type("Row", "", ["@Instantiated public let service: any Service"]))
		\(type("News", "", [badge, row]))
		\(type("Chat", "", [row]))
		\(type("Tabs", "generateDependencyTree: true", ["@Instantiated public let newsBuilder: \(builder)<News>", "@Instantiated public let chatBuilder: \(builder)<Chat>"]))
		// module: Pages package: Port
		import Tabs
		public protocol Label: AnyObject, Sendable {}
		\(type("Page", "", reversed ? [tabs, badge] : [badge, tabs]))
		\(type("LiveService", "fulfillingAdditionalTypes: [Service.self]", conformance: "Service", ["@Instantiated public let label: any Label", "@Instantiated public let pageBuilder: SendableInstantiator<Page>"]))
		\(type("Pages", "generateDependencyTree: true", pagesMakeBadge ? (reversed ? [tabs, badge] : [badge, tabs]) : [tabs]))
		// module: App package: Port
		import Pages
		import Tabs
		\(type("BadgeLabel", "fulfillingAdditionalTypes: [Label.self]", conformance: "Label", ["@Received(onlyIfAvailable: true) public let badge: Badge?"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let pages: Pages"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// `reversed` turns the two builders of `Pole` around.
	private static func appOpeningItsCallerAgain(keyType: String, reversed: Bool) -> LibraryOwnTreeApp {
		let passage = "@Instantiated public let passage: Instantiator<Passage>"
		let porch = "@Instantiated public let porch: SendableInstantiator<Porch>"
		return LibraryOwnTreeApp(name: "opens-its-caller-again", text: """
		// module: Porches package: Port
		public protocol Post: AnyObject, Sendable {}
		\(type("Porch", "generateDependencyTree: true", ["@Instantiated public let post: any Post"]))
		// module: Houses package: Port
		import Porches
		public protocol Window: AnyObject, Sendable {}
		\(type("Key", "", []))
		\(type("Passage", "", ["@Instantiated public let porch: Porch", "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"]))
		\(type("Pole", "fulfillingAdditionalTypes: [Post.self]", conformance: "Post", reversed ? [porch, passage] : [passage, porch]))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let key: Key", passage]))
		// module: App package: Port
		import Houses
		import Porches
		\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received\(keyType == "Key" ? "" : "(onlyIfAvailable: true)") public let key: \(keyType)"]))
		\(type("Main", "isRoot: true", ["@Instantiated public let house: House"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// `Tabs` builds a `Row` for `Chat`, and opens `News`, which opens one, with a thread-safe builder each. `newsReceivesChat`
	/// does what it does in `appHandingOnWhatCameBefore`.
	private static func appWithSendableBuildersInARow(newsReceivesChat: Bool) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: "sendable-builders-in-a-row", text: """
		// module: Tabs package: Port
		public protocol Service: AnyObject, Sendable {}
		\(type("Badge", "", []))
		\(type("Row", "", ["@Instantiated public let service: any Service"]))
		\(type("Chat", "", ["@Instantiated public let row: Row"]))
		\(type("News", "", ["@Instantiated public let rowBuilder: SendableInstantiator<Row>"] + (newsReceivesChat ? ["@Received public let chat: Chat"] : [])))
		\(type("Tabs", "generateDependencyTree: true", ["@Instantiated public let chat: Chat", "@Instantiated public let newsBuilder: SendableInstantiator<News>"]))
		// module: Pages package: Port
		import Tabs
		public protocol Label: AnyObject, Sendable {}
		\(type("Page", "", ["@Instantiated public let badge: Badge", "@Instantiated public let tabsBuilder: Instantiator<Tabs>"]))
		\(type("LiveService", "fulfillingAdditionalTypes: [Service.self]", conformance: "Service", ["@Instantiated public let pageBuilder: Instantiator<Page>", "@Instantiated public let label: any Label"]))
		\(type("Pages", "generateDependencyTree: true", ["@Instantiated public let tabsBuilder: SendableInstantiator<Tabs>"]))
		// module: App package: Port
		import Pages
		import Tabs
		\(type("BadgeLabel", "fulfillingAdditionalTypes: [Label.self]", conformance: "Label", ["@Received(onlyIfAvailable: true) public let badge: Badge?"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let pagesBuilder: SendableInstantiator<Pages>"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}
}

/// The declaration of a class whose initializer takes `declarations`.
private func type(_ name: String, _ arguments: String = "", conformance: String? = nil, _ declarations: [String]) -> String {
	let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
	return """
	@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
	public final class \(name): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
		public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
	\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
	}
	"""
}
