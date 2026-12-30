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
/// the place leaves a place of its own to the app, whose `Label` reads a badge: `News`’s on the one way, and on the other the
/// nearest one around `Tabs`.
struct SafeDIToolLibraryTwoWaysToFilledPlaceTests: ~Copyable {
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

	/// `Page` opens the `Tabs` it is opened from again and makes its badge after them, so no builder it passes on can hold it.
	@Test(arguments: [false, true], [false, true])
	mutating func generate_throwsUnfulfillable_whenPageMakesTheBadgeOfTheWayWithoutOneTooLate(isRequired: Bool, listsNewsFirst: Bool) async {
		let modules = TabsApp(isRequired: isRequired, listsNewsFirst: listsNewsFirst, listsBadgeFirst: false).app.modules(reversed: false)
		let (badge, receivingOnTabs) = isRequired
			? ("badge: Badge", "declare `@Received let badge: Badge` on `Tabs`, with `badge` declared above every `Tabs`, so SafeDI hands it to the builder; receive it only if available on `Tabs` and `BadgeLabel`, with `@Received(onlyIfAvailable: true) let badge: Badge?`;")
			: ("badge: Badge?", "declare `@Received(onlyIfAvailable: true) let badge: Badge?` on `Tabs`, so SafeDI hands it to the builder;")
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):11:2: error: `BadgeLabel` receives `\(badge)`, which `Page` declares between the builder for `Row`’s `service: any Service` (`service` of `serviceBuilder`) and the call by which `Page` instantiates `Tabs` again (`tabs`), but that call passes the builder on as module `Pages` fills it, which cannot hand it `Page`’s values. Declare `badge` before `tabs` in `Page`, so that call hands it to the builder; \(receivingOnTabs) or move the type that fulfills `Service`, and the types it instantiates, to module `Tabs` or a module that `Tabs` lists among its SafeDI dependencies.
			\(fixtures["Pages"]!["Pages.swift"]):18:2: note: `Page` declares `badge: Badge` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `News` opens its row by a builder and `Chat` holds one, so the library lists the two ways as places of their own. The one
	/// that `Tabs` lists first doesn’t speak for the other.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenTheWayWithTheBadgeOpensTheRowByABuilder(listsNewsFirst: Bool) async {
		let modules = TabsApp(listsNewsFirst: listsNewsFirst, listsBadgeFirst: false, newsOpensRow: true).app.modules(reversed: false)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):11:2: error: `BadgeLabel` receives `badge: Badge?`, which `Page` declares between the builder for `Row`’s `service: any Service` (`service` of `serviceBuilder`) and the call by which `Page` instantiates `Tabs` again (`tabs`), but that call passes the builder on as module `Pages` fills it, which cannot hand it `Page`’s values. Declare `badge` before `tabs` in `Page`, so that call hands it to the builder; declare `@Received(onlyIfAvailable: true) let badge: Badge?` on `Tabs`, so SafeDI hands it to the builder; or move the type that fulfills `Service`, and the types it instantiates, to module `Tabs` or a module that `Tabs` lists among its SafeDI dependencies.
			\(fixtures["Pages"]!["Pages.swift"]):18:2: note: `Page` declares `badge: Badge` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Two ways out for a badge made too late: `Page` lists it before the `Tabs`, or `Tabs` receive it as the error says.
	@Test(arguments: [false, true], [(listsBadgeFirst: true, tabsReceiveBadge: false), (listsBadgeFirst: false, tabsReceiveBadge: true)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLabelTheNearestBadge_whenPageListsItFirstOrTabsReceiveIt(isRequired: Bool, wayOut: (listsBadgeFirst: Bool, tabsReceiveBadge: Bool)) async throws {
		for listsNewsFirst in [true, false] {
			try await compareWithOneModule(TabsApp(isRequired: isRequired, listsNewsFirst: listsNewsFirst, listsBadgeFirst: wayOut.listsBadgeFirst, tabsReceiveBadge: wayOut.tabsReceiveBadge).app)
		}
	}

	/// The badge can’t enter the `@Sendable` function that opens `Chat`, whichever way `Tabs` lists first, whether what fills the
	/// place opens `Tabs` again or not, and wherever beneath it the open place and the `Label`’s read stand.
	@Test(arguments: TabsApp.OpenedAgain.allCases, [false, true])
	mutating func generate_throwsValueOutsideSendableFunction_whenOnlyOneWayMakesTheBadge(opensTabsAgain: TabsApp.OpenedAgain, listsNewsFirst: Bool) async {
		for beneath in [(place: false, read: false), (place: true, read: false), (place: false, read: true)] {
			for listsBadgeFirst in [true, false] {
				let modules = TabsApp(builder: "SendableInstantiator", opensTabsAgain: opensTabsAgain, listsNewsFirst: listsNewsFirst, listsBadgeFirst: listsBadgeFirst, leavesPlaceBeneath: beneath.place, readsBadgeBeneath: beneath.read).app.modules(reversed: false)
				await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
					let (reader, line) = beneath.read ? ("Sticker", 6) : ("BadgeLabel", 11)
					let error = "\(fixtures["App"]!["App.swift"]):\(line):2: error: `\(reader)` receives `badge: Badge?`, which"
					func errorNaming(_ library: String, atLine line: Int) -> String {
						"""
						\(error) `\(library)` declares outside the `@Sendable` function that builds `service: any Service`, and SafeDI hands the builder for `\(beneath.place ? "Frame" : "LiveService")`’s `label: any Label` (`label` of `labelSendableBuilder`) only what that function binds. Instantiate `badge` outside `\(library)` and declare `@Received let badge: Badge` on `\(library)`, so the builder’s caller reads its own, or move `BadgeLabel`\(beneath.read ? " and the types it instantiates" : "") to module `Pages` or a module that `Pages` lists among its SafeDI dependencies.
						\(fixtures["Pages"]!["Pages.swift"]):\(listsBadgeFirst ? line : line + 1):2: note: `\(library)` declares `badge: Badge` here.
						"""
					}
					return switch opensTabsAgain {
					case .byPage:
						errorNaming("Page", atLine: 17)
					case .directly:
						"""
						\(error) the builder for `Row`’s `service: any Service` (`service` of `serviceSendableBuilder`) carries from `News`, and that builder’s fill instantiates `Tabs` again (`tabsBuilder`). Inline, `\(reader)` would read `News`’s `badge` inside that `Tabs`, but the call passes the builder on as module `Pages` fills it, whose scope there does not carry `badge`, so `\(reader)` would get `nil` or another value. SafeDI hands the builder for `Row`’s `service: any Service` (`service` of `serviceSendableBuilder`) only what a `@Sendable` function binds, so no value `Tabs` receives reaches it: move the type that fulfills `Service`, and the types it instantiates, to module `Tabs` or a module that `Tabs` lists among its SafeDI dependencies.
						"""
					case .never:
						errorNaming("Pages", atLine: 17)
					}
				}) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
				}
			}
		}
	}

	/// `Page` receives the badge `Root` makes, so on the way through `Chat` the `Label` would read the one of the `News` around it.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenPageReceivesTheBadgeAndTheWayAroundItMakesOne(listsNewsFirst: Bool) async {
		let modules = TabsApp(builder: "SendableInstantiator", listsNewsFirst: listsNewsFirst, badgeAround: .madeByRoot).app.modules(reversed: false)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):11:2: error: `BadgeLabel` receives `badge: Badge?`, which `Page`’s tree builds where it instantiates `Page` again, but that call passes the builder `Page` takes for `LiveService`’s `label: any Label` on unchanged, so the caller that fills it cannot hand it those values. Instantiate `badge` outside `Page` and declare `@Received let badge: Badge` on `Page`, so the builder’s caller reads its own, or move `BadgeLabel` to module `Pages` or a module that `Pages` lists among its SafeDI dependencies, so `Page` fills the builder itself.
			\(fixtures["Tabs"]!["Tabs.swift"]):15:2: note: `News` declares `badge: Badge` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The way out that the error names for a badge that can’t enter the function: the library type receives it. `newsBuilder`
	/// keeps the received badge alive in the app without a `Page`, as it does with SafeDI 2.4.6: the place it fills on both
	/// ways carries it.
	@Test(arguments: [(opensTabsAgain: TabsApp.OpenedAgain.byPage, badgeAround: TabsApp.BadgeAround.madeByService), (opensTabsAgain: .never, badgeAround: .madeByRoot)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLabelTheNearestBadge_whenTheLibraryReceivesTheBadgeMadeOutsideIt(wayOut: (opensTabsAgain: TabsApp.OpenedAgain, badgeAround: TabsApp.BadgeAround), listsNewsFirst: Bool) async throws {
		try await compareWithOneModule(TabsApp(builder: "SendableInstantiator", opensTabsAgain: wayOut.opensTabsAgain, listsNewsFirst: listsNewsFirst, badgeAround: wayOut.badgeAround).app, judgesRetention: wayOut.opensTabsAgain == .byPage)
	}

	/// What fills the place opens `Tabs` again in no `@Sendable` function of its own, so the app’s function for it holds the badge of
	/// the `News` around it, which the way through `Chat` hands on. As with SafeDI 2.4.6, `newsBuilder` keeps the app’s badge alive without a `Page`.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLabelTheNearestBadge_whenPlainBuilderInTheFillOpensTabsAgain(isRequired: Bool, listsNewsFirst: Bool) async throws {
		try await compareWithOneModule(TabsApp(isRequired: isRequired, builder: "SendableInstantiator", buildersOfTabs: ["Instantiator"], opensTabsAgain: .directly, listsNewsFirst: listsNewsFirst, badgeAround: .unknownToLibraries).app, judgesRetention: false)
	}

	/// A `SendableInstantiator` beside the plain one captures no badge, whichever of the two what fills the place lists first.
	@Test(arguments: [["Instantiator", "SendableInstantiator"], ["SendableInstantiator", "Instantiator"]])
	mutating func generate_throwsUnfulfillable_whenSendableBuilderBesideThePlainOneOpensTabsAgain(buildersOfTabs: [String]) async {
		let modules = TabsApp(builder: "SendableInstantiator", buildersOfTabs: buildersOfTabs, opensTabsAgain: .directly, badgeAround: .unknownToLibraries).app.modules(reversed: false)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):11:2: error: `BadgeLabel` receives `badge: Badge?`, which the builder for `Row`’s `service: any Service` (`service` of `serviceSendableBuilder`) carries from `News`, and that builder’s fill instantiates `Tabs` again (`tabs0Builder` and `tabs1Builder`). Inline, `BadgeLabel` would read `News`’s `badge` inside that `Tabs`, but those calls pass the builder on as module `Pages` fills it, whose scope there does not carry `badge`, so `BadgeLabel` would get `nil` or another value. SafeDI hands the builder for `Row`’s `service: any Service` (`service` of `serviceSendableBuilder`) only what a `@Sendable` function binds, so no value `Tabs` receives reaches it: move the type that fulfills `Service`, and the types it instantiates, to module `Tabs` or a module that `Tabs` lists among its SafeDI dependencies.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What each way to the place lacks is found once for the fill, so twice the ways are twice the work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsLabelsSomeWayLacksInProportionToTheWays_whenManyWaysLeadToThePlace() async throws {
		var counts = [Int]()
		for wayCount in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = TabsApp(builder: "SendableInstantiator", opensTabsAgain: .never, badgeAround: .madeByRoot, newsCount: wayCount).app.modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			counts.append(work.recorded.filter { [.findingValuesOfLaterRounds, .gatheringHiddenValuesOfFills, .findingDeclarationsHiddenByReenteringCalls].contains($0.step) }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(counts[0] > 0)
		#expect((counts[2] - counts[1]) * 10 <= (counts[1] - counts[0]) * 2 * 11)
	}

	/// The app of `Tabs`, whose `News` and `Chat` each hold a `Row` with the place.
	struct TabsApp {
		enum OpenedAgain: CaseIterable {
			/// By a `Page`, a library type that makes a badge, which what fills the place opens.
			case byPage
			/// By what fills the place itself, inside a `Pages` that makes a badge.
			case directly
			/// Not at all: `Pages` makes the badge.
			case never
		}

		/// Where the badge around `Tabs` comes from.
		enum BadgeAround {
			/// `Page`, or `Pages` in an app without one, makes it.
			case madeByLibrary
			/// What fills the place makes it, and `Page` receives it.
			case madeByService
			/// `Root` makes it, and `Page` or `Pages` receives it.
			case madeByRoot
			/// `Root` makes it, and no library type receives it.
			case unknownToLibraries
		}

		var isRequired = false
		var builder = "Instantiator"
		/// The builders by which what fills the place opens `Tabs` again, if not by one `builder`.
		var buildersOfTabs = [String]()
		var opensTabsAgain = OpenedAgain.byPage
		var listsNewsFirst = true
		var listsBadgeFirst = true
		var tabsReceiveBadge = false
		var leavesPlaceBeneath = false
		var readsBadgeBeneath = false
		var badgeAround = BadgeAround.madeByLibrary
		/// Whether `News` opens its `Row` by a builder rather than hold one.
		var newsOpensRow = false
		/// How many types like `News`, each with a badge of its own, lead to the place.
		var newsCount = 1

		var app: LibraryOwnTreeApp {
			let read = isRequired ? "@Received public let badge: Badge" : "@Received(onlyIfAvailable: true) public let badge: Badge?"
			let news = ["News"] + (1..<newsCount).map { "News\($0)" }
			let ways = news.map { "@Instantiated public let \($0.lowercased())Builder: \(builder)<\($0)>" } + ["@Instantiated public let chatBuilder: \(builder)<Chat>"]
			let makesBadge = "@Instantiated public let badge: Badge"
			let tabs = "@Instantiated public let tabs: Tabs"
			let holdsTabs = switch badgeAround {
			case .madeByLibrary:
				listsBadgeFirst ? [makesBadge, tabs] : [tabs, makesBadge]
			case .madeByService, .madeByRoot:
				listsBadgeFirst ? ["@Received public let badge: Badge", tabs] : [tabs, "@Received public let badge: Badge"]
			case .unknownToLibraries:
				[tabs]
			}
			let rootMakesBadge = switch badgeAround {
			case .madeByLibrary, .madeByService:
				isRequired
			case .madeByRoot, .unknownToLibraries:
				true
			}
			let label = "@Instantiated public let label: any Label"
			let opened = switch opensTabsAgain {
			case .byPage:
				["@Instantiated public let pageBuilder: \(builder)<Page>"]
			case .directly:
				buildersOfTabs.isEmpty
					? ["@Instantiated public let tabsBuilder: \(builder)<Tabs>"]
					: buildersOfTabs.enumerated().map { "@Instantiated public let tabs\($0)Builder: \($1)<Tabs>" }
			case .never:
				[String]()
			}
			let pageArguments = builder == "Instantiator" ? "" : "generateDependencyTree: true"
			return LibraryOwnTreeApp(name: "two-ways", text: """
			// module: Tabs package: Port
			public protocol Service: AnyObject, Sendable {}
			\(type("Badge", "", []))
			\(type("Row", "", ["@Instantiated public let service: any Service"]))
			\(news.map { type($0, "", [makesBadge, newsOpensRow ? "@Instantiated public let rowBuilder: \(builder)<Row>" : "@Instantiated public let row: Row"]) }.joined(separator: "\n"))
			\(type("Chat", "", ["@Instantiated public let row: Row"]))
			\(type("Tabs", "generateDependencyTree: true", (tabsReceiveBadge ? [read] : []) + (listsNewsFirst ? ways : ways.reversed())))
			// module: Pages package: Port
			import Tabs
			public protocol Label: AnyObject, Sendable {}
			\(type("Frame", "", [label]))
			\(type("LiveService", "fulfillingAdditionalTypes: [Service.self]", conformance: "Service", [leavesPlaceBeneath ? "@Instantiated public let frame: Frame" : label] + (badgeAround == .madeByService ? [makesBadge] : []) + opened))
			\(opensTabsAgain == .byPage ? type("Page", pageArguments, holdsTabs) : "")
			\(type("Pages", "generateDependencyTree: true", opensTabsAgain == .byPage ? [tabs] : holdsTabs))
			// module: App package: Port
			import Pages
			import Tabs
			\(type("Sticker", "", [read]))
			\(type("BadgeLabel", "fulfillingAdditionalTypes: [Label.self]", conformance: "Label", [readsBadgeBeneath ? "@Instantiated public let sticker: Sticker" : read]))
			\(type("Root", "isRoot: true", (rootMakesBadge ? [makesBadge] : []) + ["@Instantiated public let pages: Pages"]))
			""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, judgesRetention: Bool = true) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: false), oneModule: app.oneModule(reversed: false), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, judgesRetention: judgesRetention, filesToDelete: &files)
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
