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

/// A mail list shows a sender’s row twice: directly, and in a shared section that makes an account of its own. The mail library fills
/// the row’s picture with one whose badge the app fills, and the badge reads an account. So the shared section hands the badge an
/// account, and beneath the other row it’s the account of whatever screen shows the list.
struct SafeDIToolLibraryPlaceOnWayWithoutValueTests: ~Copyable {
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

	/// `Tower` makes an account and `Shed` doesn’t, so the badge beneath `Shed` reads the app’s own, which the reversed root declares
	/// after the library type that needs it.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsBadgeAccountOfTheApp_whenOneScreenOfTheLibraryMakesNone(badgeRequiresAccount: Bool, propertiesReversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let app = Self.app(badgeRequiresAccount: badgeRequiresAccount, screens: ["Tower", "Shed"])
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: propertiesReversed), oneModule: app.oneModule(reversed: propertiesReversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}

	/// The mail library makes an account where it calls the type that holds the list, which receives none. No call can hand that
	/// account to the badge, and the shared section’s doesn’t stand in for it.
	@Test(arguments: [false, true])
	mutating func generate_throwsBuiltWhereItCallsTheInbox_whenOnlyTheSharedSectionHandsTheBadgeAnAccount(propertiesReversed: Bool) async {
		let modules = Self.app(badgeRequiresAccount: true, screens: [], isListInInbox: true).modules(reversed: propertiesReversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `AccountBadge` receives `account: Account`, which `Suite` builds where it calls `Inbox`, but `Suite` passes the builder for `SenderPicture`’s `badge: any Badge` (`badge` of `badgeBuilder`) on from its own caller, which cannot hand it `Suite`’s values. Declare `@Received let account: Account` on `Inbox`, so SafeDI hands it to the builder, or move `AccountBadge` to module `Mail` or a module that `Mail` lists among its SafeDI dependencies, so `Suite` fills the builder itself.
			\(fixtures["Mail"]!["Mail.swift"]):\(propertiesReversed ? 15 : 16):2: note: `Suite` declares `account: Account` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The error’s two ways out.
	@Test(arguments: [(true, false), (false, true)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsBadgeAccountOfTheScreen_whenTheErrorsAdviceIsFollowed(advice: (inboxReceivesAccount: Bool, isBadgeInMail: Bool), propertiesReversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let app = Self.app(badgeRequiresAccount: true, screens: [], isListInInbox: true, inboxReceivesAccount: advice.inboxReceivesAccount, isBadgeInMail: advice.isBadgeInMail)
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: propertiesReversed), oneModule: app.oneModule(reversed: propertiesReversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}

	/// What the way through each screen lacks is looked for once, among what is declared above the list there: `Suite` hands each
	/// screen’s place the screens it declares before, so the code that it writes for them grows alike.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForWhatWaysLackInProportionToWhatIsDeclaredAbove_whenManyScreensShowTheList() async throws {
		var counts = [Int]()
		let screenCounts = [4, 8, 16]
		for screenCount in screenCounts {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.app(badgeRequiresAccount: true, screens: (0..<screenCount).map { "Shed\($0)" }).modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			counts.append(work.recorded.filter { $0.step == .findingValuesOfLaterRounds }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(counts == screenCounts.map { 2 * $0 * $0 + 16 * $0 + 12 })
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// - Parameters:
	///   - screens: The types beneath `Suite` that show the list on a `Desk`, of which `Tower` makes an account.
	///   - isListInInbox: Whether `Suite` makes an account and calls `Inbox`, a library type with a tree of its own that holds the list.
	private static func app(badgeRequiresAccount: Bool, screens: [String], isListInInbox: Bool = false, inboxReceivesAccount: Bool = false, isBadgeInMail: Bool = false) -> LibraryOwnTreeApp {
		let account = "@Instantiated public let account: Account"
		let badge = type("AccountBadge", "fulfillingAdditionalTypes: [Badge.self]", conformance: "Badge", [badgeRequiresAccount ? "@Received public let account: Account" : "@Received(onlyIfAvailable: true) public let account: Account?"])
		let inbox = isListInInbox ? [
			type("Inbox", "generateDependencyTree: true", ["@Instantiated public let list: List"] + (inboxReceivesAccount ? ["@Received public let account: Account"] : [])),
		] : [type("Desk", "", ["@Instantiated public let list: List"])]
		let screenTypes = screens.map { type($0, "", ["@Instantiated public let desk: Desk"] + ($0 == "Tower" ? [account] : [])) }
		let suite = type("Suite", "generateDependencyTree: true", screens.map { "@Instantiated public let \($0.lowercased()): \($0)" } + (isListInInbox ? ["@Instantiated public let inbox: Inbox", account] : []))
		return LibraryOwnTreeApp(name: "place-on-way-without-value", text: """
		// module: Kit package: Shop
		public protocol Picture: AnyObject, Sendable {}
		public protocol Badge: AnyObject, Sendable {}
		\(type("Account", "", []))
		\(type("Row", "", ["@Instantiated public let picture: any Picture"]))
		\(type("SharedSection", "", ["@Instantiated public let row: Row", account]))
		\(type("List", "generateDependencyTree: true", ["@Instantiated public let sharedSection: SharedSection", "@Instantiated public let row: Row"]))
		// module: Mail package: Shop
		import Kit
		\(type("SenderPicture", "fulfillingAdditionalTypes: [Picture.self]", conformance: "Picture", ["@Instantiated public let badge: any Badge"]))
		\((inbox + screenTypes + [suite]).joined(separator: "\n"))
		\(isBadgeInMail ? badge : "")
		// module: App package: Shop
		import Kit
		import Mail
		\(isBadgeInMail ? "" : badge)
		\(type("Root", "isRoot: true", [account, "@Instantiated public let suite: Suite"]))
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
