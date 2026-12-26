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

/// An internal mock whose tree calls another module’s public mock, whose tree receives a value only if available that
/// nothing in the calling tree provides, takes an override for the value, as the same types built inline in one module
/// take one for their tree’s receive only if available, and passes it to the call. A public mock takes the same value as a
/// parameter of `mock()` instead.
struct SafeDIToolCallingMockOnlyIfAvailableOverrideTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsRootsWrappersInstanceInCallingMocksFills_whenRenameOnlyIfAvailableReadsLabelRootHoldsLazily() async throws {
		// `Root`'s mock calls `Seam`'s public mock, whose holes `api`, `api2` and `api3` it fills with `Live`, whose rename
		// only if available `y` reads `x`, which `Root` holds as a `LazilyInstantiated<X>`: each fill reads its instance,
		// as 2.4.5 writes it.
		let modules = [
			ModuleFixture(name: "Feature", packageName: "shop", swiftFileContent: [
				"""
				public final class X: Sendable { public init() {} }
				public protocol Api {}
				@Instantiable
				extension X: Instantiable {
				    public static func instantiate() -> X { X() }
				}
				@Instantiable(generateMock: .public)
				public final class Seam: Instantiable {
				    init(x: X?, api: any Api, mid: Mid, mid2: Mid2) { self.x = x; self.api = api; self.mid = mid; self.mid2 = mid2 }
				    @Received(onlyIfAvailable: true) let x: X?
				    @Instantiated let api: any Api
				    @Instantiated let mid: Mid
				    @Instantiated let mid2: Mid2
				}
				@Instantiable
				public final class Mid: Instantiable {
				    public init(api2: any Api) { self.api2 = api2 }
				    @Instantiated let api2: any Api
				}
				@Instantiable
				public final class Mid2: Instantiable {
				    public init(api3: any Api) { self.api3 = api3 }
				    @Instantiated let api3: any Api
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [
				"""
				import Feature
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(x: LazilyInstantiated<X>, seam: Seam) { self.x = x; self.seam = seam }
				    @Instantiated let x: LazilyInstantiated<X>
				    @Instantiated let seam: Seam
				}
				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public final class Live: Instantiable, Api {
				    public init(y: X?, inner: Inner) { self.y = y; self.inner = inner }
				    @Received(fulfilledByDependencyNamed: "x", ofType: X.self, onlyIfAvailable: true) let y: X?
				    @Instantiated let inner: Inner
				}
				@Instantiable
				public final class Inner: Instantiable {
				    public init(y: X?) { self.y = y }
				    @Received(onlyIfAvailable: true) let y: X?
				}
				""",
			], dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let appOutput = try #require(output.modules["App"])
		#expect(appOutput.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            x: (() -> X)? = nil,
		            seam: Seam.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                x: x,
		                seam: seam
		            )
		        }

		        var x: (() -> X)? { __safeDI_storage.x }
		        var seam: Seam.SafeDIOverrides { __safeDI_storage.seam }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                x: (() -> X)?,
		                seam: Seam.SafeDIOverrides
		            ) {
		                self.x = x
		                self.seam = seam
		            }

		            let x: (() -> X)?
		            let seam: Seam.SafeDIOverrides
		        }
		    }

		    static func mock(
		        apiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_x(safeDIBuilder: (() -> X)?) -> X {
		            if let safeDIBuilder { safeDIBuilder() } else { X.instantiate() }
		        }
		        let x = LazilyInstantiated<X> {
		            __safeDI_x(safeDIBuilder: safeDIOverrides.x)
		        }
		        func __safeDI_apiBuilder() -> Seam.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		            .init(api: { values in __safeDI_api(x: values.x) }, mid: { values in __safeDI_mid(x: values.x) }, mid2: { values in __safeDI_mid2(x: values.x) })
		        }
		        func __safeDI_api(x: X?) -> Live {
		            let y: X? = x // Declared as Live.y
		            let inner = Inner(y: y)
		            return Live(y: y, inner: inner)
		        }
		        func __safeDI_mid(x: X?) -> Seam.SafeDIMockScope_Api.Mid_Scope.__safeDI_Builder<any Api> {
		            .init(api2: { _ in __safeDI_api(x: x) })
		        }
		        func __safeDI_mid2(x: X?) -> Seam.SafeDIMockScope_Api.Mid2_Scope.__safeDI_Builder<any Api> {
		            .init(api3: { _ in __safeDI_api(x: x) })
		        }
		        func __safeDI_seam(safeDIOverrides: Seam.SafeDIOverrides) -> Seam {
		            _ = Seam.__safeDI_Seam_mock_E85DADD2FD1C243F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Seam.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), x: x.instance, safeDIOverrides: safeDIOverrides)
		        }
		        let seam: Seam = __safeDI_seam(safeDIOverrides: safeDIOverrides.seam)
		        return Root(x: x, seam: seam)
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesOverrideAndPassesItToCall_whenOnlyPublicMockCallReceivesValueOnlyIfAvailable() async throws {
		let modules = Self.modules(screen: """
		import Core
		import SafeDI

		@Instantiable(generateMock: true)
		public struct Screen: Instantiable {
		    public init(cache: Cache) {
		        self.cache = cache
		    }

		    @Instantiated let cache: Cache
		}
		""")
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cache: Cache.SafeDIOverrides = .init(),
		            filter: (any FilterProtocol)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache
		            )
		            self.filter = filter
		        }

		        var cache: Cache.SafeDIOverrides { __safeDI_storage.cache }
		        let filter: (any FilterProtocol)?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cache: Cache.SafeDIOverrides
		            ) {
		                self.cache = cache
		            }

		            let cache: Cache.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let filter: (any FilterProtocol)? = safeDIOverrides.filter
		        func __safeDI_cache(safeDIOverrides: Cache.SafeDIOverrides) -> Cache {
		            _ = Cache.__safeDI_Cache_mock_215B449271BCAB93.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Cache.__safeDI_mock(filter: filter, safeDIOverrides: safeDIOverrides)
		        }
		        let cache: Cache = __safeDI_cache(safeDIOverrides: safeDIOverrides.cache)
		        return Screen(cache: cache)
		    }
		}
		#endif
		"""])
		try await expectValuesAgreeWithInlineMocks(of: modules, output: output, probes: [
			DifferentialValueProbe("Screen.mock()"),
			Self.screenMockPassedFilter,
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilToCall_whenSiblingBuiltAfterCallProvidesValueCallReceivesOnlyIfAvailable() async throws {
		// `Filter` receives `cache`, so `Screen`’s mock builds `cache` first, and the call of `Cache`’s public mock is passed
		// `nil` for the `filter` its tree receives only if available, as production passes `nil` to a receive of a sibling
		// built later.
		let modules = Self.modules(
			screen: """
			import Core
			import SafeDI

			@Instantiable(generateMock: true)
			public struct Screen: Instantiable {
			    public init(cache: Cache, filter: Filter) {
			        self.cache = cache
			        self.filter = filter
			    }

			    @Instantiated let cache: Cache
			    @Instantiated let filter: Filter
			}
			""",
			filterType: "Filter?",
			coreAddition: """
			@Instantiable
			public final class Filter: Instantiable {
			    public init(cache: Cache) {
			        self.cache = cache
			    }

			    @Received let cache: Cache
			}
			""",
		)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cache: Cache.SafeDIOverrides = .init(),
		            filter: ((Cache) -> Filter)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache,
		                filter: filter
		            )
		        }

		        var cache: Cache.SafeDIOverrides { __safeDI_storage.cache }
		        var filter: ((Cache) -> Filter)? { __safeDI_storage.filter }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cache: Cache.SafeDIOverrides,
		                filter: ((Cache) -> Filter)?
		            ) {
		                self.cache = cache
		                self.filter = filter
		            }

