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

/// Node records lay out a mock root whose tree builds a type with a hand-written mock that takes an argument a dependency's
/// label names without fulfilling it (`shared: Shared? = nil` beside `@Received let shared: Shared`): the walk passes the
/// argument that dependency (`MockLowering.dependency(passedTo:among:)`), so the records pass it too and read no field of
/// the type's configuration for it. Each test lays the fixture's mock roots out from node records and pins, for each
/// root, the differences between the whole mock text the records write and the walk's that remain after the approved mock
/// differences are rewritten out (`NodeRecordsChecks.wholeMockTextObserver`), with no site refusing any root
/// (`NodeRecordRefusalSiteObservation`). A root the records refuse is compared with nothing, so each test fails where the
/// records refuse its root.
struct SafeDIToolNodeRecordsArgumentNamedLikeDependencyTests: ~Copyable {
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
	mutating func mock_laysOutRootEqualToWalk_whenMockOnlyMockTakesReceivedDependencysLabelOptionally() async throws {
		let (sites, differences) = try await layingOut([
			Self.rootInstantiatingLeaf,
			"""
			@Instantiable
			public struct Leaf: Instantiable {
			    public init(shared: Shared) {
			        self.shared = shared
			    }

			    @Received let shared: Shared
			}

			@Instantiable(mockOnly: true)
			extension Leaf {
			    public static func mock(shared: Shared? = nil) -> Leaf {
			        Leaf(shared: shared ?? Shared())
			    }
			}

			@Instantiable
			public struct Shared: Instantiable {
			    public init() {}
			}
			""",
		])

		#expect(sites == [])
		#expect(differences == ["Root": []])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootEqualToWalk_whenMockOnlyMockTakesInstantiatedDependencysLabelOptionally() async throws {
		let (sites, differences) = try await layingOut([
			Self.rootInstantiatingLeaf,
			"""
			@Instantiable
			public struct Leaf: Instantiable {
			    public init(shared: Shared) {
			        self.shared = shared
			    }

			    @Instantiated let shared: Shared
			}

			@Instantiable(mockOnly: true)
			extension Leaf {
			    public static func mock(shared: Shared? = nil) -> Leaf {
			        Leaf(shared: shared ?? Shared())
			    }
			}

			@Instantiable
			public struct Shared: Instantiable {
			    public init() {}
			}
			""",
		])

		#expect(sites == [])
		#expect(differences == ["Root": []])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootEqualToWalk_whenMockOnlyMockTakesDependencysLabelOptionallyBetweenFields() async throws {
		let (sites, differences) = try await layingOut([
			Self.rootInstantiatingLeaf,
			"""
			@Instantiable
			public struct Leaf: Instantiable {
			    public init(shared: Shared) {
			        self.shared = shared
			    }

			    @Received let shared: Shared
			}

			@Instantiable(mockOnly: true)
			extension Leaf {
			    public static func mock(name: String = "name", shared: Shared? = nil, count: Int = 1) -> Leaf {
			        Leaf(shared: shared ?? Shared())
			    }
			}

			@Instantiable
			public struct Shared: Instantiable {
			    public init() {}
			}
			""",
		])

		#expect(sites == [])
		#expect(differences == ["Root": []])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let rootInstantiatingLeaf = """
	@Instantiable(generateMock: true)
	public struct Root: Instantiable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }

	    @Instantiated let leaf: Leaf
	}
	"""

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
