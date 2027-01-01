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
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// What a module reads from the file of a library it calls says of the values its places are handed.
struct SafeDIToolLibraryRecordReadingTests: ~Copyable {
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

	/// `Screen`’s levels hand its parameter `token` on above its call of `Panel`, whose place carries nothing of it. `Shell`
	/// makes that token, and the app’s fill gets it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfLibraryBetween_whenThatLibraryHandsItToTheCallOfThePlacesLibrary(reversed: Bool) async throws {
		let app = LibraryOwnTreeApp(name: "shellToken", text: """
		// module: Library package: Shop
		import SafeDI
		public protocol Detail: AnyObject {}
		@Instantiable
		public final class Token: Instantiable { public init() {} }
		@Instantiable(generateDependencyTree: true)
		public final class Panel: Instantiable {
			public init(detail: any Detail) { self.detail = detail }
			@Instantiated public let detail: any Detail
		}
		@Instantiable
		public final class Card: Instantiable {
			public init(panel: Panel) { self.panel = panel }
			@Instantiated public let panel: Panel
		}
		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable {
			public init(token: Token, card: Card) { self.token = token; self.card = card }
			@Received public let token: Token
			@Instantiated public let card: Card
		}
		// module: Middle package: Shop
		import Library
		import SafeDI
		@Instantiable(generateDependencyTree: true)
		public final class Shell: Instantiable {
			public init(token: Token, screen: Screen) { self.token = token; self.screen = screen }
			@Instantiated public let token: Token
			@Instantiated public let screen: Screen
		}
		// module: App package: Shop
		import Library
		import Middle
		import SafeDI
		@Instantiable(fulfillingAdditionalTypes: [Detail.self])
		public final class LiveDetail: Instantiable, Detail {
			public init(token: Token?) { self.token = token }
			@Received(onlyIfAvailable: true) public let token: Token?
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(shell: Shell) { self.shell = shell }
			@Instantiated public let shell: Shell
		}
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