		            let cache: Cache.SafeDIOverrides
		            let filter: ((Cache) -> Filter)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_cache(safeDIOverrides: Cache.SafeDIOverrides) -> Cache {
		            _ = Cache.__safeDI_Cache_mock_7257C1618F8CE2B3.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Cache.__safeDI_mock(filter: nil, safeDIOverrides: safeDIOverrides)
		        }
		        let cache: Cache = __safeDI_cache(safeDIOverrides: safeDIOverrides.cache)
		        let filter = if let safeDIBuilder = safeDIOverrides.filter { safeDIBuilder(cache) } else { Filter(cache: cache) }
		        return Screen(cache: cache, filter: filter)
		    }
		}
		#endif
		"""])
		try await expectValuesAgreeWithInlineMocks(of: modules, output: output, probes: [
			DifferentialValueProbe("Screen.mock()"),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilToRootLevelFunction_whenSiblingBuiltAfterCallProvidesValueFillReceivesOnlyIfAvailable() async throws {
		// `Feed`, whose public mock `Screen` calls, builds `Model` at its root and inside `Page`, which declares `token`, so the
		// fill of `Model`’s `api` takes `token` from the root level function on the route through `Feed`’s root. `Token` and
		// `Feed` each receive the other only if available, so `Screen`’s mock builds `feed` first and the fill reads `nil`,
		// as production passes `nil` to a receive of a sibling built later: the root level function is handed `nil` too,
		// not the `token` declared after the call.
		let modules = [
			ModuleFixture(name: "Core", packageName: "Core", swiftFileContentByFilePath: ["Core.swift": """
			import SafeDI

			public protocol Api: AnyObject {}

			@Instantiable(generateMock: .public)
			public final class Feed: Instantiable {
			    init(page: Page, model: Model) {
			        self.page = page
			        self.model = model
			    }

			    @Instantiated let page: Page
			    @Instantiated let model: Model
			}

			@Instantiable
			public final class Page: Instantiable {
			    init(token: Token, model: Model) {
			        self.token = token
			        self.model = model
			    }

			    @Instantiated let token: Token
			    @Instantiated let model: Model
			}

			@Instantiable
			public final class Model: Instantiable {
			    init(api: any Api) {
			        self.api = api
			    }

			    @Instantiated let api: any Api
			}

			@Instantiable
			public final class Token: Instantiable {
			    public init(feed: Feed?) {
			        self.feed = feed
			    }

			    @Received(onlyIfAvailable: true) let feed: Feed?
			}
			"""]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: ["Screen.swift": """
			import Core
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Api.self])
			public final class LiveApi: Instantiable, Api {
			    public init(token: Token?) {
			        self.token = token
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			}

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(token: Token, feed: Feed) {
			        self.token = token
			        self.feed = feed
			    }

			    @Instantiated let token: Token
			    @Instantiated let feed: Feed
			}
			"""], dependencies: ["Core"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            feed: Feed.SafeDIOverrides = .init(),
		            token: ((Feed?) -> Token)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                feed: feed,
		                token: token
		            )
		        }

		        var feed: Feed.SafeDIOverrides { __safeDI_storage.feed }
		        var token: ((Feed?) -> Token)? { __safeDI_storage.token }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                feed: Feed.SafeDIOverrides,
		                token: ((Feed?) -> Token)?
		            ) {
		                self.feed = feed
		                self.token = token
		            }

		            let feed: Feed.SafeDIOverrides
		            let token: ((Feed?) -> Token)?
		        }
		    }

		    static func mock(
		        apiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_apiBuilder() -> Feed.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		            .init(page: { values in __safeDI_page() }, model: { values in __safeDI_model(token: nil) })
		        }
		        func __safeDI_page() -> Feed.SafeDIMockScope_Api.Page_Scope.__safeDI_Builder<any Api> {
		            .init(model: { values in __safeDI_model(token: values.token) })
		        }
		        func __safeDI_model(token: Token?) -> Feed.SafeDIMockScope_Api.Model_Scope.__safeDI_Builder<any Api> {
		            .init(api: { _ in LiveApi(token: token) })
		        }
		        func __safeDI_feed(safeDIOverrides: Feed.SafeDIOverrides) -> Feed {
		            _ = Feed.__safeDI_Feed_mock_774316E7D473A6D8.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Feed.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), feed: nil, safeDIOverrides: safeDIOverrides)
		        }
		        let feed: Feed = __safeDI_feed(safeDIOverrides: safeDIOverrides.feed)
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder(feed) } else { Token(feed: feed) }
		        return Screen(token: token, feed: feed)
		    }
		}
		#endif
		"""])
		try await expectValuesAgreeWithInlineMocks(of: modules, output: output, probes: [
			DifferentialValueProbe("Screen.mock()"),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsCallUnderOverridesLabelInsideBuilderFunction_whenTypeBuiltInInstantiatorCallsPublicMockOfLabelMockReceivesOnlyIfAvailable() async throws {
		// `Screen` receives `cache` only if available, so its mock binds the override `cache`, and `Home`, built in
		// `homeBuilder`’s function, calls `Cache`’s public mock for its own `cache`, bound under the label inside that
		// function, where it hides the override.
		let modules = Self.modules(screen: """
		import Core
		import SafeDI

		@Instantiable(generateMock: true)
		public struct Screen: Instantiable {
		    public init(cache: Cache?, homeBuilder: Instantiator<Home>) {
		        self.cache = cache
		        self.homeBuilder = homeBuilder
		    }

		    @Received(onlyIfAvailable: true) let cache: Cache?
		    @Instantiated let homeBuilder: Instantiator<Home>
		}

		@Instantiable
		public struct Home: Instantiable {
		    public init(cache: Cache) {
		        self.cache = cache
		    }

		    @Instantiated let cache: Cache
		}
		""")
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            homeBuilder: Home.SafeDIMockConfiguration = .init(),
		            cache: Cache? = nil,
		            filter: (any FilterProtocol)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                homeBuilder: homeBuilder
		            )
		            self.cache = cache
		            self.filter = filter
		        }

		        var homeBuilder: Home.SafeDIMockConfiguration { __safeDI_storage.homeBuilder }
		        let cache: Cache?
		        let filter: (any FilterProtocol)?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                homeBuilder: Home.SafeDIMockConfiguration
		            ) {
		                self.homeBuilder = homeBuilder
		            }

		            let homeBuilder: Home.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let cache: Cache? = safeDIOverrides.cache
		        let filter: (any FilterProtocol)? = safeDIOverrides.filter
		        func __safeDI_cache(safeDIOverrides: Cache.SafeDIOverrides) -> Cache {
		            _ = Cache.__safeDI_Cache_mock_215B449271BCAB93.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Cache.__safeDI_mock(filter: filter, safeDIOverrides: safeDIOverrides)
		        }
		        func __safeDI_homeBuilder(safeDIOverrides: Home.SafeDIMockConfiguration) -> Home {
		            let cache: Cache = __safeDI_cache(safeDIOverrides: safeDIOverrides.cache)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(cache) } else { Home(cache: cache) }
		        }
		        let homeBuilder = Instantiator<Home> {
		            __safeDI_homeBuilder(safeDIOverrides: safeDIOverrides.homeBuilder)
		        }
		        return Screen(cache: cache, homeBuilder: homeBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Home {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            cache: Cache.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Cache) -> Home)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var cache: Cache.SafeDIOverrides { __safeDI_storage.cache }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Cache) -> Home)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cache: Cache.SafeDIOverrides,
		                safeDIBuilder: ((Cache) -> Home)?
		            ) {
		                self.cache = cache
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let cache: Cache.SafeDIOverrides
		            let safeDIBuilder: ((Cache) -> Home)?
		        }
		    }
		}
		#endif

		"""])
		try await expectValuesAgreeWithInlineMocks(of: modules, output: output, probes: [
			DifferentialValueProbe("Screen.mock()"),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesOverrideAndPassesItToCall_whenListedCallersPublicMockCallReceivesValueOnlyIfAvailable() async throws {
		let modules = Self.modules(screen: """
		import Core
		import SafeDI

		@Instantiable
		public struct Screen: Instantiable {
		    public init(cache: Cache) {
		        self.cache = cache
		    }

		    @Instantiated let cache: Cache
		}
		""", appFiles: ["SafeDIConfiguration.swift": "import SafeDI\n\n#SafeDIConfiguration(additionalMocksToGenerate: [\"Screen\"])\n"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cache: Cache.SafeDIOverrides = .init(),
		            filter: (any FilterProtocol)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache
		            )
		            self.filter = filter
		        }

		        var cache: Cache.SafeDIOverrides { __safeDI_storage.cache }
		        let filter: (any FilterProtocol)?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cache: Cache.SafeDIOverrides
		            ) {
		                self.cache = cache
		            }

		            let cache: Cache.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let filter: (any FilterProtocol)? = safeDIOverrides.filter
		        func __safeDI_cache(safeDIOverrides: Cache.SafeDIOverrides) -> Cache {
		            _ = Cache.__safeDI_Cache_mock_215B449271BCAB93.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Cache.__safeDI_mock(filter: filter, safeDIOverrides: safeDIOverrides)
		        }
		        let cache: Cache = __safeDI_cache(safeDIOverrides: safeDIOverrides.cache)
		        return Screen(cache: cache)
		    }
		}
		#endif
		"""])
		try await expectValuesAgreeWithInlineMocks(of: modules, output: output, probes: [
			DifferentialValueProbe("Screen.mock()"),
			Self.screenMockPassedFilter,
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesOverrideToCallInsideInstantiator_whenInstantiatorBuildsPublicMockReceivingValueOnlyIfAvailable() async throws {
		let modules = Self.modules(screen: """
		import Core
		import SafeDI

		@Instantiable(generateMock: true)
		public struct Screen: Instantiable {
		    public init(cacheBuilder: Instantiator<Cache>) {
		        self.cacheBuilder = cacheBuilder
		    }

		    @Instantiated public let cacheBuilder: Instantiator<Cache>
		}
		""")
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cacheBuilder: Cache.SafeDIOverrides = .init(),
		            filter: (any FilterProtocol)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cacheBuilder: cacheBuilder
		            )
		            self.filter = filter
		        }

		        var cacheBuilder: Cache.SafeDIOverrides { __safeDI_storage.cacheBuilder }
		        let filter: (any FilterProtocol)?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cacheBuilder: Cache.SafeDIOverrides
		            ) {
		                self.cacheBuilder = cacheBuilder
		            }

		            let cacheBuilder: Cache.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let filter: (any FilterProtocol)? = safeDIOverrides.filter
		        func __safeDI_cacheBuilder(safeDIOverrides: Cache.SafeDIOverrides) -> Cache {
		            _ = Cache.__safeDI_Cache_mock_215B449271BCAB93.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Cache.__safeDI_mock(filter: filter, safeDIOverrides: safeDIOverrides)
		        }
		        let cacheBuilder = Instantiator<Cache> {
		            __safeDI_cacheBuilder(safeDIOverrides: safeDIOverrides.cacheBuilder)
		        }
		        return Screen(cacheBuilder: cacheBuilder)
		    }
		}
		#endif
		"""])
		try await expectValuesAgreeWithInlineMocks(of: modules, output: output, probes: [
			DifferentialValueProbe(name: "Screen.mock()’s cache", expression: "Screen.mock().cacheBuilder.instantiate()", knownRightExpression: "Screen.mock().cacheBuilder.instantiate()"),
			DifferentialValueProbe(
				name: "Screen.mock() passed a filter, its cache",
				expression: "Screen.mock(safeDIOverrides: .init(filter: ProbeFilter())).cacheBuilder.instantiate()",
				knownRightExpression: "Screen.mock(safeDIOverrides: .init(filter: ProbeFilter())).cacheBuilder.instantiate()",
			),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesOneOverrideToEveryCall_whenTwoPublicMocksReceiveValueOnlyIfAvailable() async throws {
		let modules = Self.modules(screen: """
		import Core
		import SafeDI

		@Instantiable(generateMock: true)
		public struct Screen: Instantiable {
		    public init(cache: Cache, vault: Vault) {
		        self.cache = cache
		        self.vault = vault
		    }

		    @Instantiated let cache: Cache
		    @Instantiated let vault: Vault
		}
		""", coreAddition: """
		@Instantiable(generateMock: .public)
		public struct Vault: Instantiable {
		    package init(tokenCache: TokenCache) {
		        self.tokenCache = tokenCache
		    }

		    @Instantiated let tokenCache: TokenCache
		}
		""")
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cache: Cache.SafeDIOverrides = .init(),
		            vault: Vault.SafeDIOverrides = .init(),
		            filter: (any FilterProtocol)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache,
		                vault: vault
		            )
		            self.filter = filter
		        }

		        var cache: Cache.SafeDIOverrides { __safeDI_storage.cache }
		        var vault: Vault.SafeDIOverrides { __safeDI_storage.vault }
		        let filter: (any FilterProtocol)?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cache: Cache.SafeDIOverrides,
		                vault: Vault.SafeDIOverrides
		            ) {
		                self.cache = cache
		                self.vault = vault
		            }

		            let cache: Cache.SafeDIOverrides
		            let vault: Vault.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let filter: (any FilterProtocol)? = safeDIOverrides.filter
		        func __safeDI_cache(safeDIOverrides: Cache.SafeDIOverrides) -> Cache {
		            _ = Cache.__safeDI_Cache_mock_215B449271BCAB93.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Cache.__safeDI_mock(filter: filter, safeDIOverrides: safeDIOverrides)
		        }
		        let cache: Cache = __safeDI_cache(safeDIOverrides: safeDIOverrides.cache)
		        func __safeDI_vault(safeDIOverrides: Vault.SafeDIOverrides) -> Vault {
		            _ = Vault.__safeDI_Vault_mock_215B449271BCAB93.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Vault.__safeDI_mock(filter: filter, safeDIOverrides: safeDIOverrides)
		        }
		        let vault: Vault = __safeDI_vault(safeDIOverrides: safeDIOverrides.vault)
		        return Screen(cache: cache, vault: vault)
		    }
		}
		#endif
		"""])
		try await expectValuesAgreeWithInlineMocks(of: modules, output: output, probes: [
			DifferentialValueProbe("Screen.mock()"),
			Self.screenMockPassedFilter,
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesInstanceOverrideAndPassesItsWrapperToCall_whenOnlyPublicMockCallReceivesLazilyInstantiatedValueOnlyIfAvailable() async throws {
		let modules = Self.modules(screen: """
		import Core
		import SafeDI

		@Instantiable(generateMock: true)
		public struct Screen: Instantiable {
		    public init(cache: Cache) {
		        self.cache = cache
		    }

		    @Instantiated let cache: Cache
		}
		""", filterType: "LazilyInstantiated<any FilterProtocol>?")
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cache: Cache.SafeDIOverrides = .init(),
		            filter: (any FilterProtocol)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache
		            )
		            self.filter = filter
		        }

		        var cache: Cache.SafeDIOverrides { __safeDI_storage.cache }
		        let filter: (any FilterProtocol)?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cache: Cache.SafeDIOverrides
		            ) {
		                self.cache = cache
		            }

		            let cache: Cache.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let filter: (any FilterProtocol)? = safeDIOverrides.filter
		        let filter_lazilyInstantiated = filter.map { instance in LazilyInstantiated<any FilterProtocol> { instance } }
		        func __safeDI_cache(safeDIOverrides: Cache.SafeDIOverrides) -> Cache {
		            _ = Cache.__safeDI_Cache_mock_8045DFD2FB3769D2.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Cache.__safeDI_mock(filter: filter_lazilyInstantiated, safeDIOverrides: safeDIOverrides)
		        }
		        let cache: Cache = __safeDI_cache(safeDIOverrides: safeDIOverrides.cache)
		        return Screen(cache: cache)
		    }
		}
		#endif
		"""])
		try await expectValuesAgreeWithInlineMocks(of: modules, output: output, probes: [
			DifferentialValueProbe("Screen.mock()"),
			Self.screenMockPassedFilter,
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenOnlyPublicMockCallReceivesLazilyInstantiatedValueOnlyIfAvailable() async throws {
		// `Screen`’s mock wraps the `filter` override it takes in a `LazilyInstantiated`, bound under a name apart, and passes
		// that wrapper to `Cache`’s public mock: the call’s record reads it by that name, as the walk passes it.
		let modules = Self.modules(screen: """
		import Core
		import SafeDI

		@Instantiable(generateMock: true)
		public struct Screen: Instantiable {
		    public init(cache: Cache) {
		        self.cache = cache
		    }

		    @Instantiated let cache: Cache
		}
		""", filterType: "LazilyInstantiated<any FilterProtocol>?")
		let walkOutput = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.isMockRoot && report.root == "Screen" {
			reports.append(report)
		}

		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.modules["App"]?.generatedFiles == walkOutput.modules["App"]?.generatedFiles)
		try await expectValuesAgreeWithInlineMocks(of: modules, output: output, probes: [
			DifferentialValueProbe("Screen.mock()"),
			Self.screenMockPassedFilter,
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesOverrideCalledMockBuildsWhenPassedNil_whenCallerCannotConstructValueCalledMockRequires() async throws {
		// `Session` is `public` with a `package` initializer, so `App` names it but cannot build it: `Cache`’s mock builds it
		// when passed `nil`, since `SessionReader` requires it, and `Screen`’s mock takes an override that defaults to `nil`.
		let modules = Self.modules(screen: """
		import Core
		import SafeDI

		@Instantiable(generateMock: true)
		public struct Screen: Instantiable {
		    public init(cache: Cache) {
		        self.cache = cache
		    }

		    @Instantiated let cache: Cache
		}
		""", coreAddition: """
		@Instantiable
		public final class Session: Instantiable {
		    package init() {}
		}

		@Instantiable
		package struct SessionReader: Instantiable {
		    package init(session: Session) {
		        self.session = session
		    }

		    @Received let session: Session
		}
		""", cacheInstantiatesSessionReader: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cache: Cache.SafeDIOverrides = .init(),
		            filter: (any FilterProtocol)? = nil,
		            session: Session? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache
		            )
		            self.filter = filter
		            self.session = session
		        }

		        var cache: Cache.SafeDIOverrides { __safeDI_storage.cache }
		        let filter: (any FilterProtocol)?
		        let session: Session?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cache: Cache.SafeDIOverrides
		            ) {
		                self.cache = cache
		            }

		            let cache: Cache.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let filter: (any FilterProtocol)? = safeDIOverrides.filter
		        let session: Session? = safeDIOverrides.session
		        func __safeDI_cache(safeDIOverrides: Cache.SafeDIOverrides) -> Cache {
		            _ = Cache.__safeDI_Cache_mock_9029937F38DBD702.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Cache.__safeDI_mock(filter: filter, session: session, safeDIOverrides: safeDIOverrides)
		        }
		        let cache: Cache = __safeDI_cache(safeDIOverrides: safeDIOverrides.cache)
		        return Screen(cache: cache)
		    }
		}
		#endif
		"""])
		try await expectValuesAgreeWithInlineMocks(of: modules, output: output, probes: [
			DifferentialValueProbe("Screen.mock()"),
			Self.screenMockPassedFilter,
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesOverrideApartAndKeepsParameterLabel_whenTreeRequiresLabelInAnotherFormNothingBuilds() async throws {
		// `Reader` requires `filter: Marker`, which nothing builds, so `mock()` takes it as a parameter, which keeps its label:
		// the override for the `filter` only `Cache`’s call receives is named apart from it. The same types built inline name
		// the parameter apart from their own override instead.
		let modules = Self.modules(screen: """
		import Core
		import SafeDI

		@Instantiable(generateMock: true)
		public struct Screen: Instantiable {
		    public init(cache: Cache, reader: Reader) {
		        self.cache = cache
		        self.reader = reader
		    }

		    @Instantiated let cache: Cache
		    @Instantiated let reader: Reader
		}

		public final class Marker {
		    public init() {}
		}

		@Instantiable
		public struct Reader: Instantiable {
		    public init(filter: Marker) {
		        self.filter = filter
		    }

		    @Received let filter: Marker
		}
		""")
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cache: Cache.SafeDIOverrides = .init(),
		            reader: ((Marker) -> Reader)? = nil,
		            filter_FilterProtocol: (any FilterProtocol)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache,
		                reader: reader
		            )
		            self.filter_FilterProtocol = filter_FilterProtocol
		        }

		        var cache: Cache.SafeDIOverrides { __safeDI_storage.cache }
		        var reader: ((Marker) -> Reader)? { __safeDI_storage.reader }
		        let filter_FilterProtocol: (any FilterProtocol)?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cache: Cache.SafeDIOverrides,
		                reader: ((Marker) -> Reader)?
		            ) {
		                self.cache = cache
		                self.reader = reader
		            }

		            let cache: Cache.SafeDIOverrides
		            let reader: ((Marker) -> Reader)?
		        }
		    }

		    static func mock(
		        filter: Marker,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let filter_FilterProtocol: (any FilterProtocol)? = safeDIOverrides.filter_FilterProtocol
		        func __safeDI_cache(safeDIOverrides: Cache.SafeDIOverrides) -> Cache {
		            _ = Cache.__safeDI_Cache_mock_215B449271BCAB93.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Cache.__safeDI_mock(filter: filter_FilterProtocol, safeDIOverrides: safeDIOverrides)
		        }
		        let cache: Cache = __safeDI_cache(safeDIOverrides: safeDIOverrides.cache)
		        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(filter) } else { Reader(filter: filter) }
		        return Screen(cache: cache, reader: reader)
		    }
		}
		#endif
		"""])
		try await expectValuesAgreeWithInlineMocks(of: modules, output: output, probes: [
			DifferentialValueProbe(
				name: "Screen.mock() passed a marker and a filter",
				expression: "Screen.mock(filter: Marker(), safeDIOverrides: .init(filter_FilterProtocol: ProbeFilter()))",
				knownRightExpression: "Screen.mock(filter_Marker: Marker(), safeDIOverrides: .init(filter: ProbeFilter()))",
			),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsOwnOverrideLabelAndNamesNewOverrideApart_whenTreeReceivesLabelOnlyIfAvailableAsAnotherType() async throws {
		// `Reader` receives `filter: Marker?` only if available, which nothing provides, so `mock()` takes an override for it,
		// as it did before it took one for what `Cache`’s call receives: that override keeps its label, and the override for
		// the `filter` only `Cache`’s call receives is named apart from it. The same types built inline name both apart.
		let modules = Self.modules(screen: """
		import Core
		import SafeDI

		@Instantiable(generateMock: true)
		public struct Screen: Instantiable {
		    public init(cache: Cache, reader: Reader) {
		        self.cache = cache
		        self.reader = reader
		    }

		    @Instantiated let cache: Cache
		    @Instantiated let reader: Reader
		}

		public final class Marker {
		    public init() {}
		}

		@Instantiable
		public struct Reader: Instantiable {
		    public init(filter: Marker?) {
		        self.filter = filter
		    }

		    @Received(onlyIfAvailable: true) let filter: Marker?
		}
		""")
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cache: Cache.SafeDIOverrides = .init(),
		            reader: ((Marker?) -> Reader)? = nil,
		            filter_FilterProtocol: (any FilterProtocol)? = nil,
		            filter: Marker? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache,
		                reader: reader
		            )
		            self.filter_FilterProtocol = filter_FilterProtocol
		            self.filter = filter
		        }

		        var cache: Cache.SafeDIOverrides { __safeDI_storage.cache }
		        var reader: ((Marker?) -> Reader)? { __safeDI_storage.reader }
		        let filter_FilterProtocol: (any FilterProtocol)?
		        let filter: Marker?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cache: Cache.SafeDIOverrides,
		                reader: ((Marker?) -> Reader)?
		            ) {
		                self.cache = cache
		                self.reader = reader
		            }

		            let cache: Cache.SafeDIOverrides
		            let reader: ((Marker?) -> Reader)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let filter_FilterProtocol: (any FilterProtocol)? = safeDIOverrides.filter_FilterProtocol
		        let filter: Marker? = safeDIOverrides.filter
		        func __safeDI_cache(safeDIOverrides: Cache.SafeDIOverrides) -> Cache {
		            _ = Cache.__safeDI_Cache_mock_215B449271BCAB93.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Cache.__safeDI_mock(filter: filter_FilterProtocol, safeDIOverrides: safeDIOverrides)
		        }
		        let cache: Cache = __safeDI_cache(safeDIOverrides: safeDIOverrides.cache)
		        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(filter) } else { Reader(filter: filter) }
		        return Screen(cache: cache, reader: reader)
		    }
		}
		#endif
		"""])
		try await expectValuesAgreeWithInlineMocks(of: modules, output: output, probes: [
			DifferentialValueProbe(
				name: "Screen.mock() passed a marker",
				expression: "Screen.mock(safeDIOverrides: .init(filter: Marker()))",
				knownRightExpression: "Screen.mock(safeDIOverrides: .init(filter_Marker: Marker()))",
			),
			DifferentialValueProbe(
				name: "Screen.mock() passed a filter and a marker",
				expression: "Screen.mock(safeDIOverrides: .init(filter_FilterProtocol: ProbeFilter(), filter: Marker()))",
				knownRightExpression: "Screen.mock(safeDIOverrides: .init(filter_FilterProtocol: ProbeFilter(), filter_Marker: Marker()))",
			),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesNoOverrideAndPassesCallNil_whenCallInSendableFunctionReceivesValueOnlyIfAvailable() async throws {
		// `Wrapper` is built inside the `@Sendable` builder function of a `SendableInstantiator`, where an override the mock
		// bound above it would be captured, and `any FilterProtocol` is not `Sendable`: the mock takes no override, and the
		// call passes `nil`, so the mock compiles. The same types built inline take an override that does not compile here.
		let modules = Self.modules(screen: """
		import Core
		import SafeDI

		@Instantiable
		public struct Wrapper: Instantiable {
		    public init(cache: Cache) {
		        self.cache = cache
		    }

		    @Instantiated let cache: Cache
		}

		@Instantiable(generateMock: true)
		public struct Screen: Instantiable {
		    public init(wrapperBuilder: SendableInstantiator<Wrapper>) {
		        self.wrapperBuilder = wrapperBuilder
		    }

		    @Instantiated let wrapperBuilder: SendableInstantiator<Wrapper>
		}
		""")
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            wrapperBuilder: Wrapper.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                wrapperBuilder: wrapperBuilder
		            )
		        }

		        var wrapperBuilder: Wrapper.SafeDIMockConfiguration { __safeDI_storage.wrapperBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                wrapperBuilder: Wrapper.SafeDIMockConfiguration
		            ) {
		                self.wrapperBuilder = wrapperBuilder
		            }

		            let wrapperBuilder: Wrapper.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        @Sendable nonisolated func __safeDI_cache(safeDIOverrides: Cache.SafeDIOverrides) -> Cache {
		            _ = Cache.__safeDI_Cache_mock_215B449271BCAB93.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Cache.__safeDI_mock(filter: nil, safeDIOverrides: safeDIOverrides)
		        }
		        @Sendable nonisolated func __safeDI_wrapperBuilder(safeDIOverrides: Wrapper.SafeDIMockConfiguration) -> Wrapper {
		            let cache: Cache = __safeDI_cache(safeDIOverrides: safeDIOverrides.cache?() ?? .init())
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(cache) } else { Wrapper(cache: cache) }
		        }
		        let __safeDI_wrapperBuilder__overrides = safeDIOverrides.wrapperBuilder
		        let wrapperBuilder = SendableInstantiator<Wrapper> {
		            __safeDI_wrapperBuilder(safeDIOverrides: __safeDI_wrapperBuilder__overrides)
		        }
		        return Screen(wrapperBuilder: wrapperBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Wrapper {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            cache: (@Sendable () -> Cache.SafeDIOverrides)? = nil,
		            _ safeDIBuilder: (@Sendable (Cache) -> Wrapper)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var cache: (@Sendable () -> Cache.SafeDIOverrides)? { __safeDI_storage.cache }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Cache) -> Wrapper)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                cache: (@Sendable () -> Cache.SafeDIOverrides)?,
		                safeDIBuilder: (@Sendable (Cache) -> Wrapper)?
		            ) {
		                self.cache = cache
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let cache: (@Sendable () -> Cache.SafeDIOverrides)?
		            let safeDIBuilder: (@Sendable (Cache) -> Wrapper)?
		        }
		    }
		}
		#endif
		""" + "\n"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesNoOverrideAndPassesEveryCallNil_whenAnotherCallOutsideSendableFunctionReceivesValueToo() async throws {
		// `Screen`’s own call of `Cache`’s mock reads `filter` outside every `@Sendable` function, but `Wrapper`’s reads it inside
		// one: the mock takes no override for it, and both calls pass `nil`.
		let modules = Self.modules(screen: """
		import Core
		import SafeDI

		@Instantiable
		public struct Wrapper: Instantiable {
		    public init(cache: Cache) {
		        self.cache = cache
		    }

		    @Instantiated let cache: Cache
		}

		@Instantiable(generateMock: true)
		public struct Screen: Instantiable {
		    public init(cache: Cache, wrapperBuilder: SendableInstantiator<Wrapper>) {
		        self.cache = cache
		        self.wrapperBuilder = wrapperBuilder
		    }

		    @Instantiated let cache: Cache
		    @Instantiated let wrapperBuilder: SendableInstantiator<Wrapper>
		}
		""")
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cache: Cache.SafeDIOverrides = .init(),
		            wrapperBuilder: Wrapper.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache,
		                wrapperBuilder: wrapperBuilder
		            )
		        }

		        var cache: Cache.SafeDIOverrides { __safeDI_storage.cache }
		        var wrapperBuilder: Wrapper.SafeDIMockConfiguration { __safeDI_storage.wrapperBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cache: Cache.SafeDIOverrides,
		                wrapperBuilder: Wrapper.SafeDIMockConfiguration
		            ) {
		                self.cache = cache
		                self.wrapperBuilder = wrapperBuilder
		            }

		            let cache: Cache.SafeDIOverrides
		            let wrapperBuilder: Wrapper.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_cache(safeDIOverrides: Cache.SafeDIOverrides) -> Cache {
		            _ = Cache.__safeDI_Cache_mock_215B449271BCAB93.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Cache.__safeDI_mock(filter: nil, safeDIOverrides: safeDIOverrides)
		        }
		        let cache: Cache = __safeDI_cache(safeDIOverrides: safeDIOverrides.cache)
		        @Sendable nonisolated func __safeDI_cache_(safeDIOverrides: Cache.SafeDIOverrides) -> Cache {
		            _ = Cache.__safeDI_Cache_mock_215B449271BCAB93.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Cache.__safeDI_mock(filter: nil, safeDIOverrides: safeDIOverrides)
		        }
		        @Sendable nonisolated func __safeDI_wrapperBuilder(safeDIOverrides: Wrapper.SafeDIMockConfiguration) -> Wrapper {
		            let cache: Cache = __safeDI_cache_(safeDIOverrides: safeDIOverrides.cache?() ?? .init())
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(cache) } else { Wrapper(cache: cache) }
		        }
		        let __safeDI_wrapperBuilder__overrides = safeDIOverrides.wrapperBuilder
		        let wrapperBuilder = SendableInstantiator<Wrapper> {
		            __safeDI_wrapperBuilder(safeDIOverrides: __safeDI_wrapperBuilder__overrides)
		        }
		        return Screen(cache: cache, wrapperBuilder: wrapperBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Wrapper {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            cache: (@Sendable () -> Cache.SafeDIOverrides)? = nil,
		            _ safeDIBuilder: (@Sendable (Cache) -> Wrapper)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var cache: (@Sendable () -> Cache.SafeDIOverrides)? { __safeDI_storage.cache }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Cache) -> Wrapper)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                cache: (@Sendable () -> Cache.SafeDIOverrides)?,
		                safeDIBuilder: (@Sendable (Cache) -> Wrapper)?
		            ) {
		                self.cache = cache
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let cache: (@Sendable () -> Cache.SafeDIOverrides)?
		            let safeDIBuilder: (@Sendable (Cache) -> Wrapper)?
		        }
		    }
		}
		#endif
		""" + "\n"])
	}

	/// Before, the calling mock took its own `filter: (() -> Filter)?` override for the instance its tree requires and
	/// passed the call `nil`; now it promotes the wrapper, as the inline mock does, so the override is
	/// `(@Sendable () -> Filter)?` and the call is handed the wrapper whose instance the tree reads.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesNoOverrideAndPassesCallNil_whenCallInFillOfCallInSendableFunctionReceivesValueOnlyIfAvailable() async throws {
		// `Lamp` is built inside the `@Sendable` builder function of a `SendableInstantiator`, and so is the fill of its place
		// `shade`, whose `Shade` calls `Base`’s mock: the function could not capture an override of `bulb`, so the mock takes none,
		// as 2.4.6 writes it.
		let modules = [
			ModuleFixture(name: "Feature", packageName: "shop", swiftFileContent: [
				"""
				public protocol Shading: Sendable {}

				public final class Bulb {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public final class Lamp: Instantiable, @unchecked Sendable {
				    init(shade: any Shading) {
				        self.shade = shade
				    }

				    @Instantiated public let shade: any Shading
				}

				@Instantiable(generateMock: .public)
				public final class Base: Instantiable, @unchecked Sendable {
				    init(bulb: Bulb?) {
				        self.bulb = bulb
				    }

				    @Received(onlyIfAvailable: true) public let bulb: Bulb?
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Shading.self])
				public final class Shade: Instantiable, Shading {
				    public init(mount: Base) {
				        self.mount = mount
				    }

				    @Instantiated public let mount: Base
				}

				@Instantiable(generateMock: true)
				public final class House: Instantiable, Sendable {
				    public init(lampBuilder: SendableInstantiator<Lamp>) {
				        self.lampBuilder = lampBuilder
				    }

				    @Instantiated public let lampBuilder: SendableInstantiator<Lamp>
				}
				""",
			], dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let appOutput = try #require(output.modules["App"])
		#expect(appOutput.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		#if DEBUG
		extension House {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            lampBuilder: (@Sendable (@escaping () -> any Shading) -> Lamp)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                lampBuilder: lampBuilder
		            )
		        }

		        var lampBuilder: (@Sendable (@escaping () -> any Shading) -> Lamp)? { __safeDI_storage.lampBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                lampBuilder: (@Sendable (@escaping () -> any Shading) -> Lamp)?
		            ) {
		                self.lampBuilder = lampBuilder
		            }

		            let lampBuilder: (@Sendable (@escaping () -> any Shading) -> Lamp)?
		        }
		    }

		    static func mock(
		        shadingSendableBuilder: (@Sendable () -> any Shading)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> House {
		        @Sendable nonisolated func __safeDI_shadingBuilder() -> Lamp.SafeDIMockScope_Shading.__safeDI_Builder<any Shading> {
		            .init(shade: { _ in __safeDI_shade() })
		        }
		        @Sendable nonisolated func __safeDI_shade() -> Shade {
		            let mount: Base = __safeDI_mount()
		            return Shade(mount: mount)
		        }
		        @Sendable nonisolated func __safeDI_mount() -> Base {
		            _ = Base.__safeDI_Base_mock_5AD2B13C678E0E64.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Base.__safeDI_mock(bulb: nil)
		        }
		        @Sendable nonisolated func __safeDI_lampBuilder(safeDIBuilder: ((@escaping () -> any Shading) -> Lamp)?) -> Lamp {
		            _ = Lamp.__safeDI_Lamp_mock_1872283860623464.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder({ if let shadingSendableBuilder { shadingSendableBuilder() } else { __safeDI_shade() } }) } else { Lamp.__safeDI_mock(shadingBuilder: shadingSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_shadingBuilder()) }
		        }
		        let __safeDI_lampBuilder__overrides = safeDIOverrides.lampBuilder
		        let lampBuilder = SendableInstantiator<Lamp> {
		            __safeDI_lampBuilder(safeDIBuilder: __safeDI_lampBuilder__overrides)
		        }
		        return House(lampBuilder: lampBuilder)
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesNoOverrideAndPassesEveryCallNil_whenCallInFillInsideSendableFunctionAndCallOutsideItReceiveValueOnlyIfAvailable() async throws {
		// `House`’s own call of `Base`’s mock reads `bulb` outside every `@Sendable` function, but the fill of `Lamp`’s place reads it
		// inside one: the mock takes no override of it, and passes both calls `nil`, as 2.4.6 writes them.
		let modules = [
			ModuleFixture(name: "Feature", packageName: "shop", swiftFileContent: [
				"""
				public protocol Shading: Sendable {}

				public final class Bulb {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public final class Lamp: Instantiable, @unchecked Sendable {
				    init(shade: any Shading) {
				        self.shade = shade
				    }

				    @Instantiated public let shade: any Shading
				}

				@Instantiable(generateMock: .public)
				public final class Base: Instantiable, @unchecked Sendable {
				    init(bulb: Bulb?) {
				        self.bulb = bulb
				    }

				    @Received(onlyIfAvailable: true) public let bulb: Bulb?
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Shading.self])
				public final class Shade: Instantiable, Shading {
				    public init(mount: Base) {
				        self.mount = mount
				    }

				    @Instantiated public let mount: Base
				}

				@Instantiable(generateMock: true)
				public final class House: Instantiable, Sendable {
				    public init(lampBuilder: SendableInstantiator<Lamp>, base: Base) {
				        self.lampBuilder = lampBuilder
				        self.base = base
				    }

				    @Instantiated public let lampBuilder: SendableInstantiator<Lamp>
				    @Instantiated public let base: Base
				}
				""",
			], dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let appOutput = try #require(output.modules["App"])
		#expect(appOutput.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		#if DEBUG
		extension House {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            lampBuilder: (@Sendable (@escaping () -> any Shading) -> Lamp)? = nil,
		            base: ((Bulb?) -> Base)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                lampBuilder: lampBuilder,
		                base: base
		            )
		        }

		        var lampBuilder: (@Sendable (@escaping () -> any Shading) -> Lamp)? { __safeDI_storage.lampBuilder }
		        var base: ((Bulb?) -> Base)? { __safeDI_storage.base }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                lampBuilder: (@Sendable (@escaping () -> any Shading) -> Lamp)?,
		                base: ((Bulb?) -> Base)?
		            ) {
		                self.lampBuilder = lampBuilder
		                self.base = base
		            }

		            let lampBuilder: (@Sendable (@escaping () -> any Shading) -> Lamp)?
		            let base: ((Bulb?) -> Base)?
		        }
		    }

		    static func mock(
		        shadingSendableBuilder: (@Sendable () -> any Shading)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> House {
		        @Sendable nonisolated func __safeDI_shadingBuilder() -> Lamp.SafeDIMockScope_Shading.__safeDI_Builder<any Shading> {
		            .init(shade: { _ in __safeDI_shade() })
		        }
		        @Sendable nonisolated func __safeDI_shade() -> Shade {
		            let mount: Base = __safeDI_mount()
		            return Shade(mount: mount)
		        }
		        @Sendable nonisolated func __safeDI_mount() -> Base {
		            _ = Base.__safeDI_Base_mock_5AD2B13C678E0E64.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Base.__safeDI_mock(bulb: nil)
		        }
		        @Sendable nonisolated func __safeDI_lampBuilder(safeDIBuilder: ((@escaping () -> any Shading) -> Lamp)?) -> Lamp {
		            _ = Lamp.__safeDI_Lamp_mock_1872283860623464.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder({ if let shadingSendableBuilder { shadingSendableBuilder() } else { __safeDI_shade() } }) } else { Lamp.__safeDI_mock(shadingBuilder: shadingSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_shadingBuilder()) }
		        }
		        let __safeDI_lampBuilder__overrides = safeDIOverrides.lampBuilder
		        let lampBuilder = SendableInstantiator<Lamp> {
		            __safeDI_lampBuilder(safeDIBuilder: __safeDI_lampBuilder__overrides)
		        }
		        func __safeDI_base(safeDIBuilder: ((Bulb?) -> Base)?) -> Base {
		            _ = Base.__safeDI_Base_mock_5AD2B13C678E0E64.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder(nil) } else { Base.__safeDI_mock(bulb: nil) }
		        }
		        let base: Base = __safeDI_base(safeDIBuilder: safeDIOverrides.base)
		        return House(lampBuilder: lampBuilder, base: base)
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesNoOverrideAndPassesEveryCallNil_whenCalledMockAndCallInItsFillReceiveValueOnlyIfAvailableInSendableFunction() async throws {
		// `Lamp`’s mock receives `bulb` only if available itself, as `Base`’s does in the fill of `Lamp`’s place: `House`’s mock passes
		// both `nil` inside the `@Sendable` builder function, as 2.4.6 writes them.
		let modules = [
			ModuleFixture(name: "Feature", packageName: "shop", swiftFileContent: [
				"""
				public protocol Shading: Sendable {}

				public final class Bulb: Sendable {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public final class Lamp: Instantiable, @unchecked Sendable {
				    init(bulb: Bulb?, shade: any Shading) {
				        self.bulb = bulb
				        self.shade = shade
				    }

				    @Received(onlyIfAvailable: true) public let bulb: Bulb?
				    @Instantiated public let shade: any Shading
				}

				@Instantiable(generateMock: .public)
				public final class Base: Instantiable, @unchecked Sendable {
				    init(bulb: Bulb?) {
				        self.bulb = bulb
				    }

				    @Received(onlyIfAvailable: true) public let bulb: Bulb?
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Shading.self])
				public final class Shade: Instantiable, Shading {
				    public init(mount: Base) {
				        self.mount = mount
				    }

				    @Instantiated public let mount: Base
				}

				@Instantiable(generateMock: true)
				public final class House: Instantiable, Sendable {
				    public init(lampBuilder: SendableInstantiator<Lamp>) {
				        self.lampBuilder = lampBuilder
				    }

				    @Instantiated public let lampBuilder: SendableInstantiator<Lamp>
				}
				""",
			], dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let appOutput = try #require(output.modules["App"])
		#expect(appOutput.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		#if DEBUG
		extension House {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            lampBuilder: (@Sendable (@escaping () -> any Shading, Bulb?) -> Lamp)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                lampBuilder: lampBuilder
		            )
		        }

		        var lampBuilder: (@Sendable (@escaping () -> any Shading, Bulb?) -> Lamp)? { __safeDI_storage.lampBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                lampBuilder: (@Sendable (@escaping () -> any Shading, Bulb?) -> Lamp)?
		            ) {
		                self.lampBuilder = lampBuilder
		            }

		            let lampBuilder: (@Sendable (@escaping () -> any Shading, Bulb?) -> Lamp)?
		        }
		    }

		    static func mock(
		        shadingSendableBuilder: (@Sendable () -> any Shading)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> House {
		        @Sendable nonisolated func __safeDI_shadingBuilder() -> Lamp.SafeDIMockScope_Shading.__safeDI_Builder<any Shading> {
		            .init(shade: { values in __safeDI_shade(bulb: values.bulb) })
		        }
		        @Sendable nonisolated func __safeDI_shade(bulb: Bulb?) -> Shade {
		            let mount: Base = __safeDI_mount(bulb: bulb)
		            return Shade(mount: mount)
		        }
		        @Sendable nonisolated func __safeDI_mount(bulb: Bulb?) -> Base {
		            _ = Base.__safeDI_Base_mock_5AD2B13C678E0E64.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Base.__safeDI_mock(bulb: bulb)
		        }
		        @Sendable nonisolated func __safeDI_lampBuilder(safeDIBuilder: ((@escaping () -> any Shading, Bulb?) -> Lamp)?) -> Lamp {
		            _ = Lamp.__safeDI_Lamp_mock_9A61BE697128B4C1.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder({ if let shadingSendableBuilder { shadingSendableBuilder() } else { __safeDI_shade(bulb: nil) } }, nil) } else { Lamp.__safeDI_mock(shadingBuilder: shadingSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_shadingBuilder(), bulb: nil) }
		        }
		        let __safeDI_lampBuilder__overrides = safeDIOverrides.lampBuilder
		        let lampBuilder = SendableInstantiator<Lamp> {
		            __safeDI_lampBuilder(safeDIBuilder: __safeDI_lampBuilder__overrides)
		        }
		        return House(lampBuilder: lampBuilder)
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_promotesWrapperAndPassesItToCall_whenCalledMockReceivesSendableWrapperOnlyIfAvailableAndTreeRequiresItsInstance() async throws {
		let modules = [
			ModuleFixture(name: "Core", packageName: "pkg", swiftFileContentByFilePath: ["Cache.swift": """
			import SafeDI

			@Instantiable
			public final class Filter: Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable
			package struct TokenCache: Instantiable {
			    package init(filter: SendableLazilyInstantiated<Filter>?) {
			        self.filter = filter
			    }

			    @Received(onlyIfAvailable: true) let filter: SendableLazilyInstantiated<Filter>?
			}

			@Instantiable(generateMock: .public)
			public struct Cache: Instantiable {
			    package init(tokenCache: TokenCache) {
			        self.tokenCache = tokenCache
			    }

			    @Instantiated let tokenCache: TokenCache
			}
			"""]),
			ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: ["Screen.swift": """
			import Core
			import SafeDI

			@Instantiable(generateMock: true)
			public struct Screen: Instantiable {
			    public init(cache: Cache, reader: Reader) {
			        self.cache = cache
			        self.reader = reader
			    }

			    @Instantiated let cache: Cache
			    @Instantiated let reader: Reader
			}

			@Instantiable
			public struct Reader: Instantiable {
			    public init(filter: Filter) {
			        self.filter = filter
			    }

			    @Received let filter: Filter
			}
			"""], dependencies: ["Core"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            filter: (@Sendable () -> Filter)? = nil,
		            cache: Cache.SafeDIOverrides = .init(),
		            reader: ((Filter) -> Reader)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                filter: filter,
		                cache: cache,
		                reader: reader
		            )
		        }

		        var filter: (@Sendable () -> Filter)? { __safeDI_storage.filter }
		        var cache: Cache.SafeDIOverrides { __safeDI_storage.cache }
		        var reader: ((Filter) -> Reader)? { __safeDI_storage.reader }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                filter: (@Sendable () -> Filter)?,
		                cache: Cache.SafeDIOverrides,
		                reader: ((Filter) -> Reader)?
		            ) {
		                self.filter = filter
		                self.cache = cache
		                self.reader = reader
		            }

		            let filter: (@Sendable () -> Filter)?
		            let cache: Cache.SafeDIOverrides
		            let reader: ((Filter) -> Reader)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        @Sendable nonisolated func __safeDI_filter(safeDIBuilder: (() -> Filter)?) -> Filter {
		            if let safeDIBuilder { safeDIBuilder() } else { Filter() }
		        }
		        let __safeDI_filter__overrides = safeDIOverrides.filter
		        let filter = SendableLazilyInstantiated<Filter> {
		            __safeDI_filter(safeDIBuilder: __safeDI_filter__overrides)
		        }
		        func __safeDI_cache(safeDIOverrides: Cache.SafeDIOverrides) -> Cache {
		            _ = Cache.__safeDI_Cache_mock_5E1700DCC2ECDE3C.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Cache.__safeDI_mock(filter: filter, safeDIOverrides: safeDIOverrides)
		        }
		        let cache: Cache = __safeDI_cache(safeDIOverrides: safeDIOverrides.cache)
		        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(filter.instance) } else { Reader(filter: filter.instance) }
		        return Screen(cache: cache, reader: reader)
		    }
		}
		#endif
		"""])
		try await expectValuesAgreeWithInlineMocks(of: modules, output: output, probes: [
			DifferentialValueProbe("Screen.mock()"),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToCall_whenPublicMockReceivesLabelCallReadsAsLazyWrapperOfAnotherType() async throws {
		// `Screen`’s public mock takes `session: LazilyInstantiated<Session>?`, and the call of `Cache`’s public mock reads
		// `session` as `Mark?`. The mock’s own parameter of that label holds another type, so the call is passed `nil`, as
		// 2.4.5 passes it, and `Screen`’s mock is laid out from node records. The mock binds the `session_Mark` it promotes for
		// the call and reads it nowhere, as 2.4.5’s mock does, so the generated code draws that one warning, checked below.
		let modules = Self.lazyWrapperOfAnotherTypeModules
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		if compileVerificationIsEnabled {
			let compilation = try #require(output.compilation)
			#expect(compilation.failure == nil, "\(compilation.failure.map { "\($0)" } ?? "")")
			// The diagnostic group that ends the message is spelled `[#no-usage]` by Swift 6.2 and `[#NoUsage]` by later
			// compilers, so the comparison drops it.
			#expect(compilation.modules.map { module in
				module.generatedCodeWarnings.map { warning in
					let message = warning.split(separator: "warning: ", maxSplits: 1).last.map(String.init) ?? warning
					return message.range(of: " [#", options: .backwards).map { String(message[..<$0.lowerBound]) } ?? message
				}
			} == [
				[],
				["immutable value 'session_Mark' was never used; consider replacing with '_' or removing it"],
			])
		}

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            cache: Cache.SafeDIOverrides = .init(),
		            session_Session: (() -> Session)? = nil,
		            session_Mark: (() -> Mark)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache,
		                session_Session: session_Session,
		                session_Mark: session_Mark
		            )
		        }

		        public var cache: Cache.SafeDIOverrides { __safeDI_storage.cache }
		        public var session_Session: (() -> Session)? { __safeDI_storage.session_Session }
		        public var session_Mark: (() -> Mark)? { __safeDI_storage.session_Mark }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cache: Cache.SafeDIOverrides,
		                session_Session: (() -> Session)?,
		                session_Mark: (() -> Mark)?
		            ) {
		                self.cache = cache
		                self.session_Session = session_Session
		                self.session_Mark = session_Mark
		            }

		            let cache: Cache.SafeDIOverrides
		            let session_Session: (() -> Session)?
		            let session_Mark: (() -> Mark)?
		        }
		    }

		    public static func mock(
		        session: LazilyInstantiated<Session>? = nil,
		        session_Mark: Mark? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        Screen.__safeDI_mock(session: session, session_Mark: session_Mark, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        session: LazilyInstantiated<Session>? = nil,
		        session_Mark: Mark? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_cache(safeDIOverrides: Cache.SafeDIOverrides) -> Cache {
		            _ = Cache.__safeDI_Cache_mock_D1CA4FC7F5515D8E.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Cache.__safeDI_mock(session: nil, safeDIOverrides: safeDIOverrides)
		        }
		        let cache: Cache = __safeDI_cache(safeDIOverrides: safeDIOverrides.cache)
		        func __safeDI_session(safeDIBuilder: (() -> Session)?) -> Session {
		            if let safeDIBuilder { safeDIBuilder() } else { Session() }
		        }
		        let session_Session = if let session { session } else { LazilyInstantiated<Session> {
		            __safeDI_session(safeDIBuilder: safeDIOverrides.session_Session)
		        } }
		        let session_Mark: Mark? = if let session_Mark { session_Mark } else { if let safeDIBuilder = safeDIOverrides.session_Mark { safeDIBuilder() } else { Mark() } }
		        return Screen(session: session_Session, cache: cache)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_mock_38E914006CCFA382 {}
		}
		#endif
		"""])
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(modules: modules.map { module in
				try DifferentialValueModule(
					name: module.name,
					packageName: module.packageName,
					dependencyModuleNames: module.dependencies,
					fixtureFiles: module.swiftFileContentByFilePath,
					generatedFiles: #require(output.modules[module.name]).generatedFiles,
				)
			}),
			knownRight: DifferentialValuePath(modules: modules.map { module in
				DifferentialValueModule(
					name: module.name,
					packageName: module.packageName,
					dependencyModuleNames: module.dependencies,
					fixtureFiles: module.swiftFileContentByFilePath,
					generatedFiles: ["\(module.name).swift": module.name == "Core" ? Self.twoFourFiveLazyWrapperOfAnotherTypeCoreOutput : Self.twoFourFiveLazyWrapperOfAnotherTypeAppOutput],
				)
			}),
			probes: [
				DifferentialValueProbe("Screen.mock()"),
				DifferentialValueProbe("Screen.mock(session: LazilyInstantiated { Session() }, session_Mark: Mark())"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesOverridesApart_whenAliasOnlyIfAvailableAndCalledPublicMockReadOneLabel() async throws {
		// `Menu` reads `page` as `front`, and `Home`’s public mock, which `Link` calls, takes it too. The two receives name the value
		// in two forms, and the override of `Link`’s own `page` still has a name apart from it, as in 2.4.6.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Library", packageName: "shop", swiftFileContent: [
					"""
					public protocol Page {}
					@Instantiable(fulfillingAdditionalTypes: [Page.self], generateMock: .public)
					public final class Home: Page, Instantiable {
					    init(menu: Menu) { self.menu = menu }
					    @Instantiated let menu: Menu
					}
					@Instantiable
					public final class Menu: Instantiable {
					    public init(link: Link, front: (any Page)?) { self.link = link; self.front = front }
					    @Instantiated let link: Link
					    @Received(fulfilledByDependencyNamed: "page", ofType: (any Page).self, onlyIfAvailable: true) let front: (any Page)?
					}
					@Instantiable
					public final class Link: Instantiable {
					    public init(homeBuilder: Instantiator<Home>, page: LazilyInstantiated<Home>?) { self.homeBuilder = homeBuilder; self.page = page }
					    @Instantiated let homeBuilder: Instantiator<Home>
					    @Received(onlyIfAvailable: true) let page: LazilyInstantiated<Home>?
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [
					"""
					import Library
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(menu: Menu) { self.menu = menu }
					    @Instantiated let menu: Menu
					}
					""",
				], dependencies: ["Library"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Library)
		import Library
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            menu: Menu.SafeDIMockConfiguration = .init(),
		            page_Home: Home? = nil,
		            page_Page: (any Page)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                menu: menu
		            )
		            self.page_Home = page_Home
		            self.page_Page = page_Page
		        }

		        var menu: Menu.SafeDIMockConfiguration { __safeDI_storage.menu }
		        let page_Home: Home?
		        let page_Page: (any Page)?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                menu: Menu.SafeDIMockConfiguration
		            ) {
		                self.menu = menu
		            }

		            let menu: Menu.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let page_Home: Home? = safeDIOverrides.page_Home
		        let page_Page: (any Page)? = safeDIOverrides.page_Page
		        let page_lazilyInstantiated = page_Home.map { instance in LazilyInstantiated<Home> { instance } }
		        func __safeDI_link(safeDIOverrides: Link.SafeDIMockConfiguration) -> Link {
		            let homeBuilder = Instantiator<Home> {
		                __safeDI_homeBuilder(safeDIOverrides: safeDIOverrides.homeBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(homeBuilder, page_lazilyInstantiated) } else { Link(homeBuilder: homeBuilder, page: page_lazilyInstantiated) }
		        }
		        func __safeDI_homeBuilder(safeDIOverrides: Home.SafeDIOverrides) -> Home {
		            _ = Home.__safeDI_Home_mock_7821BCE8AC8DB807.self // If this line does not compile, compile the code SafeDI generates for module Library into Library: under Bazel, add Library’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Home.__safeDI_mock(page_Home: page_lazilyInstantiated, safeDIOverrides: safeDIOverrides)
		        }
		        func __safeDI_menu(safeDIOverrides: Menu.SafeDIMockConfiguration) -> Menu {
		            let link: Link = __safeDI_link(safeDIOverrides: safeDIOverrides.link)
		            let front: (any Page)? = page_Page // Declared as Menu.front
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(link, front) } else { Menu(link: link, front: front) }
		        }
		        let menu: Menu = __safeDI_menu(safeDIOverrides: safeDIOverrides.menu)
		        return Screen(menu: menu)
		    }
		}
		#endif

		#if DEBUG
		extension Link {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            homeBuilder: Home.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Instantiator<Home>, LazilyInstantiated<Home>?) -> Link)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                homeBuilder: homeBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var homeBuilder: Home.SafeDIOverrides { __safeDI_storage.homeBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Home>, LazilyInstantiated<Home>?) -> Link)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                homeBuilder: Home.SafeDIOverrides,
		                safeDIBuilder: ((Instantiator<Home>, LazilyInstantiated<Home>?) -> Link)?
		            ) {
		                self.homeBuilder = homeBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let homeBuilder: Home.SafeDIOverrides
		            let safeDIBuilder: ((Instantiator<Home>, LazilyInstantiated<Home>?) -> Link)?
		        }
		    }
		}

		extension Menu {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            link: Link.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Link, (any Page)?) -> Menu)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                link: link,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var link: Link.SafeDIMockConfiguration { __safeDI_storage.link }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Link, (any Page)?) -> Menu)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                link: Link.SafeDIMockConfiguration,
		                safeDIBuilder: ((Link, (any Page)?) -> Menu)?
		            ) {
		                self.link = link
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let link: Link.SafeDIMockConfiguration
		            let safeDIBuilder: ((Link, (any Page)?) -> Menu)?
		        }
		    }
		}
		#endif

		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersValueNothingReads_whenTypesInLoopReadItBesideCallOfPublicMockThatTakesBuilder() async throws {
		// `Page` reads `page` beneath a builder of that label, so nothing reads the override. 2.4.6 offers it beside a call that
		// takes a builder, and a test that names the label must keep compiling.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Library", packageName: "shop", swiftFileContent: [
					"""
					public protocol Engine {}
					public protocol Title {}
					@Instantiable(generateMock: .public)
					public final class Player: Instantiable {
					    init(engine: any Engine) { self.engine = engine }
					    @Instantiated let engine: any Engine
					}
					@Instantiable
					public final class Page: Instantiable {
					    public init(link: Link, page: (any Title)?) { self.link = link; self.page = page }
					    @Instantiated let link: Link
					    @Received(onlyIfAvailable: true) let page: (any Title)?
					}
					@Instantiable
					public final class Link: Instantiable {
					    public init(page: Instantiator<Page>) { self.page = page }
					    @Received let page: Instantiator<Page>
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [
					"""
					import Library
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(player: Player, link: Link) { self.player = player; self.link = link }
					    @Instantiated let player: Player
					    @Instantiated let link: Link
					}
					""",
				], dependencies: ["Library"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Library)
		import Library
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            player: ((@escaping () -> any Engine) -> Player)? = nil,
		            page: Page.SafeDIMockConfiguration = .init(),
		            link: ((Instantiator<Page>) -> Link)? = nil,
		            page_Title: (any Title)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                player: player,
		                page: page,
		                link: link
		            )
		            self.page_Title = page_Title
		        }

		        var player: ((@escaping () -> any Engine) -> Player)? { __safeDI_storage.player }
		        var page: Page.SafeDIMockConfiguration { __safeDI_storage.page }
		        var link: ((Instantiator<Page>) -> Link)? { __safeDI_storage.link }
		        let page_Title: (any Title)?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                player: ((@escaping () -> any Engine) -> Player)?,
		                page: Page.SafeDIMockConfiguration,
		                link: ((Instantiator<Page>) -> Link)?
		            ) {
		                self.player = player
		                self.page = page
		                self.link = link
		            }

		            let player: ((@escaping () -> any Engine) -> Player)?
		            let page: Page.SafeDIMockConfiguration
		            let link: ((Instantiator<Page>) -> Link)?
		        }
		    }

		    static func mock(
		        engineBuilder: @escaping () -> any Engine,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_engineBuilder = engineBuilder
		        func __safeDI_player(safeDIBuilder: ((@escaping () -> any Engine) -> Player)?) -> Player {
		            _ = Player.__safeDI_Player_mock_969FE87DA33E0E0B.self // If this line does not compile, compile the code SafeDI generates for module Library into Library: under Bazel, add Library’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder(__safeDI_engineBuilder) } else { Player.__safeDI_mock(engineBuilder: .init(__safeDI_noScope: __safeDI_engineBuilder)) }
		        }
		        let player: Player = __safeDI_player(safeDIBuilder: safeDIOverrides.player)
		        func __safeDI_page(page: Instantiator<Page>, safeDIOverrides: Page.SafeDIMockConfiguration) -> Page {
		            let link = if let safeDIBuilder = safeDIOverrides.link { safeDIBuilder(page) } else { Link(page: page) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(link, nil) } else { Page(link: link, page: nil) }
		        }
		        func __safeDI_make_page() -> Instantiator<Page> {
		            Instantiator<Page> {
		                __safeDI_page(page: __safeDI_make_page(), safeDIOverrides: safeDIOverrides.page)
		            }
		        }
		        let page = __safeDI_make_page()
		        let link = if let safeDIBuilder = safeDIOverrides.link { safeDIBuilder(page) } else { Link(page: page) }
		        return Screen(player: player, link: link)
		    }
		}
		#endif

		#if DEBUG
		extension Page {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            link: ((Instantiator<Page>) -> Link)? = nil,
		            _ safeDIBuilder: ((Link, (any Title)?) -> Page)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                link: link,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var link: ((Instantiator<Page>) -> Link)? { __safeDI_storage.link }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Link, (any Title)?) -> Page)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                link: ((Instantiator<Page>) -> Link)?,
		                safeDIBuilder: ((Link, (any Title)?) -> Page)?
		            ) {
		                self.link = link
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let link: ((Instantiator<Page>) -> Link)?
		            let safeDIBuilder: ((Link, (any Title)?) -> Page)?
		        }
		    }
		}
		#endif

		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersValueNothingReads_whenTypesInLoopReadItInMockOfTypeWithOpenPlace() async throws {
		// As beside a call that takes a builder: here `Screen`’s own mock takes one, for its open place `engine`.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Library", packageName: "shop", swiftFileContent: [
					"""
					public protocol Engine {}
					public protocol Title {}
					@Instantiable
					public final class Page: Instantiable {
					    public init(link: Link, page: (any Title)?) { self.link = link; self.page = page }
					    @Instantiated let link: Link
					    @Received(onlyIfAvailable: true) let page: (any Title)?
					}
					@Instantiable
					public final class Link: Instantiable {
					    public init(page: Instantiator<Page>) { self.page = page }
					    @Received let page: Instantiator<Page>
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [
					"""
					import Library
					@Instantiable(generateDependencyTree: true, generateMock: true)
					public final class Screen: Instantiable {
					    public init(engine: any Engine, link: Link) { self.engine = engine; self.link = link }
					    @Instantiated let engine: any Engine
					    @Instantiated let link: Link
					}
					""",
				], dependencies: ["Library"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Library)
		import Library
		#endif

		extension Screen {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_EngineCarrier<__safeDI_Built> {
		        public let engine: (Instantiator<Page>, Link) -> __safeDI_Built

		        public init(engine: @escaping (Instantiator<Page>, Link) -> __safeDI_Built) {
		            self.engine = engine
		        }
		    }

		    // SafeDI counts `Engine` as `public`: no module it reads declares it narrower. If `Engine` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_page page: Instantiator<Page>, __safeDI_engineBuilder: __safeDI_EngineCarrier<any Engine>) {
		        let link = Link(page: page)
		        let engine: any Engine = __safeDI_engineBuilder.engine(page, link)
		        self.init(engine: engine, link: link)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_0F92A72B1C9CD27E {}
		}

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            page: Page.SafeDIMockConfiguration = .init(),
		            link: ((Instantiator<Page>) -> Link)? = nil,
		            page_Title: (any Title)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                page: page,
		                link: link
		            )
		            self.page_Title = page_Title
		        }

		        var page: Page.SafeDIMockConfiguration { __safeDI_storage.page }
		        var link: ((Instantiator<Page>) -> Link)? { __safeDI_storage.link }
		        let page_Title: (any Title)?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                page: Page.SafeDIMockConfiguration,
		                link: ((Instantiator<Page>) -> Link)?
		            ) {
		                self.page = page
		                self.link = link
		            }

		            let page: Page.SafeDIMockConfiguration
		            let link: ((Instantiator<Page>) -> Link)?
		        }
		    }

		    static func mock(
		        engineBuilder: @escaping () -> any Engine,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let engine: any Engine = engineBuilder()
		        func __safeDI_page(page: Instantiator<Page>, safeDIOverrides: Page.SafeDIMockConfiguration) -> Page {
		            let link = if let safeDIBuilder = safeDIOverrides.link { safeDIBuilder(page) } else { Link(page: page) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(link, nil) } else { Page(link: link, page: nil) }
		        }
		        func __safeDI_make_page() -> Instantiator<Page> {
		            Instantiator<Page> {
		                __safeDI_page(page: __safeDI_make_page(), safeDIOverrides: safeDIOverrides.page)
		            }
		        }
		        let page = __safeDI_make_page()
		        let link = if let safeDIBuilder = safeDIOverrides.link { safeDIBuilder(page) } else { Link(page: page) }
		        return Screen(engine: engine, link: link)
		    }
		}
		#endif

		#if DEBUG
		extension Page {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            link: ((Instantiator<Page>) -> Link)? = nil,
		            _ safeDIBuilder: ((Link, (any Title)?) -> Page)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                link: link,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var link: ((Instantiator<Page>) -> Link)? { __safeDI_storage.link }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Link, (any Title)?) -> Page)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                link: ((Instantiator<Page>) -> Link)?,
		                safeDIBuilder: ((Link, (any Title)?) -> Page)?
		            ) {
		                self.link = link
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let link: ((Instantiator<Page>) -> Link)?
		            let safeDIBuilder: ((Link, (any Title)?) -> Page)?
		        }
		    }
		}
		#endif

		"""])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Core` declares `Cache`, whose public mock takes the `Mark` its `Entry` receives as `session`, and receives a
	/// `Session` only if available under the same label; `App`’s `Screen` receives `session` as a lazy wrapper of `Session`.
	private static let lazyWrapperOfAnotherTypeModules = [
		ModuleFixture(name: "Core", packageName: "pkg", swiftFileContentByFilePath: ["Cache.swift": """
		import SafeDI

		@Instantiable(generateMock: .public)
		public final class Cache: Instantiable {
		    init(session: Session?, entry: Entry) {
		        self.session = session
		        self.entry = entry
		    }

		    @Received(onlyIfAvailable: true) let session: Session?
		    @Instantiated let entry: Entry
		}

		@Instantiable
		public final class Entry: Instantiable {
		    public init(session: Mark) {
		        self.session = session
		    }

		    @Received let session: Mark
		}

		@Instantiable
		public final class Mark: Instantiable {
		    public init() {}
		}

		@Instantiable
		public final class Session: Instantiable {
		    public init() {}
		}
		"""]),
		ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: ["Screen.swift": """
		import Core
		import SafeDI

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    public init(session: LazilyInstantiated<Session>, cache: Cache) {
		        self.session = session
		        self.cache = cache
		    }

		    @Received let session: LazilyInstantiated<Session>
		    @Instantiated let cache: Cache
		}
		"""], dependencies: ["Core"]),
	]

	/// What 2.4.5 generates for `lazyWrapperOfAnotherTypeModules`' `Core`.
	private static let twoFourFiveLazyWrapperOfAnotherTypeCoreOutput = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Cache {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            session: (() -> Mark)? = nil,
	            entry: ((Mark) -> Entry)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                session: session,
	                entry: entry
	            )
	        }

	        public var session: (() -> Mark)? { __safeDI_storage.session }
	        public var entry: ((Mark) -> Entry)? { __safeDI_storage.entry }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                session: (() -> Mark)?,
	                entry: ((Mark) -> Entry)?
	            ) {
	                self.session = session
	                self.entry = entry
	            }

	            let session: (() -> Mark)?
	            let entry: ((Mark) -> Entry)?
	        }
	    }

	    public static func mock(
	        session: Mark? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Cache {
	        Cache.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        session: Mark? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Cache {
	        let session = if let session { session } else if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Mark() }
	        let entry = if let safeDIBuilder = safeDIOverrides.entry { safeDIBuilder(session) } else { Entry(session: session) }
	        return Cache(session: nil, entry: entry)
	    }
	}

	extension Cache {
	    public enum __safeDI_Cache_mock_D1CA4FC7F5515D8E {}
	}
	#endif
	"""

	/// What 2.4.5 generates for `lazyWrapperOfAnotherTypeModules`' `App`.
	private static let twoFourFiveLazyWrapperOfAnotherTypeAppOutput = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(Core)
	import Core
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Screen {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            session_Mark: (() -> Mark)? = nil,
	            cache: Cache.SafeDIOverrides = .init(),
	            session_Session: (() -> Session)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                session_Mark: session_Mark,
	                cache: cache,
	                session_Session: session_Session
	            )
	        }

	        public var session_Mark: (() -> Mark)? { __safeDI_storage.session_Mark }
	        public var cache: Cache.SafeDIOverrides { __safeDI_storage.cache }
	        public var session_Session: (() -> Session)? { __safeDI_storage.session_Session }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                session_Mark: (() -> Mark)?,
	                cache: Cache.SafeDIOverrides,
	                session_Session: (() -> Session)?
	            ) {
	                self.session_Mark = session_Mark
	                self.cache = cache
	                self.session_Session = session_Session
	            }

	            let session_Mark: (() -> Mark)?
	            let cache: Cache.SafeDIOverrides
	            let session_Session: (() -> Session)?
	        }
	    }

	    public static func mock(
	        session: LazilyInstantiated<Session>? = nil,
	        session_Mark: Mark? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Screen {
	        Screen.__safeDI_mock(session: session, session_Mark: session_Mark, safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        session: LazilyInstantiated<Session>? = nil,
	        session_Mark: Mark? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Screen {
	        let session_Mark: Mark? = if let session_Mark { session_Mark } else { if let safeDIBuilder = safeDIOverrides.session_Mark { safeDIBuilder() } else { Mark() } }
	        func __safeDI_cache(safeDIOverrides: Cache.SafeDIOverrides) -> Cache {
	            _ = Cache.__safeDI_Cache_mock_D1CA4FC7F5515D8E.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
	            return Cache.__safeDI_mock(session: nil, safeDIOverrides: safeDIOverrides)
	        }
	        let cache: Cache = __safeDI_cache(safeDIOverrides: safeDIOverrides.cache)
	        func __safeDI_session(safeDIBuilder: (() -> Session)?) -> Session {
	            if let safeDIBuilder { safeDIBuilder() } else { Session() }
	        }
	        let session_Session = if let session { session } else { LazilyInstantiated<Session> {
	            __safeDI_session(safeDIBuilder: safeDIOverrides.session_Session)
	        } }
	        return Screen(session: session_Session, cache: cache)
	    }
	}

	extension Screen {
	    public enum __safeDI_Screen_mock_38E914006CCFA382 {}
	}
	#endif
	"""

	/// The probe that passes `ProbeFilter` through the override, which the inline mock takes for its tree’s receive only if
	/// available.
	private static let screenMockPassedFilter = DifferentialValueProbe(
		name: "Screen.mock() passed a filter",
		expression: "Screen.mock(safeDIOverrides: .init(filter: ProbeFilter()))",
		knownRightExpression: "Screen.mock(safeDIOverrides: .init(filter: ProbeFilter()))",
	)

	/// `Core`, whose `Cache` has a public mock and holds the `package` `TokenCache`, which `App`, in another package, cannot
	/// build, so `App` calls `Cache`’s public mock; `TokenCache` receives `filter` only if available, and nothing in `Core`
	/// provides it, so `Cache`’s mock takes `filter: (any FilterProtocol)? = nil`. `App` declares `screen` and `ProbeFilter`,
	/// which the probes pass as `filter`.
	/// `filterType` is the type `TokenCache` receives `filter` as; `coreAddition`, when not empty, is a second file of `Core`;
	/// and `Cache` also instantiates `Core`’s `SessionReader` when `cacheInstantiatesSessionReader`.
	private static func modules(
		screen: String,
		appFiles: [String: String] = [:],
		filterType: String = "(any FilterProtocol)?",
		coreAddition: String = "",
		cacheInstantiatesSessionReader: Bool = false,
	) -> [ModuleFixture] {
		var files = appFiles
		files["Screen.swift"] = screen + "\n\n" + """
		public final class ProbeFilter: FilterProtocol {
		    public init() {}
		}
		"""
		let cache = if cacheInstantiatesSessionReader {
			"""
			@Instantiable(generateMock: .public)
			public struct Cache: Instantiable {
			    package init(tokenCache: TokenCache, sessionReader: SessionReader) {
			        self.tokenCache = tokenCache
			        self.sessionReader = sessionReader
			    }

			    @Instantiated let tokenCache: TokenCache
			    @Instantiated let sessionReader: SessionReader
			}
			"""
		} else {
			"""
			@Instantiable(generateMock: .public)
			public struct Cache: Instantiable {
			    package init(tokenCache: TokenCache) {
			        self.tokenCache = tokenCache
			    }

			    @Instantiated let tokenCache: TokenCache
			}
			"""
		}
		var coreFiles = ["Cache.swift": """
		import SafeDI

		public protocol FilterProtocol {}

		@Instantiable
		package struct TokenCache: Instantiable {
		    package init(filter: \(filterType)) {
		        self.filter = filter
		    }

		    @Received(onlyIfAvailable: true) let filter: \(filterType)
		}

		\(cache)
		"""]
		if !coreAddition.isEmpty {
			coreFiles["Addition.swift"] = "import SafeDI\n\n" + coreAddition
		}
		return [
			ModuleFixture(name: "Core", packageName: "pkg", swiftFileContentByFilePath: coreFiles),
			ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: files, dependencies: ["Core"]),
		]
	}

	/// Compiles `output` and the same types built in one module, with every public mock an internal one, and compares what
	/// `probes` build in each.
	private mutating func expectValuesAgreeWithInlineMocks(
		of modules: [ModuleFixture],
		output: MultiModuleTestOutput,
		probes: [DifferentialValueProbe],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let moduleNames = Set(modules.map(\.name))
		func inline(_ source: String) -> String {
			source
				.split(separator: "\n", omittingEmptySubsequences: false)
				.filter { line in !moduleNames.contains { line == "import \($0)" } }
				.joined(separator: "\n")
				.replacingOccurrences(of: "generateMock: .public", with: "generateMock: true")
		}
		var inlineFiles = [String: String]()
		for module in modules {
			for (fileName, content) in module.swiftFileContentByFilePath {
				inlineFiles["\(module.name)_\(fileName)"] = inline(content)
			}
		}
		let inlineModules = [ModuleFixture(name: modules[0].name, packageName: modules[0].packageName, swiftFileContentByFilePath: inlineFiles)]
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		func path(of modules: [ModuleFixture], output: MultiModuleTestOutput) throws -> DifferentialValuePath {
			try DifferentialValuePath(modules: modules.map { module in
				try DifferentialValueModule(
					name: module.name,
					packageName: module.packageName,
					dependencyModuleNames: module.dependencies,
					fixtureFiles: module.swiftFileContentByFilePath,
					generatedFiles: #require(output.modules[module.name], sourceLocation: sourceLocation).generatedFiles,
				)
			})
		}
		try await expectDifferentialValuesAgree(
			feature: path(of: modules, output: output),
			knownRight: path(of: inlineModules, output: inlineOutput),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
