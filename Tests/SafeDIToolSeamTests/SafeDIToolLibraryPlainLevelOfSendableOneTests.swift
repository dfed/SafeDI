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
import Testing
@testable import SafeDIToolTestSupport

/// A library’s `Tab` holds a sender’s `Card`, which opens a `Thread` again, and the `Preview` that fills the `Thread`’s page holds
/// the next `Card`. The app fills the share button that each `Preview` builds only if available. `Tab` builds its `Card` in
/// plain code and a `Preview` its own in a `@Sendable` function, so every later `Card` is built from a closure of `Tab`’s that
/// returns a plain level. Only the `Sendable` builder that `Tab` is handed leads there, so the closure makes the level of that one.
struct SafeDIToolLibraryPlainLevelOfSendableOneTests: ~Copyable {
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

	@Test(arguments: ["Instantiator", "LazilyInstantiated"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsShareButtonInEachRound_whenLaterCardsAreBuiltInSendableFunction(threadOfCard: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(threadOfCard: threadOfCard, accountOfThread: false), reversed: reversed)
	}

	/// Each share button is handed the account of the `Thread` around it.
	@Test(arguments: ["Instantiator", "LazilyInstantiated"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsShareButtonTheAccountOfItsThread_whenLaterCardsAreBuiltInSendableFunction(threadOfCard: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(threadOfCard: threadOfCard, accountOfThread: true), reversed: reversed)
	}

	// MARK: Private

	private var filesToDelete: [URL]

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

	private static func app(threadOfCard: String, accountOfThread: Bool) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let text = """
		// module: Mail package: shop
		public protocol Page: AnyObject, Sendable {}
		public protocol ShareButton: AnyObject, Sendable {}
		\(type.type("Account", []))
		\(type.type("Thread", isLibraryType: true, (accountOfThread ? ["@Instantiated let account: Account"] : []) + ["@Instantiated(fulfilledByType: \"Preview\") let page: ErasedInstantiator<(), any Page>"]))
		// module: Senders package: shop
		import Mail
		\(type.type("Tab", isLibraryType: true, ["@Instantiated let card: LazilyInstantiated<Card>"]))
		\(type.type("Card", ["@Instantiated let thread: \(threadOfCard)<Thread>"]))
		\(type.type("Preview", conformance: "Page", fulfilling: "Page", ["@Instantiated(onlyIfAvailable: true) let share: (any ShareButton)?", "@Instantiated let card: SendableLazilyInstantiated<Card>"]))
		// module: App package: shop
		import Mail
		import Senders
		\(type.type("MailShareButton", conformance: "ShareButton", fulfilling: "ShareButton", accountOfThread ? ["@Received let account: Account"] : []))
		\(type.type("Root", isRoot: true, ["@Instantiated let tab: Tab"]))
		"""
		return LibraryOwnTreeApp(name: "plain-level-of-sendable-one", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}
}
