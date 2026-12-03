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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootPassingArgumentItsOwnName_whenBuildLeavesMockConditionInactive() async throws {
		// Only `#if DEBUG`, which a release build leaves inactive, declares `analytics`, which `DefaultUserService`'s
		// hand-written mock, outside the `#if`, takes with no default. The records pass it the value of its own name, as a
		// fill's call of a hand-written mock does, where the walk reads a member of the node's override: the generated mock
		// is under the same `#if DEBUG`, so no compiler reads either text, and only a run that leaves the mock condition
		// inactive writes this one.
		let (output, outcomes) = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) { () -> (MultiModuleTestOutput, [String]) in
			let (stream, continuation) = AsyncStream.makeStream(of: String.self)
			let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { report in
				if report.isMockRoot {
					continuation.yield("\(report.root) \(report.isLaidOutFromNodeRecords ? "laid out" : "walked")")
				}
			}) {
				try await executeSafeDIToolMultiModuleTest(
					modules: [
						ModuleFixture(
							name: "App",
							packageName: "app",
							swiftFileContent: [
								"""
								@Instantiable
								public final class Analytics: Instantiable {
								    public init() {}
								}
								""",
								"""
								@Instantiable(generateMock: true)
								public final class Screen: Instantiable {
								    public init(analytics: Analytics, userService: DefaultUserService) {
								        self.analytics = analytics
								        self.userService = userService
								    }

								    @Instantiated let analytics: Analytics
								    @Instantiated let userService: DefaultUserService
								}
								""",
							],
							swiftFileContentByFilePath: ["DefaultUserService.swift": """
							@Instantiable
							public final class DefaultUserService: Instantiable {
							    #if DEBUG
							    public init(analytics: Analytics) {
							        self.analytics = analytics
							    }

							    @Received let analytics: Analytics
							    #else
							    public init() {}
							    #endif

							    public static func mock(analytics: Analytics) -> DefaultUserService {
							        #if DEBUG
							        DefaultUserService(analytics: analytics)
							        #else
							        DefaultUserService()
							        #endif
							    }
							}
							"""],
							isReleaseConfiguration: true,
						),
					],
					integration: .moduleInfo,
					filesToDelete: &filesToDelete,
				)
			}
			continuation.finish()
			var reports = [String]()
			for await report in stream {
				reports.append(report)
			}
			return (output, reports)
		}

		#expect(outcomes == ["Screen laid out"])
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if DEBUG
		#error("SafeDI scanned this module assuming `#if DEBUG` was inactive, but it is active in this compilation. Report the conditions this target compiles with to SafeDITool, as the \\"Reporting active conditions\\" section of the SafeDI manual describes for your build system.")
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            analytics: (() -> Analytics)? = nil,
		            userService: ((Analytics) -> DefaultUserService)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                analytics: analytics,
		                userService: userService
		            )
		        }

		        var analytics: (() -> Analytics)? { __safeDI_storage.analytics }
		        var userService: ((Analytics) -> DefaultUserService)? { __safeDI_storage.userService }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                analytics: (() -> Analytics)?,
		                userService: ((Analytics) -> DefaultUserService)?
		            ) {
		                self.analytics = analytics
		                self.userService = userService
		            }

		            let analytics: (() -> Analytics)?
		            let userService: ((Analytics) -> DefaultUserService)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let analytics = if let safeDIBuilder = safeDIOverrides.analytics { safeDIBuilder() } else { Analytics() }
		        let userService = if let safeDIBuilder = safeDIOverrides.userService { safeDIBuilder(analytics) } else { DefaultUserService.mock(analytics: analytics) }
		        return Screen(analytics: analytics, userService: userService)
		    }
		}
		#endif
		"""])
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
