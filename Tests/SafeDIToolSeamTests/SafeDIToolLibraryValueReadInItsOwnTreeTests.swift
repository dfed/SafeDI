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

/// `Inner`, beneath the library type `Shop`, holds a lazy `Page`, a library type of another module whose place `footer` the app
/// fills with a type that opens `Shop` again. So the next round’s `Shop`, with its place `badge`, stands in the tree of the page
/// itself, which isn’t made yet there and hides every other `page` further out. What fills `badge` receives the page only if
/// available and gets none there, as in one module. SafeDI once stopped the app, since each round’s page hides the one before.
struct SafeDIToolLibraryValueReadInItsOwnTreeTests: ~Copyable {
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

	/// The app’s root holds a page of its own in half of the apps, which the badge of the first round reads and no later one.
	@Test(arguments: App.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsNoValueBeneathItsOwnTree_whenWhatFillsPlaceOfLaterRoundReceivesItOnlyIfAvailable(app: App, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let app = app.source
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	// MARK: App

	struct App: CaseIterable, CustomTestStringConvertible {
		let wrapper: String
		let builder: String
		let isPageOfRootDeclared: Bool

		static let allCases = ["LazilyInstantiated", "SendableLazilyInstantiated"].flatMap { wrapper in
			["Instantiator", "SendableInstantiator"].flatMap { builder in
				[false, true].map { App(wrapper: wrapper, builder: builder, isPageOfRootDeclared: $0) }
			}
		}

		var testDescription: String {
			"\(wrapper) page, \(builder)\(isPageOfRootDeclared ? ", root declares a page" : "")"
		}

		var source: LibraryOwnTreeApp {
			func type(_ name: String, _ properties: [String], isLibraryType: Bool = false, isRoot: Bool = false, fulfilling place: String? = nil) -> String {
				SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: place, fulfilling: place.map { "(any \($0))" }, properties)
			}
			let page = "@Instantiated let page: \(wrapper)<Page>"
			return LibraryOwnTreeApp(
				name: testDescription,
				text: """
				// module: Pages package: shop
				public protocol Badge: AnyObject, Sendable {}
				public protocol Footer: AnyObject, Sendable {}
				\(type("Page", ["@Instantiated let footer: any Footer"], isLibraryType: true))
				// module: Shops package: shop
				import Pages
				\(type("Inner", [page]))
				\(type("Shop", ["@Instantiated let badge: any Badge", "@Instantiated let inner: Inner"], isLibraryType: true))
				// module: Tops package: shop
				import Pages
				import Shops
				\(type("Top", ["@Instantiated let shopBuilder: Instantiator<Shop>"], isLibraryType: true))
				// module: App package: shop
				import Pages
				import Shops
				import Tops
				\(type("AppBadge", ["@Received(onlyIfAvailable: true) let page: \(wrapper)<Page>?"], fulfilling: "Badge"))
				\(type("AppFooter", ["@Instantiated let shopBuilder: \(builder)<Shop>"], fulfilling: "Footer"))
				\(type("Root", (isPageOfRootDeclared ? [page] : []) + ["@Instantiated let top: Top"], isRoot: true))
				""",
				openAsWrittenUntil: nil,
				openReversedUntil: nil,
				rejection: nil,
				reversedRejection: nil,
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
