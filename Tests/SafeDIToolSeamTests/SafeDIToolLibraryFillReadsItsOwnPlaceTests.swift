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

/// `App` fills the `badge` of the library type `Screen` with a `LiveBadge`, whose `Dot` receives a `badge` only if available.
/// The nearest `badge` is the place that is being filled, which can’t be handed to what fills it, so the dot has none. `Root`
/// has a `badge` of its own, which the dot must not get in its stead: nothing would say that it is another one.
struct SafeDIToolLibraryFillReadsItsOwnPlaceTests: ~Copyable {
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

	@Test(arguments: MultiModuleIntegration.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesReadNil_whenFillReadsThePlaceItFillsAndRootDeclaresTheSameLabel(integration: MultiModuleIntegration, reversed: Bool) async throws {
		let app = LibraryOwnTreeApp(name: "fill-reads-its-own-place", text: """
		// module: Feature package: shop
		import SafeDI
		public protocol Badge: AnyObject, Sendable {}
		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable, @unchecked Sendable {
		    public init(badge: any Badge) { self.badge = badge }
		    @Instantiated public let badge: any Badge
		}
		// module: App package: shop
		import Feature
		import SafeDI
		@Instantiable
		public final class Dot: Instantiable, @unchecked Sendable {
		    public init(badge: (any Badge)?) { self.badge = badge }
		    @Received(onlyIfAvailable: true) public let badge: (any Badge)?
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
		public final class LiveBadge: Instantiable, Badge, @unchecked Sendable {
		    public init(dot: Dot) { self.dot = dot }
		    @Instantiated public let dot: Dot
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(badge: any Badge, screen: Screen) { self.badge = badge; self.screen = screen }
		    @Instantiated public let badge: any Badge
		    @Instantiated public let screen: Screen
		}
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		var files = [URL]()
		defer { filesToDelete += files }
		let dotHasBadge = "(Root().screen.badge as! LiveBadge).dot.badge != nil"
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), integration: integration, oneModule: app.oneModule(reversed: reversed), probe: "false", splitProbe: dotHasBadge, filesToDelete: &files)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
