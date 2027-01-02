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
		        @inline(never) func __safeDI_loggerBuilder() -> __safeDI_Core_Page.__safeDI_LoggerCarrier<any Logger> {
		            .init(logger: { __safeDI_logger() })
		        }
		        @inline(never) func __safeDI_logger() -> DefaultLogger {
		            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		            return DefaultLogger(aBuilder: aBuilder)
		        }
		        @inline(never) func __safeDI_aBuilder() -> A {
		            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
		            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
		            return A(bBuilder: bBuilder, cBuilder: cBuilder)
		        }
		        @inline(never) func __safeDI_bBuilder() -> B {
		            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		            return B(aBuilder: aBuilder)
		        }
		        @inline(never) func __safeDI_cBuilder() -> C {
		            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		            return C(aBuilder: aBuilder)
		        }
		        @inline(never) func __safeDI_serviceBuilder() -> __safeDI_Core_Page.__safeDI_ServiceCarrier<any Service> {
		            .init(service: { values_logger in __safeDI_service() })
		        }
		        @inline(never) func __safeDI_service() -> DefaultService {
		            let book: Book = __safeDI_book()
		            return DefaultService(book: book)
		        }
		        @inline(never) func __safeDI_book() -> Book {
		            _ = Book.__safeDI_Book_5BCE87B5B8CC6925.self // If this line does not compile, compile the code SafeDI generates for module Mid into Mid: under Bazel, add Mid’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Book(__safeDI_loggerBuilder: __safeDI_loggerBuilder_(), __safeDI_serviceBuilder: __safeDI_serviceBuilder_())
		        }
		        @inline(never) func __safeDI_serviceBuilder_() -> __safeDI_Mid_Book.__safeDI_ServiceCarrier<any Service> {
		            .init(pageBuilder: __safeDI_serviceBuilder())
		        }
		        @inline(never) func __safeDI_loggerBuilder_() -> __safeDI_Mid_Book.__safeDI_LoggerCarrier<any Logger> {
		            .init(pageBuilder: __safeDI_loggerBuilder())
		        }
		        @inline(never) func __safeDI_page() -> Page {
		            _ = Page.__safeDI_Page_F20981E1730A4006.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Page(__safeDI_loggerBuilder: __safeDI_loggerBuilder(), __safeDI_serviceBuilder: __safeDI_serviceBuilder())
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
		        @inline(never) func __safeDI_serviceBuilder() -> __safeDI_Core_Page.__safeDI_ServiceCarrier<any Service> {
		            .init(service: { __safeDI_service() })
		        }
		        @inline(never) func __safeDI_service() -> DefaultService {
		            let book: Book = __safeDI_book()
		            let chapter: Chapter = __safeDI_chapter()
		            let volume: Volume = __safeDI_volumeBuilder()
		            return DefaultService(book: book, chapter: chapter, volume: volume)
		        }
		        @inline(never) func __safeDI_book() -> Book {
		            _ = Book.__safeDI_Book_15E1E888FD9DDFFA.self // If this line does not compile, compile the code SafeDI generates for module Mid into Mid: under Bazel, add Mid’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Book(__safeDI_serviceBuilder: __safeDI_serviceBuilder_())
		        }
		        @inline(never) func __safeDI_serviceBuilder_() -> __safeDI_Mid_Book.__safeDI_ServiceCarrier<any Service> {
		            .init(pageBuilder: __safeDI_serviceBuilder())
		        }
		        @inline(never) func __safeDI_chapter() -> Chapter {
		            _ = Chapter.__safeDI_Chapter_C2B4DD008D11C74A.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Chapter(__safeDI_storeBuilder: __safeDI_storeBuilder())
		        }
		        @inline(never) func __safeDI_storeBuilder() -> __safeDI_Core_Chapter.__safeDI_StoreCarrier<any Store> {
		            .init(store: { __safeDI_store() })
		        }
		        @inline(never) func __safeDI_store() -> DefaultStore {
		            let volumeBuilder = Instantiator<Volume>(__safeDI_volumeBuilder)
		            return DefaultStore(volumeBuilder: volumeBuilder)
		        }
		        @inline(never) func __safeDI_volumeBuilder() -> Volume {
		            _ = Volume.__safeDI_Volume_4ED582B2CE95B79B.self // If this line does not compile, compile the code SafeDI generates for module Mid into Mid: under Bazel, add Mid’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Volume(__safeDI_shelfBuilder: __safeDI_shelfBuilder(), __safeDI_storeBuilder: __safeDI_storeBuilder_())
		        }
		        @inline(never) func __safeDI_storeBuilder_() -> __safeDI_Mid_Volume.__safeDI_StoreCarrier<any Store> {
		            .init(chapter: __safeDI_storeBuilder())
		        }
		        @inline(never) func __safeDI_shelfBuilder() -> __safeDI_Mid_Volume.__safeDI_ShelfCarrier<any Shelf> {
		            .init(shelf: { values_chapter in DefaultShelf() })
		        }
		        @inline(never) func __safeDI_page() -> Page {
		            _ = Page.__safeDI_Page_CC6D10F1397D8E8C.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Page(__safeDI_serviceBuilder: __safeDI_serviceBuilder())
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
		let modules = Self.homeFilledByLoopOfJoins(home: .stepBuilderBesideCache)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["AppTypes.swift"]):13:2: error: `Live` receives `cache: Cache`, which `Screen` declares between where `Home` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI can hand the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the `cache` of an earlier level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or move `Live` and the types it instantiates to module `Core` or a module that `Core` lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):24:2: note: `Screen` declares `cache: Cache` here.
			\(fixtures["App"]!["AppTypes.swift"]):33:2: error: `Reader` receives `cache: Cache`, which `Screen` declares between where `Home` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI can hand the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the `cache` of an earlier level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or move `Live` and the types it instantiates to module `Core` or a module that `Core` lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):24:2: note: `Screen` declares `cache: Cache` here.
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
		let modules = Self.homeFilledByLoopOfJoins(rootBuildsJoin: true, home: .stepBuilderBesideCache)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["AppTypes.swift"]):13:2: error: `Live` receives `cache: Cache`, which `Screen` declares between where `Home` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI can hand the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the `cache` of an earlier level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or move `Live` and the types it instantiates to module `Core` or a module that `Core` lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):24:2: note: `Screen` declares `cache: Cache` here.
			\(fixtures["App"]!["AppTypes.swift"]):33:2: error: `Reader` receives `cache: Cache`, which `Screen` declares between where `Home` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI can hand the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the `cache` of an earlier level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or move `Live` and the types it instantiates to module `Core` or a module that `Core` lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):24:2: note: `Screen` declares `cache: Cache` here.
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
		let modules = Self.homeFilledByLoopOfJoins(loopCallsOther: true, home: .stepBuilderBesideCache)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["AppTypes.swift"]):13:2: error: `Live` receives `cache: Cache`, which `Screen` declares between where `Home` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI can hand the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the `cache` of an earlier level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or move `Live` and the types it instantiates to module `Core` or a module that `Core` lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):24:2: note: `Screen` declares `cache: Cache` here.
			\(fixtures["App"]!["AppTypes.swift"]):33:2: error: `Reader` receives `cache: Cache`, which `Screen` declares between where `Home` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI can hand the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the `cache` of an earlier level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or move `Live` and the types it instantiates to module `Core` or a module that `Core` lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):24:2: note: `Screen` declares `cache: Cache` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [(false, false), (true, false), (false, true)], [Home.screen, .step, .stepBesideCache])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillsReadersValueOfTheirLevel_whenFillEntersCycleAndEveryScreenHasALevel(graph: (rootBuildsJoin: Bool, loopCallsOther: Bool), home: Home) async throws {
		// The three graphs above, where no `Step` gets the level of `Home`’s `cache`: each `Screen` has a level, which hands its `cache` to `Live` and
		// the first `Reader` of the `Step` it builds, and `Join2`’s goes to the readers beneath it.
		let modules = Self.homeFilledByLoopOfJoins(rootBuildsJoin: graph.rootBuildsJoin, loopCallsOther: graph.loopCallsOther, home: home)
		let oneModule = [ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: Dictionary(uniqueKeysWithValues: modules.compactMap { module in
			module.swiftFileContentByFilePath["\(module.name)Types.swift"].map { source in
				("\(module.name)Types.swift", source.replacingOccurrences(of: "import Core\n", with: "").replacingOccurrences(of: "import Mid\n", with: "").replacingOccurrences(of: "(generateDependencyTree: true)", with: ""))
			}
		}))]
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: "loop-of-joins", modules: modules, oneModule: oneModule, probe: "Root()", limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsHoleFillReceivesCycleLabelError_whenLibrarysFillEntersItsLoopAtTypesThatTakeDifferentValues() async {
		// `App` is a library too: its `Second` has the place `open`. `Live` builds both types of the loop, and only the loop's
		// function for `First` takes `cache` where nothing in the loop has declared it yet.
		let modules = Self.homeFilledByLoopOfLibrary(live: ["firstBuilder: Instantiator<First>", "secondBuilder: Instantiator<Second>"], second: "cache: Cache")
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["AppTypes.swift"]):31:2: error: `Reader` receives `cache: Cache`, which `Screen` declares between where `Home` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI can hand the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the `cache` of an earlier level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or move `Live` and the types it instantiates to module `Core` or a module that `Core` lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):20:2: note: `Screen` declares `cache: Cache` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	/// `Live` declares the `cache` that the `First` it builds takes, and the `Second` it builds has one of its own. One of the
	/// two has the place `open`, which the app fills with a type that reads `cache` or reads nothing. `Third` closes the loop on both of
	/// them, or on `First` alone, so that the loop has one way round.
	@Test(arguments: [("First", false), ("First", true), ("Second", false), ("Second", true)].flatMap { place in [false, true].map { (owner: place.0, isFilledByReaderOfCache: place.1, hasOneWayRound: $0) } }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSameValuesAsOneModule_whenLibrarysFillEntersItsLoopAtTypesThatTakeDifferentValuesAndLeavesPlaceOpen(place: (owner: String, isFilledByReaderOfCache: Bool, hasOneWayRound: Bool), reversed: Bool) async throws {
		let app = Self.appFillingPlaceInLoopOfLibrarysFill(placeOwner: place.owner, fillReadsCache: place.isFilledByReaderOfCache, hasOneWayRound: place.hasOneWayRound)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsHoleFillReceivesCycleLabelError_whenEachTypeOfLibrarysLoopInItsFillReadsTheLabel() async {
		// `App` is a library too: its `Second` has the place `open`. `First` and `Second` build each other through `Third`, and
		// each builds a `Reader` of the `cache` that `Screen` declares above the fill.
		let modules = Self.homeFilledByLoopOfLibrary(live: ["firstBuilder: Instantiator<First>"], second: "reader: Reader")
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["AppTypes.swift"]):30:2: error: `Reader` receives `cache: Cache`, which `Screen` declares between where `Home` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI can hand the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the `cache` of an earlier level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or move `Live` and the types it instantiates to module `Core` or a module that `Core` lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):20:2: note: `Screen` declares `cache: Cache` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsCycleReentryErrorAtFillsReader_whenFillEntersLoopWhoseMemberDeclaresLabelOnSomeWaysOnly() async {
		// `T0` opens `T1` directly and by way of `T3`, which declares `cache`, and `T1` leads back to `T0`. So `T1`’s reader gets
		// `Screen`’s `cache` on the first way and `T3`’s on the second: only the first is what the error is about.
		let modules = Self.homeFilledByLibrary(places: ["Api"], types: [
			("Live", ["t0Builder: Instantiator<T0>"]),
			("Reader", ["received cache: Cache"]),
			("T0", ["t3Builder: Instantiator<T3>", "t1Builder: Instantiator<T1>"]),
			("T1", ["reader: Reader", "t1Builder: Instantiator<T1>", "t0Builder: Instantiator<T0>", "homeBuilder: Instantiator<Home>"]),
			("T2", ["t1Builder: Instantiator<T1>", "reader: Reader", "open: any Open", "t0Builder: Instantiator<T0>"]),
			("T3", ["cache: Cache", "homeBuilder: Instantiator<Home>", "t2Builder: Instantiator<T2>"]),
			("Root", ["home: Home"]),
		])
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["AppTypes.swift"]):15:2: error: `Reader` receives `cache: Cache`, which `Screen` declares between where `Home` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI can hand the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the `cache` of an earlier level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or move `Live` and the types it instantiates to module `Core` or a module that `Core` lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):20:2: note: `Screen` declares `cache: Cache` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsCycleReentryErrorAtFillsReaders_whenTwoFillsEnterLoopWithTwoWaysRoundAtDifferentTypes() async {
		// `Api`’s fill enters the loop of `First`, `Second` and `Between` at `First`, `Other`’s fill at `Second`, which declares
		// `cache`. So the function of `First` takes `cache` from outside at one place and not at the other, and as two ways lead
		// round the loop, the types above don’t say which place a step into it builds: the values of both count.
		let modules = Self.homeFilledByLibrary(places: ["Api", "Other"], types: [
			("Live", ["received cache: Cache", "firstBuilder: Instantiator<First>"]),
			("LiveOther", ["secondBuilder: Instantiator<Second>"]),
			("Reader", ["received cache: Cache"]),
			("Between", ["firstBuilder: Instantiator<First>"]),
			("First", ["reader: Reader", "secondBuilder: Instantiator<Second>", "betweenBuilder: Instantiator<Between>"]),
			("Second", ["cache: Cache", "firstBuilder: Instantiator<First>", "lastBuilder: Instantiator<Last>", "open: any Open"]),
			("Last", ["homeBuilder: Instantiator<Home>"]),
			("Root", ["cache: Cache", "last: Last", "home: Home"]),
		])
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["AppTypes.swift"]):9:2: error: `Live` receives `cache: Cache`, which `Screen` declares between where `Home` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI can hand the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the `cache` of an earlier level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or move `Live` and the types it instantiates to module `Core` or a module that `Core` lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):21:2: note: `Screen` declares `cache: Cache` here.
			\(fixtures["App"]!["AppTypes.swift"]):22:2: error: `Reader` receives `cache: Cache`, which `Screen` declares between where `Home` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI can hand the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the `cache` of an earlier level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or move `Live` and the types it instantiates to module `Core` or a module that `Core` lists among its SafeDI dependencies.
			\(fixtures["Core"]!["CoreTypes.swift"]):21:2: note: `Screen` declares `cache: Cache` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	/// `Live` fills `Step`’s place and leads to `Table`, which builds itself again through `Urn`. Every `Door` leads to every `Gate`, and
	/// each of those to `Table`, whose function so has a place for each pair of them and takes every cup at each. It lists a cup
	/// once, not once for each place.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_listsEachValueOncePerFunction_whenPlacesOfFunctionsInFillsLoopAndTheirValuesGrow() async throws {
		var steps = [[Int]]()
		for gateCount in [2, 4, 8] {
			var stepsOfGates = [Int]()
			for cupCount in [2, 4, 8] {
				let modules = Self.homeFilledByTableBeneathGates(gateCount: gateCount, cupCount: cupCount)
				let work = GenerationWorkTotals()
				var files = [URL]()
				defer { filesToDelete += files }
				// The walk that the fold is compared with visits every route, which is no work of SafeDI’s.
				_ = try await FulfillmentFoldChecks.$comparesFoldWithWalk.withValue(false) {
					try await GenerationWork.$observer.withValue(work.observer) {
						try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
					}
				}
				stepsOfGates.append(work.recorded.reduce(0) { $1.step == .makingStatesInsideFills ? $0 + $1.elementCount : $0 })
			}
			steps.append(stepsOfGates)
		}
		#expect(steps == [[126, 162, 234], [222, 274, 378], [510, 594, 762]])
	}

	// MARK: Private

	/// `homeFilledByLibrary`, where `Live` makes the cups that `Table`’s `Reader` receives and leads to `Table`, `Urn` and every door.
	/// There are as many doors as gates. `Urn` makes cups of its own, so `Table` takes the cups wherever it stands beneath no `Urn`,
	/// and none beneath one.
	private static func homeFilledByTableBeneathGates(gateCount: Int, cupCount: Int) -> [ModuleFixture] {
		let cups: [String] = (0..<cupCount).map { "cup\($0): Cup\($0)" }
		let gateBuilders: [String] = (0..<gateCount).map { "gate\($0)Builder: Instantiator<Gate\($0)>" }
		let doorBuilders: [String] = (0..<gateCount).map { "door\($0)Builder: Instantiator<Door\($0)>" }
		let tableBuilder = "tableBuilder: Instantiator<Table>"
		let urnBuilder = "urnBuilder: Instantiator<Urn>"
		var types: [(name: String, properties: [String])] = [
			("Live", cups + [tableBuilder, urnBuilder] + doorBuilders),
			("Reader", cups.map { "received \($0)" }),
			("Table", ["reader: Reader", "open: any Open", "homeBuilder: Instantiator<Home>", urnBuilder] + doorBuilders),
			("Urn", cups + [tableBuilder]),
			("Root", ["home: Home"]),
		]
		types += (0..<gateCount).map { ("Door\($0)", gateBuilders) }
		types += (0..<gateCount).map { ("Gate\($0)", [tableBuilder]) }
		types += (0..<cupCount).map { ("Cup\($0)", []) }
		return homeFilledByLibrary(places: ["Api"], types: types)
	}

	private var filesToDelete: [URL]

	private static func appFillingPlaceInLoopOfLibrarysFill(placeOwner: String, fillReadsCache: Bool, hasOneWayRound: Bool) -> LibraryOwnTreeApp {
		let place = "@Instantiated public let open: any Open"
		func type(_ name: String, arguments: String? = nil, conformances: String = "", _ declarations: [String] = []) -> String {
			seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: conformances)
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable\(arguments.map { "(\($0))" } ?? "")\n")
		}
		return LibraryOwnTreeApp(
			name: "place-in-loop-of-librarys-fill",
			text: """
			// module: Core package: Shop
			public protocol Api: AnyObject {}
			\(type("Cache"))
			\(type("Home", arguments: "generateDependencyTree: true", ["@Instantiated public let screen: Screen"]))
			\(type("Screen", ["@Instantiated public let cache: Cache", "@Instantiated public let stepBuilder: Instantiator<Step>"]))
			\(type("Step", ["@Instantiated public let api: any Api", "@Instantiated public let screenBuilder: Instantiator<Screen>"]))
			// module: Stalls package: Shop
			import Core
			public protocol Open: AnyObject {}
			\(type("Live", arguments: "fulfillingAdditionalTypes: [(any Api).self]", conformances: ", Api", ["@Instantiated public let cache: Cache", "@Instantiated public let firstBuilder: Instantiator<First>", "@Instantiated public let secondBuilder: Instantiator<Second>"]))
			\(type("First", ["@Instantiated public let reader: Reader", "@Instantiated public let secondBuilder: Instantiator<Second>"] + (placeOwner == "First" ? [place] : [])))
			\(type("Second", ["@Instantiated public let cache: Cache", "@Instantiated public let thirdBuilder: Instantiator<Third>"] + (placeOwner == "Second" ? [place] : [])))
			\(type("Reader", ["@Received public let cache: Cache"]))
			\(type("Third", (hasOneWayRound ? [] : ["@Instantiated public let secondBuilder: Instantiator<Second>"]) + ["@Instantiated public let firstBuilder: Instantiator<First>", "@Instantiated public let homeBuilder: Instantiator<Home>"]))
			\(type("Mall", arguments: "generateDependencyTree: true", ["@Instantiated public let home: Home"]))
			// module: App package: Shop
			import Core
			import Stalls
			\(type("Lamp", arguments: "fulfillingAdditionalTypes: [(any Open).self]", conformances: ", Open", fillReadsCache ? ["@Received public let cache: Cache"] : []))
			\(type("Root", arguments: "isRoot: true", ["@Instantiated public let mall: Mall"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
	}

	/// An initializer that takes `properties`, and the declarations that instantiate them.
	private static func declarations(_ properties: [String]) -> String {
		let labels = properties.map { $0.prefix { $0 != ":" } }
		return "\tpublic init(\(properties.joined(separator: ", "))) { \(labels.map { "self.\($0) = \($0)" }.joined(separator: "; ")) }\n"
			+ properties.map { "\t@Instantiated let \($0)" }.joined(separator: "\n")
	}

	/// What `Core`'s `Home` builds. `Screen` declares `cache`, and builds the `Step` with the place that `App` fills.
	enum Home: CaseIterable {
		/// Every `Step` is beneath a `Screen`, whose level hands its `cache`.
		case screen
		/// The first `Step` is beneath none, and the fill there reads the `cache` that `Root` makes. A `Screen` further down has a
		/// level of its own.
		case step
		/// The first `Step` is beneath the `cache` of `Home`, and each `Screen` has a level of its own.
		case stepBesideCache
		/// `Home` hands every `Step` the level that holds its `cache`, whichever `Screen` builds it, since the builders of `Home`
		/// and `Screen` call one function.
		case stepBuilderBesideCache

		var properties: [String] {
			switch self {
			case .screen: ["screen: Screen"]
			case .step: ["step: Step"]
			case .stepBesideCache: ["cache: Cache", "step: Step"]
			case .stepBuilderBesideCache: ["cache: Cache", "stepBuilder: Instantiator<Step>"]
			}
		}

		var needsCacheOfRoot: Bool {
			self == .step
		}
	}

	/// `Core`'s `Home`, whose `Screen` and `Step` build each other, and `App`, whose `Live` fills `Step`'s `api` and enters the
	/// loop of `Join` and `Join2`, which declares a `cache` of its own. `B`, which `Join` builds, calls `Home` again and, where
	/// `loopCallsOther`, `Core`'s `Other`, whose place `Live` fills too.
	private static func homeFilledByLoopOfJoins(rootBuildsJoin: Bool = false, loopCallsOther: Bool = false, home: Home) -> [ModuleFixture] {
		let other = """

		@Instantiable(generateDependencyTree: true)
		public final class Other: Instantiable {
			init(api: any Api) {
				self.api = api
			}

			@Instantiated let api: any Api
		}
		"""
		return modules(
			core: """
			import SafeDI

			public protocol Api {}

			@Instantiable
			public final class Cache: Instantiable {
				public init() {}
			}

			@Instantiable(generateDependencyTree: true)
			public final class Home: Instantiable {
			\(declarations(home.properties))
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
			\(loopCallsOther ? other : "")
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
			\(declarations(["homeBuilder: Instantiator<Home>"] + (loopCallsOther ? ["otherBuilder: Instantiator<Other>"] : [])))
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			\(declarations((home.needsCacheOfRoot || rootBuildsJoin ? ["cache: Cache"] : []) + (rootBuildsJoin ? ["join: Join"] : []) + ["home: Home"]))
			}
			""",
		)
	}

	/// `Core`'s `Home`, which declares `cache`, as does its `Screen`, which opens a loop with `Step`, and `App`, whose `Live` fills `Step`'s
	/// place with a loop of three types that builds `Home` again and leaves the place `open` of `Second` to a module above.
	/// `live` lists what `Live` builds, and `second` what `Second` builds beside its place.
	private static func homeFilledByLoopOfLibrary(live: [String], second: String) -> [ModuleFixture] {
		modules(
			core: """
			import SafeDI

			public protocol Api: AnyObject {}

			@Instantiable
			public final class Cache: Instantiable {
				public init() {}
			}

			@Instantiable(generateDependencyTree: true)
			public final class Home: Instantiable {
			\(declarations(Home.stepBuilderBesideCache.properties))
			}

			@Instantiable
			public final class Screen: Instantiable {
				init(cache: Cache, stepBuilder: Instantiator<Step>) { self.cache = cache; self.stepBuilder = stepBuilder }
				@Instantiated let cache: Cache
				@Instantiated let stepBuilder: Instantiator<Step>
			}

			@Instantiable
			public final class Step: Instantiable {
				init(api: any Api, screenBuilder: Instantiator<Screen>) { self.api = api; self.screenBuilder = screenBuilder }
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
			import SafeDI

			public protocol Open: AnyObject {}

			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
			\(declarations(live))
			}

			@Instantiable
			public final class First: Instantiable {
			\(declarations(["reader: Reader", "secondBuilder: Instantiator<Second>"]))
			}

			@Instantiable
			public final class Second: Instantiable {
			\(declarations([second, "thirdBuilder: Instantiator<Third>", "open: any Open"]))
			}

			@Instantiable
			public final class Reader: Instantiable {
				public init(cache: Cache) { self.cache = cache }
				@Received let cache: Cache
			}

			@Instantiable
			public final class Third: Instantiable {
			\(declarations(["secondBuilder: Instantiator<Second>", "firstBuilder: Instantiator<First>", "homeBuilder: Instantiator<Home>"]))
			}

			@Instantiable(generateDependencyTree: true)
			public final class Root: Instantiable {
			\(declarations(["home: Home"]))
			}
			""",
		)
	}

	/// `Core`'s `Home`, which declares `cache`, as does its `Screen`, which opens a loop with `Step`, which holds a place for each protocol of
	/// `places`, and `App`, whose `Live` fills `Api` and whose `LiveOther` fills `Other`. `types` lists `App`'s types with what
	/// each instantiates, or receives where a property starts with `received`; `Root` is a library type.
	private static func homeFilledByLibrary(places: [String], types: [(name: String, properties: [String])]) -> [ModuleFixture] {
		func declarations(_ properties: [String]) -> String {
			let properties = properties.map { property in
				let isReceived = property.hasPrefix("received ")
				return (attribute: isReceived ? "@Received" : "@Instantiated", property: isReceived ? String(property.dropFirst("received ".count)) : property)
			}
			let labels = properties.map { $0.property.prefix { $0 != ":" } }
			return "\tpublic init(\(properties.map(\.property).joined(separator: ", "))) { \(labels.map { "self.\($0) = \($0)" }.joined(separator: "; ")) }\n"
				+ properties.map { "\t\($0.attribute) let \($0.property)" }.joined(separator: "\n")
		}
		let fulfilledPlaceByType = ["Live": "Api", "LiveOther": "Other"]
		let appTypes = types.map { name, properties in
			let place = fulfilledPlaceByType[name]
			let arguments = name == "Root" ? "(generateDependencyTree: true)" : place.map { "(fulfillingAdditionalTypes: [(any \($0)).self])" } ?? ""
			return """
			@Instantiable\(arguments)
			public final class \(name): Instantiable\(place.map { ", \($0)" } ?? "") {
			\(declarations(properties))
			}
			"""
		}
		let placeLabels = places.map { "\($0.lowercased()): any \($0)" }
		return modules(
			core: """
			import SafeDI

			\(places.map { "public protocol \($0): AnyObject {}" }.joined(separator: "\n"))

			@Instantiable
			public final class Cache: Instantiable {
				public init() {}
			}

			@Instantiable(generateDependencyTree: true)
			public final class Home: Instantiable {
			\(declarations(Home.stepBuilderBesideCache.properties))
			}

			@Instantiable
			public final class Screen: Instantiable {
			\(declarations(["cache: Cache", "stepBuilder: Instantiator<Step>"]))
			}

			@Instantiable
			public final class Step: Instantiable {
			\(declarations(placeLabels + ["screenBuilder: Instantiator<Screen>"]))
			}
			""",
			mid: """
			import Core
			import SafeDI
			""",
			app: """
			import Core
			import SafeDI

			public protocol Open: AnyObject {}

			\(appTypes.joined(separator: "\n\n"))
			""",
		)
	}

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
