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

/// Node records lay out a mock root whose children include one named apart under a label a required receive pins from
/// above, built ahead of an earlier child: the world orders the root's level with the mock root's pins applied
/// (`TypeFactsGraph.rootLevelReceives(of:…)`), so a receive only if available the mock passes `nil` orders no sibling, as
/// the walk orders them. Each test lays the fixture's mock roots out from node records and pins, for each root, the
/// differences between the whole mock text the records write and the walk's that remain after the approved mock
/// differences are rewritten out (`NodeRecordsChecks.wholeMockTextObserver`), with no site refusing any root
/// (`NodeRecordRefusalSiteObservation`). A root the records refuse is compared with nothing, so each test fails where the
/// records refuse its root.
struct SafeDIToolNodeRecordsPinnedRootChildOrderTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootEqualToWalk_whenRootPromotesTwoFormsOfLabelPinnedFromAbove() async throws {
		let (sites, differences) = try await layingOut(Self.fixture(screenDeclaresSourceFirst: false))

		#expect(sites == [])
		#expect(differences == ["Screen": []])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootEqualToWalk_whenRootReceivesPromotedChildBeforeChildrenReadingPinnedLabel() async throws {
		let (sites, differences) = try await layingOut(Self.fixture(screenDeclaresSourceFirst: true))

		#expect(sites == [])
		#expect(differences == ["Screen": []])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A screen whose mock promotes `token` in two forms, named apart: the `Token` its reader requires and the
	/// `Instantiator<Token>` its received source requires, while a leaf beneath it receives `token` only if available.
	private static func fixture(screenDeclaresSourceFirst: Bool) -> [String] {
		let screenProperties = screenDeclaresSourceFirst
			? """
			    @Received let source: Source
			    @Instantiated let leaf: Leaf
			    @Instantiated let reader: Reader
			"""
			: """
			    @Instantiated let leaf: Leaf
			    @Instantiated let reader: Reader
			    @Received let source: Source
			"""
		return [
			"""
			@Instantiable
			public final class Host: Instantiable {
			    public init(token: Instantiator<Token>, source: Source, middle: Middle) {
			        self.token = token
			        self.source = source
			        self.middle = middle
			    }

			    @Instantiated let token: Instantiator<Token>
			    @Instantiated let source: Source
			    @Instantiated let middle: Middle
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?) {
			        self.token = token
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			}
			""",
			"""
			@Instantiable
			public final class Maker: Instantiable {
			    public init(leafBuilder: Instantiator<Leaf>) {
			        self.leafBuilder = leafBuilder
			    }

			    @Instantiated let leafBuilder: Instantiator<Leaf>
			}
			""",
			"""
			@Instantiable
			public final class Middle: Instantiable {
			    public init(token: Token, screen: Screen) {
			        self.token = token
			        self.screen = screen
			    }

			    @Instantiated let token: Token
			    @Instantiated let screen: Screen
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }

			    @Received let token: Token
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(leaf: Leaf, reader: Reader, source: Source) {
			        self.leaf = leaf
			        self.reader = reader
			        self.source = source
			    }

			\(screenProperties)
			}
			""",
			"""
			@Instantiable
			public final class Source: Instantiable {
			    public init(token: Instantiator<Token>, maker: Maker) {
			        self.token = token
			        self.maker = maker
			    }

			    @Received let token: Instantiator<Token>
			    @Instantiated let maker: Maker
			}
			""",
			"""
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		]
	}

	/// The sites that refuse a root of `fixture` with node records laying out its mock roots, and, by root, the differences
	/// each comparison of a mock's whole text with the walk's leaves after the approved mock differences: empty for a root
	/// compared and equal, and absent for a root never compared.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func layingOut(_ fixture: [String]) async throws -> (sites: [String], differences: [String: [String]]) {
		let (stream, continuation) = AsyncStream.makeStream(of: (root: String, differences: [String]).self)
		let (_, sites) = try await NodeRecordsOracleObservation.$observer.withValue(TaskLocalFunction { event in
			if case let .compared(root, .walk) = event {
				continuation.yield((root: root, differences: []))
			}
		}) {
			try await NodeRecordsChecks.$wholeMockTextObserver.withValue(TaskLocalFunction { report, _, differences in
				continuation.yield((root: report.root, differences: differences))
			}) {
				try await NodeRecordRefusalSiteChecks.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
					try await executeSafeDIToolTest(
						swiftFileContent: fixture,
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesToDelete,
					)
				}
			}
		}
		continuation.finish()
		var differences = [String: [String]]()
		for await comparison in stream {
			differences[comparison.root, default: []] += comparison.differences
		}
		return (sites, differences)
	}
}
