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

/// `Tabs`, a library type, leads to one place on two ways, and what fills the place opens `Tabs` again. A value that a type on the
/// way round makes can’t reach every place of the next round.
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

	/// The thread-safe builder of `News` can’t reach the badge that `Page` makes on the way round, so what it opens would hand
	/// `BadgeLabel` none, though `Chat` beside it hands that badge on.
	@Test
	mutating func generate_throwsUnfulfillable_whenSendableBuilderOnTheLoopHandsOnWhatCameBeforeIt() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `BadgeLabel` receives `badge: Badge?`, which `Page` declares between where `Row` instantiates `service: any Service` and where `Tabs` instantiates it again. Inline, the `LiveService` built again receives `Page`’s `badge`, but SafeDI hands the builder for `LiveService`’s `label: any Label` (`label` of `labelSendableBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Label` in module `Pages` or a module it lists among its SafeDI dependencies.
			\(fixtures["Pages"]!["Pages.swift"]):6:2: note: `Page` declares `badge: Badge` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appHandingOnWhatCameBefore(rowMakesBadge: false, badgeType: "Badge?").modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The thread-safe builder of `News` stands before the one that `News` opens its `Row` with, and `Page` opens `Tabs` with a
	/// plain one, so the level that `Tabs` is handed there never reaches the `Row` of `News`.
	@Test
	mutating func generate_throwsUnfulfillable_whenSendableBuildersFollowEachOtherOnTheLoop() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `BadgeLabel` receives `badge: Badge?`, which `Page` declares between where `Row` instantiates `service: any Service` and where `Tabs` instantiates it again. Inline, the `LiveService` built again receives `Page`’s `badge`, but SafeDI hands the builder for `LiveService`’s `label: any Label` (`label` of `labelSendableBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Label` in module `Pages` or a module it lists among its SafeDI dependencies.
			\(fixtures["Pages"]!["Pages.swift"]):6:2: note: `Page` declares `badge: Badge` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appWithSendableBuildersInARow.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same loop, with a badge that each `Row` makes: it is nearer than the one of `Page`, and every way to the place hands it.
	@Test(arguments: ["Badge", "Badge?"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLabelTheBadgeOfItsRow_whenSendableBuilderOnTheLoopHandsOnWhatCameBeforeIt(badgeType: String) async throws {
		let app = Self.appHandingOnWhatCameBefore(rowMakesBadge: true, badgeType: badgeType)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: false), oneModule: app.oneModule(reversed: false), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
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
			\(fixtures["App"]!["App.swift"]):6:2: error: `BadgeLabel` receives `badge: Badge?`, which the builder for `Row`’s `service: any Service` (`service` of `serviceSendableBuilder`) carries from `Chat`, and that builder’s fill instantiates `Tabs` again (`tabsBuilder`). Inline, `BadgeLabel` would read `Chat`’s `badge` inside that `Tabs`, but the call passes the builder on as module `Pages` fills it, whose scope there does not carry `badge`, so `BadgeLabel` would get `nil` or another value. SafeDI hands the builder for `Row`’s `service: any Service` (`service` of `serviceSendableBuilder`) only what a `@Sendable` function binds, so no value `Tabs` receives reaches it: declare an @Instantiable type that fulfills `Service` in module `Tabs` or a module it lists among its SafeDI dependencies.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appMakingTheBadgeOnOneWay(rowOfNews: rowOfNews, tabsBuilder: "SendableInstantiator<Tabs>").modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same loop closed by a plain builder, which hands the badge of its own round on, in both orders.
	@Test(arguments: ["@Instantiated public let row: Row", "@Instantiated public let rowBuilder: Instantiator<Row>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLabelTheBadgeOfTheChatBefore_whenAPlainBuilderClosesTheLoopThatOneWayMakesTheBadgeOn(rowOfNews: String, reversed: Bool) async throws {
		let app = Self.appMakingTheBadgeOnOneWay(rowOfNews: rowOfNews, tabsBuilder: "Instantiator<Tabs>")
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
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

	/// `Tabs` builds a `Row` for `Chat`, and `News` opens one with a thread-safe builder.
	private static func appHandingOnWhatCameBefore(rowMakesBadge: Bool, badgeType: String) -> LibraryOwnTreeApp {
		let badge = "@Instantiated public let badge: Badge"
		let service = "@Instantiated public let service: any Service"
		return LibraryOwnTreeApp(name: "hands-on-what-came-before", text: """
		// module: Tabs package: Port
		public protocol Service: AnyObject, Sendable {}
		\(type("Badge", "", []))
		\(type("Row", "", rowMakesBadge ? [badge, service] : [service]))
		\(type("Chat", "", ["@Instantiated public let row: Row"]))
		\(type("News", "", ["@Instantiated public let rowBuilder: SendableInstantiator<Row>"]))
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

	/// `Tabs` opens `Chat`, which makes a badge, and `News`, which doesn’t, with a thread-safe builder each, and `LiveService` opens
	/// `Tabs` again.
	private static func appMakingTheBadgeOnOneWay(rowOfNews: String, tabsBuilder: String) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: "makes-the-badge-on-one-way", text: """
		// module: Tabs package: Port
		public protocol Service: AnyObject, Sendable {}
		\(type("Badge", "", []))
		\(type("Row", "", ["@Instantiated public let service: any Service"]))
		\(type("Chat", "", ["@Instantiated public let badge: Badge", "@Instantiated public let row: Row"]))
		\(type("News", "", [rowOfNews]))
		\(type("Tabs", "generateDependencyTree: true", ["@Instantiated public let chatBuilder: SendableInstantiator<Chat>", "@Instantiated public let newsBuilder: SendableInstantiator<News>"]))
		// module: Pages package: Port
		import Tabs
		public protocol Label: AnyObject, Sendable {}
		\(type("LiveService", "fulfillingAdditionalTypes: [Service.self]", conformance: "Service", ["@Instantiated public let label: any Label", "@Instantiated public let tabsBuilder: \(tabsBuilder)"]))
		\(type("Pages", "generateDependencyTree: true", ["@Instantiated public let tabs: Tabs"]))
		// module: App package: Port
		import Pages
		import Tabs
		\(type("BadgeLabel", "fulfillingAdditionalTypes: [Label.self]", conformance: "Label", ["@Received(onlyIfAvailable: true) public let badge: Badge?"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let pages: Pages"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// `Tabs` builds a `Row` for `Chat`, and opens `News`, which opens one, with a thread-safe builder each.
	private static var appWithSendableBuildersInARow: LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: "sendable-builders-in-a-row", text: """
		// module: Tabs package: Port
		public protocol Service: AnyObject, Sendable {}
		\(type("Badge", "", []))
		\(type("Row", "", ["@Instantiated public let service: any Service"]))
		\(type("Chat", "", ["@Instantiated public let row: Row"]))
		\(type("News", "", ["@Instantiated public let rowBuilder: SendableInstantiator<Row>"]))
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
