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

/// A public mock that fills another public mock’s place may leave a place of its own open. A mock that calls both takes the
/// builder for it, also where the call that leaves it open stands inside a fill alone.
struct SafeDIToolPublicMockFillPassesPlaceUpTests: ~Copyable {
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

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesBuilderForRequiredPlace_thatAnotherModulesMockInAFillLeavesOpen(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(isPlaceRequired: true, reversed: reversed),
			showing: """
			let overlay = SponsorOverlay()
			let tab = HomeTab.mock(adOverlayBuilder: { overlay })
			walk.show("overlay is the test’s", (tab.feedPage.player as! StreamingPlayer).overlay === overlay)
			""",
			printed: "overlay is the test’s = true",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesBuilderForPlaceOnlyIfAvailable_thatAnotherModulesMockInAFillLeavesOpen(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(isPlaceRequired: false, reversed: reversed),
			showing: """
			let overlay = SponsorOverlay()
			let tab = HomeTab.mock(adOverlayOptionalBuilder: { overlay })
			walk.show("overlay is the test’s", (tab.feedPage.player as! StreamingPlayer).overlay === overlay)
			walk.show("overlay without a builder", (HomeTab.mock().feedPage.player as! StreamingPlayer).overlay == nil)
			""",
			printed: """
			overlay is the test’s = true
			overlay without a builder = true
			""",
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `StreamingPlayer` (module `PlayerKit`) fills the `player` of `FeedPage` (module `FeedKit`) in the mock of `HomeTab` (module
	/// `HomeKit`), which sees nothing that fulfills the player’s `overlay`.
	private static func modules(isPlaceRequired: Bool, reversed: Bool) -> [ModuleFixture] {
		let overlay = isPlaceRequired ? "overlay: any AdOverlay" : "overlay: (any AdOverlay)?"
		let declared = [
			(attribute: isPlaceRequired ? "@Instantiated" : "@Instantiated(onlyIfAvailable: true)", property: overlay, label: "overlay"),
			(attribute: "@Instantiated", property: "clock: Clock", label: "clock"),
		]
		let properties = reversed ? declared.reversed() : declared
		return [
			ModuleFixture(name: "FeedKit", packageName: "FeedKit", swiftFileContentByFilePath: ["FeedPage.swift": """
			public protocol VideoPlayer: AnyObject {}
			public protocol AdOverlay: AnyObject {}

			@Instantiable
			public final class Clock: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class FeedPage: Instantiable {
			    init(player: any VideoPlayer) { self.player = player }
			    @Instantiated public let player: any VideoPlayer
			}
			"""]),
			ModuleFixture(name: "PlayerKit", packageName: "PlayerKit", swiftFileContentByFilePath: ["StreamingPlayer.swift": """
			import FeedKit

			@Instantiable(fulfillingAdditionalTypes: [(any VideoPlayer).self], generateMock: .public)
			public final class StreamingPlayer: VideoPlayer, Instantiable {
			    init(\(properties.map(\.property).joined(separator: ", "))) { \(properties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
			\(properties.map { "    \($0.attribute) public let \($0.property)" }.joined(separator: "\n"))
			}
			"""], dependencies: ["FeedKit"]),
			ModuleFixture(name: "HomeKit", packageName: "HomeKit", swiftFileContentByFilePath: ["HomeTab.swift": """
			import FeedKit
			import PlayerKit

			public final class SponsorOverlay: AdOverlay {}

			@Instantiable(generateMock: .public)
			public final class HomeTab: Instantiable {
			    public init(feedPage: FeedPage) { self.feedPage = feedPage }
			    @Instantiated public let feedPage: FeedPage
			}
			"""], dependencies: ["FeedKit", "PlayerKit"]),
		]
	}
}
