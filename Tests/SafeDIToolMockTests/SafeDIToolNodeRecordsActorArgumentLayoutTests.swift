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

/// Node records lay out a mock root's world that two shapes once kept on the walk: a configuration of the `Sendable` form
/// read beneath an actor's argument, and a child of the root named apart whose property is optional. Each test lays the
/// fixture's mock roots out from node records and pins, for each root, the differences between the whole mock text the
/// records write and the walk's that remain after the approved mock differences are rewritten out
/// (`NodeRecordsChecks.wholeMockTextObserver`), with no site refusing any root (`NodeRecordRefusalSiteObservation`). A
/// root the records refuse is compared with nothing, so each test fails where the records refuse its root.
///
/// Beneath an actor's argument the walk reads the configuration whole into one local and nests capturing copies of the
/// functions beneath it, where the records hand each function its configuration (entries 3 and 1+2 of
/// `Scripts/node-records-mock-approved-differences.py`); the generated code compiles in either form, which each test's
/// compile verification checks.
struct SafeDIToolNodeRecordsActorArgumentLayoutTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests – a configuration of the `Sendable` form beneath an actor's argument

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootEqualToWalk_whenActorsArgumentBuildsConfiguredTypeWithDefaultValuedParameter() async throws {
		let (sites, differences) = try await layingOut([
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public actor Root: Instantiable {
			    public init(worker: Worker) {
			        self.worker = worker
			    }

			    @Instantiated let worker: Worker
			}
			""",
			"""
			@Instantiable
			public final class Worker: Instantiable {
			    public init(name: String = "worker") {}
			}
			""",
		])

		#expect(sites == [])
		#expect(differences == ["Root": []])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootEqualToWalk_whenInstantiatorTwoLevelsBeneathActorBuildsConfiguredType() async throws {
		let (sites, differences) = try await layingOut([
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public actor Root: Instantiable {
			    public init(worker: Worker) {
			        self.worker = worker
			    }

			    @Instantiated let worker: Worker
			}
			""",
			"""
			@Instantiable
			public final class Worker: Instantiable {
			    public init(helper: Helper) {
			        self.helper = helper
			    }

			    @Instantiated let helper: Helper
			}
			""",
			"""
			@Instantiable
			public final class Helper: Instantiable {
			    public init(childBuilder: Instantiator<Child>) {
			        self.childBuilder = childBuilder
			    }

			    @Instantiated let childBuilder: Instantiator<Child>
			}
			""",
			"""
			@Instantiable
			public final class Child: Instantiable {
			    public init(name: String = "child") {}
			}
			""",
		])

		#expect(sites == [])
		#expect(differences == ["Root": []])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootEqualToWalk_whenLazyWrapperBeneathActorsArgumentBuildsConfiguredType() async throws {
		let (sites, differences) = try await layingOut([
			"""
			@Instantiable(generateMock: true)
			public actor Store: Instantiable {
			    public init(worker: Worker) {
			        self.worker = worker
			    }

			    @Instantiated let worker: Worker
			}
			""",
			"""
			@Instantiable
			public final class Worker: Instantiable {
			    public init(token: Token, helper: Helper) {
			        self.token = token
			        self.helper = helper
			    }

			    @Instantiated let token: Token
			    @Instantiated let helper: Helper
			}
			""",
			"""
			@Instantiable
			public final class Helper: Instantiable {
			    public init(child: LazilyInstantiated<Child>) {
			        self.child = child
			    }

			    @Instantiated let child: LazilyInstantiated<Child>
			}
			""",
			"""
			@Instantiable
			public final class Child: Instantiable {
			    public init(token: Token, name: String = "child") {
			        self.token = token
			    }

			    @Received let token: Token
			}
			""",
			"""
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		])

		#expect(sites == [])
		#expect(differences == ["Store": []])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootsEqualToWalk_whenActorBeneathClassRootBuildsConfiguredType() async throws {
		let (sites, differences) = try await layingOut([
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
			    public init(store: Store, other: Other) {
			        self.store = store
			        self.other = other
			    }

			    @Instantiated let store: Store
			    @Instantiated let other: Other
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public actor Store: Instantiable {
			    public init(worker: Worker) {
			        self.worker = worker
			    }

			    @Instantiated let worker: Worker
			}
			""",
			"""
			@Instantiable
			public final class Worker: Instantiable {
			    public init(childBuilder: Instantiator<Child>) {
			        self.childBuilder = childBuilder
			    }

			    @Instantiated let childBuilder: Instantiator<Child>
			}
			""",
			"""
			@Instantiable
			public final class Child: Instantiable {
			    public init(name: String = "child") {}
			}
			""",
			"""
			@Instantiable
			public final class Other: Instantiable {
			    public init() {}
			}
			""",
		])

		#expect(sites == [])
		#expect(differences == ["Root": [], "Store": []])
	}

	// MARK: Tests – a child of the root named apart whose property is optional

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootEqualToWalk_whenRootBindsOptionalAliasApartBesidePromotedTree() async throws {
		// `Screen`'s alias `leafProtocol: LeafProtocol?` is named apart at its root, beside the `leafProtocol` that
		// `Promoted`'s tree requires.
		let (sites, differences) = try await layingOut([
			"""
			protocol LeafProtocol {}

			@Instantiable(generateMock: true)
			final class Screen: Instantiable {
			    init(leaf: Leaf, leafProtocol: LeafProtocol?, promoted: Promoted) {
			        self.leaf = leaf
			        self.leafProtocol = leafProtocol
			        self.promoted = promoted
			    }

			    @Instantiated let leaf: Leaf
			    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) let leafProtocol: LeafProtocol?
			    @Received let promoted: Promoted
			}
			""",
			"""
			@Instantiable
			final class Promoted: Instantiable {
			    init(leafProtocol: LeafProtocol) {
			        self.leafProtocol = leafProtocol
			    }

			    @Received let leafProtocol: LeafProtocol
			}
			""",
			"""
			@Instantiable
			final class Leaf: Instantiable, LeafProtocol {
			    init() {}
			}
			""",
		])

		#expect(sites == [])
		#expect(differences == ["Screen": []])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootEqualToWalk_whenRootBindsOptionalErasedInstantiatorAliasApartBesidePromotedTree() async throws {
		let (sites, differences) = try await layingOut([
			"""
			final class AnyValue {}

			@Instantiable(generateMock: true)
			final class Screen: Instantiable {
			    init(valueBuilderAlias: ErasedInstantiator<(), AnyValue>?, promoted: Promoted) {
			        self.valueBuilderAlias = valueBuilderAlias
			        self.promoted = promoted
			    }

			    @Received(fulfilledByDependencyNamed: "valueBuilder", ofType: ErasedInstantiator<(), AnyValue>.self, onlyIfAvailable: true) let valueBuilderAlias: ErasedInstantiator<(), AnyValue>?
			    @Received let promoted: Promoted
			}
			""",
			"""
			@Instantiable
			final class Promoted: Instantiable {
			    init(valueBuilderAlias: ErasedInstantiator<(), AnyValue>) {
			        self.valueBuilderAlias = valueBuilderAlias
			    }

			    @Received let valueBuilderAlias: ErasedInstantiator<(), AnyValue>
			}
			""",
		])

		#expect(sites == [])
		#expect(differences == ["Screen": []])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The sites that refuse a root of `fixture` with node records laying out its mock roots, and, by root, the differences
	/// each comparison of a mock's whole text with the walk's leaves after the approved mock differences: empty for a root
	/// compared and equal, since a comparison that finds the texts equal reports no differences
	/// (`reportMockTextDifferences`), and absent for a root never compared.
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
