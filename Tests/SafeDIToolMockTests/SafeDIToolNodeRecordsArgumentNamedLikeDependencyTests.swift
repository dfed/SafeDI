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
/// the type's configuration for it.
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
	mutating func mock_passesReceivedDependencyToOptionalArgumentBetweenDefaultedFields_whenMockOnlyMockTakesDependencysLabel() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Root: Instantiable {
				    public init(leaf: Leaf) {
				        self.leaf = leaf
				    }

				    @Instantiated let leaf: Leaf
				}
				""",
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
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shared: (() -> Shared)? = nil,
		            leaf: Leaf.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shared: shared,
		                leaf: leaf
		            )
		        }

		        var shared: (() -> Shared)? { __safeDI_storage.shared }
		        var leaf: Leaf.SafeDIMockConfiguration { __safeDI_storage.leaf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shared: (() -> Shared)?,
		                leaf: Leaf.SafeDIMockConfiguration
		            ) {
		                self.shared = shared
		                self.leaf = leaf
		            }

		            let shared: (() -> Shared)?
		            let leaf: Leaf.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let shared = if let safeDIBuilder = safeDIOverrides.shared { safeDIBuilder() } else { Shared() }
		        func __safeDI_leaf(safeDIOverrides: Leaf.SafeDIMockConfiguration) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.name, shared, safeDIOverrides.count) } else { Leaf.mock(name: safeDIOverrides.name, shared: shared, count: safeDIOverrides.count) }
		        }
		        let leaf: Leaf = __safeDI_leaf(safeDIOverrides: safeDIOverrides.leaf)
		        return Root(leaf: leaf)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesReceivedDependencyToOptionalArgument_whenMockOnlyMockTakesNothingButDependencysLabel() async throws {
		// Nothing of the type's configuration is a field here, so a call that left the argument out would build `Leaf` with a
		// `Shared` of its own.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Root: Instantiable {
				    public init(leaf: Leaf) {
				        self.leaf = leaf
				    }

				    @Instantiated let leaf: Leaf
				}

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
				public final class Shared: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shared: (() -> Shared)? = nil,
		            leaf: ((Shared?) -> Leaf)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shared: shared,
		                leaf: leaf
		            )
		        }

		        var shared: (() -> Shared)? { __safeDI_storage.shared }
		        var leaf: ((Shared?) -> Leaf)? { __safeDI_storage.leaf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shared: (() -> Shared)?,
		                leaf: ((Shared?) -> Leaf)?
		            ) {
		                self.shared = shared
		                self.leaf = leaf
		            }

		            let shared: (() -> Shared)?
		            let leaf: ((Shared?) -> Leaf)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let shared = if let safeDIBuilder = safeDIOverrides.shared { safeDIBuilder() } else { Shared() }
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder(shared) } else { Leaf.mock(shared: shared) }
		        return Root(leaf: leaf)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootPassingArgumentItsOwnName_whenBuildLeavesMockConditionInactive() async throws {
		// Only `#if DEBUG`, which a release build leaves inactive, declares `analytics`, which `DefaultUserService`'s
		// hand-written mock, outside the `#if`, takes with no default. The records pass it the value of its own name, as a
		// fill's call of a hand-written mock does, where the walk reads a member of the node's override: the generated mock
		// is under the same `#if DEBUG`, so no compiler reads either text, and only a run that leaves the mock condition
		// inactive writes this one.
		let (output, outcomes) = try await { () async throws -> (MultiModuleTestOutput, [String]) in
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
		}()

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
}
