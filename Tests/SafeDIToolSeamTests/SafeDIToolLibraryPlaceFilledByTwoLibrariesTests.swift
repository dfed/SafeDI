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
import SafeDIToolLibrary
import Testing
@testable import SafeDIToolTestSupport

/// Two feature libraries that each fill the header of a shared `Card` with a type of their own, which holds a badge that only
/// the app builds. The app tells the two headers apart, and its badge is reached through each.
struct SafeDIToolLibraryPlaceFilledByTwoLibrariesTests: ~Copyable {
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

	@Test(arguments: ModuleLists.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheAppsBadgeToHeadersOfBothLibraries_whenHeadersTakeItOnlyIfAvailable(moduleLists: ModuleLists, reversed: Bool) async throws {
		try await expectAppBuildsWhatItDoesWithBadgeDeclaredBeneathBothLibraries(badge: Self.optionalBadge, moduleLists: moduleLists, reversed: reversed)
	}

	@Test(arguments: ModuleLists.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheAppsBadgeToHeadersOfBothLibraries_whenHeadersRequireIt(moduleLists: ModuleLists) async throws {
		try await expectAppBuildsWhatItDoesWithBadgeDeclaredBeneathBothLibraries(badge: Self.requiredBadge, moduleLists: moduleLists, reversed: false)
	}

	/// The app calls one more library, which declares the badge and calls the screens of both.
	@Test(arguments: ModuleLists.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsBadgeOfFurtherLibraryToHeadersOfBothLibraries_whenItCallsTheirScreens(moduleLists: ModuleLists) async throws {
		try await expectAppBuildsWhatItDoesWithBadgeDeclaredBeneathBothLibraries(badge: Self.optionalBadge, tabsAreInLibrary: true, moduleLists: moduleLists, reversed: false)
	}

	/// Each library also declares a footer that nothing opens. Only the app has a type for the link that the footers hold, and
	/// a link takes a value that only a builder is given, so no footer could be built.
	@Test(arguments: ModuleLists.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheAppsBadgeToHeadersOfBothLibraries_whenBothAlsoDeclareFooterThatNothingOpensAndNothingCanBuild(moduleLists: ModuleLists) async throws {
		try await expectAppBuildsWhatItDoesWithBadgeDeclaredBeneathBothLibraries(badge: Self.optionalBadge, declaresFooters: true, moduleLists: moduleLists, reversed: false)
	}

	@Test(arguments: [requiredBadge, optionalBadge])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_saysThatOnlyBuilderIsGivenTheBadgesValue_whenHeadersOfBothLibrariesHoldBadge(badge: String) async {
		var app = Self.app(badge: badge, badgeModule: "App", badgeTakesValue: true, tabsAreInLibrary: false)
		app.dependsOnlyOnImports = false
		let property = badge.contains("?") ? "badge: (any Badge)?" : "badge: any Badge"

		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			let note = "\(fixtures["App"]!["App.swift"]):10:5: note: @Forwarded property `name: String` is declared here"
			return ["Chat", "Mail"].map { module in
				"""
				\(fixtures[module]!["\(module).swift"]):9:5: error: `\(property)` on `\(module)Header` cannot build `TeamBadge`, which has @Forwarded properties that only an instantiator is passed. Declare it as `Instantiator<TeamBadge>`, or as `SendableInstantiator<TeamBadge>` if `\(module)Header` is Sendable.
				\(note)
				"""
			}.joined(separator: "\n")
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [requiredBadge, optionalBadge], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesTheHeaderOfEachLibraryAndTheModulesToList_whenLibrariesListOnlyWhatTheyImport(badge: String, frameOpensHeader: Bool) async {
		func message(header: String, screen: String, module: String) -> String {
			"error: `\(header)` fulfills \(frameOpensHeader ? "`any Header`, which @Instantiated property `headerBuilder: ErasedInstantiator<(), any Header>`" : "`Header`, which @Instantiated property `header: any Header`") instantiates in chain: Root -> \(screen) -> Card -> Frame, but the initializer SafeDI generated for `\(screen)` does not build it, because module `\(module)` does not list every module on that chain. List `Cards` and `Frames` both in module `\(module)` and in module `App`: for each, list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist, or list its `.safedi` file in the file you pass to `--dependent-module-info-file-path` in a custom build."
		}
		var app = Self.app(badge: badge, badgeModule: "App", tabsAreInLibrary: false, frameOpensHeader: frameOpensHeader)
		app.dependsOnlyOnImports = true

		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):19:5: \(message(header: "MailHeader", screen: "MailScreen", module: "Mail"))
			\(fixtures["App"]!["App.swift"]):20:5: \(message(header: "ChatHeader", screen: "ChatScreen", module: "Chat"))
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Private

	/// What the run of each module is told of the modules beneath it.
	enum ModuleLists: CaseIterable {
		/// Every module beneath it, as a Tuist project may list them.
		case everyModuleBeneath
		/// Those it imports, and the rest beneath it, as Bazel’s rule passes them.
		case importsAndTheRestBeneath
		/// Every file of the modules beneath it, as SwiftPM’s plugin passes them.
		case filesBeneath
	}

	private var filesToDelete: [URL]

	private static let requiredBadge = "@Instantiated let badge: any Badge"
	private static let optionalBadge = "@Instantiated(onlyIfAvailable: true) let badge: (any Badge)?"

	/// Where the badge is declared beneath both libraries, each builds its header’s own.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectAppBuildsWhatItDoesWithBadgeDeclaredBeneathBothLibraries(badge: String, tabsAreInLibrary: Bool = false, declaresFooters: Bool = false, moduleLists: ModuleLists, reversed: Bool) async throws {
		var app = Self.app(badge: badge, badgeModule: tabsAreInLibrary ? "Tabs" : "App", tabsAreInLibrary: tabsAreInLibrary, declaresFooters: declaresFooters)
		app.dependsOnlyOnImports = moduleLists != .everyModuleBeneath
		let appWithBadgeBeneath = Self.app(badge: badge, badgeModule: "Protocols", tabsAreInLibrary: tabsAreInLibrary, declaresFooters: declaresFooters)
		// Following an optional value takes what the bodies of every library called do, which a module’s run doesn’t read of a library
		// that it only has beneath it, so that run computes everything again (`MissingBodySteps`).
		let failureObserver: TaskLocalFunction<@Sendable (StoredBlockDecodeObservation.Block) -> Void>? = moduleLists == .importsAndTheRestBeneath ? TaskLocalFunction { _ in } : nil
		var files = [URL]()
		defer { filesToDelete += files }
		try await StoredBlockDecodeObservation.$failureObserver.withValue(failureObserver) {
			try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
				name: app.name,
				modules: app.modules(reversed: reversed),
				integration: moduleLists == .filesBeneath ? .swiftPackagePlugin : .moduleInfo,
				oneModule: appWithBadgeBeneath.modules(reversed: reversed),
				probe: app.probe,
				modulesBeneath: moduleLists == .importsAndTheRestBeneath ? { $0 } : nil,
				filesToDelete: &files,
			)
		}
	}

	private static func app(badge: String, badgeModule: String, badgeTakesValue: Bool = false, tabsAreInLibrary: Bool, declaresFooters: Bool = false, frameOpensHeader: Bool = false) -> LibraryOwnTreeApp {
		func badgeType(in module: String) -> String {
			module == badgeModule ? """
			@Instantiable(fulfillingAdditionalTypes: [Badge.self])
			public final class TeamBadge: Instantiable, Badge {
			    public init(\(badgeTakesValue ? "name: String" : "")) {
			        \(badgeTakesValue ? "self.name = name" : "")
			    }
			    \(badgeTakesValue ? "@Forwarded let name: String" : "")
			}
			""" : ""
		}
		func footer(of name: String) -> String {
			declaresFooters ? """
			@Instantiable(fulfillingAdditionalTypes: [Footer.self])
			final class \(name)Footer: Instantiable, Footer {
			    init(link: any Link) {
			        self.link = link
			    }
			    @Instantiated let link: any Link
			}
			""" : ""
		}
		func feature(_ name: String) -> String {
			"""
			// module: \(name) package: shop
			import Cards
			import Protocols
			import SafeDI
			@Instantiable(fulfillingAdditionalTypes: [Header.self])
			final class \(name)Header: Instantiable, Header {
			    init(badge: \(badge.contains("?") ? "(any Badge)?" : "any Badge")) {
			        self.badge = badge
			    }
			    \(badge)
			}
			\(footer(of: name))
			@Instantiable(generateDependencyTree: true)
			public final class \(name)Screen: Instantiable {
			    public init(card: Card) {
			        self.card = card
			    }
			    @Instantiated let card: Card
			}
			"""
		}
		func tabs(_ name: String, attribute: String) -> String {
			"""
			@Instantiable(\(attribute))
			public final class \(name): Instantiable {
			    public init(mailScreen: MailScreen, chatScreen: ChatScreen) {
			        self.mailScreen = mailScreen
			        self.chatScreen = chatScreen
			    }
			    @Instantiated let mailScreen: MailScreen
			    @Instantiated let chatScreen: ChatScreen
			}
			"""
		}
		let link = declaresFooters ? """
		@Instantiable(fulfillingAdditionalTypes: [Link.self])
		public final class HelpLink: Instantiable, Link {
		    public init(address: String) {
		        self.address = address
		    }
		    @Forwarded let address: String
		}
		""" : ""
		let app = tabsAreInLibrary ? """
		// module: Tabs package: shop
		import Chat
		import Mail
		import Protocols
		import SafeDI
		\(badgeType(in: "Tabs"))
		\(tabs("TabBar", attribute: "generateDependencyTree: true"))
		// module: App package: shop
		import SafeDI
		import Tabs
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(tabBar: TabBar) {
		        self.tabBar = tabBar
		    }
		    @Instantiated let tabBar: TabBar
		}
		""" : """
		// module: App package: shop
		import Chat
		import Mail
		import Protocols
		import SafeDI
		\(badgeType(in: "App"))
		\(link)
		\(tabs("Root", attribute: "isRoot: true"))
		"""
		let headerLabel = frameOpensHeader ? "headerBuilder" : "header"
		let header = "\(headerLabel): \(frameOpensHeader ? "ErasedInstantiator<(), any Header>" : "any Header")"
		let text = """
		// module: Protocols package: shop
		import SafeDI
		public protocol Header {}
		public protocol Badge {}
		public protocol Footer {}
		public protocol Link {}
		\(badgeType(in: "Protocols"))
		// module: Frames package: shop
		import Protocols
		import SafeDI
		@Instantiable(generateDependencyTree: true)
		public final class Frame: Instantiable {
		    public init(\(header)) {
		        self.\(headerLabel) = \(headerLabel)
		    }
		    @Instantiated let \(header)
		}
		// module: Cards package: shop
		import Frames
		import SafeDI
		@Instantiable(generateDependencyTree: true)
		public final class Card: Instantiable {
		    public init(frame: Frame) {
		        self.frame = frame
		    }
		    @Instantiated let frame: Frame
		}
		\(feature("Mail"))
		\(feature("Chat"))
		\(app)
		"""
		return LibraryOwnTreeApp(name: "place-filled-by-two-libraries", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}
}
