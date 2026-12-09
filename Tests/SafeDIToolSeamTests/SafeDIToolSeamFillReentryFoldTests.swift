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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Graphs of three modules whose seam calls the fold of what re-entered fills hide (`fillReentryHidings`) answers: `Core`
/// and `Mid` declare seams with holes, and `App` fills them with trees that build a seam again inside its own fill.
struct SafeDIToolSeamFillReentryFoldTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsFill_whenItsTreeHoldsTwoCyclesThroughOneTypeAndReentersNoFillOfTheCall() async throws {
		// `logger`'s fill builds `A`, which `B` and `C` each build again: the fill holds no one simple cycle, so the fold
		// asks every state the fill reaches whether it re-enters a fill of `Page`'s call. None does (`service`'s fill builds
		// `Book`, which calls `Page` again, outside `logger`'s), so the fill hides nothing, and `Screen` builds `Page`.
		let modules = Self.modules(
			core: """
			import SafeDI

			public protocol Service: AnyObject {}

			public protocol Logger: AnyObject {}

			@Instantiable(generateDependencyTree: true)
			public final class Page: Instantiable {
				init(logger: any Logger, service: any Service) { self.logger = logger; self.service = service }
				@Instantiated public let logger: any Logger
				@Instantiated public let service: any Service
			}
			""",
			mid: """
			import Core
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			public final class Book: Instantiable {
				init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
				@Instantiated public let pageBuilder: Instantiator<Page>
			}
			""",
			app: """
			import Core
			import Mid
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [(any Service).self])
			public final class DefaultService: Service, Instantiable {
				public init(book: Book) { self.book = book }
				@Instantiated let book: Book
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Logger).self])
			public final class DefaultLogger: Logger, Instantiable {
				public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				@Instantiated let aBuilder: Instantiator<A>
			}

			@Instantiable
			public final class A: Instantiable {
				public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) { self.bBuilder = bBuilder; self.cBuilder = cBuilder }
				@Instantiated let bBuilder: Instantiator<B>
				@Instantiated let cBuilder: Instantiator<C>
			}

			@Instantiable
			public final class B: Instantiable {
				public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				@Instantiated let aBuilder: Instantiator<A>
			}

			@Instantiable
			public final class C: Instantiable {
				public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				@Instantiated let aBuilder: Instantiator<A>
			}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable {
				public init(page: Page) { self.page = page }
				@Instantiated let page: Page
			}
			""",
		)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Mid)
		import Mid
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Screen {
		    /// Code you write and code SafeDI generates can both call this initializer.
		    public convenience init() {
		        @inline(never) func __safeDI_loggerBuilder_Page_logger() -> any Logger {
		            @inline(never) func __safeDI_logger() -> DefaultLogger {
		                @inline(never) func __safeDI_aBuilder() -> A {
		                    @inline(never) func __safeDI_bBuilder() -> B {
		                        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		                        return B(aBuilder: aBuilder)
		                    }
		                    let bBuilder = Instantiator<B>(__safeDI_bBuilder)
		                    @inline(never) func __safeDI_cBuilder() -> C {
		                        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		                        return C(aBuilder: aBuilder)
		                    }
		                    let cBuilder = Instantiator<C>(__safeDI_cBuilder)
		                    return A(bBuilder: bBuilder, cBuilder: cBuilder)
		                }
		                let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		                return DefaultLogger(aBuilder: aBuilder)
		            }
		            let logger: any Logger = __safeDI_logger()
		            return logger
		        }
		        @inline(never) func __safeDI_serviceBuilder_Page_service(_ scope_logger: any Logger) -> any Service {
		            @inline(never) func __safeDI_service() -> DefaultService {
		                @inline(never) func __safeDI_book() -> Book {
		                    _ = Book.__safeDI_Book_5BCE87B5B8CC6925.self // If this line does not compile, compile the code SafeDI generates for module Mid into Mid: under Bazel, add Mid’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Book(__safeDI_loggerBuilder: __safeDI_loggerBuilder_Book(), __safeDI_serviceBuilder: __safeDI_serviceBuilder_Book())
		                }
		                let book: Book = __safeDI_book()
		                return DefaultService(book: book)
		            }
		            let service: any Service = __safeDI_service()
		            return service
		        }
		        @inline(never) func __safeDI_loggerBuilder_Book() -> Book.__safeDI_LoggerCarrier<any Logger> {
		            .init(pageBuilder: __safeDI_loggerBuilder_Page())
		        }
		        @inline(never) func __safeDI_serviceBuilder_Book() -> Book.__safeDI_ServiceCarrier<any Service> {
		            .init(pageBuilder: __safeDI_serviceBuilder_Page())
		        }
		        @inline(never) func __safeDI_loggerBuilder_Page() -> Page.__safeDI_LoggerCarrier<any Logger> {
		            .init(logger: { __safeDI_loggerBuilder_Page_logger() })
		        }
		        @inline(never) func __safeDI_serviceBuilder_Page() -> Page.__safeDI_ServiceCarrier<any Service> {
		            .init(service: { scope_logger in __safeDI_serviceBuilder_Page_service(scope_logger) })
		        }
		        @inline(never) func __safeDI_page() -> Page {
		            _ = Page.__safeDI_Page_F20981E1730A4006.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Page(__safeDI_loggerBuilder: __safeDI_loggerBuilder_Page(), __safeDI_serviceBuilder: __safeDI_serviceBuilder_Page())
		        }
		        let page: Page = __safeDI_page()
		        self.init(page: page)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_CBF29CE484222325 {}
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsCall_whenFillsEnclosingItAlongTwoPathsHoldTheSameKeys() async throws {
		// `Volume` is called inside `service`'s fill, and again inside `store`'s fill of the `Chapter` that `Volume` holds:
		// the fold meets the keys of the fills enclosing `Volume`'s call along both paths, and numbers them once.
		let modules = Self.modules(
			core: """
			import SafeDI

			public protocol Service: AnyObject {}

			public protocol Store: AnyObject {}

			@Instantiable(generateDependencyTree: true)
			public final class Page: Instantiable {
				init(service: any Service) { self.service = service }
				@Instantiated public let service: any Service
			}

			@Instantiable(generateDependencyTree: true)
			public final class Chapter: Instantiable {
				init(store: any Store) { self.store = store }
				@Instantiated public let store: any Store
			}
			""",
			mid: """
			import Core
			import SafeDI

			public protocol Shelf: AnyObject {}

			@Instantiable(generateDependencyTree: true)
			public final class Book: Instantiable {
				init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
				@Instantiated public let pageBuilder: Instantiator<Page>
			}

			@Instantiable(generateDependencyTree: true)
			public final class Volume: Instantiable {
				init(shelf: any Shelf, chapter: Chapter) { self.shelf = shelf; self.chapter = chapter }
				@Instantiated public let shelf: any Shelf
				@Instantiated public let chapter: Chapter
			}
			""",
			app: """
			import Core
			import Mid
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [(any Service).self])
			public final class DefaultService: Service, Instantiable {
				public init(book: Book, chapter: Chapter, volume: Volume) { self.book = book; self.chapter = chapter; self.volume = volume }
				@Instantiated let book: Book
				@Instantiated let chapter: Chapter
				@Instantiated let volume: Volume
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Store).self])
			public final class DefaultStore: Store, Instantiable {
				public init(volumeBuilder: Instantiator<Volume>) { self.volumeBuilder = volumeBuilder }
				@Instantiated let volumeBuilder: Instantiator<Volume>
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Shelf).self])
			public final class DefaultShelf: Shelf, Instantiable {
				public init() {}
			}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable {
				public init(page: Page) { self.page = page }
				@Instantiated let page: Page
			}
			""",
		)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Mid)
		import Mid
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Screen {
		    /// Code you write and code SafeDI generates can both call this initializer.
		    public convenience init() {
		        @inline(never) func __safeDI_serviceBuilder_Page_service() -> any Service {
		            @inline(never) func __safeDI_service() -> DefaultService {
		                @inline(never) func __safeDI_book() -> Book {
		                    _ = Book.__safeDI_Book_15E1E888FD9DDFFA.self // If this line does not compile, compile the code SafeDI generates for module Mid into Mid: under Bazel, add Mid’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Book(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Book())
		                }
		                let book: Book = __safeDI_book()
		                @inline(never) func __safeDI_chapter() -> Chapter {
		                    _ = Chapter.__safeDI_Chapter_C2B4DD008D11C74A.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Chapter(__safeDI_storeBuilder: __safeDI_storeBuilder_Chapter())
		                }
		                let chapter: Chapter = __safeDI_chapter()
		                @inline(never) func __safeDI_volume() -> Volume {
		                    _ = Volume.__safeDI_Volume_4ED582B2CE95B79B.self // If this line does not compile, compile the code SafeDI generates for module Mid into Mid: under Bazel, add Mid’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    @inline(never) func __safeDI_storeBuilder_Chapter_store() -> any Store {
		                        @inline(never) func __safeDI_store() -> DefaultStore {
		                            @inline(never) func __safeDI_volumeBuilder() -> Volume {
		                                _ = Volume.__safeDI_Volume_4ED582B2CE95B79B.self // If this line does not compile, compile the code SafeDI generates for module Mid into Mid: under Bazel, add Mid’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Volume(__safeDI_shelfBuilder: __safeDI_shelfBuilder_Volume(), __safeDI_storeBuilder: __safeDI_storeBuilder_Volume())
		                            }
		                            let volumeBuilder = Instantiator<Volume>(__safeDI_volumeBuilder)
		                            return DefaultStore(volumeBuilder: volumeBuilder)
		                        }
		                        let store: any Store = __safeDI_store()
		                        return store
		                    }
		                    @inline(never) func __safeDI_storeBuilder_Volume() -> Volume.__safeDI_StoreCarrier<any Store> {
		                        .init(chapter: __safeDI_storeBuilder_Chapter())
		                    }
		                    @inline(never) func __safeDI_storeBuilder_Chapter() -> Chapter.__safeDI_StoreCarrier<any Store> {
		                        .init(store: { __safeDI_storeBuilder_Chapter_store() })
		                    }
		                    return Volume(__safeDI_shelfBuilder: __safeDI_shelfBuilder_Volume(), __safeDI_storeBuilder: __safeDI_storeBuilder_Volume())
		                }
		                let volume: Volume = __safeDI_volume()
		                return DefaultService(book: book, chapter: chapter, volume: volume)
		            }
		            let service: any Service = __safeDI_service()
		            return service
		        }
		        @inline(never) func __safeDI_serviceBuilder_Book() -> Book.__safeDI_ServiceCarrier<any Service> {
		            .init(pageBuilder: __safeDI_serviceBuilder_Page())
		        }
		        @inline(never) func __safeDI_storeBuilder_Chapter_store() -> any Store {
		            @inline(never) func __safeDI_store() -> DefaultStore {
		                @inline(never) func __safeDI_volumeBuilder() -> Volume {
		                    _ = Volume.__safeDI_Volume_4ED582B2CE95B79B.self // If this line does not compile, compile the code SafeDI generates for module Mid into Mid: under Bazel, add Mid’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Volume(__safeDI_shelfBuilder: __safeDI_shelfBuilder_Volume(), __safeDI_storeBuilder: __safeDI_storeBuilder_Volume())
		                }
		                let volumeBuilder = Instantiator<Volume>(__safeDI_volumeBuilder)
		                return DefaultStore(volumeBuilder: volumeBuilder)
		            }
		            let store: any Store = __safeDI_store()
		            return store
		        }
		        @inline(never) func __safeDI_shelfBuilder_Volume() -> Volume.__safeDI_ShelfCarrier<any Shelf> {
		            .init(shelf: { scope_chapter in
		                let shelf: any Shelf = DefaultShelf()
		                return shelf
		            })
		        }
		        @inline(never) func __safeDI_storeBuilder_Volume() -> Volume.__safeDI_StoreCarrier<any Store> {
		            .init(chapter: __safeDI_storeBuilder_Chapter())
		        }
		        @inline(never) func __safeDI_storeBuilder_Chapter() -> Chapter.__safeDI_StoreCarrier<any Store> {
		            .init(store: { __safeDI_storeBuilder_Chapter_store() })
		        }
		        @inline(never) func __safeDI_serviceBuilder_Page() -> Page.__safeDI_ServiceCarrier<any Service> {
		            .init(service: { __safeDI_serviceBuilder_Page_service() })
		        }
		        @inline(never) func __safeDI_page() -> Page {
		            _ = Page.__safeDI_Page_CC6D10F1397D8E8C.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Page(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Page())
		        }
		        let page: Page = __safeDI_page()
		        self.init(page: page)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_CBF29CE484222325 {}
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsCycleReentryErrorAtFillsReaders_whenFillEntersCycleAtFunctionWhosePlacesTakeDifferentCycleParameters() async {
		// `api`'s fill enters the cycle of `Join` and `Join2` at `Join`, whose function takes `cache` at the place nothing of
		// the cycle is above and nothing at the place beneath `Join2`, which declares it. Nothing of the cycle is above the
		// step from `Live`, so the fold reads the first place's parameters, and the run reports what `Live` and `Reader`
		// receive across the cycle of `Screen` and `Step`, as 2.4.6 does.
		let modules = Self.modules(
			core: """
			import SafeDI

			public protocol Api {}

			@Instantiable
			public final class Cache: Instantiable {
				public init() {}
			}

			@Instantiable(generateDependencyTree: true)
			public final class Home: Instantiable {
				init(screen: Screen) {
					self.screen = screen
				}

				@Instantiated let screen: Screen
			}

			@Instantiable
			public final class Screen: Instantiable {
				init(cache: Cache, stepBuilder: Instantiator<Step>) {
					self.cache = cache
					self.stepBuilder = stepBuilder
				}

				@Instantiated let cache: Cache
				@Instantiated let stepBuilder: Instantiator<Step>
			}

			@Instantiable
			public final class Step: Instantiable {
				init(api: any Api, screenBuilder: Instantiator<Screen>) {
					self.api = api
					self.screenBuilder = screenBuilder
				}

				@Instantiated let api: any Api
				@Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
			mid: """
			import Core
			import SafeDI
			""",
			app: """
			import Core
			import Mid
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
				public init(cache: Cache, joinBuilder: Instantiator<Join>, yBuilder: Instantiator<Y>) {
					self.cache = cache
					self.joinBuilder = joinBuilder
					self.yBuilder = yBuilder
				}

				@Received let cache: Cache
				@Instantiated let joinBuilder: Instantiator<Join>
				@Instantiated let yBuilder: Instantiator<Y>
			}

			@Instantiable
			public final class Y: Instantiable {
				public init(join2Builder: Instantiator<Join2>) {
					self.join2Builder = join2Builder
				}

				@Instantiated let join2Builder: Instantiator<Join2>
			}

			@Instantiable
			public final class Reader: Instantiable {
				public init(cache: Cache) {
					self.cache = cache
				}

				@Received let cache: Cache
			}

			@Instantiable
			public final class Join: Instantiable {
				public init(reader: Reader, join2Builder: Instantiator<Join2>, bBuilder: Instantiator<B>) {
					self.reader = reader
					self.join2Builder = join2Builder
					self.bBuilder = bBuilder
				}

				@Instantiated let reader: Reader
				@Instantiated let join2Builder: Instantiator<Join2>
				@Instantiated let bBuilder: Instantiator<B>
			}

			@Instantiable
			public final class Join2: Instantiable {
				public init(cache: Cache, joinBuilder: Instantiator<Join>) {
					self.cache = cache
					self.joinBuilder = joinBuilder
				}

				@Instantiated let cache: Cache
				@Instantiated let joinBuilder: Instantiator<Join>
			}

			@Instantiable
			public final class B: Instantiable {
				public init(homeBuilder: Instantiator<Home>) {
					self.homeBuilder = homeBuilder
				}

				@Instantiated let homeBuilder: Instantiator<Home>
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(home: Home) {
					self.home = home
				}

				@Instantiated let home: Home
			}
			""",
		)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["AppTypes.swift"]):13:2: error: `Live` receives `cache: Cache`, which `Screen` declares between where `Screen` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI hands the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Core` or a module it lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):26:2: note: `Screen` declares `cache: Cache` here.
			\(fixtures["App"]!["AppTypes.swift"]):33:2: error: `Reader` receives `cache: Cache`, which `Screen` declares between where `Screen` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI hands the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Core` or a module it lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):26:2: note: `Screen` declares `cache: Cache` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsCycleReentryErrorAtFillsReaders_whenFillEntersCycleWhoseMembersAreAboveTheCallAtFunctionWhosePlacesTakeDifferentCycleParameters() async {
		// As above, but `Root` builds `Join` too, so the `Home` that `B` calls is beneath `Join`, and `Live`, `B` and that
		// call are members of `Join`'s cycle. Inside the fill only `Live`, its root, is a member above the step into `Join`,
		// so every place of `Join` the step can build ends with `Live`, and each of those takes `cache`: the run reports what
		// `Live` and `Reader` receive across the cycle of `Screen` and `Step`, as 2.4.6 does.
		let modules = Self.modules(
			core: """
			import SafeDI

			public protocol Api {}

			@Instantiable
			public final class Cache: Instantiable {
				public init() {}
			}

			@Instantiable(generateDependencyTree: true)
			public final class Home: Instantiable {
				init(screen: Screen) {
					self.screen = screen
				}

				@Instantiated let screen: Screen
			}

			@Instantiable
			public final class Screen: Instantiable {
				init(cache: Cache, stepBuilder: Instantiator<Step>) {
					self.cache = cache
					self.stepBuilder = stepBuilder
				}

				@Instantiated let cache: Cache
				@Instantiated let stepBuilder: Instantiator<Step>
			}

			@Instantiable
			public final class Step: Instantiable {
				init(api: any Api, screenBuilder: Instantiator<Screen>) {
					self.api = api
					self.screenBuilder = screenBuilder
				}

				@Instantiated let api: any Api
				@Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
			mid: """
			import Core
			import SafeDI
			""",
			app: """
			import Core
			import Mid
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
				public init(cache: Cache, joinBuilder: Instantiator<Join>, yBuilder: Instantiator<Y>) {
					self.cache = cache
					self.joinBuilder = joinBuilder
					self.yBuilder = yBuilder
				}

				@Received let cache: Cache
				@Instantiated let joinBuilder: Instantiator<Join>
				@Instantiated let yBuilder: Instantiator<Y>
			}

			@Instantiable
			public final class Y: Instantiable {
				public init(join2Builder: Instantiator<Join2>) {
					self.join2Builder = join2Builder
				}

				@Instantiated let join2Builder: Instantiator<Join2>
			}

			@Instantiable
			public final class Reader: Instantiable {
				public init(cache: Cache) {
					self.cache = cache
				}

				@Received let cache: Cache
			}

			@Instantiable
			public final class Join: Instantiable {
				public init(reader: Reader, join2Builder: Instantiator<Join2>, bBuilder: Instantiator<B>) {
					self.reader = reader
					self.join2Builder = join2Builder
					self.bBuilder = bBuilder
				}

				@Instantiated let reader: Reader
				@Instantiated let join2Builder: Instantiator<Join2>
				@Instantiated let bBuilder: Instantiator<B>
			}

			@Instantiable
			public final class Join2: Instantiable {
				public init(cache: Cache, joinBuilder: Instantiator<Join>) {
					self.cache = cache
					self.joinBuilder = joinBuilder
				}

				@Instantiated let cache: Cache
				@Instantiated let joinBuilder: Instantiator<Join>
			}

			@Instantiable
			public final class B: Instantiable {
				public init(homeBuilder: Instantiator<Home>) {
					self.homeBuilder = homeBuilder
				}

				@Instantiated let homeBuilder: Instantiator<Home>
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(cache: Cache, join: Join, home: Home) {
					self.cache = cache
					self.join = join
					self.home = home
				}

				@Instantiated let cache: Cache
				@Instantiated let join: Join
				@Instantiated let home: Home
			}
			""",
		)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["AppTypes.swift"]):13:2: error: `Live` receives `cache: Cache`, which `Screen` declares between where `Screen` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI hands the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Core` or a module it lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):26:2: note: `Screen` declares `cache: Cache` here.
			\(fixtures["App"]!["AppTypes.swift"]):33:2: error: `Reader` receives `cache: Cache`, which `Screen` declares between where `Screen` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI hands the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Core` or a module it lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):26:2: note: `Screen` declares `cache: Cache` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsCycleReentryErrorAtFillsReaders_whenFillReachesAnotherMemberOfCycleBeforeEnteringFunctionWhosePlacesTakeDifferentCycleParameters() async {
		// As the first graph, but `B` also calls the seam `Other`, which `Live` fills too: inside `api`'s fill of `Home`,
		// `Live` is built again beneath `Other`'s call, a member of `Join`'s cycle other than the fill's root, before its
		// step into `Join`. Which place that step builds follows the members above it inside the innermost fill on the path,
		// which the fold keeps on each path, so the errors name `Join2`'s `cache` on that path as 2.4.6 does, beside the
		// first graph's.
		let modules = Self.modules(
			core: """
			import SafeDI

			public protocol Api {}

			@Instantiable
			public final class Cache: Instantiable {
				public init() {}
			}

			@Instantiable(generateDependencyTree: true)
			public final class Home: Instantiable {
				init(screen: Screen) {
					self.screen = screen
				}

				@Instantiated let screen: Screen
			}

			@Instantiable
			public final class Screen: Instantiable {
				init(cache: Cache, stepBuilder: Instantiator<Step>) {
					self.cache = cache
					self.stepBuilder = stepBuilder
				}

				@Instantiated let cache: Cache
				@Instantiated let stepBuilder: Instantiator<Step>
			}

			@Instantiable
			public final class Step: Instantiable {
				init(api: any Api, screenBuilder: Instantiator<Screen>) {
					self.api = api
					self.screenBuilder = screenBuilder
				}

				@Instantiated let api: any Api
				@Instantiated let screenBuilder: Instantiator<Screen>
			}

			@Instantiable(generateDependencyTree: true)
			public final class Other: Instantiable {
				init(api: any Api) {
					self.api = api
				}

				@Instantiated let api: any Api
			}
			""",
			mid: """
			import Core
			import SafeDI
			""",
			app: """
			import Core
			import Mid
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
				public init(cache: Cache, joinBuilder: Instantiator<Join>, yBuilder: Instantiator<Y>) {
					self.cache = cache
					self.joinBuilder = joinBuilder
					self.yBuilder = yBuilder
				}

				@Received let cache: Cache
				@Instantiated let joinBuilder: Instantiator<Join>
				@Instantiated let yBuilder: Instantiator<Y>
			}

			@Instantiable
			public final class Y: Instantiable {
				public init(join2Builder: Instantiator<Join2>) {
					self.join2Builder = join2Builder
				}

				@Instantiated let join2Builder: Instantiator<Join2>
			}

			@Instantiable
			public final class Reader: Instantiable {
				public init(cache: Cache) {
					self.cache = cache
				}

				@Received let cache: Cache
			}

			@Instantiable
			public final class Join: Instantiable {
				public init(reader: Reader, join2Builder: Instantiator<Join2>, bBuilder: Instantiator<B>) {
					self.reader = reader
					self.join2Builder = join2Builder
					self.bBuilder = bBuilder
				}

				@Instantiated let reader: Reader
				@Instantiated let join2Builder: Instantiator<Join2>
				@Instantiated let bBuilder: Instantiator<B>
			}

			@Instantiable
			public final class Join2: Instantiable {
				public init(cache: Cache, joinBuilder: Instantiator<Join>) {
					self.cache = cache
					self.joinBuilder = joinBuilder
				}

				@Instantiated let cache: Cache
				@Instantiated let joinBuilder: Instantiator<Join>
			}

			@Instantiable
			public final class B: Instantiable {
				public init(homeBuilder: Instantiator<Home>, otherBuilder: Instantiator<Other>) {
					self.homeBuilder = homeBuilder
					self.otherBuilder = otherBuilder
				}

				@Instantiated let homeBuilder: Instantiator<Home>
				@Instantiated let otherBuilder: Instantiator<Other>
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(home: Home) {
					self.home = home
				}

				@Instantiated let home: Home
			}
			""",
		)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["AppTypes.swift"]):13:2: error: `Live` receives `cache: Cache`, which `Join2` declares on the path from the builder for `Other`’s `api: any Api` (`api` of `apiBuilder`) to the call by which `B` instantiates `Other` again (`otherBuilder`) and `Reader` declares on the path from the builder for `Other`’s `api: any Api` (`api` of `apiBuilder`) to the call by which `B` instantiates `Other` again (`otherBuilder`), but that call passes the builder on as module `App` fills it, which cannot hand it `Join2`’s and `Reader`’s values. Declare `@Received let cache: Cache` on `Other`, with `cache` declared on every route to `Other`, so SafeDI hands it to the builder; receive it only if available on `Other` and `Live`, with `@Received(onlyIfAvailable: true) let cache: Cache?`; or declare an @Instantiable type that fulfills `Api` in module `Core` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["AppTypes.swift"]):33:2: note: `Reader` declares `cache: Cache` here.
			\(fixtures["App"]!["AppTypes.swift"]):56:2: note: `Join2` declares `cache: Cache` here.
			\(fixtures["App"]!["AppTypes.swift"]):13:2: error: `Live` receives `cache: Cache`, which `Screen` declares between where `Screen` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI hands the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Core` or a module it lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):26:2: note: `Screen` declares `cache: Cache` here.
			\(fixtures["App"]!["AppTypes.swift"]):33:2: error: `Reader` receives `cache: Cache`, which `Join2` declares on the path from the builder for `Other`’s `api: any Api` (`api` of `apiBuilder`) to the call by which `B` instantiates `Other` again (`otherBuilder`) and `Reader` declares on the path from the builder for `Other`’s `api: any Api` (`api` of `apiBuilder`) to the call by which `B` instantiates `Other` again (`otherBuilder`), but that call passes the builder on as module `App` fills it, which cannot hand it `Join2`’s and `Reader`’s values. Declare `@Received let cache: Cache` on `Other`, with `cache` declared on every route to `Other`, so SafeDI hands it to the builder; receive it only if available on `Other` and `Reader`, with `@Received(onlyIfAvailable: true) let cache: Cache?`; or declare an @Instantiable type that fulfills `Api` in module `Core` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["AppTypes.swift"]):33:2: note: `Reader` declares `cache: Cache` here.
			\(fixtures["App"]!["AppTypes.swift"]):56:2: note: `Join2` declares `cache: Cache` here.
			\(fixtures["App"]!["AppTypes.swift"]):33:2: error: `Reader` receives `cache: Cache`, which `Screen` declares between where `Screen` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI hands the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Core` or a module it lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):26:2: note: `Screen` declares `cache: Cache` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Core`, `Mid` above it, and `App` above both, in one package, whose roots' initializers take no argument.
	private static func modules(core: String, mid: String, app: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContentByFilePath: ["CoreTypes.swift": core]),
			ModuleFixture(name: "Mid", packageName: "Shop", swiftFileContentByFilePath: ["MidTypes.swift": mid], dependencies: ["Core"]),
			ModuleFixture(
				name: "App",
				packageName: "Shop",
				swiftFileContentByFilePath: ["AppTypes.swift": app].merging(plainDependencyTreeInitializersConfiguration) { first, _ in first },
				dependencies: ["Core", "Mid"],
			),
		]
	}
}
