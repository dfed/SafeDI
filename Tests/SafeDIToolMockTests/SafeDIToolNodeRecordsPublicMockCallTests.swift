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

/// A call of another module's public mock, laid out from node records (`NodeRecords+PublicMockCall.swift`): each cell is an
/// internal mock in `App` that calls `Feed`'s public mock, whose bytes equal the walk's, and whose mock root node records lay
/// out. Each refusal cell names the refusal the root's world holds.
struct SafeDIToolNodeRecordsPublicMockCallTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Laid out

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenConstantCallPassesReceivedValue() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, screen: Screen) {
			        self.session = session
			        self.screen = screen
			    }

			    @Instantiated let session: Session
			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let screen = Screen.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides.screen)
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsLeafInsideFillWithDefaultsOfConfigurationMadeAfresh_whenRootBuildsLeafWithDefaultValuedParameterToo() async throws {
		// `Root` builds a `Token`, which takes a default-valued parameter, and so does `Middle`, in the fill of `Page`’s place.
		// No override reaches the fill, so the fill’s `Token` is handed a configuration made afresh, whose field holds
		// the default production’s call takes, never a field of overrides no body around the fill holds.
		let modules = [
			ModuleFixture(name: "Core", packageName: "corepkg", swiftFileContentByFilePath: ["Page.swift": """
			import SafeDI

			public protocol Service: AnyObject {}

			@Instantiable(generateMock: .public)
			public final class Page: Instantiable {
			    init(service: any Service) { self.service = service }
			    @Instantiated public let service: any Service
			}
			"""]),
			ModuleFixture(name: "Mid", packageName: "midpkg", swiftFileContentByFilePath: ["Book.swift": """
			import Core
			import SafeDI

			@Instantiable(generateMock: .public)
			public final class Book: Instantiable {
			    init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
			    @Instantiated public let pageBuilder: Instantiator<Page>
			}
			"""], dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": """
			import Core
			import Mid
			import SafeDI

			@Instantiable
			public final class Token: Instantiable {
			    public init(stamp: Int = 7) { self.stamp = stamp }
			    let stamp: Int
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Service).self])
			final class DefaultService: Service, Instantiable {
			    init(token: Token, middle: Middle) { self.token = token; self.middle = middle }
			    @Received let token: Token
			    @Instantiated let middle: Middle
			}

			@Instantiable
			final class Middle: Instantiable {
			    init(token: Token, book: Book) { self.token = token; self.book = book }
			    @Instantiated let token: Token
			    @Instantiated let book: Book
			}

			@Instantiable(generateMock: true)
			final class Root: Instantiable {
			    init(token: Token, page: Page) { self.token = token; self.page = page }
			    @Instantiated let token: Token
			    @Instantiated let page: Page
			}
			"""], dependencies: ["Core", "Mid"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let generated = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
				try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
				}
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.isMockRoot && report.root == "Root" {
			reports.append(report)
		}
		let output = generated.modules["App"]?.generatedFiles.values.first
		#expect(output == generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Mid)
		import Mid
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: Token.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token
		            )
		        }

		        var token: Token.SafeDIMockConfiguration { __safeDI_storage.token }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: Token.SafeDIMockConfiguration
		            ) {
		                self.token = token
		            }

		            let token: Token.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> any Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_token(safeDIOverrides: Token.SafeDIMockConfiguration) -> Token {
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.stamp) } else { Token(stamp: safeDIOverrides.stamp) }
		        }
		        let token: Token = __safeDI_token(safeDIOverrides: safeDIOverrides.token)
		        func __safeDI_page() -> Page {
		            func __safeDI_serviceBuilder_Page_service(_ scope: Page.SafeDIMockScope_Service.service_Values, token: Token) -> any Service {
		                func __safeDI_service() -> DefaultService {
		                    func __safeDI_middle() -> Middle {
		                        func __safeDI_token(safeDIOverrides: Token.SafeDIMockConfiguration) -> Token {
		                            return Token(stamp: safeDIOverrides.stamp)
		                        }
		                        let token: Token = __safeDI_token(safeDIOverrides: Token.SafeDIMockConfiguration())
		                        func __safeDI_book() -> Book {
		                            func __safeDI_serviceBuilder_Book() -> Book.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
		                                .init(pageBuilder: { _ in __safeDI_serviceBuilder_Page(token: token) })
		                            }
		                            return Book.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Book())
		                        }
		                        let book: Book = __safeDI_book()
		                        return Middle(token: token, book: book)
		                    }
		                    let middle: Middle = __safeDI_middle()
		                    return DefaultService(token: token, middle: middle)
		                }
		                let service: any Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Page(token: Token) -> Page.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
		                .init(service: { scope in __safeDI_serviceBuilder_Page_service(scope, token: token) })
		            }
		            _ = Page.__safeDI_Page_mock_4A57B09DFB8A9D2C.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Page.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Page(token: token))
		        }
		        let page: Page = __safeDI_page()
		        return Root(token: token, page: page)
		    }
		}
		#endif

		#if DEBUG
		extension Token {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            stamp: Int = 7,
		            _ safeDIBuilder: ((Int) -> Token)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                stamp: stamp,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var stamp: Int { __safeDI_storage.stamp }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Token)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                stamp: Int,
		                safeDIBuilder: ((Int) -> Token)?
		            ) {
		                self.stamp = stamp
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let stamp: Int
		            let safeDIBuilder: ((Int) -> Token)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_triesPassedValueAtCallOfEachFunction_whenPublicMockBuildsPromotedCallsInFunctionsRebindingLabelSpelledTwoWays() async throws {
		// `Desk`’s mock takes `reader` and `writer`, which it receives, and calls `Reader`’s and `Writer`’s public mocks,
		// which read `count` spelled two ways, so each call is built in a function that binds `count` again. The value
		// `mock()` takes is tried at the function’s call, where `mock()`’s parameter is in scope, never inside the function.
		let modules = [
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: ["Reader.swift": """
			import SafeDI

			@Instantiable(generateMock: .public)
			public final class Reader: Instantiable {
			    package init(count: Swift.Int?) { self.count = count }
			    @Received(onlyIfAvailable: true) let count: Swift.Int?
			}

			@Instantiable(generateMock: .public)
			public final class Writer: Instantiable {
			    package init(count: Int?) { self.count = count }
			    @Received(onlyIfAvailable: true) let count: Int?
			}
			"""]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Desk.swift": """
			import Feature
			import SafeDI

			@Instantiable(generateMock: .public)
			public final class Desk: Instantiable {
			    public init(reader: Reader, writer: Writer) { self.reader = reader; self.writer = writer }
			    @Received let reader: Reader
			    @Received let writer: Writer
			}
			"""], dependencies: ["Feature"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let generated = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.isMockRoot && report.root == "Desk" {
			reports.append(report)
		}
		let output = generated.modules["App"]?.generatedFiles.values.first
		#expect(output == generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Desk {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            reader: ((Swift.Int?) -> Reader)? = nil,
		            writer: ((Int?) -> Writer)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                reader: reader,
		                writer: writer
		            )
		        }

		        public var reader: ((Swift.Int?) -> Reader)? { __safeDI_storage.reader }
		        public var writer: ((Int?) -> Writer)? { __safeDI_storage.writer }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                reader: ((Swift.Int?) -> Reader)?,
		                writer: ((Int?) -> Writer)?
		            ) {
		                self.reader = reader
		                self.writer = writer
		            }

		            let reader: ((Swift.Int?) -> Reader)?
		            let writer: ((Int?) -> Writer)?
		        }
		    }

		    public static func mock(
		        count_Int: Int? = nil,
		        count_Swift_Int: Swift.Int? = nil,
		        reader: Reader? = nil,
		        writer: Writer? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Desk {
		        Desk.__safeDI_mock(count_Int: count_Int, count_Swift_Int: count_Swift_Int, reader: reader, writer: writer, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        count_Int: Int? = nil,
		        count_Swift_Int: Swift.Int? = nil,
		        reader: Reader? = nil,
		        writer: Writer? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Desk {
		        _ = Reader.__safeDI_Reader_mock_A253A38B7D1B9A19.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_reader() -> Reader {
		            let count: Swift.Int? = count_Swift_Int
		            return if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(count) } else { Reader.__safeDI_mock(count: count) }
		        }
		        let reader: Reader = if let reader { reader } else { __safeDI_reader() }
		        _ = Writer.__safeDI_Writer_mock_DB38DDF11649D95A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_writer() -> Writer {
		            let count: Int? = count_Int
		            return if let safeDIBuilder = safeDIOverrides.writer { safeDIBuilder(count) } else { Writer.__safeDI_mock(count: count) }
		        }
		        let writer: Writer = if let writer { writer } else { __safeDI_writer() }
		        return Desk(reader: reader, writer: writer)
		    }
		}

		extension Desk {
		    public enum __safeDI_Desk_mock_02678F41C1AA664B {}
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	/// The graph of `mock_triesPassedValueAtCallOfEachFunction_whenPublicMockBuildsPromotedCallsInFunctionsRebindingLabelSpelledTwoWays`,
	/// with each type carrying a marker. `Desk` holds the `Reader` and the `Writer` `mock()` is passed, and builds each one it
	/// is not passed, passing both, one, or neither.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsEachPassedValueAndBuildsTheOthers_whenPublicMockBuildsPromotedCallsInFunctionsRebindingLabelSpelledTwoWays() async throws {
		let modules = [
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: ["Reader.swift": """
			import SafeDI

			public protocol Marked: AnyObject {
			    var marker: String { get set }
			}

			public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    value.marker = marker
			    return value
			}

			@Instantiable(generateMock: .public)
			public final class Reader: Instantiable, Marked {
			    package init(count: Swift.Int?) { self.count = count }
			    @Received(onlyIfAvailable: true) let count: Swift.Int?
			    public var marker = "built"
			}

			@Instantiable(generateMock: .public)
			public final class Writer: Instantiable, Marked {
			    package init(count: Int?) { self.count = count }
			    @Received(onlyIfAvailable: true) let count: Int?
			    public var marker = "built"
			}
			"""]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Desk.swift": """
			import Feature
			import SafeDI

			@Instantiable(generateMock: .public)
			public final class Desk: Instantiable {
			    public init(reader: Reader, writer: Writer) { self.reader = reader; self.writer = writer }
			    @Received public let reader: Reader
			    @Received public let writer: Writer
			}
			"""], dependencies: ["Feature"]),
		]
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
		}
		let probes = [
			("neither", "Desk.mock()"),
			("reader", "Desk.mock(reader: marked(Reader.mock(), \"passed reader\"))"),
			("writer", "Desk.mock(writer: marked(Writer.mock(), \"passed writer\"))"),
			("both", "Desk.mock(reader: marked(Reader.mock(), \"passed reader\"), writer: marked(Writer.mock(), \"passed writer\"))"),
		]
		var descriptionsByProbe = [String: String]()
		for (name, expression) in probes {
			let description = try await DifferentialValueOracle.describe(
				DifferentialValuePath(output: output, modules: modules),
				probes: [DifferentialValueProbe(name: name, expression: "{ let desk = \(expression); return desk.reader.marker + \"/\" + desk.writer.marker }()")],
				filesToDelete: &filesToDelete,
			)
			// Nothing is described where compile verification is off.
			guard let description else { return }
			descriptionsByProbe[name] = description
		}
		#expect(descriptionsByProbe == [
			"neither": "probe neither\nString \"built/built\"\n",
			"reader": "probe reader\nString \"passed reader/built\"\n",
			"writer": "probe writer\nString \"built/passed writer\"\n",
			"both": "probe both\nString \"passed reader/passed writer\"\n",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenCallIsHeldLazily() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, screen: LazilyInstantiated<Screen>) {
			        self.session = session
			        self.screen = screen
			    }

			    @Instantiated let session: Session
			    @Instantiated let screen: LazilyInstantiated<Screen>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_screen() -> Screen {
		            Screen.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen = LazilyInstantiated<Screen>(__safeDI_screen)
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenCalledMockTakesSendableAutoclosureDefault() async throws {
		// The call's overrides are the called mock's `SafeDIOverrides`, which hold no builder and no field of its construction,
		// so the call starts no extraction of the locals a `@Sendable` `@autoclosure` argument reads.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			@Instantiable
			public final class Session: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(session: Session, retries: Int = 3, pollInterval: @autoclosure @escaping @Sendable () -> Int = 3) {
			        self.session = session
			    }

			    @Received let session: Session
			}
			""",
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, screen: Screen) {
			        self.session = session
			        self.screen = screen
			    }

			    @Instantiated let session: Session
			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        _ = Screen.__safeDI_Screen_mock_0AFE01A05C5B597A.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let screen = Screen.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides.screen)
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""", "Unexpected output \(output ?? "")")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenCallTakingCalledMocksOverridesIsBuiltInSendableFunction() async throws {
		// `Screen`'s mock takes its own `SafeDIOverrides`, for `tag`, and `Host`, built in a `@Sendable` function, builds the
		// call in the `@Sendable` function of a `SendableInstantiator`: `Host`'s configuration holds the call's overrides as a
		// `@Sendable` closure, which the call's function reads from the local `Host`'s body binds before it, as a call whose
		// called mock takes no overrides does.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			@Instantiable
			public final class Tag: Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable, Sendable {
			    init(tag: Tag) {
			        self.tag = tag
			    }

			    @Instantiated let tag: Tag
			}
			""",
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(hostBuilder: SendableInstantiator<Host>) {
			        self.hostBuilder = hostBuilder
			    }

			    @Instantiated let hostBuilder: SendableInstantiator<Host>
			}

			@Instantiable
			public final class Host: Instantiable, Sendable {
			    public init(screenBuilder: SendableInstantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let screenBuilder: SendableInstantiator<Screen>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            hostBuilder: Host.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hostBuilder: hostBuilder
		            )
		        }

		        var hostBuilder: Host.SafeDIMockConfiguration { __safeDI_storage.hostBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                hostBuilder: Host.SafeDIMockConfiguration
		            ) {
		                self.hostBuilder = hostBuilder
		            }

		            let hostBuilder: Host.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_hostBuilder__overrides = safeDIOverrides.hostBuilder
		        _ = Screen.__safeDI_Screen_mock_51799E6AA5E7B634.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		            Screen.__safeDI_mock(safeDIOverrides: __safeDI_hostBuilder__overrides.screenBuilder?() ?? .init())
		        }
		        @Sendable nonisolated func __safeDI_hostBuilder() -> Host {
		            let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		            return if let safeDIBuilder = __safeDI_hostBuilder__overrides.safeDIBuilder { safeDIBuilder(screenBuilder) } else { Host(screenBuilder: screenBuilder) }
		        }
		        let hostBuilder = SendableInstantiator<Host>(__safeDI_hostBuilder)
		        return Root(hostBuilder: hostBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Host {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)? = nil,
		            _ safeDIBuilder: (@Sendable (SendableInstantiator<Screen>) -> Host)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)? { __safeDI_storage.screenBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableInstantiator<Screen>) -> Host)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)?,
		                safeDIBuilder: (@Sendable (SendableInstantiator<Screen>) -> Host)?
		            ) {
		                self.screenBuilder = screenBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)?
		            let safeDIBuilder: (@Sendable (SendableInstantiator<Screen>) -> Host)?
		        }
		    }
		}
		#endif

		""", "Unexpected output \(output ?? "")")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsFieldOfCapturedLocal_whenCallThatFillsPlaceIsSpelledInPlaceBeneathSendableFunctionThatCapturesItsParentsLocal() async throws {
		// As in `mock_readsCapturedOverridesLocal_whenCallThatFillsPlaceIsSpelledInPlaceInSendableFunctionOfNodeBeneathRoot`, but
		// the root builds `Holder` in a `SendableLazilyInstantiated`, whose `@Sendable` function captures the local the root
		// binds `Holder`'s configuration to. `Holder`'s body binds no local of the call's override: the call reads its field of
		// that local, as 2.4.5 writes it.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public protocol GadgetApi: Sendable {}

			@Instantiable
			public final class Tag: Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Widget: Instantiable, Sendable {
			    init(tag: Tag, gadget: any GadgetApi) {
			        self.tag = tag
			        self.gadget = gadget
			    }

			    @Instantiated let tag: Tag
			    @Instantiated let gadget: any GadgetApi
			}
			""",
			app: """
			@Instantiable(fulfillingAdditionalTypes: [GadgetApi.self])
			public final class Gadget: GadgetApi, Instantiable {
			    public init() {}
			}

			@Instantiable
			public final class Holder: Instantiable, Sendable {
			    public init(widgetBuilder: SendableInstantiator<Widget>) {
			        self.widgetBuilder = widgetBuilder
			    }

			    @Instantiated let widgetBuilder: SendableInstantiator<Widget>
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(holder: SendableLazilyInstantiated<Holder>) {
			        self.holder = holder
			    }

			    @Instantiated let holder: SendableLazilyInstantiated<Holder>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.holder = holder
		            }

		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        gadgetApiSendableBuilder: (@Sendable () -> any GadgetApi)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_holder__overrides = safeDIOverrides.holder
		        @Sendable nonisolated func __safeDI_holder() -> Holder {
		            @Sendable nonisolated func __safeDI_widgetBuilder() -> Widget {
		                func __safeDI_gadgetApiBuilder_Widget() -> Widget.SafeDIMockScope_GadgetApi.__safeDI_Builder<any GadgetApi> {
		                    .init(gadget: { _ in
		                        let gadget: any GadgetApi = Gadget()
		                        return gadget
		                    })
		                }
		                _ = Widget.__safeDI_Widget_mock_91D9C6B26EFCDD39.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Widget.__safeDI_mock(gadgetApiBuilder: gadgetApiSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetApiBuilder_Widget(), safeDIOverrides: __safeDI_holder__overrides.widgetBuilder?() ?? .init())
		            }
		            let widgetBuilder = SendableInstantiator<Widget>(__safeDI_widgetBuilder)
		            return if let safeDIBuilder = __safeDI_holder__overrides.safeDIBuilder { safeDIBuilder(widgetBuilder) } else { Holder(widgetBuilder: widgetBuilder) }
		        }
		        let holder = SendableLazilyInstantiated<Holder>(__safeDI_holder)
		        return Root(holder: holder)
		    }
		}
		#endif

		#if DEBUG
		extension Holder {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            widgetBuilder: (@Sendable () -> Widget.SafeDIOverrides)? = nil,
		            _ safeDIBuilder: (@Sendable (SendableInstantiator<Widget>) -> Holder)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                widgetBuilder: widgetBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var widgetBuilder: (@Sendable () -> Widget.SafeDIOverrides)? { __safeDI_storage.widgetBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableInstantiator<Widget>) -> Holder)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                widgetBuilder: (@Sendable () -> Widget.SafeDIOverrides)?,
		                safeDIBuilder: (@Sendable (SendableInstantiator<Widget>) -> Holder)?
		            ) {
		                self.widgetBuilder = widgetBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let widgetBuilder: (@Sendable () -> Widget.SafeDIOverrides)?
		            let safeDIBuilder: (@Sendable (SendableInstantiator<Widget>) -> Holder)?
		        }
		    }
		}
		#endif

		""", "Unexpected output \(output ?? "")")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsCapturedOverridesLocal_whenCallThatFillsPlaceIsSpelledInPlaceInSendableFunctionOfNodeBeneathRoot() async throws {
		// `Widget`'s mock takes its own `SafeDIOverrides`, for `tag`. `Holder`, which the root builds lazily, builds `Widget`'s call in the `@Sendable` function of a
		// `SendableInstantiator`, and the call fills `Widget`'s place of `GadgetApi`, so it is spelled in place in that function,
		// which `Holder`'s function declares after the local it binds the call's overrides to. The call reads that local, as
		// 2.4.6 writes it: the function takes no parameter to be handed `Holder`'s configuration through.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public protocol GadgetApi: Sendable {}

			@Instantiable
			public final class Tag: Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Widget: Instantiable, Sendable {
			    init(tag: Tag, gadget: any GadgetApi) {
			        self.tag = tag
			        self.gadget = gadget
			    }

			    @Instantiated let tag: Tag
			    @Instantiated let gadget: any GadgetApi
			}
			""",
			app: """
			@Instantiable(fulfillingAdditionalTypes: [GadgetApi.self])
			public final class Gadget: GadgetApi, Instantiable {
			    public init() {}
			}

			@Instantiable
			public final class Holder: Instantiable, Sendable {
			    public init(widgetBuilder: SendableInstantiator<Widget>) {
			        self.widgetBuilder = widgetBuilder
			    }

			    @Instantiated let widgetBuilder: SendableInstantiator<Widget>
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(holder: LazilyInstantiated<Holder>) {
			        self.holder = holder
			    }

			    @Instantiated let holder: LazilyInstantiated<Holder>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.holder = holder
		            }

		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        gadgetApiSendableBuilder: (@Sendable () -> any GadgetApi)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let __safeDI_widgetBuilder__safeDIBuilder = safeDIOverrides.widgetBuilder
		            @Sendable nonisolated func __safeDI_widgetBuilder() -> Widget {
		                func __safeDI_gadgetApiBuilder_Widget() -> Widget.SafeDIMockScope_GadgetApi.__safeDI_Builder<any GadgetApi> {
		                    .init(gadget: { _ in
		                        let gadget: any GadgetApi = Gadget()
		                        return gadget
		                    })
		                }
		                _ = Widget.__safeDI_Widget_mock_91D9C6B26EFCDD39.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Widget.__safeDI_mock(gadgetApiBuilder: gadgetApiSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetApiBuilder_Widget(), safeDIOverrides: __safeDI_widgetBuilder__safeDIBuilder?() ?? .init())
		            }
		            let widgetBuilder = SendableInstantiator<Widget>(__safeDI_widgetBuilder)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(widgetBuilder) } else { Holder(widgetBuilder: widgetBuilder) }
		        }
		        let holder = LazilyInstantiated<Holder> {
		            __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        }
		        return Root(holder: holder)
		    }
		}
		#endif

		#if DEBUG
		extension Holder {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            widgetBuilder: (@Sendable () -> Widget.SafeDIOverrides)? = nil,
		            _ safeDIBuilder: ((SendableInstantiator<Widget>) -> Holder)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                widgetBuilder: widgetBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var widgetBuilder: (@Sendable () -> Widget.SafeDIOverrides)? { __safeDI_storage.widgetBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((SendableInstantiator<Widget>) -> Holder)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                widgetBuilder: (@Sendable () -> Widget.SafeDIOverrides)?,
		                safeDIBuilder: ((SendableInstantiator<Widget>) -> Holder)?
		            ) {
		                self.widgetBuilder = widgetBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let widgetBuilder: (@Sendable () -> Widget.SafeDIOverrides)?
		            let safeDIBuilder: ((SendableInstantiator<Widget>) -> Holder)?
		        }
		    }
		}
		#endif

		""", "Unexpected output \(output ?? "")")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutFromNodeRecords_whenNodeTakingSendableAutoclosureDefaultBuildsCallOfPublicMock() async throws {
		// `Leaf` passes a field to a `@Sendable` `@autoclosure`, so its locals would be read before its function, and so would
		// those of each node beneath it; but it builds `Screen` by a call of `Feed`'s public mock, whose overrides are `Screen`'s
		// own `SafeDIOverrides`, which hold no builder and no field to read into a local. So `Leaf` reads no locals: its
		// function takes its fields as arguments, and the records lay the root out.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(retries: Int = 3, pollInterval: @autoclosure @escaping @Sendable () -> Int = 3) {}
			}
			""",
			app: """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(screen: Screen, tag: @autoclosure @escaping @Sendable () -> String = "tag") {
			        self.screen = screen
			        self.tag = tag
			    }

			    @Instantiated let screen: Screen
			    let tag: @Sendable () -> String
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leaf: Leaf.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf
		            )
		        }

		        var leaf: Leaf.SafeDIMockConfiguration { __safeDI_storage.leaf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: Leaf.SafeDIMockConfiguration
		            ) {
		                self.leaf = leaf
		            }

		            let leaf: Leaf.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_leaf(safeDIOverrides: Leaf.SafeDIMockConfiguration, __safeDI_leaf__tag: @escaping @Sendable () -> String) -> Leaf {
		            _ = Screen.__safeDI_Screen_mock_C4CC0BE6381A15CA.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let screen = if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder() } else { Screen.__safeDI_mock() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen, __safeDI_leaf__tag()) } else { Leaf(screen: screen, tag: __safeDI_leaf__tag()) }
		        }
		        let leaf: Leaf = __safeDI_leaf(safeDIOverrides: safeDIOverrides.leaf, __safeDI_leaf__tag: safeDIOverrides.leaf.tag)
		        return Root(leaf: leaf)
		    }
		}
		#endif

		#if DEBUG
		extension Leaf {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: (() -> Screen)? = nil,
		            tag: @autoclosure @escaping @Sendable () -> String = "tag",
		            _ safeDIBuilder: ((Screen, String) -> Leaf)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                tag: tag,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: (() -> Screen)? { __safeDI_storage.screen }
		        var tag: @Sendable () -> String { __safeDI_storage.tag }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen, String) -> Leaf)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: (() -> Screen)?,
		                tag: @escaping @Sendable () -> String,
		                safeDIBuilder: ((Screen, String) -> Leaf)?
		            ) {
		                self.screen = screen
		                self.tag = tag
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: (() -> Screen)?
		            let tag: @Sendable () -> String
		            let safeDIBuilder: ((Screen, String) -> Leaf)?
		        }
		    }
		}
		#endif

		""", "Unexpected output \(output ?? "")")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsCallersValueFirst_whenPublicMockPromotesCallOfAnotherModulesPublicMock() async throws {
		// `Root`'s public mock promotes `screen`, which it builds by `Screen`'s public mock, and takes it as `screen: Screen? =
		// nil`: the records read the value its caller passes first, as the walk does (graph fuzzer public mock corpus, seed
		// 666), or a `screen` a test passes would be ignored. The switches are the mock gate's, under which the records lay the
		// root out and its whole text is compared with the walk's.
		let (output, reports) = try await mockOfRootUnderMockGateSwitches(
			feed: Self.screen(),
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(session: Session, screen: Screen) {
			        self.session = session
			        self.screen = screen
			    }

			    @Instantiated let session: Session
			    @Received let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        public var session: (() -> Session)? { __safeDI_storage.session }
		        public var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    public static func mock(
		        screen: Screen? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(screen: screen, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        screen: Screen? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let screen = if let screen { screen } else { Screen.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides.screen) }
		        return Root(session: session, screen: screen)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_A0334DDD7D678997 {}
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRoot_whenChildWithDefaultValuedParameterReceivesInstanceMockTakesAndWraps() async throws {
		// `Root`’s mock takes the instance `session` and wraps it in `session_lazilyInstantiated`, so `Detail` reads
		// `session` by name: no child the root promotes holds the label, and binding the wrapper again under it is a binding
		// the walk does not make, which the records cannot lay out beside `Detail`’s default-valued parameter (graph fuzzer
		// public mock corpus, seeds 6, 382, 598 and 651, with the value kit’s default-valued parameters).
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public final class Session: Sendable {
			    public init() {}
			}
			""",
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: LazilyInstantiated<Session>, detail: Detail, list: List) {
			        self.session = session
			        self.detail = detail
			        self.list = list
			    }

			    @Received let session: LazilyInstantiated<Session>
			    @Instantiated let detail: Detail
			    @Instantiated let list: List
			}

			@Instantiable
			public final class Detail: Instantiable {
			    public init(session: Session, stamp: Int = 1) {
			        self.session = session
			        self.stamp = stamp
			    }

			    @Received let session: Session
			    let stamp: Int
			}

			@Instantiable
			public final class List: Instantiable {
			    public init(session: LazilyInstantiated<Session>?) {
			        self.session = session
			    }

			    @Received(onlyIfAvailable: true) let session: LazilyInstantiated<Session>?
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            list: ((LazilyInstantiated<Session>?) -> List)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detail: detail,
		                list: list
		            )
		        }

		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        var list: ((LazilyInstantiated<Session>?) -> List)? { __safeDI_storage.list }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                detail: Detail.SafeDIMockConfiguration,
		                list: ((LazilyInstantiated<Session>?) -> List)?
		            ) {
		                self.detail = detail
		                self.list = list
		            }

		            let detail: Detail.SafeDIMockConfiguration
		            let list: ((LazilyInstantiated<Session>?) -> List)?
		        }
		    }

		    static func mock(
		        session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session_lazilyInstantiated = LazilyInstantiated<Session> { session }
		        func __safeDI_detail() -> Detail {
		            return if let safeDIBuilder = safeDIOverrides.detail.safeDIBuilder { safeDIBuilder(session, safeDIOverrides.detail.stamp) } else { Detail(session: session, stamp: safeDIOverrides.detail.stamp) }
		        }
		        let detail: Detail = __safeDI_detail()
		        let list = if let safeDIBuilder = safeDIOverrides.list { safeDIBuilder(session_lazilyInstantiated) } else { List(session: session_lazilyInstantiated) }
		        return Root(session: session_lazilyInstantiated, detail: detail, list: list)
		    }
		}
		#endif

		#if DEBUG
		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            stamp: Int = 1,
		            _ safeDIBuilder: ((Session, Int) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                stamp: stamp,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var stamp: Int { __safeDI_storage.stamp }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Session, Int) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                stamp: Int,
		                safeDIBuilder: ((Session, Int) -> Detail)?
		            ) {
		                self.stamp = stamp
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let stamp: Int
		            let safeDIBuilder: ((Session, Int) -> Detail)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRoot_whenChildRequiresInstanceOfWrapperPublicMockTakesThatTreeReadsOnlyOptionally() async throws {
		// `Root`’s public mock takes `session` as the `LazilyInstantiated<Session>` `Detail`’s required receive of its instance
		// makes it take, named apart from the `session: Mark` it promotes, while the only receive of the wrapper itself, `List`’s,
		// is optional: the records bind the wrapper again under the label inside `Detail`’s builder function, as for a tree that
		// receives the wrapper outright, where they read the promoted `session: Mark?`, whose read of `session: Session` could not
		// be spelled (graph fuzzer public mock corpus, seed 508).
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public final class Session: Sendable {
			    public init() {}
			}
			""",
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(badge: Badge, detail: Detail, list: List) {
			        self.badge = badge
			        self.detail = detail
			        self.list = list
			    }

			    @Instantiated let badge: Badge
			    @Instantiated let detail: Detail
			    @Instantiated let list: List
			}

			@Instantiable
			public final class Mark: Instantiable {
			    public init() {}
			}

			@Instantiable
			public final class Badge: Instantiable {
			    public init(session: Mark) {
			        self.session = session
			    }

			    @Received let session: Mark
			}

			@Instantiable
			public final class Detail: Instantiable {
			    public init(session: Session) {
			        self.session = session
			    }

			    @Received let session: Session
			}

			@Instantiable
			public final class List: Instantiable {
			    public init(session: LazilyInstantiated<Session>?) {
			        self.session = session
			    }

			    @Received(onlyIfAvailable: true) let session: LazilyInstantiated<Session>?
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            session: (() -> Mark)? = nil,
		            badge: ((Mark) -> Badge)? = nil,
		            detail: ((Session) -> Detail)? = nil,
		            list: ((LazilyInstantiated<Session>?) -> List)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                badge: badge,
		                detail: detail,
		                list: list
		            )
		        }

		        public var session: (() -> Mark)? { __safeDI_storage.session }
		        public var badge: ((Mark) -> Badge)? { __safeDI_storage.badge }
		        public var detail: ((Session) -> Detail)? { __safeDI_storage.detail }
		        public var list: ((LazilyInstantiated<Session>?) -> List)? { __safeDI_storage.list }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Mark)?,
		                badge: ((Mark) -> Badge)?,
		                detail: ((Session) -> Detail)?,
		                list: ((LazilyInstantiated<Session>?) -> List)?
		            ) {
		                self.session = session
		                self.badge = badge
		                self.detail = detail
		                self.list = list
		            }

		            let session: (() -> Mark)?
		            let badge: ((Mark) -> Badge)?
		            let detail: ((Session) -> Detail)?
		            let list: ((LazilyInstantiated<Session>?) -> List)?
		        }
		    }

		    // SafeDI counts `Session` as `public`: no module it reads declares it narrower. If `Session` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    public static func mock(
		        session_Session: LazilyInstantiated<Session>,
		        session: Mark? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(session_Session: session_Session, session: session, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        session_Session: LazilyInstantiated<Session>,
		        session: Mark? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let session { session } else if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Mark() }
		        let badge = if let safeDIBuilder = safeDIOverrides.badge { safeDIBuilder(session) } else { Badge(session: session) }
		        func __safeDI_detail() -> Detail {
		            let session: LazilyInstantiated<Session> = session_Session
		            return if let safeDIBuilder = safeDIOverrides.detail { safeDIBuilder(session.instance) } else { Detail(session: session.instance) }
		        }
		        let detail: Detail = __safeDI_detail()
		        let list = if let safeDIBuilder = safeDIOverrides.list { safeDIBuilder(session_Session) } else { List(session: session_Session) }
		        return Root(badge: badge, detail: detail, list: list)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_955AD65DF186C807 {}
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRoot_whenChildReceivesInstanceOfWrapperPublicMockTakesBesidePromotedValueOfLabel() async throws {
		// `Root`’s public mock takes `session` as the `LazilyInstantiated<Session>` its tree receives, named apart from the
		// `session: Mark` it promotes, and `Detail` receives the wrapper’s instance only if available: the records bind the
		// wrapper again under the label inside `Detail`’s builder function and hand `Detail` its instance (graph fuzzer public
		// mock corpus, seeds 16 and 982), where they read the promoted `session: Mark?`, whose read of `session: Session?`
		// could not be spelled.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public final class Session: Sendable {
			    public init() {}
			}
			""",
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(session: LazilyInstantiated<Session>?, badge: Badge, detailBuilder: Instantiator<Detail>, list: List) {
			        self.session = session
			        self.badge = badge
			        self.detailBuilder = detailBuilder
			        self.list = list
			    }

			    @Received(onlyIfAvailable: true) let session: LazilyInstantiated<Session>?
			    @Instantiated let badge: Badge
			    @Instantiated let detailBuilder: Instantiator<Detail>
			    @Instantiated let list: List
			}

			@Instantiable
			public final class Mark: Instantiable {
			    public init() {}
			}

			@Instantiable
			public final class Badge: Instantiable {
			    public init(session: Mark) {
			        self.session = session
			    }

			    @Received let session: Mark
			}

			@Instantiable
			public final class Detail: Instantiable {
			    public init(session: Session?) {
			        self.session = session
			    }

			    @Received(onlyIfAvailable: true) let session: Session?
			}

			@Instantiable
			public final class List: Instantiable {
			    public init(session: LazilyInstantiated<Session>) {
			        self.session = session
			    }

			    @Received let session: LazilyInstantiated<Session>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            session: (() -> Mark)? = nil,
		            badge: ((Mark) -> Badge)? = nil,
		            detailBuilder: ((Session?) -> Detail)? = nil,
		            list: ((LazilyInstantiated<Session>) -> List)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                badge: badge,
		                detailBuilder: detailBuilder,
		                list: list
		            )
		        }

		        public var session: (() -> Mark)? { __safeDI_storage.session }
		        public var badge: ((Mark) -> Badge)? { __safeDI_storage.badge }
		        public var detailBuilder: ((Session?) -> Detail)? { __safeDI_storage.detailBuilder }
		        public var list: ((LazilyInstantiated<Session>) -> List)? { __safeDI_storage.list }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Mark)?,
		                badge: ((Mark) -> Badge)?,
		                detailBuilder: ((Session?) -> Detail)?,
		                list: ((LazilyInstantiated<Session>) -> List)?
		            ) {
		                self.session = session
		                self.badge = badge
		                self.detailBuilder = detailBuilder
		                self.list = list
		            }

		            let session: (() -> Mark)?
		            let badge: ((Mark) -> Badge)?
		            let detailBuilder: ((Session?) -> Detail)?
		            let list: ((LazilyInstantiated<Session>) -> List)?
		        }
		    }

		    // SafeDI counts `Session` as `public`: no module it reads declares it narrower. If `Session` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    public static func mock(
		        session_Session: LazilyInstantiated<Session>,
		        session: Mark? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(session_Session: session_Session, session: session, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        session_Session: LazilyInstantiated<Session>,
		        session: Mark? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let session { session } else if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Mark() }
		        let badge = if let safeDIBuilder = safeDIOverrides.badge { safeDIBuilder(session) } else { Badge(session: session) }
		        func __safeDI_detailBuilder() -> Detail {
		            let session: LazilyInstantiated<Session> = session_Session
		            return if let safeDIBuilder = safeDIOverrides.detailBuilder { safeDIBuilder(session.instance) } else { Detail(session: session.instance) }
		        }
		        let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		        let list = if let safeDIBuilder = safeDIOverrides.list { safeDIBuilder(session_Session) } else { List(session: session_Session) }
		        return Root(session: nil, badge: badge, detailBuilder: detailBuilder, list: list)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_955AD65DF186C807 {}
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRoot_whenPublicMockPromotesValueItsCallReceivesOnlyIfAvailable() async throws {
		// `Screen`’s public mock takes `shelf` as `shelf: Shelf? = nil` and builds it when passed `nil`, so `Root`’s public mock
		// promotes `shelf` for an optional receive and takes it as `shelf: Shelf? = nil` too: the records declare that
		// parameter once optional, as `mock()` takes it, and lay the root out (graph fuzzer public mock corpus, seed 45), where they declared it
		// `shelf: Shelf??`, which the call’s read of `shelf: Shelf?` could not be spelled from.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			@Instantiable
			public final class Shelf: Instantiable, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable, @unchecked Sendable {
			    package init(shelf: Shelf) {
			        self.shelf = shelf
			    }

			    @Received let shelf: Shelf
			}
			""",
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(pageBuilder: SendableInstantiator<Page>) {
			        self.pageBuilder = pageBuilder
			    }

			    @Instantiated let pageBuilder: SendableInstantiator<Page>
			}

			@Instantiable
			public final class Page: Instantiable, @unchecked Sendable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            shelf: (() -> Shelf)? = nil,
		            pageBuilder: __safeDI_App_Page_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shelf: shelf,
		                pageBuilder: pageBuilder
		            )
		        }

		        public var shelf: (() -> Shelf)? { __safeDI_storage.shelf }
		        public var pageBuilder: __safeDI_App_Page_MockConfiguration { __safeDI_storage.pageBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shelf: (() -> Shelf)?,
		                pageBuilder: __safeDI_App_Page_MockConfiguration
		            ) {
		                self.shelf = shelf
		                self.pageBuilder = pageBuilder
		            }

		            let shelf: (() -> Shelf)?
		            let pageBuilder: __safeDI_App_Page_MockConfiguration
		        }
		    }

		    public static func mock(
		        shelf: Shelf? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(shelf: shelf, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        shelf: Shelf? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let shelf = if let shelf { shelf } else if let safeDIBuilder = safeDIOverrides.shelf { safeDIBuilder() } else { Shelf() }
		        let __safeDI_pageBuilder__pageBuilder_screen_safeDIBuilder = safeDIOverrides.pageBuilder.screen
		        let __safeDI_pageBuilder__safeDIBuilder = safeDIOverrides.pageBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_pageBuilder() -> Page {
		            _ = Screen.__safeDI_Screen_mock_5B47CA5BED24E3CD.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let screen = Screen.__safeDI_mock(shelf: shelf, safeDIOverrides: __safeDI_pageBuilder__pageBuilder_screen_safeDIBuilder?() ?? .init())
		            return Page.__safeDI_init(screen: screen, safeDIBuilder: __safeDI_pageBuilder__safeDIBuilder)
		        }
		        let pageBuilder = SendableInstantiator<Page>(__safeDI_pageBuilder)
		        return Root(pageBuilder: pageBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_5B47CA5BED24E3CD {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Page` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Page_MockConfiguration: Sendable {
		    public init(
		        screen: (@Sendable () -> Screen.SafeDIOverrides)? = nil,
		        _ safeDIBuilder: (@Sendable (Screen) -> Page)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            screen: screen,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var screen: (@Sendable () -> Screen.SafeDIOverrides)? { __safeDI_storage.screen }
		    /// Overrides how `Page` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Screen) -> Page)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            screen: (@Sendable () -> Screen.SafeDIOverrides)?,
		            safeDIBuilder: (@Sendable (Screen) -> Page)?
		        ) {
		            self.screen = screen
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let screen: (@Sendable () -> Screen.SafeDIOverrides)?
		        let safeDIBuilder: (@Sendable (Screen) -> Page)?
		    }
		}

		extension Page {
		    static func __safeDI_init(screen: Screen, safeDIBuilder: (@Sendable (Screen) -> Page)?) -> Page {
		        if let safeDIBuilder { safeDIBuilder(screen) } else { Page(screen: screen) }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsNoFieldOfCallsConfiguration_whenSendableFunctionBuildsCallOfAnotherModulesPublicMockWhoseHoleIsFilled() async throws {
		// `Root`'s public mock builds `Page` in the `@Sendable` function of `pageBuilder`, so it reads the fields of
		// `pageBuilder`'s configuration into locals before the function. `Page` calls `Screen`'s public mock, whose hole
		// `App`'s `HoleFake` fills. The call's configuration is a closure that makes `Screen`'s overrides, which holds no field
		// for the fill, so the records read no local beneath the call (graph fuzzer public mock corpus, seed 1479), where
		// they read `safeDIOverrides.pageBuilder.screen.hole`, which did not compile.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public protocol HoleProtocol: AnyObject {}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable, @unchecked Sendable {
			    package init(hole: any HoleProtocol) {
			        self.hole = hole
			    }

			    @Instantiated let hole: any HoleProtocol
			}
			""",
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(pageBuilder: SendableInstantiator<Page>) {
			        self.pageBuilder = pageBuilder
			    }

			    @Instantiated let pageBuilder: SendableInstantiator<Page>
			}

			@Instantiable
			public final class Page: Instantiable, @unchecked Sendable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}

			@Instantiable(fulfillingAdditionalTypes: [HoleProtocol.self], mockOnly: true)
			public final class HoleFake: HoleProtocol {
			    public init() {}
			    public static func mock() -> HoleFake {
			        HoleFake()
			    }
			}
			""",
		)
		#expect(output == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            pageBuilder: __safeDI_App_Page_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                pageBuilder: pageBuilder
		            )
		        }

		        public var pageBuilder: __safeDI_App_Page_MockConfiguration { __safeDI_storage.pageBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                pageBuilder: __safeDI_App_Page_MockConfiguration
		            ) {
		                self.pageBuilder = pageBuilder
		            }

		            let pageBuilder: __safeDI_App_Page_MockConfiguration
		        }
		    }

		    public static func mock(
		        holeProtocolSendableBuilder: (@Sendable () -> any HoleProtocol)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(holeProtocolSendableBuilder: holeProtocolSendableBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        holeProtocolSendableBuilder __safeDI_holeProtocolSendableBuilder: (@Sendable () -> any HoleProtocol)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_pageBuilder__pageBuilder_screen_safeDIBuilder = safeDIOverrides.pageBuilder.screen
		        let __safeDI_pageBuilder__safeDIBuilder = safeDIOverrides.pageBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_pageBuilder() -> Page {
		            func __safeDI_screen() -> Screen {
		                func __safeDI_holeProtocolBuilder_Screen_hole() -> any HoleProtocol {
		                    let hole: any HoleProtocol = HoleFake.mock()
		                    return hole
		                }
		                func __safeDI_holeProtocolBuilder_Screen() -> Screen.SafeDIMockScope_HoleProtocol.__safeDI_Builder<any HoleProtocol> {
		                    .init(hole: { _ in __safeDI_holeProtocolBuilder_Screen_hole() })
		                }
		                _ = Screen.__safeDI_Screen_mock_71C9029D22088955.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return if let safeDIBuilder = __safeDI_pageBuilder__pageBuilder_screen_safeDIBuilder { safeDIBuilder({ if let __safeDI_holeProtocolSendableBuilder { __safeDI_holeProtocolSendableBuilder() } else { __safeDI_holeProtocolBuilder_Screen_hole() } }) } else { Screen.__safeDI_mock(holeProtocolBuilder: __safeDI_holeProtocolSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_holeProtocolBuilder_Screen()) }
		            }
		            let screen: Screen = __safeDI_screen()
		            return Page.__safeDI_init(screen: screen, safeDIBuilder: __safeDI_pageBuilder__safeDIBuilder)
		        }
		        let pageBuilder = SendableInstantiator<Page>(__safeDI_pageBuilder)
		        return Root(pageBuilder: pageBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_889417CE596C2B6D {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Page` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Page_MockConfiguration: Sendable {
		    public init(
		        screen: (@Sendable (@escaping () -> any HoleProtocol) -> Screen)? = nil,
		        _ safeDIBuilder: (@Sendable (Screen) -> Page)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            screen: screen,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var screen: (@Sendable (@escaping () -> any HoleProtocol) -> Screen)? { __safeDI_storage.screen }
		    /// Overrides how `Page` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Screen) -> Page)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            screen: (@Sendable (@escaping () -> any HoleProtocol) -> Screen)?,
		            safeDIBuilder: (@Sendable (Screen) -> Page)?
		        ) {
		            self.screen = screen
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let screen: (@Sendable (@escaping () -> any HoleProtocol) -> Screen)?
		        let safeDIBuilder: (@Sendable (Screen) -> Page)?
		    }
		}

		extension Page {
		    static func __safeDI_init(screen: Screen, safeDIBuilder: (@Sendable (Screen) -> Page)?) -> Page {
		        if let safeDIBuilder { safeDIBuilder(screen) } else { Page(screen: screen) }
		    }
		}
		#endif

		""", "Unexpected output \(output ?? "")")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesCallWrappersInstance_whenRootsOwnParameterOfLabelHoldsAnotherTypeAndWrapperIsNamedApart() async throws {
		// `Root`'s public mock takes `session: Mark?` for `MarkReader`, and names the `LazilyInstantiated<Session>` its own
		// receive and `WrapperReader` read apart, as `session_Session`. The call of `Cache`'s public mock reads `session` only
		// if available as a `Session?`: the walk looks the root's names apart up by type and passes the wrapper's
		// `instance`, as 2.4.5 does, where a read of the label would find the `Mark?` and pass `nil` (graph fuzzer public
		// mock corpus, seed 4211).
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public final class Session: Sendable {
			    public init() {}
			}

			@Instantiable
			public final class Mark: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Cache: Instantiable {
			    init(session: Session?) {
			        self.session = session
			    }

			    @Received(onlyIfAvailable: true) public let session: Session?
			}
			""",
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(session: LazilyInstantiated<Session>?, cache: Cache, markReader: MarkReader, sessionReaderBuilder: Instantiator<SessionReader>, wrapperReader: WrapperReader) {
			        self.session = session
			        self.cache = cache
			        self.markReader = markReader
			        self.sessionReaderBuilder = sessionReaderBuilder
			        self.wrapperReader = wrapperReader
			    }

			    @Received(onlyIfAvailable: true) let session: LazilyInstantiated<Session>?
			    @Instantiated public let cache: Cache
			    @Instantiated let markReader: MarkReader
			    @Instantiated let sessionReaderBuilder: Instantiator<SessionReader>
			    @Instantiated let wrapperReader: WrapperReader
			}

			@Instantiable
			public final class MarkReader: Instantiable {
			    public init(session: Mark) {
			        self.session = session
			    }

			    @Received let session: Mark
			}

			@Instantiable
			public final class SessionReader: Instantiable {
			    public init(session: Session) {
			        self.session = session
			    }

			    @Received let session: Session
			}

			@Instantiable
			public final class WrapperReader: Instantiable {
			    public init(session: LazilyInstantiated<Session>?) {
			        self.session = session
			    }

			    @Received(onlyIfAvailable: true) let session: LazilyInstantiated<Session>?
			}
			""",
		)
		#expect(output == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            cache: ((Session?) -> Cache)? = nil,
		            session: (() -> Mark)? = nil,
		            markReader: ((Mark) -> MarkReader)? = nil,
		            sessionReaderBuilder: ((Session) -> SessionReader)? = nil,
		            wrapperReader: ((LazilyInstantiated<Session>?) -> WrapperReader)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cache: cache,
		                session: session,
		                markReader: markReader,
		                sessionReaderBuilder: sessionReaderBuilder,
		                wrapperReader: wrapperReader
		            )
		        }

		        public var cache: ((Session?) -> Cache)? { __safeDI_storage.cache }
		        public var session: (() -> Mark)? { __safeDI_storage.session }
		        public var markReader: ((Mark) -> MarkReader)? { __safeDI_storage.markReader }
		        public var sessionReaderBuilder: ((Session) -> SessionReader)? { __safeDI_storage.sessionReaderBuilder }
		        public var wrapperReader: ((LazilyInstantiated<Session>?) -> WrapperReader)? { __safeDI_storage.wrapperReader }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cache: ((Session?) -> Cache)?,
		                session: (() -> Mark)?,
		                markReader: ((Mark) -> MarkReader)?,
		                sessionReaderBuilder: ((Session) -> SessionReader)?,
		                wrapperReader: ((LazilyInstantiated<Session>?) -> WrapperReader)?
		            ) {
		                self.cache = cache
		                self.session = session
		                self.markReader = markReader
		                self.sessionReaderBuilder = sessionReaderBuilder
		                self.wrapperReader = wrapperReader
		            }

		            let cache: ((Session?) -> Cache)?
		            let session: (() -> Mark)?
		            let markReader: ((Mark) -> MarkReader)?
		            let sessionReaderBuilder: ((Session) -> SessionReader)?
		            let wrapperReader: ((LazilyInstantiated<Session>?) -> WrapperReader)?
		        }
		    }

		    public static func mock(
		        session_Session: LazilyInstantiated<Session>,
		        session: Mark? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(session_Session: session_Session, session: session, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        session_Session: LazilyInstantiated<Session>,
		        session: Mark? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Cache.__safeDI_Cache_mock_D4A974D59A93702C.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let cache = if let safeDIBuilder = safeDIOverrides.cache { safeDIBuilder(session_Session.instance) } else { Cache.__safeDI_mock(session: session_Session.instance) }
		        let session = if let session { session } else if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Mark() }
		        let markReader = if let safeDIBuilder = safeDIOverrides.markReader { safeDIBuilder(session) } else { MarkReader(session: session) }
		        func __safeDI_sessionReaderBuilder() -> SessionReader {
		            let session: LazilyInstantiated<Session> = session_Session
		            return if let safeDIBuilder = safeDIOverrides.sessionReaderBuilder { safeDIBuilder(session.instance) } else { SessionReader(session: session.instance) }
		        }
		        let sessionReaderBuilder = Instantiator<SessionReader>(__safeDI_sessionReaderBuilder)
		        let wrapperReader = if let safeDIBuilder = safeDIOverrides.wrapperReader { safeDIBuilder(session_Session) } else { WrapperReader(session: session_Session) }
		        return Root(session: nil, cache: cache, markReader: markReader, sessionReaderBuilder: sessionReaderBuilder, wrapperReader: wrapperReader)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_955AD65DF186C807 {}
		}
		#endif
		""", "Unexpected output \(output ?? "")")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsNoLocalForCall_whenSendableFunctionBuildsCallOfPublicMockWhoseConfigurationHasNoMemberForIt() async throws {
		// `Root`'s public mock builds `Page` in the `@Sendable` function of `pageBuilder`, so it reads the members of
		// `pageBuilder`'s configuration into locals before the function. `Page` calls `Screen`'s public mock, which takes no
		// overrides and whose two places of `Hole` (`hole`, `holeBuilder`) `App`'s fill builds: the call cannot hand its
		// override closure a function over that fill, so `Page`'s configuration has no member for it, and the records bind no
		// local for it (graph fuzzer public mock corpus, seed 1931), where they read `safeDIOverrides.pageBuilder.screen`,
		// which did not compile.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public final class Hole: Sendable {
			    public init() {}
			}

			public final class Session: Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable, @unchecked Sendable {
			    package init(session: LazilyInstantiated<Session>, hole: Hole, holeBuilder: ErasedInstantiator<(), Hole>) {
			        self.session = session
			        self.hole = hole
			        self.holeBuilder = holeBuilder
			    }

			    @Received let session: LazilyInstantiated<Session>
			    @Instantiated let hole: Hole
			    @Instantiated(fulfilledByType: "Hole") let holeBuilder: ErasedInstantiator<(), Hole>
			}
			""",
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(pageBuilder: SendableInstantiator<Page>) {
			        self.pageBuilder = pageBuilder
			    }

			    @Instantiated let pageBuilder: SendableInstantiator<Page>
			}

			@Instantiable
			public final class Page: Instantiable, @unchecked Sendable {
			    public init(session: LazilyInstantiated<Session>, screen: Screen) {
			        self.session = session
			        self.screen = screen
			    }

			    @Instantiated let session: LazilyInstantiated<Session>
			    @Instantiated let screen: Screen
			}

			@Instantiable
			extension Hole: Instantiable {
			    public static func instantiate(session: LazilyInstantiated<Session>) -> Hole {
			        Hole()
			    }
			}

			@Instantiable
			extension Session: Instantiable {
			    public static func instantiate() -> Session {
			        Session()
			    }
			}
			""",
		)
		#expect(output == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            pageBuilder: __safeDI_App_Page_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                pageBuilder: pageBuilder
		            )
		        }

		        public var pageBuilder: __safeDI_App_Page_MockConfiguration { __safeDI_storage.pageBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                pageBuilder: __safeDI_App_Page_MockConfiguration
		            ) {
		                self.pageBuilder = pageBuilder
		            }

		            let pageBuilder: __safeDI_App_Page_MockConfiguration
		        }
		    }

		    public static func mock(
		        holeSendableBuilder: (@Sendable () -> Hole)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(holeSendableBuilder: holeSendableBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        holeSendableBuilder __safeDI_holeSendableBuilder: (@Sendable () -> Hole)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_pageBuilder__pageBuilder_session_safeDIBuilder = safeDIOverrides.pageBuilder.session
		        let __safeDI_pageBuilder__safeDIBuilder = safeDIOverrides.pageBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_session() -> Session {
		            if let safeDIBuilder = __safeDI_pageBuilder__pageBuilder_session_safeDIBuilder { safeDIBuilder() } else { Session.instantiate() }
		        }
		        @Sendable nonisolated func __safeDI_pageBuilder() -> Page {
		            let session = LazilyInstantiated<Session>(__safeDI_session)
		            func __safeDI_screen() -> Screen {
		                func __safeDI_holeBuilder_Screen_holeBuilder(session: LazilyInstantiated<Session>) -> ErasedInstantiator<(), Hole>.Builder {
		                    func __safeDI_holeBuilder() -> Hole {
		                        Hole.instantiate(session: session)
		                    }
		                    return { _ in __safeDI_holeBuilder() }
		                }
		                func __safeDI_holeBuilder_Screen() -> Screen.SafeDIMockScope_Hole.__safeDI_Builder<Hole> {
		                    .init(
		                        hole: { scope in
		                            let session = scope.session
		                            let hole: Hole = Hole.instantiate(session: session)
		                            return hole
		                        },
		                        holeBuilder: { values in __safeDI_holeBuilder_Screen_holeBuilder(session: values.session) }
		                    )
		                }
		                _ = Screen.__safeDI_Screen_mock_EC54FDCF536AB6AA.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Screen.__safeDI_mock(session: session, holeBuilder: __safeDI_holeSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_holeBuilder_Screen())
		            }
		            let screen: Screen = __safeDI_screen()
		            return Page.__safeDI_init(session: session, screen: screen, safeDIBuilder: __safeDI_pageBuilder__safeDIBuilder)
		        }
		        let pageBuilder = SendableInstantiator<Page>(__safeDI_pageBuilder)
		        return Root(pageBuilder: pageBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_94C2F805921F2309 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Page` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Page_MockConfiguration: Sendable {
		    public init(
		        session: (@Sendable () -> Session)? = nil,
		        _ safeDIBuilder: (@Sendable (LazilyInstantiated<Session>, Screen) -> Page)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            session: session,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var session: (@Sendable () -> Session)? { __safeDI_storage.session }
		    /// Overrides how `Page` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (LazilyInstantiated<Session>, Screen) -> Page)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            session: (@Sendable () -> Session)?,
		            safeDIBuilder: (@Sendable (LazilyInstantiated<Session>, Screen) -> Page)?
		        ) {
		            self.session = session
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let session: (@Sendable () -> Session)?
		        let safeDIBuilder: (@Sendable (LazilyInstantiated<Session>, Screen) -> Page)?
		    }
		}

		extension Page {
		    static func __safeDI_init(session: LazilyInstantiated<Session>, screen: Screen, safeDIBuilder: (@Sendable (LazilyInstantiated<Session>, Screen) -> Page)?) -> Page {
		        if let safeDIBuilder { safeDIBuilder(session, screen) } else { Page(session: session, screen: screen) }
		    }
		}
		#endif

		""", "Unexpected output \(output ?? "")")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_triesMocksOptionalBuilderFirst_whenPublicMocksCallOfAnotherModulesPublicMockFillsPlace() async throws {
		// `Root`'s public mock calls `Screen`'s, whose place of `Service` its fill builds with `DefaultService`, and takes
		// `serviceBuilder: (() -> Service)? = nil` for that place: the records hand the call the builder a test passes before
		// the fill, and hand the override closure of `screen` the same choice, as the walk does, or a builder a test passes
		// would be ignored. The root keeps its tree, whose walk the records are compared with.
		let (output, reports) = try await mockOfRootUnderMockGateSwitches(feed: Self.screenFillingService, app: Self.rootCallingScreenFillingService)
		#expect(output == Self.rootCallingScreenFillingServiceMock)
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsFillsTreeFromRecords_whenFillBuildsTypeThatDeclaresPublicMock() async throws {
		// `Root`'s mock calls `Screen`'s and fills its place of `Service` with `DefaultService`, which builds `Badge`, whose
		// type declares a public mock and has no place: no override reaches a fill's tree, so the walk builds `Badge` with its
		// initializer, as production does, and the records make the fill's tree the same way. The root keeps its tree, whose
		// walk the records are compared with.
		let (output, reports) = try await mockOfRootUnderMockGateSwitches(feed: Self.screenFillingServiceAndBadge, app: Self.rootFillingServiceWithBadge)
		#expect(output == Self.rootFillingServiceWithBadgeMock)
		#expect(reports.map { "\($0.root) \($0.refusal ?? "-") \($0.isLaidOutFromNodeRecords)" } == ["Root - true"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsFillsTreeFromRecords_whenFillBuildsTypeThatDeclaresPublicMockAndHasPlace() async throws {
		// As `mock_buildsFillsTreeFromRecords_whenFillBuildsTypeThatDeclaresPublicMock`, but `Badge` has a place of `Gadget`,
		// which the walk binds from the builder `Root`'s mock takes: the call of `Badge`'s mock inside the fill has records of
		// its own, which bind it from that builder too.
		let (_, reports) = try await mockOfRootUnderMockGateSwitches(feed: Self.screenFillingServiceAndBadgeWithPlace, app: Self.rootFillingServiceWithBadge)
		#expect(reports.map { "\($0.root) \($0.refusal ?? "-") \($0.isLaidOutFromNodeRecords)" } == ["Root - true"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsFillsTreeFromRecords_whenPublicMocksFillBuildsTypeThatDeclaresPublicMock() async throws {
		// As `mock_buildsFillsTreeFromRecords_whenFillBuildsTypeThatDeclaresPublicMock`, with `Root`'s mock public.
		let (output, reports) = try await mockOfRootUnderMockGateSwitches(feed: Self.screenFillingServiceAndBadge, app: Self.publicRootFillingServiceWithBadge)
		#expect(output == Self.publicRootFillingServiceWithBadgeMock)
		#expect(reports.map { "\($0.root) \($0.refusal ?? "-") \($0.isLaidOutFromNodeRecords)" } == ["Root - true"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesPublicMockUnbuilt_whenItsWorldNamesBuilderForPlacesItsCallFills() async throws {
		// `Root` is left unbuilt, and takes its signature from its world, which names the builder of the places its call of
		// `Screen`'s public mock fills (`ScopeGenerator.publicMockFilledFamilies(ofWorldNames:)`): the records hand the call
		// that builder before its fill, as the tree's walk does.
		let (output, _, treeSkips) = try await mockOfRootReportingTreeSkips(feed: Self.screenFillingService, app: Self.rootCallingScreenFillingService)
		#expect(output == Self.rootCallingScreenFillingServiceMock)
		#expect(treeSkips == [MockRootTreeSkipReport(root: "Root", outcome: MockRootTreeSkipReport.leftUnbuilt)])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootFromRecords_whenPublicMocksCallThatFillsPlacesIsBuiltBeneathAnotherNode() async throws {
		// `Root`'s public mock builds `Holder`, which calls `Screen`'s public mock, whose place of `Service` `DefaultService`
		// fills: the records hand `Holder`'s function its configuration as an argument, as they hand every node of a public
		// mock its own, and lay the root out; the generated code compiles.
		let (_, reports) = try await mockOfRootUnderMockGateSwitches(feed: Self.screenFillingService, app: Self.rootBuildingHolderCallingScreenFillingService)
		#expect(reports.filter(\.isMockRoot).map { "\($0.refusal ?? "-") \($0.isLaidOutFromNodeRecords)" } == ["- true"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootAsTheWalkWritesIt_whenBuilderCallPassesUpIsBoundAgain() async throws {
		// `Root`'s mock calls `Screen`'s, fills its place of `Service` with `LiveService`, and passes up its place of
		// `ServiceSendable`, whose builder the call binds again under its label after the mock's guard, as it binds `Mark` again for
		// `MarkReader`: the records hand the called mock the builder's struct made of that binding, as the walk does.
		let (_, reports) = try await mockOfRootUnderMockGateSwitches(feed: Self.screenFillingServicePassingUpServiceSendableReceivingMark, app: Self.rootCallingScreenFillingServiceWithLive)
		#expect(reports.map { "\($0.root) \($0.refusal ?? "-") \($0.isLaidOutFromNodeRecords)" } == ["Root - true"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutFillsPlaceFromRecords_whenPublicMocksCallIsFilledByTypeWhosePlaceItTakes() async throws {
		// `Root`'s public mock calls `Screen`'s and fills its place of `Service` with `DefaultService`, which builds a place
		// of `Gadget` that `Root`'s mock takes a builder of: the place is one of `Root`'s own sites, and the records write
		// the call with no override of its own and hand the fill the builder of its place, as the walk wrote it.
		let (output, reports) = try await mockOfRootUnderMockGateSwitches(feed: Self.screenFillingService, app: Self.rootCallingScreenFillingServiceThatBuildsPlace)
		#expect(output == Self.rootCallingScreenFillingServiceThatBuildsPlaceMock)
		#expect(reports.filter(\.isMockRoot).map { "\($0.refusal ?? "-") \($0.isLaidOutFromNodeRecords)" } == ["- true"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsPromotedCallUnwrapped_whenCalledMocksTakeItAsOptionalParameter() async throws {
		// `Service`’s and `Vault`’s public mocks take `analytics` as an optional parameter, which `Root` promotes and builds
		// once by `Analytics`’s public mock: bound as the type the call returns, as the walk binds it.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			@Instantiable(generateMock: .public)
			public final class Analytics: Instantiable {
			    package init() {}
			}

			@Instantiable(generateMock: .public)
			public struct Service: Instantiable {
			    package init(analytics: Analytics) {
			        self.analytics = analytics
			    }

			    @Received let analytics: Analytics
			}

			@Instantiable(generateMock: .public)
			public struct Vault: Instantiable {
			    package init(analytics: Analytics) {
			        self.analytics = analytics
			    }

			    @Received let analytics: Analytics
			}
			""",
			app: """
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(service: Service, vault: Vault) {
			        self.service = service
			        self.vault = vault
			    }

			    @Received let service: Service
			    @Received let vault: Vault
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            analytics: (() -> Analytics)? = nil,
		            service: Service.SafeDIOverrides = .init(),
		            vault: Vault.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                analytics: analytics,
		                service: service,
		                vault: vault
		            )
		        }

		        var analytics: (() -> Analytics)? { __safeDI_storage.analytics }
		        var service: Service.SafeDIOverrides { __safeDI_storage.service }
		        var vault: Vault.SafeDIOverrides { __safeDI_storage.vault }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                analytics: (() -> Analytics)?,
		                service: Service.SafeDIOverrides,
		                vault: Vault.SafeDIOverrides
		            ) {
		                self.analytics = analytics
		                self.service = service
		                self.vault = vault
		            }

		            let analytics: (() -> Analytics)?
		            let service: Service.SafeDIOverrides
		            let vault: Vault.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Analytics.__safeDI_Analytics_mock_CBF29CE484222325.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let analytics = if let safeDIBuilder = safeDIOverrides.analytics { safeDIBuilder() } else { Analytics.__safeDI_mock() }
		        _ = Service.__safeDI_Service_mock_81027395670D1D21.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let service = Service.__safeDI_mock(analytics: analytics, safeDIOverrides: safeDIOverrides.service)
		        _ = Vault.__safeDI_Vault_mock_81027395670D1D21.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let vault = Vault.__safeDI_mock(analytics: analytics, safeDIOverrides: safeDIOverrides.vault)
		        return Root(service: service, vault: vault)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenConstantCallIsErasedToPropertysType() async throws {
		// Two terms claim `service`: the call, and production's erasure, which wraps the call in `AnyServicing`.
		let (output, reports) = try await mockOfRoot(
			feed: Self.erasedService,
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(analytics: Analytics, service: AnyServicing) {
			        self.analytics = analytics
			        self.service = service
			    }

			    @Instantiated let analytics: Analytics
			    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: true) let service: AnyServicing
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            analytics: (() -> Analytics)? = nil,
		            service: Service.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                analytics: analytics,
		                service: service
		            )
		        }

		        var analytics: (() -> Analytics)? { __safeDI_storage.analytics }
		        var service: Service.SafeDIOverrides { __safeDI_storage.service }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                analytics: (() -> Analytics)?,
		                service: Service.SafeDIOverrides
		            ) {
		                self.analytics = analytics
		                self.service = service
		            }

		            let analytics: (() -> Analytics)?
		            let service: Service.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let analytics = if let safeDIBuilder = safeDIOverrides.analytics { safeDIBuilder() } else { Analytics() }
		        _ = Service.__safeDI_Service_mock_81027395670D1D21.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let service = AnyServicing(Service.__safeDI_mock(analytics: analytics, safeDIOverrides: safeDIOverrides.service))
		        return Root(analytics: analytics, service: service)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenErasedInstantiatorCallsMock() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: Self.erasedService,
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(analytics: Analytics, serviceBuilder: ErasedInstantiator<(), AnyServicing>) {
			        self.analytics = analytics
			        self.serviceBuilder = serviceBuilder
			    }

			    @Instantiated let analytics: Analytics
			    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: true) let serviceBuilder: ErasedInstantiator<(), AnyServicing>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            analytics: (() -> Analytics)? = nil,
		            serviceBuilder: Service.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                analytics: analytics,
		                serviceBuilder: serviceBuilder
		            )
		        }

		        var analytics: (() -> Analytics)? { __safeDI_storage.analytics }
		        var serviceBuilder: Service.SafeDIOverrides { __safeDI_storage.serviceBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                analytics: (() -> Analytics)?,
		                serviceBuilder: Service.SafeDIOverrides
		            ) {
		                self.analytics = analytics
		                self.serviceBuilder = serviceBuilder
		            }

		            let analytics: (() -> Analytics)?
		            let serviceBuilder: Service.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let analytics = if let safeDIBuilder = safeDIOverrides.analytics { safeDIBuilder() } else { Analytics() }
		        _ = Service.__safeDI_Service_mock_81027395670D1D21.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_serviceBuilder() -> AnyServicing {
		            AnyServicing(Service.__safeDI_mock(analytics: analytics, safeDIOverrides: safeDIOverrides.serviceBuilder))
		        }
		        let serviceBuilder = ErasedInstantiator<(), AnyServicing>(__safeDI_serviceBuilder)
		        return Root(analytics: analytics, serviceBuilder: serviceBuilder)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenInstantiatorCallForwardsValue() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(forwardsID: true),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, screenBuilder: Instantiator<Screen>) {
			        self.session = session
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let session: Session
			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screenBuilder: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screenBuilder: screenBuilder
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screenBuilder: Screen.SafeDIOverrides { __safeDI_storage.screenBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screenBuilder: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screenBuilder = screenBuilder
		            }

		            let session: (() -> Session)?
		            let screenBuilder: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        _ = Screen.__safeDI_Screen_mock_B3DFA5A0540208AE.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_screenBuilder(id: Int) -> Screen {
		            Screen.__safeDI_mock(id: id, session: session, safeDIOverrides: safeDIOverrides.screenBuilder)
		        }
		        let screenBuilder = Instantiator<Screen> {
		            __safeDI_screenBuilder(id: $0)
		        }
		        return Root(session: session, screenBuilder: screenBuilder)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	/// The bytes pinned here are the engine's, which lifts every function into the root's body, and differ from the walk's;
	/// the values equal the walk's (`mock_readsEveryOverride_whenEveryPlaceOfCallsBeneathRootAndAnotherNodeIsOverridden`).
	/// Only a test lays a mock root out from records (`NodeRecordsObservation.laysOutMockRoots`, observed or not), so no
	/// run of `generate` writes these bytes.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenInstantiatorCallIsBuiltBeneathAnotherNode() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(forwardsID: true),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, middleBuilder: Instantiator<Middle>) {
			        self.session = session
			        self.middleBuilder = middleBuilder
			    }

			    @Instantiated let session: Session
			    @Instantiated let middleBuilder: Instantiator<Middle>
			}

			@Instantiable
			public final class Middle: Instantiable {
			    public init(session: Session, screenBuilder: Instantiator<Screen>) {
			        self.session = session
			        self.screenBuilder = screenBuilder
			    }

			    @Received let session: Session
			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            middleBuilder: Middle.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                middleBuilder: middleBuilder
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var middleBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.middleBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                middleBuilder: Middle.SafeDIMockConfiguration
		            ) {
		                self.session = session
		                self.middleBuilder = middleBuilder
		            }

		            let session: (() -> Session)?
		            let middleBuilder: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        _ = Screen.__safeDI_Screen_mock_B3DFA5A0540208AE.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_screenBuilder(id: Int, safeDIOverrides: Screen.SafeDIOverrides) -> Screen {
		            Screen.__safeDI_mock(id: id, session: session, safeDIOverrides: safeDIOverrides)
		        }
		        func __safeDI_middleBuilder(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let screenBuilder = Instantiator<Screen> {
		                __safeDI_screenBuilder(id: $0, safeDIOverrides: safeDIOverrides.screenBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session, screenBuilder) } else { Middle(session: session, screenBuilder: screenBuilder) }
		        }
		        let middleBuilder = Instantiator<Middle> {
		            __safeDI_middleBuilder(safeDIOverrides: safeDIOverrides.middleBuilder)
		        }
		        return Root(session: session, middleBuilder: middleBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Middle {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screenBuilder: Screen.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Session, Instantiator<Screen>) -> Middle)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screenBuilder: Screen.SafeDIOverrides { __safeDI_storage.screenBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Session, Instantiator<Screen>) -> Middle)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: Screen.SafeDIOverrides,
		                safeDIBuilder: ((Session, Instantiator<Screen>) -> Middle)?
		            ) {
		                self.screenBuilder = screenBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screenBuilder: Screen.SafeDIOverrides
		            let safeDIBuilder: ((Session, Instantiator<Screen>) -> Middle)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutEachCallFromNodeRecords_whenTwoLabelsCallOneMock() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, first: Screen, second: Screen) {
			        self.session = session
			        self.first = first
			        self.second = second
			    }

			    @Instantiated let session: Session
			    @Instantiated let first: Screen
			    @Instantiated let second: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            first: Screen.SafeDIOverrides = .init(),
		            second: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                first: first,
		                second: second
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var first: Screen.SafeDIOverrides { __safeDI_storage.first }
		        var second: Screen.SafeDIOverrides { __safeDI_storage.second }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                first: Screen.SafeDIOverrides,
		                second: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.first = first
		                self.second = second
		            }

		            let session: (() -> Session)?
		            let first: Screen.SafeDIOverrides
		            let second: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let first = Screen.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides.first)
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let second = Screen.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides.second)
		        return Root(session: session, first: first, second: second)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenMockPromotesIt() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, screen: Screen) {
			        self.session = session
			        self.screen = screen
			    }

			    @Instantiated let session: Session
			    @Received let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let screen = Screen.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides.screen)
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenCalledMockTakesNoOverrides() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(holdsAnalytics: false, receivesSession: false),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, screen: Screen) {
			        self.session = session
			        self.screen = screen
			    }

			    @Instantiated let session: Session
			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: (() -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: (() -> Screen)? { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: (() -> Screen)?
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: (() -> Screen)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        _ = Screen.__safeDI_Screen_mock_CBF29CE484222325.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let screen = if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder() } else { Screen.__safeDI_mock() }
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsCalledMocksOverridesInPublicConfiguration_whenPublicMocksConfiguredNodeCallsMockThatTakesOverrides() async throws {
		// `Holder`'s public configuration holds `Screen`'s own overrides under the call's label, as the walk's does; `Holder`'s
		// function takes that configuration as its overrides, where the walk reads `safeDIOverrides.holder.screen` from
		// `mock()`'s overrides instead (numbered difference 48).
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(receivesSession: false),
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(holder: Holder) {
			        self.holder = holder
			    }

			    @Instantiated let holder: Holder
			}

			@Instantiable
			public final class Holder: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            holder: __safeDI_App_Holder_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder
		            )
		        }

		        public var holder: __safeDI_App_Holder_MockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: __safeDI_App_Holder_MockConfiguration
		            ) {
		                self.holder = holder
		            }

		            let holder: __safeDI_App_Holder_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_holder(safeDIOverrides: __safeDI_App_Holder_MockConfiguration) -> Holder {
		            _ = Screen.__safeDI_Screen_mock_51799E6AA5E7B634.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let screen = Screen.__safeDI_mock(safeDIOverrides: safeDIOverrides.screen)
		            return Holder.__safeDI_init(screen: screen, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(holder: holder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Holder` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Holder_MockConfiguration {
		    public init(
		        screen: Screen.SafeDIOverrides = .init(),
		        _ safeDIBuilder: ((Screen) -> Holder)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            screen: screen,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		    /// Overrides how `Holder` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Screen) -> Holder)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            screen: Screen.SafeDIOverrides,
		            safeDIBuilder: ((Screen) -> Holder)?
		        ) {
		            self.screen = screen
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let screen: Screen.SafeDIOverrides
		        let safeDIBuilder: ((Screen) -> Holder)?
		    }
		}

		extension Holder {
		    static func __safeDI_init(screen: Screen, safeDIBuilder: ((Screen) -> Holder)?) -> Holder {
		        if let safeDIBuilder { safeDIBuilder(screen) } else { Holder(screen: screen) }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsOverrideClosureInPublicOverrides_whenPublicMockCallsMockThatTakesNoOverrides() async throws {
		// `Screen`'s mock takes no overrides, so `Root`'s public overrides hold the closure that builds it, as the walk's do.
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(holdsAnalytics: false, receivesSession: false),
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            screen: (() -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		        }

		        public var screen: (() -> Screen)? { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: (() -> Screen)?
		            ) {
		                self.screen = screen
		            }

		            let screen: (() -> Screen)?
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Screen.__safeDI_Screen_mock_CBF29CE484222325.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let screen = if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder() } else { Screen.__safeDI_mock() }
		        return Root(screen: screen)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenInstantiatorCallsMockThatTakesNoOverrides() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(forwardsID: true, holdsAnalytics: false, receivesSession: false),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, screenBuilder: Instantiator<Screen>) {
			        self.session = session
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let session: Session
			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screenBuilder: ((Int) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screenBuilder: screenBuilder
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screenBuilder: ((Int) -> Screen)? { __safeDI_storage.screenBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screenBuilder: ((Int) -> Screen)?
		            ) {
		                self.session = session
		                self.screenBuilder = screenBuilder
		            }

		            let session: (() -> Session)?
		            let screenBuilder: ((Int) -> Screen)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        _ = Screen.__safeDI_Screen_mock_F04A337DED4167F6.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_screenBuilder(id: Int) -> Screen {
		            if let safeDIBuilder = safeDIOverrides.screenBuilder { safeDIBuilder(id) } else { Screen.__safeDI_mock(id: id) }
		        }
		        let screenBuilder = Instantiator<Screen> {
		            __safeDI_screenBuilder(id: $0)
		        }
		        return Root(session: session, screenBuilder: screenBuilder)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenCallPassesBuilderUp() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(holdsService: true),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, screen: Screen) {
			        self.session = session
			        self.screen = screen
			    }

			    @Instantiated let session: Session
			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: @escaping () -> Service,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_serviceBuilder = serviceBuilder
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_screen() -> Screen {
		            let serviceBuilder: () -> Service = __safeDI_serviceBuilder
		            return Screen.__safeDI_mock(serviceBuilder: .init(__safeDI_noScope: serviceBuilder), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideClosureBuilderAsMockTakesIt_whenCallPassesBuilderUpToMockThatTakesNoOverrides() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(holdsService: true, holdsAnalytics: false, receivesSession: false),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, screen: Screen) {
			        self.session = session
			        self.screen = screen
			    }

			    @Instantiated let session: Session
			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: ((@escaping () -> Service) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: ((@escaping () -> Service) -> Screen)? { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: ((@escaping () -> Service) -> Screen)?
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: ((@escaping () -> Service) -> Screen)?
		        }
		    }

		    static func mock(
		        serviceBuilder: @escaping () -> Service,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_serviceBuilder = serviceBuilder
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_screen() -> Screen {
		            let serviceBuilder: () -> Service = __safeDI_serviceBuilder
		            return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder(serviceBuilder) } else { Screen.__safeDI_mock(serviceBuilder: .init(__safeDI_noScope: serviceBuilder)) }
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsOverrideBeforeLaidOutNodes_whenTypeThatCallsMockInstantiatesLabelOnlyIfAvailableThatNothingFulfills() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(),
			app: """
			public protocol Tracker {}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, tracker: (any Tracker)?, screen: Screen) {
			        self.session = session
			        self.tracker = tracker
			        self.screen = screen
			    }

			    @Instantiated let session: Session
			    @Instantiated(onlyIfAvailable: true) let tracker: (any Tracker)?
			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init(),
		            tracker: (any Tracker)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		            self.tracker = tracker
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        let tracker: (any Tracker)?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let tracker: (any Tracker)? = safeDIOverrides.tracker
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let screen = Screen.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides.screen)
		        return Root(session: session, tracker: tracker, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_returnsPlacesTypeFromCallsFunction_whenOverrideClosureOfPublicMockFulfillingAdditionalTypeReturnsPlacesType() async throws {
		// `Widget`'s `gadget` is `any GadgetApi`, which `Feed`'s `KitGadget` fulfills as an additional type. The override
		// closure of the call of `KitGadget`'s public mock returns the place's type, so the call's function returns it too,
		// as the walk's does.
		let (output, reports) = try await mockOfRootUnderMockGateSwitches(
			feed: """
			import SafeDI

			public protocol GadgetApi {}
			public protocol KitPartApi {}

			@Instantiable(fulfillingAdditionalTypes: [GadgetApi.self], generateMock: .public)
			public final class KitGadget: Instantiable, GadgetApi {
			    init(kitPart: any KitPartApi) {
			        self.kitPart = kitPart
			    }

			    @Instantiated let kitPart: any KitPartApi
			}
			""",
			app: """
			@Instantiable
			public final class Widget: Instantiable {
			    public init(gadget: any GadgetApi) {
			        self.gadget = gadget
			    }

			    @Instantiated let gadget: any GadgetApi
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(widgetBuilder: Instantiator<Widget>) {
			        self.widgetBuilder = widgetBuilder
			    }

			    @Instantiated let widgetBuilder: Instantiator<Widget>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            widgetBuilder: Widget.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                widgetBuilder: widgetBuilder
		            )
		        }

		        var widgetBuilder: Widget.SafeDIMockConfiguration { __safeDI_storage.widgetBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                widgetBuilder: Widget.SafeDIMockConfiguration
		            ) {
		                self.widgetBuilder = widgetBuilder
		            }

		            let widgetBuilder: Widget.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        kitPartApiBuilder: @escaping () -> any KitPartApi,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_kitPartApiBuilder = kitPartApiBuilder
		        _ = KitGadget.__safeDI_KitGadget_mock_C05ED1ABFC2E67AE.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_gadget(safeDIOverrides: ((@escaping () -> any KitPartApi) -> any GadgetApi)?) -> any GadgetApi {
		            let kitPartApiBuilder: () -> any KitPartApi = __safeDI_kitPartApiBuilder
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(kitPartApiBuilder) } else { KitGadget.__safeDI_mock(kitPartApiBuilder: .init(__safeDI_noScope: kitPartApiBuilder)) }
		        }
		        func __safeDI_widgetBuilder(safeDIOverrides: Widget.SafeDIMockConfiguration) -> Widget {
		            let gadget: any GadgetApi = __safeDI_gadget(safeDIOverrides: safeDIOverrides.gadget)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gadget) } else { Widget(gadget: gadget) }
		        }
		        let widgetBuilder = Instantiator<Widget> {
		            __safeDI_widgetBuilder(safeDIOverrides: safeDIOverrides.widgetBuilder)
		        }
		        return Root(widgetBuilder: widgetBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Widget {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gadget: ((@escaping () -> any KitPartApi) -> any GadgetApi)? = nil,
		            _ safeDIBuilder: ((any GadgetApi) -> Widget)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gadget: gadget,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gadget: ((@escaping () -> any KitPartApi) -> any GadgetApi)? { __safeDI_storage.gadget }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((any GadgetApi) -> Widget)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gadget: ((@escaping () -> any KitPartApi) -> any GadgetApi)?,
		                safeDIBuilder: ((any GadgetApi) -> Widget)?
		            ) {
		                self.gadget = gadget
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gadget: ((@escaping () -> any KitPartApi) -> any GadgetApi)?
		            let safeDIBuilder: ((any GadgetApi) -> Widget)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_returnsPlacesTypeFromCallSpelledInPlace_whenOverrideClosureOfPublicMockFulfillingAdditionalTypeReturnsPlacesType() async throws {
		// As above, but `App` fills `KitGadget`'s place of `KitPartApi`, so the call is spelled in place with its fill: its
		// function returns the place's type too.
		let (output, reports) = try await mockOfRootUnderMockGateSwitches(
			feed: """
			import SafeDI

			public protocol GadgetApi {}
			public protocol KitPartApi {}

			@Instantiable(fulfillingAdditionalTypes: [GadgetApi.self], generateMock: .public)
			public final class KitGadget: Instantiable, GadgetApi {
			    init(kitPart: any KitPartApi) {
			        self.kitPart = kitPart
			    }

			    @Instantiated let kitPart: any KitPartApi
			}
			""",
			app: """
			@Instantiable(fulfillingAdditionalTypes: [KitPartApi.self])
			public final class KitPartImpl: Instantiable, KitPartApi {
			    public init() {}
			}

			@Instantiable
			public final class Widget: Instantiable {
			    public init(gadget: any GadgetApi) {
			        self.gadget = gadget
			    }

			    @Instantiated let gadget: any GadgetApi
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(widgetBuilder: Instantiator<Widget>) {
			        self.widgetBuilder = widgetBuilder
			    }

			    @Instantiated let widgetBuilder: Instantiator<Widget>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            widgetBuilder: Widget.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                widgetBuilder: widgetBuilder
		            )
		        }

		        var widgetBuilder: Widget.SafeDIMockConfiguration { __safeDI_storage.widgetBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                widgetBuilder: Widget.SafeDIMockConfiguration
		            ) {
		                self.widgetBuilder = widgetBuilder
		            }

		            let widgetBuilder: Widget.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        kitPartApiBuilder: (() -> any KitPartApi)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_widgetBuilder(safeDIOverrides: Widget.SafeDIMockConfiguration) -> Widget {
		            func __safeDI_gadget() -> any GadgetApi {
		                func __safeDI_kitPartApiBuilder_KitGadget_kitPart() -> any KitPartApi {
		                    let kitPart: any KitPartApi = KitPartImpl()
		                    return kitPart
		                }
		                func __safeDI_kitPartApiBuilder_KitGadget() -> KitGadget.SafeDIMockScope_KitPartApi.__safeDI_Builder<any KitPartApi> {
		                    .init(kitPart: { _ in __safeDI_kitPartApiBuilder_KitGadget_kitPart() })
		                }
		                _ = KitGadget.__safeDI_KitGadget_mock_C05ED1ABFC2E67AE.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return if let safeDIBuilder = safeDIOverrides.gadget { safeDIBuilder({ if let kitPartApiBuilder { kitPartApiBuilder() } else { __safeDI_kitPartApiBuilder_KitGadget_kitPart() } }) } else { KitGadget.__safeDI_mock(kitPartApiBuilder: kitPartApiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_kitPartApiBuilder_KitGadget()) }
		            }
		            let gadget: any GadgetApi = __safeDI_gadget()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gadget) } else { Widget(gadget: gadget) }
		        }
		        let widgetBuilder = Instantiator<Widget> {
		            __safeDI_widgetBuilder(safeDIOverrides: safeDIOverrides.widgetBuilder)
		        }
		        return Root(widgetBuilder: widgetBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Widget {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gadget: ((@escaping () -> any KitPartApi) -> any GadgetApi)? = nil,
		            _ safeDIBuilder: ((any GadgetApi) -> Widget)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gadget: gadget,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gadget: ((@escaping () -> any KitPartApi) -> any GadgetApi)? { __safeDI_storage.gadget }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((any GadgetApi) -> Widget)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gadget: ((@escaping () -> any KitPartApi) -> any GadgetApi)?,
		                safeDIBuilder: ((any GadgetApi) -> Widget)?
		            ) {
		                self.gadget = gadget
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gadget: ((@escaping () -> any KitPartApi) -> any GadgetApi)?
		            let safeDIBuilder: ((any GadgetApi) -> Widget)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallPassingNil_whenSiblingTheCallReceivesOnlyIfAvailableIsBuiltAfterIt() async throws {
		// `Holder` and the call of `Screen`'s mock receive each other only if available. The call is built first and passed
		// `nil` for `holder`, which no call into its variant hands a declaration of, so the records lay it out as the walk
		// does.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			@Instantiable
			public final class Holder: Instantiable {
			    public init(screen: Screen?) {
			        self.screen = screen
			    }

			    @Received(onlyIfAvailable: true) let screen: Screen?
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(holder: Holder?) {
			        self.holder = holder
			    }

			    @Received(onlyIfAvailable: true) let holder: Holder?
			}
			""",
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(holder: Holder, screen: Screen) {
			        self.holder = holder
			        self.screen = screen
			    }

			    @Instantiated let holder: Holder
			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: ((Holder?) -> Screen)? = nil,
		            holder: ((Screen?) -> Holder)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                holder: holder
		            )
		        }

		        var screen: ((Holder?) -> Screen)? { __safeDI_storage.screen }
		        var holder: ((Screen?) -> Holder)? { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: ((Holder?) -> Screen)?,
		                holder: ((Screen?) -> Holder)?
		            ) {
		                self.screen = screen
		                self.holder = holder
		            }

		            let screen: ((Holder?) -> Screen)?
		            let holder: ((Screen?) -> Holder)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Screen.__safeDI_Screen_mock_7DA295844564D49E.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let screen = if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder(nil) } else { Screen.__safeDI_mock(holder: nil) }
		        let holder = if let safeDIBuilder = safeDIOverrides.holder { safeDIBuilder(screen) } else { Holder(screen: screen) }
		        return Root(holder: holder, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallReadingInstance_whenPublicMockTakesWrapperOfValueCallReceivesOnlyIfAvailable() async throws {
		// `Root.mock()` cannot build `Session` and takes the `LazilyInstantiated<Session>` its tree receives; the call of
		// `Screen`'s mock receives `session: Session?` only if available and is passed that wrapper's instance, as the walk
		// passes it.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public final class Session: Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(session: Session?) {
			        self.session = session
			    }

			    @Received(onlyIfAvailable: true) let session: Session?
			}
			""",
			app: """
			@Instantiable
			public final class Feed2: Instantiable {
			    public init(session: LazilyInstantiated<Session>) {
			        self.session = session
			    }

			    @Received let session: LazilyInstantiated<Session>
			}

			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(screen: Screen, feed2: Feed2) {
			        self.screen = screen
			        self.feed2 = feed2
			    }

			    @Instantiated let screen: Screen
			    @Instantiated let feed2: Feed2
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            screen: ((Session?) -> Screen)? = nil,
		            feed2: ((LazilyInstantiated<Session>) -> Feed2)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                feed2: feed2
		            )
		        }

		        public var screen: ((Session?) -> Screen)? { __safeDI_storage.screen }
		        public var feed2: ((LazilyInstantiated<Session>) -> Feed2)? { __safeDI_storage.feed2 }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: ((Session?) -> Screen)?,
		                feed2: ((LazilyInstantiated<Session>) -> Feed2)?
		            ) {
		                self.screen = screen
		                self.feed2 = feed2
		            }

		            let screen: ((Session?) -> Screen)?
		            let feed2: ((LazilyInstantiated<Session>) -> Feed2)?
		        }
		    }

		    public static func mock(
		        session: LazilyInstantiated<Session>,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        session: LazilyInstantiated<Session>,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Screen.__safeDI_Screen_mock_D4A974D59A93702C.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let screen = if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder(session.instance) } else { Screen.__safeDI_mock(session: session.instance) }
		        let feed2 = if let safeDIBuilder = safeDIOverrides.feed2 { safeDIBuilder(session) } else { Feed2(session: session) }
		        return Root(screen: screen, feed2: feed2)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_1237EAC7E69790A2 {}
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	// MARK: Refused

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenCalledMockTakesEscapingClosure() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			@Instantiable
			package final class Analytics: Instantiable {
			    package init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    package init(analytics: Analytics, onTap: @escaping () -> Void) {
			        self.analytics = analytics
			        self.onTap = onTap
			    }

			    @Instantiated let analytics: Analytics
			    @Received let onTap: () -> Void
			}
			""",
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		        }

		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        onTap: @escaping () -> Void,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Screen.__safeDI_Screen_mock_860690856004ABE7.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let screen = Screen.__safeDI_mock(onTap: onTap, safeDIOverrides: safeDIOverrides.screen)
		        return Root(screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootFromRecords_whenTreeBuildsPlaceOfPublicMockInlineFromPassedUpBuilder() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public protocol TrackerService: AnyObject {}

			public protocol Navigator: AnyObject {}

			@Instantiable
			public final class Session: Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable
			public final class Step: Instantiable {
			    init(trackerService: any TrackerService) {
			        self.trackerService = trackerService
			    }

			    @Instantiated public let trackerService: any TrackerService
			}

			@Instantiable
			public final class Hub: Instantiable {
			    init(navigator: any Navigator) {
			        self.navigator = navigator
			    }

			    @Instantiated public let navigator: any Navigator
			}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    init(step: Step, hub: Hub) {
			        self.step = step
			        self.hub = hub
			    }

			    @Instantiated public let step: Step
			    @Instantiated public let hub: Hub
			}

			@Instantiable(generateMock: .public)
			public final class Dock: Instantiable {
			    public init(trackerService: any TrackerService) {
			        self.trackerService = trackerService
			    }

			    @Instantiated public let trackerService: any TrackerService
			}
			""",
			app: """
			@Instantiable(fulfillingAdditionalTypes: [(any TrackerService).self])
			final class StubTracker: TrackerService, Instantiable {
			    init(session: Session) {
			        self.session = session
			    }

			    @Received let session: Session
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Navigator).self])
			final class LiveNavigator: Navigator, Instantiable {
			    init(panelBuilder: Instantiator<Panel>) {
			        self.panelBuilder = panelBuilder
			    }

			    @Instantiated let panelBuilder: Instantiator<Panel>
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    init(session: LazilyInstantiated<Session>, panel: Panel, dock: Dock) {
			        self.session = session
			        self.panel = panel
			        self.dock = dock
			    }

			    @Instantiated let session: LazilyInstantiated<Session>
			    @Instantiated let panel: Panel
			    @Instantiated let dock: Dock
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            panel: Panel.SafeDIOverrides = .init(),
		            dock: Dock.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                panel: panel,
		                dock: dock
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var panel: Panel.SafeDIOverrides { __safeDI_storage.panel }
		        var dock: Dock.SafeDIMockConfiguration { __safeDI_storage.dock }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                panel: Panel.SafeDIOverrides,
		                dock: Dock.SafeDIMockConfiguration
		            ) {
		                self.session = session
		                self.panel = panel
		                self.dock = dock
		            }

		            let session: (() -> Session)?
		            let panel: Panel.SafeDIOverrides
		            let dock: Dock.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        navigatorBuilder: @escaping () -> any Navigator,
		        trackerServiceBuilder: @escaping () -> any TrackerService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_navigatorBuilder = navigatorBuilder
		        let __safeDI_trackerServiceBuilder = trackerServiceBuilder
		        func __safeDI_session() -> Session {
		            if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        }
		        let session = LazilyInstantiated<Session>(__safeDI_session)
		        _ = Panel.__safeDI_Panel_mock_1704C117EB1F879C.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_panel() -> Panel {
		            let navigatorBuilder: () -> any Navigator = __safeDI_navigatorBuilder
		            let trackerServiceBuilder: () -> any TrackerService = __safeDI_trackerServiceBuilder
		            return Panel.__safeDI_mock(navigatorBuilder: .init(__safeDI_noScope: navigatorBuilder), trackerServiceBuilder: .init(__safeDI_noScope: trackerServiceBuilder), safeDIOverrides: safeDIOverrides.panel)
		        }
		        let panel: Panel = __safeDI_panel()
		        func __safeDI_dock(safeDIOverrides: Dock.SafeDIMockConfiguration) -> Dock {
		            let trackerService: any TrackerService = if safeDIOverrides.trackerService == nil { __safeDI_trackerServiceBuilder() } else if let safeDIBuilder = safeDIOverrides.trackerService { safeDIBuilder(session.instance) } else { StubTracker(session: session.instance) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(trackerService) } else { Dock(trackerService: trackerService) }
		        }
		        let dock: Dock = __safeDI_dock(safeDIOverrides: safeDIOverrides.dock)
		        return Root(session: session, panel: panel, dock: dock)
		    }
		}
		#endif

		#if DEBUG
		extension Dock {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            trackerService: ((Session) -> any TrackerService)? = nil,
		            _ safeDIBuilder: ((any TrackerService) -> Dock)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                trackerService: trackerService,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var trackerService: ((Session) -> any TrackerService)? { __safeDI_storage.trackerService }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((any TrackerService) -> Dock)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                trackerService: ((Session) -> any TrackerService)?,
		                safeDIBuilder: ((any TrackerService) -> Dock)?
		            ) {
		                self.trackerService = trackerService
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let trackerService: ((Session) -> any TrackerService)?
		            let safeDIBuilder: ((any TrackerService) -> Dock)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenTypeThatCallsMockBuildsItselfAndPassesAnswerOnlyIfAvailableThrough() async throws {
		// `Screen`’s public mock receives `session` only if available. `Holder` calls it, and `Holder` is built by `Root`, which
		// declares `session`, and by itself through `holderBuilder`, which passes the answer it is handed through. The answer
		// is read once around that loop: read again on every lap, the walk never ended.
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(receivesSessionOnlyIfAvailable: true),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, holder: Holder) {
			        self.session = session
			        self.holder = holder
			    }

			    @Instantiated let session: Session
			    @Instantiated let holder: Holder
			}

			@Instantiable
			public final class Holder: Instantiable {
			    public init(screen: Screen, holderBuilder: Instantiator<Holder>) {
			        self.screen = screen
			        self.holderBuilder = holderBuilder
			    }

			    @Instantiated let screen: Screen
			    @Instantiated let holderBuilder: Instantiator<Holder>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                holder: holder
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.session = session
		                self.holder = holder
		            }

		            let session: (() -> Session)?
		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_holder(__safeDI_entered: __safeDI_Entered<Holder.SafeDIMockConfiguration>) -> Holder {
		            _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let screen = Screen.__safeDI_mock(session: session, safeDIOverrides: __safeDI_entered.configuration.screen)
		            let holderBuilder = Instantiator<Holder> { __safeDI_holder(__safeDI_entered: __safeDI_entered.entering(0, Holder.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen, holderBuilder) } else { Holder(screen: screen, holderBuilder: holderBuilder) }
		        }
		        let holder: Holder = __safeDI_holder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.holder))
		        return Root(session: session, holder: holder)
		    }
		}
		#endif

		#if DEBUG
		extension Holder {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: Screen.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Screen, Instantiator<Holder>) -> Holder)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen, Instantiator<Holder>) -> Holder)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides,
		                safeDIBuilder: ((Screen, Instantiator<Holder>) -> Holder)?
		            ) {
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: Screen.SafeDIOverrides
		            let safeDIBuilder: ((Screen, Instantiator<Holder>) -> Holder)?
		        }
		    }
		}

		final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    lazy var configuration: Configuration = make()
		    let make: () -> Configuration
		}
		struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		        self.init(made: __safeDI_Made(configuration), top: top)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: found.made, top: place)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		    }
		    func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), above: top))
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenCallOfMockTakingNoOverridesIsBuiltByTypeThatBuildsItselfAndTakesEnteredPlaces() async throws {
		// `Screen`’s public mock takes no overrides, so `Holder`’s configuration holds a closure for it. `Holder` builds itself
		// through `holderBuilder`, so its function takes the places its mock entered, and hands the closure on with them. The
		// closure of the call is entered with them, or `nil` where `holderBuilder` leaves it out. `Screen` takes a default-valued
		// parameter, and `Feed2` receives a `session` of another type than `Screen`’s, which renames `Screen`’s.
		let (output, reports) = try await mockOfRoot(
			feed: Self.stampedScreen(holdsAnalytics: false),
			app: Self.holderBuildingItselfBesideFeedReceivingSessionOfAnotherType,
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init(),
		            session: (() -> Marker)? = nil,
		            feed2: ((Marker) -> Feed2)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder,
		                session: session,
		                feed2: feed2
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }
		        var session: (() -> Marker)? { __safeDI_storage.session }
		        var feed2: ((Marker) -> Feed2)? { __safeDI_storage.feed2 }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration,
		                session: (() -> Marker)?,
		                feed2: ((Marker) -> Feed2)?
		            ) {
		                self.holder = holder
		                self.session = session
		                self.feed2 = feed2
		            }

		            let holder: Holder.SafeDIMockConfiguration
		            let session: (() -> Marker)?
		            let feed2: ((Marker) -> Feed2)?
		        }
		    }

		    static func mock(
		        session_Session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        _ = Screen.__safeDI_Screen_mock_2DF0D21098B54001.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_screen(__safeDI_entered: __safeDI_Entered<((Session) -> Screen)?>) -> Screen {
		            let session: Session = session_Session
		            return if let safeDIBuilder = __safeDI_entered.configuration { safeDIBuilder(session) } else { Screen.__safeDI_mock(session: session) }
		        }
		        func __safeDI_holderBuilder(__safeDI_entered: __safeDI_Entered<Holder.SafeDIMockConfiguration>) -> Holder {
		            let screen: Screen = __safeDI_screen(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.screen))
		            let holderBuilder = Instantiator<Holder> { __safeDI_holderBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Holder.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if __safeDI_entered.isLeftOut { Holder(screen: screen, holderBuilder: holderBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen, holderBuilder) } else { Holder(screen: screen, holderBuilder: holderBuilder) }
		        }
		        func __safeDI_holder(__safeDI_entered: __safeDI_Entered<Holder.SafeDIMockConfiguration>) -> Holder {
		            let screen: Screen = __safeDI_screen(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.screen))
		            let holderBuilder = Instantiator<Holder> { __safeDI_holderBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Holder.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen, holderBuilder) } else { Holder(screen: screen, holderBuilder: holderBuilder) }
		        }
		        let holder: Holder = __safeDI_holder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.holder))
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Marker() }
		        let feed2 = if let safeDIBuilder = safeDIOverrides.feed2 { safeDIBuilder(session) } else { Feed2(session: session) }
		        return Root(holder: holder, feed2: feed2)
		    }
		}
		#endif

		#if DEBUG
		extension Holder {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: ((Session) -> Screen)? = nil,
		            _ safeDIBuilder: ((Screen, Instantiator<Holder>) -> Holder)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: ((Session) -> Screen)? { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen, Instantiator<Holder>) -> Holder)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: ((Session) -> Screen)?,
		                safeDIBuilder: ((Screen, Instantiator<Holder>) -> Holder)?
		            ) {
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: ((Session) -> Screen)?
		            let safeDIBuilder: ((Screen, Instantiator<Holder>) -> Holder)?
		        }
		    }
		}

		final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    lazy var configuration: Configuration = make()
		    let make: () -> Configuration
		}
		struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let isLeftOut: Bool
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        self.isLeftOut = isLeftOut
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		        self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		        self.made = made
		        self.top = top
		        self.isLeftOut = isLeftOut
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    let isLeftOut: Bool
		    var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: place.isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func passing<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        .init(made: __safeDI_Made(handed), top: top, isLeftOut: isLeftOut)
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenCallOfMockTakingOverridesIsBuiltByTypeThatBuildsItselfAndTakesEnteredPlaces() async throws {
		// `Screen`’s public mock takes its own overrides, so `Holder`’s configuration holds them. `Holder` builds itself through
		// `holderBuilder`, so its function takes the places its mock entered, and hands the overrides on with them: the
		// overrides are entered with them, or an empty value where `holderBuilder` leaves them out. `Screen` takes a
		// default-valued parameter, and `Feed2` receives a `session` of another type than `Screen`’s, which renames `Screen`’s.
		let (output, reports) = try await mockOfRoot(
			feed: Self.stampedScreen(holdsAnalytics: true),
			app: Self.holderBuildingItselfBesideFeedReceivingSessionOfAnotherType,
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init(),
		            session: (() -> Marker)? = nil,
		            feed2: ((Marker) -> Feed2)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder,
		                session: session,
		                feed2: feed2
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }
		        var session: (() -> Marker)? { __safeDI_storage.session }
		        var feed2: ((Marker) -> Feed2)? { __safeDI_storage.feed2 }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration,
		                session: (() -> Marker)?,
		                feed2: ((Marker) -> Feed2)?
		            ) {
		                self.holder = holder
		                self.session = session
		                self.feed2 = feed2
		            }

		            let holder: Holder.SafeDIMockConfiguration
		            let session: (() -> Marker)?
		            let feed2: ((Marker) -> Feed2)?
		        }
		    }

		    static func mock(
		        session_Session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        _ = Screen.__safeDI_Screen_mock_294C71A74CC28720.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_screen(__safeDI_entered: __safeDI_Entered<Screen.SafeDIOverrides>) -> Screen {
		            let session: Session = session_Session
		            return Screen.__safeDI_mock(session: session, safeDIOverrides: __safeDI_entered.configuration)
		        }
		        func __safeDI_holderBuilder(__safeDI_entered: __safeDI_Entered<Holder.SafeDIMockConfiguration>) -> Holder {
		            let screen: Screen = __safeDI_screen(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? Screen.SafeDIOverrides() : __safeDI_entered.configuration.screen))
		            let holderBuilder = Instantiator<Holder> { __safeDI_holderBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Holder.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if __safeDI_entered.isLeftOut { Holder(screen: screen, holderBuilder: holderBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen, holderBuilder) } else { Holder(screen: screen, holderBuilder: holderBuilder) }
		        }
		        func __safeDI_holder(__safeDI_entered: __safeDI_Entered<Holder.SafeDIMockConfiguration>) -> Holder {
		            let screen: Screen = __safeDI_screen(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.screen))
		            let holderBuilder = Instantiator<Holder> { __safeDI_holderBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Holder.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen, holderBuilder) } else { Holder(screen: screen, holderBuilder: holderBuilder) }
		        }
		        let holder: Holder = __safeDI_holder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.holder))
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Marker() }
		        let feed2 = if let safeDIBuilder = safeDIOverrides.feed2 { safeDIBuilder(session) } else { Feed2(session: session) }
		        return Root(holder: holder, feed2: feed2)
		    }
		}
		#endif

		#if DEBUG
		extension Holder {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: Screen.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Screen, Instantiator<Holder>) -> Holder)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen, Instantiator<Holder>) -> Holder)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides,
		                safeDIBuilder: ((Screen, Instantiator<Holder>) -> Holder)?
		            ) {
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: Screen.SafeDIOverrides
		            let safeDIBuilder: ((Screen, Instantiator<Holder>) -> Holder)?
		        }
		    }
		}

		final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    lazy var configuration: Configuration = make()
		    let make: () -> Configuration
		}
		struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let isLeftOut: Bool
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        self.isLeftOut = isLeftOut
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		        self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		        self.made = made
		        self.top = top
		        self.isLeftOut = isLeftOut
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    let isLeftOut: Bool
		    var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: place.isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func passing<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        .init(made: __safeDI_Made(handed), top: top, isLeftOut: isLeftOut)
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsOverridesClosure_whenConstantCallIsBuiltBeneathSendableInstantiator() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: Self.sendableScreen,
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, Sendable {
			    public init(middleBuilder: SendableInstantiator<Middle>) {
			        self.middleBuilder = middleBuilder
			    }

			    @Instantiated let middleBuilder: SendableInstantiator<Middle>
			}

			@Instantiable
			public final class Middle: Instantiable, Sendable {
			    public init(session: Session, screen: Screen) {
			        self.session = session
			        self.screen = screen
			    }

			    @Instantiated let session: Session
			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            middleBuilder: Middle.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                middleBuilder: middleBuilder
		            )
		        }

		        var middleBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.middleBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                middleBuilder: Middle.SafeDIMockConfiguration
		            ) {
		                self.middleBuilder = middleBuilder
		            }

		            let middleBuilder: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_middleBuilder__overrides = safeDIOverrides.middleBuilder
		        @Sendable nonisolated func __safeDI_middleBuilder() -> Middle {
		            let session = if let safeDIBuilder = __safeDI_middleBuilder__overrides.session { safeDIBuilder() } else { Session() }
		            _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let screen = Screen.__safeDI_mock(session: session, safeDIOverrides: __safeDI_middleBuilder__overrides.screen?() ?? .init())
		            return if let safeDIBuilder = __safeDI_middleBuilder__overrides.safeDIBuilder { safeDIBuilder(session, screen) } else { Middle(session: session, screen: screen) }
		        }
		        let middleBuilder = SendableInstantiator<Middle>(__safeDI_middleBuilder)
		        return Root(middleBuilder: middleBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Middle {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            session: (@Sendable () -> Session)? = nil,
		            screen: (@Sendable () -> Screen.SafeDIOverrides)? = nil,
		            _ safeDIBuilder: (@Sendable (Session, Screen) -> Middle)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var session: (@Sendable () -> Session)? { __safeDI_storage.session }
		        var screen: (@Sendable () -> Screen.SafeDIOverrides)? { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Session, Screen) -> Middle)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                session: (@Sendable () -> Session)?,
		                screen: (@Sendable () -> Screen.SafeDIOverrides)?,
		                safeDIBuilder: (@Sendable (Session, Screen) -> Middle)?
		            ) {
		                self.session = session
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let session: (@Sendable () -> Session)?
		            let screen: (@Sendable () -> Screen.SafeDIOverrides)?
		            let safeDIBuilder: (@Sendable (Session, Screen) -> Middle)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesPlainOverrides_whenRootPromotesCallTypeBuiltBeneathSendableInstantiatorReceives() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: Self.sendableScreen,
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, Sendable {
			    public init(middleBuilder: SendableInstantiator<Middle>) {
			        self.middleBuilder = middleBuilder
			    }

			    @Instantiated let middleBuilder: SendableInstantiator<Middle>
			}

			@Instantiable
			public final class Middle: Instantiable, Sendable {
			    public init(session: Session, screen: Screen) {
			        self.session = session
			        self.screen = screen
			    }

			    @Instantiated let session: Session
			    @Received let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init(),
		            middleBuilder: Middle.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen,
		                middleBuilder: middleBuilder
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        var middleBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.middleBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides,
		                middleBuilder: Middle.SafeDIMockConfiguration
		            ) {
		                self.session = session
		                self.screen = screen
		                self.middleBuilder = middleBuilder
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		            let middleBuilder: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let screen = Screen.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides.screen)
		        let __safeDI_middleBuilder__overrides = safeDIOverrides.middleBuilder
		        @Sendable nonisolated func __safeDI_middleBuilder() -> Middle {
		            let session = if let safeDIBuilder = __safeDI_middleBuilder__overrides.session { safeDIBuilder() } else { Session() }
		            return if let safeDIBuilder = __safeDI_middleBuilder__overrides.safeDIBuilder { safeDIBuilder(session, screen) } else { Middle(session: session, screen: screen) }
		        }
		        let middleBuilder = SendableInstantiator<Middle>(__safeDI_middleBuilder)
		        return Root(middleBuilder: middleBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Middle {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            session: (@Sendable () -> Session)? = nil,
		            _ safeDIBuilder: (@Sendable (Session, Screen) -> Middle)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var session: (@Sendable () -> Session)? { __safeDI_storage.session }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Session, Screen) -> Middle)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                session: (@Sendable () -> Session)?,
		                safeDIBuilder: (@Sendable (Session, Screen) -> Middle)?
		            ) {
		                self.session = session
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let session: (@Sendable () -> Session)?
		            let safeDIBuilder: (@Sendable (Session, Screen) -> Middle)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsOverridesClosure_whenInstantiatorCallIsBuiltBeneathSendableInstantiator() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: Self.sendableScreen,
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, Sendable {
			    public init(middleBuilder: SendableInstantiator<Middle>) {
			        self.middleBuilder = middleBuilder
			    }

			    @Instantiated let middleBuilder: SendableInstantiator<Middle>
			}

			@Instantiable
			public final class Middle: Instantiable, @unchecked Sendable {
			    public init(session: Session, screenBuilder: Instantiator<Screen>) {
			        self.session = session
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let session: Session
			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            middleBuilder: Middle.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                middleBuilder: middleBuilder
		            )
		        }

		        var middleBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.middleBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                middleBuilder: Middle.SafeDIMockConfiguration
		            ) {
		                self.middleBuilder = middleBuilder
		            }

		            let middleBuilder: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_middleBuilder__overrides = safeDIOverrides.middleBuilder
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        @Sendable nonisolated func __safeDI_screenBuilder(session: Session?) -> Screen {
		            Screen.__safeDI_mock(session: session, safeDIOverrides: __safeDI_middleBuilder__overrides.screenBuilder?() ?? .init())
		        }
		        @Sendable nonisolated func __safeDI_middleBuilder() -> Middle {
		            let session = if let safeDIBuilder = __safeDI_middleBuilder__overrides.session { safeDIBuilder() } else { Session() }
		            let screenBuilder = Instantiator<Screen> {
		                __safeDI_screenBuilder(session: session)
		            }
		            return if let safeDIBuilder = __safeDI_middleBuilder__overrides.safeDIBuilder { safeDIBuilder(session, screenBuilder) } else { Middle(session: session, screenBuilder: screenBuilder) }
		        }
		        let middleBuilder = SendableInstantiator<Middle>(__safeDI_middleBuilder)
		        return Root(middleBuilder: middleBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Middle {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            session: (@Sendable () -> Session)? = nil,
		            screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)? = nil,
		            _ safeDIBuilder: (@Sendable (Session, Instantiator<Screen>) -> Middle)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screenBuilder: screenBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var session: (@Sendable () -> Session)? { __safeDI_storage.session }
		        var screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)? { __safeDI_storage.screenBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Session, Instantiator<Screen>) -> Middle)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                session: (@Sendable () -> Session)?,
		                screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)?,
		                safeDIBuilder: (@Sendable (Session, Instantiator<Screen>) -> Middle)?
		            ) {
		                self.session = session
		                self.screenBuilder = screenBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let session: (@Sendable () -> Session)?
		            let screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)?
		            let safeDIBuilder: (@Sendable (Session, Instantiator<Screen>) -> Middle)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFunctionOverridesClosureMakes_whenInstantiatorCallIsBuiltBeneathConstantOfSendableConfiguration() async throws {
		let (output, reports) = try await mockOfRoot(
			feed: Self.sendableScreen,
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(middle: Middle) {
			        self.middle = middle
			    }

			    @Instantiated let middle: Middle
			}

			@Instantiable(generateMock: true)
			public final class Holder: Instantiable, Sendable {
			    public init(middleBuilder: SendableInstantiator<Middle>) {
			        self.middleBuilder = middleBuilder
			    }

			    @Instantiated let middleBuilder: SendableInstantiator<Middle>
			}

			@Instantiable
			public final class Middle: Instantiable, @unchecked Sendable {
			    public init(session: Session, screenBuilder: Instantiator<Screen>) {
			        self.session = session
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let session: Session
			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Holder {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            middleBuilder: Middle.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                middleBuilder: middleBuilder
		            )
		        }

		        var middleBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.middleBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                middleBuilder: Middle.SafeDIMockConfiguration
		            ) {
		                self.middleBuilder = middleBuilder
		            }

		            let middleBuilder: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Holder {
		        let __safeDI_middleBuilder__overrides = safeDIOverrides.middleBuilder
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        @Sendable nonisolated func __safeDI_screenBuilder(session: Session?) -> Screen {
		            Screen.__safeDI_mock(session: session, safeDIOverrides: __safeDI_middleBuilder__overrides.screenBuilder?() ?? .init())
		        }
		        @Sendable nonisolated func __safeDI_middleBuilder() -> Middle {
		            let session = if let safeDIBuilder = __safeDI_middleBuilder__overrides.session { safeDIBuilder() } else { Session() }
		            let screenBuilder = Instantiator<Screen> {
		                __safeDI_screenBuilder(session: session)
		            }
		            return if let safeDIBuilder = __safeDI_middleBuilder__overrides.safeDIBuilder { safeDIBuilder(session, screenBuilder) } else { Middle(session: session, screenBuilder: screenBuilder) }
		        }
		        let middleBuilder = SendableInstantiator<Middle>(__safeDI_middleBuilder)
		        return Holder(middleBuilder: middleBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            middle: Middle.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                middle: middle
		            )
		        }

		        var middle: Middle.SafeDIMockConfiguration { __safeDI_storage.middle }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                middle: Middle.SafeDIMockConfiguration
		            ) {
		                self.middle = middle
		            }

		            let middle: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_screenBuilder(session: Session?, safeDIOverrides: Screen.SafeDIOverrides) -> Screen {
		            Screen.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides)
		        }
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		            let screenBuilder = Instantiator<Screen> {
		                __safeDI_screenBuilder(session: session, safeDIOverrides: safeDIOverrides.screenBuilder?() ?? .init())
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session, screenBuilder) } else { Middle(session: session, screenBuilder: screenBuilder) }
		        }
		        let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		        return Root(middle: middle)
		    }
		}
		#endif

		#if DEBUG
		extension Middle {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            session: (@Sendable () -> Session)? = nil,
		            screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)? = nil,
		            _ safeDIBuilder: (@Sendable (Session, Instantiator<Screen>) -> Middle)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screenBuilder: screenBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var session: (@Sendable () -> Session)? { __safeDI_storage.session }
		        var screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)? { __safeDI_storage.screenBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Session, Instantiator<Screen>) -> Middle)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                session: (@Sendable () -> Session)?,
		                screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)?,
		                safeDIBuilder: (@Sendable (Session, Instantiator<Screen>) -> Middle)?
		            ) {
		                self.session = session
		                self.screenBuilder = screenBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let session: (@Sendable () -> Session)?
		            let screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)?
		            let safeDIBuilder: (@Sendable (Session, Instantiator<Screen>) -> Middle)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallReadingOverridesInEachParentsForm_whenOneParentsConfigurationIsSendableAndAnothersIsNot() async throws {
		// `Screen`, another module's public mock, is called beneath `Middle`, built in a `SendableInstantiator`, whose
		// configuration holds the call's overrides as a `@Sendable` closure, and beneath `Other`, built by value, whose
		// configuration holds them as they are. One record makes the call, and each parent's body reads the overrides in its
		// own configuration's form, as the walk writes the call in each.
		let app = """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable, Sendable {
		    public init(middleBuilder: SendableInstantiator<Middle>, other: Other) {
		        self.middleBuilder = middleBuilder
		        self.other = other
		    }

		    @Instantiated let middleBuilder: SendableInstantiator<Middle>
		    @Instantiated let other: Other
		}

		@Instantiable
		public final class Middle: Instantiable, Sendable {
		    public init(session: Session, screen: Screen) {
		        self.session = session
		        self.screen = screen
		    }

		    @Instantiated let session: Session
		    @Instantiated let screen: Screen
		}

		@Instantiable
		public final class Other: Instantiable, Sendable {
		    public init(session: Session, screen: Screen) {
		        self.session = session
		        self.screen = screen
		    }

		    @Instantiated let session: Session
		    @Instantiated let screen: Screen
		}
		"""
		let (output, reports) = try await mockOfRoot(feed: Self.sendableScreen, app: app)

		#expect(reports.map(\.everyRefusal) == [[]])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            middleBuilder: Middle.SafeDIMockConfiguration = .init(),
		            other: Other.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                middleBuilder: middleBuilder,
		                other: other
		            )
		        }

		        var middleBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.middleBuilder }
		        var other: Other.SafeDIMockConfiguration { __safeDI_storage.other }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                middleBuilder: Middle.SafeDIMockConfiguration,
		                other: Other.SafeDIMockConfiguration
		            ) {
		                self.middleBuilder = middleBuilder
		                self.other = other
		            }

		            let middleBuilder: Middle.SafeDIMockConfiguration
		            let other: Other.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_middleBuilder__overrides = safeDIOverrides.middleBuilder
		        @Sendable nonisolated func __safeDI_middleBuilder() -> Middle {
		            let session = if let safeDIBuilder = __safeDI_middleBuilder__overrides.session { safeDIBuilder() } else { Session() }
		            _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let screen = Screen.__safeDI_mock(session: session, safeDIOverrides: __safeDI_middleBuilder__overrides.screen?() ?? .init())
		            return if let safeDIBuilder = __safeDI_middleBuilder__overrides.safeDIBuilder { safeDIBuilder(session, screen) } else { Middle(session: session, screen: screen) }
		        }
		        let middleBuilder = SendableInstantiator<Middle>(__safeDI_middleBuilder)
		        func __safeDI_other(safeDIOverrides: Other.SafeDIMockConfiguration) -> Other {
		            let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		            _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let screen = Screen.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides.screen)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session, screen) } else { Other(session: session, screen: screen) }
		        }
		        let other: Other = __safeDI_other(safeDIOverrides: safeDIOverrides.other)
		        return Root(middleBuilder: middleBuilder, other: other)
		    }
		}
		#endif

		#if DEBUG
		extension Middle {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            session: (@Sendable () -> Session)? = nil,
		            screen: (@Sendable () -> Screen.SafeDIOverrides)? = nil,
		            _ safeDIBuilder: (@Sendable (Session, Screen) -> Middle)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var session: (@Sendable () -> Session)? { __safeDI_storage.session }
		        var screen: (@Sendable () -> Screen.SafeDIOverrides)? { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Session, Screen) -> Middle)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                session: (@Sendable () -> Session)?,
		                screen: (@Sendable () -> Screen.SafeDIOverrides)?,
		                safeDIBuilder: (@Sendable (Session, Screen) -> Middle)?
		            ) {
		                self.session = session
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let session: (@Sendable () -> Session)?
		            let screen: (@Sendable () -> Screen.SafeDIOverrides)?
		            let safeDIBuilder: (@Sendable (Session, Screen) -> Middle)?
		        }
		    }
		}

		extension Other {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Session, Screen) -> Other)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Session, Screen) -> Other)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides,
		                safeDIBuilder: ((Session, Screen) -> Other)?
		            ) {
		                self.session = session
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		            let safeDIBuilder: ((Session, Screen) -> Other)?
		        }
		    }
		}
		#endif

		""", "Unexpected output \(output ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallHandedOverridesInEachParentsForm_whenCallHeldInInstantiatorUnderParentsOfBothForms() async throws {
		// As above, with each parent holding the call in an `Instantiator`, whose builder function is handed the call's
		// overrides: each parent's body hands them in its own configuration's form. The types are not `Sendable`, since an
		// `Instantiator` is not.
		let app = """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(middleBuilder: SendableInstantiator<Middle>, other: Other) {
		        self.middleBuilder = middleBuilder
		        self.other = other
		    }

		    @Instantiated let middleBuilder: SendableInstantiator<Middle>
		    @Instantiated let other: Other
		}

		@Instantiable
		public final class Middle: Instantiable {
		    public init(session: Session, screenBuilder: Instantiator<Screen>) {
		        self.session = session
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated let session: Session
		    @Instantiated let screenBuilder: Instantiator<Screen>
		}

		@Instantiable
		public final class Other: Instantiable {
		    public init(session: Session, screenBuilder: Instantiator<Screen>) {
		        self.session = session
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated let session: Session
		    @Instantiated let screenBuilder: Instantiator<Screen>
		}
		"""
		let (output, reports) = try await mockOfRoot(feed: Self.sendableScreen, app: app)

		#expect(reports.map(\.everyRefusal) == [[]])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            middleBuilder: Middle.SafeDIMockConfiguration = .init(),
		            other: Other.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                middleBuilder: middleBuilder,
		                other: other
		            )
		        }

		        var middleBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.middleBuilder }
		        var other: Other.SafeDIMockConfiguration { __safeDI_storage.other }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                middleBuilder: Middle.SafeDIMockConfiguration,
		                other: Other.SafeDIMockConfiguration
		            ) {
		                self.middleBuilder = middleBuilder
		                self.other = other
		            }

		            let middleBuilder: Middle.SafeDIMockConfiguration
		            let other: Other.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_middleBuilder__overrides = safeDIOverrides.middleBuilder
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        @Sendable nonisolated func __safeDI_screenBuilder(session: Session?, safeDIOverrides: Screen.SafeDIOverrides) -> Screen {
		            Screen.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides)
		        }
		        @Sendable nonisolated func __safeDI_middleBuilder() -> Middle {
		            let session = if let safeDIBuilder = __safeDI_middleBuilder__overrides.session { safeDIBuilder() } else { Session() }
		            let screenBuilder = Instantiator<Screen> {
		                __safeDI_screenBuilder(session: session, safeDIOverrides: __safeDI_middleBuilder__overrides.screenBuilder?() ?? .init())
		            }
		            return if let safeDIBuilder = __safeDI_middleBuilder__overrides.safeDIBuilder { safeDIBuilder(session, screenBuilder) } else { Middle(session: session, screenBuilder: screenBuilder) }
		        }
		        let middleBuilder = SendableInstantiator<Middle>(__safeDI_middleBuilder)
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_screenBuilder_(session: Session?, safeDIOverrides: Screen.SafeDIOverrides) -> Screen {
		            Screen.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides)
		        }
		        func __safeDI_other(safeDIOverrides: Other.SafeDIMockConfiguration) -> Other {
		            let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		            let screenBuilder = Instantiator<Screen> {
		                __safeDI_screenBuilder_(session: session, safeDIOverrides: safeDIOverrides.screenBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session, screenBuilder) } else { Other(session: session, screenBuilder: screenBuilder) }
		        }
		        let other: Other = __safeDI_other(safeDIOverrides: safeDIOverrides.other)
		        return Root(middleBuilder: middleBuilder, other: other)
		    }
		}
		#endif

		#if DEBUG
		extension Middle {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            session: (@Sendable () -> Session)? = nil,
		            screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)? = nil,
		            _ safeDIBuilder: (@Sendable (Session, Instantiator<Screen>) -> Middle)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screenBuilder: screenBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var session: (@Sendable () -> Session)? { __safeDI_storage.session }
		        var screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)? { __safeDI_storage.screenBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Session, Instantiator<Screen>) -> Middle)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                session: (@Sendable () -> Session)?,
		                screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)?,
		                safeDIBuilder: (@Sendable (Session, Instantiator<Screen>) -> Middle)?
		            ) {
		                self.session = session
		                self.screenBuilder = screenBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let session: (@Sendable () -> Session)?
		            let screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)?
		            let safeDIBuilder: (@Sendable (Session, Instantiator<Screen>) -> Middle)?
		        }
		    }
		}

		extension Other {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            session: (() -> Session)? = nil,
		            screenBuilder: Screen.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Session, Instantiator<Screen>) -> Other)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screenBuilder: screenBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screenBuilder: Screen.SafeDIOverrides { __safeDI_storage.screenBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Session, Instantiator<Screen>) -> Other)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screenBuilder: Screen.SafeDIOverrides,
		                safeDIBuilder: ((Session, Instantiator<Screen>) -> Other)?
		            ) {
		                self.session = session
		                self.screenBuilder = screenBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let session: (() -> Session)?
		            let screenBuilder: Screen.SafeDIOverrides
		            let safeDIBuilder: ((Session, Instantiator<Screen>) -> Other)?
		        }
		    }
		}
		#endif

		""", "Unexpected output \(output ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsFillsPlaceFromBuilder_whenCallsFillInstantiatesTypeNothingFulfills() async throws {
		// `DefaultService`, the fill of `Screen`'s `service`, instantiates `gizmo: any Gizmo`, which nothing fulfills, so
		// `mock()` takes `gizmoBuilder`, which the fill's function calls at its top, as the walk binds it.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				public protocol Gizmo {}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init(gizmo: any Gizmo) {
				        self.gizmo = gizmo
				    }

				    @Instantiated let gizmo: any Gizmo
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        gizmoBuilder: @escaping () -> any Gizmo,
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service(_ scope: Screen.SafeDIMockScope_Service.service_Values) -> Service {
		                func __safeDI_service() -> DefaultService {
		                    let gizmo: any Gizmo = gizmoBuilder()
		                    return DefaultService(gizmo: gizmo)
		                }
		                let service: Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { scope in __safeDI_serviceBuilder_Screen_service(scope) })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsPlaceBeneathFillFromBuilder_whenTypeInsideCallsFillInstantiatesTypeNothingFulfills() async throws {
		// `DefaultService`, the fill of `Screen`'s `service`, instantiates `Holder`, which instantiates `gizmo: any Gizmo`,
		// which nothing fulfills, so `mock()` takes `gizmoBuilder`, which `Holder`'s function calls at its top.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				public protocol Gizmo {}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init(holder: Holder) {
				        self.holder = holder
				    }

				    @Instantiated let holder: Holder
				}

				@Instantiable
				public final class Holder: Instantiable {
				    public init(gizmo: any Gizmo) {
				        self.gizmo = gizmo
				    }

				    @Instantiated let gizmo: any Gizmo
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        gizmoBuilder: @escaping () -> any Gizmo,
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service(_ scope: Screen.SafeDIMockScope_Service.service_Values) -> Service {
		                func __safeDI_service() -> DefaultService {
		                    func __safeDI_holder() -> Holder {
		                        let gizmo: any Gizmo = gizmoBuilder()
		                        return Holder(gizmo: gizmo)
		                    }
		                    let holder: Holder = __safeDI_holder()
		                    return DefaultService(holder: holder)
		                }
		                let service: Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { scope in __safeDI_serviceBuilder_Screen_service(scope) })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenCallFillsBuilder() async throws {
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init() {}
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in
		                    let service: Service = DefaultService()
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenInstantiatorCallFillsBuilder() async throws {
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screenBuilder: Instantiator<Screen>) {
				        self.session = session
				        self.screenBuilder = screenBuilder
				    }

				    @Instantiated let session: Session
				    @Instantiated let screenBuilder: Instantiator<Screen>
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init() {}
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screenBuilder: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screenBuilder: screenBuilder
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screenBuilder: Screen.SafeDIOverrides { __safeDI_storage.screenBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screenBuilder: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screenBuilder = screenBuilder
		            }

		            let session: (() -> Session)?
		            let screenBuilder: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screenBuilder() -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in
		                    let service: Service = DefaultService()
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screenBuilder)
		        }
		        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		        return Root(session: session, screenBuilder: screenBuilder)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFunctionForwardedValue_whenInstantiatorCallThatFillsBuilderForwardsValue() async throws {
		// The function the `Instantiator` holds takes the value `Screen` is forwarded, and declares the call's fills inside it.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(forwardsID: true, holdsService: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screenBuilder: Instantiator<Screen>) {
				        self.session = session
				        self.screenBuilder = screenBuilder
				    }

				    @Instantiated let session: Session
				    @Instantiated let screenBuilder: Instantiator<Screen>
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init() {}
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screenBuilder: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screenBuilder: screenBuilder
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screenBuilder: Screen.SafeDIOverrides { __safeDI_storage.screenBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screenBuilder: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screenBuilder = screenBuilder
		            }

		            let session: (() -> Session)?
		            let screenBuilder: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screenBuilder(id: Int) -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in
		                    let service: Service = DefaultService()
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_EE19BEC0E5EBECD4.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(id: id, serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screenBuilder)
		        }
		        let screenBuilder = Instantiator<Screen> {
		            __safeDI_screenBuilder(id: $0)
		        }
		        return Root(session: session, screenBuilder: screenBuilder)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideClosureFunctionOverFill_whenInstantiatorCallFillsBuilderOfMockThatTakesNoOverrides() async throws {
		// `Screen`'s mock takes no overrides, so `Root`'s hold a closure that builds `Screen`, which each call the
		// `Instantiator` makes hands a function over the fill of `service`, or the builder `mock()` takes in its place.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true, holdsAnalytics: false, receivesSession: false),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screenBuilder: Instantiator<Screen>) {
				        self.session = session
				        self.screenBuilder = screenBuilder
				    }

				    @Instantiated let session: Session
				    @Instantiated let screenBuilder: Instantiator<Screen>
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init() {}
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screenBuilder: ((@escaping () -> Service) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screenBuilder: screenBuilder
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screenBuilder: ((@escaping () -> Service) -> Screen)? { __safeDI_storage.screenBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screenBuilder: ((@escaping () -> Service) -> Screen)?
		            ) {
		                self.session = session
		                self.screenBuilder = screenBuilder
		            }

		            let session: (() -> Session)?
		            let screenBuilder: ((@escaping () -> Service) -> Screen)?
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screenBuilder() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service() -> Service {
		                let service: Service = DefaultService()
		                return service
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in __safeDI_serviceBuilder_Screen_service() })
		            }
		            _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = safeDIOverrides.screenBuilder { safeDIBuilder({ if let serviceBuilder { serviceBuilder() } else { __safeDI_serviceBuilder_Screen_service() } }) } else { Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen()) }
		        }
		        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		        return Root(session: session, screenBuilder: screenBuilder)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenCallThatFillsBuilderIsBuiltBeneathAnotherNode() async throws {
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, middle: Middle) {
				        self.session = session
				        self.middle = middle
				    }

				    @Instantiated let session: Session
				    @Instantiated let middle: Middle
				}

				@Instantiable
				public final class Middle: Instantiable {
				    public init(screen: Screen) {
				        self.screen = screen
				    }

				    @Instantiated let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init() {}
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            middle: Middle.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                middle: middle
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var middle: Middle.SafeDIMockConfiguration { __safeDI_storage.middle }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                middle: Middle.SafeDIMockConfiguration
		            ) {
		                self.session = session
		                self.middle = middle
		            }

		            let session: (() -> Session)?
		            let middle: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            func __safeDI_screen() -> Screen {
		                func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                    .init(service: { _ in
		                        let service: Service = DefaultService()
		                        return service
		                    })
		                }
		                _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		            }
		            let screen: Screen = __safeDI_screen()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen) } else { Middle(screen: screen) }
		        }
		        let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		        return Root(session: session, middle: middle)
		    }
		}
		#endif

		#if DEBUG
		extension Middle {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: Screen.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Screen) -> Middle)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen) -> Middle)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides,
		                safeDIBuilder: ((Screen) -> Middle)?
		            ) {
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: Screen.SafeDIOverrides
		            let safeDIBuilder: ((Screen) -> Middle)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsRootsOverridesAndNodesConfiguration_whenRootAndNodeBeneathItBuildCallThatFillsBuilder() async throws {
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen, middle: Middle) {
				        self.session = session
				        self.screen = screen
				        self.middle = middle
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				    @Instantiated let middle: Middle
				}

				@Instantiable
				public final class Middle: Instantiable {
				    public init(screen: Screen) {
				        self.screen = screen
				    }

				    @Instantiated let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init() {}
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init(),
		            middle: Middle.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen,
		                middle: middle
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        var middle: Middle.SafeDIMockConfiguration { __safeDI_storage.middle }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides,
		                middle: Middle.SafeDIMockConfiguration
		            ) {
		                self.session = session
		                self.screen = screen
		                self.middle = middle
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		            let middle: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in
		                    let service: Service = DefaultService()
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            func __safeDI_screen() -> Screen {
		                func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                    .init(service: { _ in
		                        let service: Service = DefaultService()
		                        return service
		                    })
		                }
		                _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		            }
		            let screen: Screen = __safeDI_screen()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen) } else { Middle(screen: screen) }
		        }
		        let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		        return Root(session: session, screen: screen, middle: middle)
		    }
		}
		#endif

		#if DEBUG
		extension Middle {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: Screen.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Screen) -> Middle)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen) -> Middle)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides,
		                safeDIBuilder: ((Screen) -> Middle)?
		            ) {
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: Screen.SafeDIOverrides
		            let safeDIBuilder: ((Screen) -> Middle)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsEachBodysConfiguration_whenTwoNodesBuildCallThatFillsBuilder() async throws {
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, middle: Middle, other: Other) {
				        self.session = session
				        self.middle = middle
				        self.other = other
				    }

				    @Instantiated let session: Session
				    @Instantiated let middle: Middle
				    @Instantiated let other: Other
				}

				@Instantiable
				public final class Other: Instantiable {
				    public init(screen: Screen) {
				        self.screen = screen
				    }

				    @Instantiated let screen: Screen
				}

				@Instantiable
				public final class Middle: Instantiable {
				    public init(screen: Screen) {
				        self.screen = screen
				    }

				    @Instantiated let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init() {}
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            middle: Middle.SafeDIMockConfiguration = .init(),
		            other: Other.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                middle: middle,
		                other: other
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var middle: Middle.SafeDIMockConfiguration { __safeDI_storage.middle }
		        var other: Other.SafeDIMockConfiguration { __safeDI_storage.other }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                middle: Middle.SafeDIMockConfiguration,
		                other: Other.SafeDIMockConfiguration
		            ) {
		                self.session = session
		                self.middle = middle
		                self.other = other
		            }

		            let session: (() -> Session)?
		            let middle: Middle.SafeDIMockConfiguration
		            let other: Other.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            func __safeDI_screen() -> Screen {
		                func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                    .init(service: { _ in
		                        let service: Service = DefaultService()
		                        return service
		                    })
		                }
		                _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		            }
		            let screen: Screen = __safeDI_screen()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen) } else { Middle(screen: screen) }
		        }
		        let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		        func __safeDI_other(safeDIOverrides: Other.SafeDIMockConfiguration) -> Other {
		            func __safeDI_screen() -> Screen {
		                func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                    .init(service: { _ in
		                        let service: Service = DefaultService()
		                        return service
		                    })
		                }
		                _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		            }
		            let screen: Screen = __safeDI_screen()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen) } else { Other(screen: screen) }
		        }
		        let other: Other = __safeDI_other(safeDIOverrides: safeDIOverrides.other)
		        return Root(session: session, middle: middle, other: other)
		    }
		}
		#endif

		#if DEBUG
		extension Middle {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: Screen.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Screen) -> Middle)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen) -> Middle)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides,
		                safeDIBuilder: ((Screen) -> Middle)?
		            ) {
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: Screen.SafeDIOverrides
		            let safeDIBuilder: ((Screen) -> Middle)?
		        }
		    }
		}

		extension Other {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: Screen.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Screen) -> Other)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen) -> Other)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides,
		                safeDIBuilder: ((Screen) -> Other)?
		            ) {
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: Screen.SafeDIOverrides
		            let safeDIBuilder: ((Screen) -> Other)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsConfigurationFunctionWasEnteredWith_whenRootAndTypeThatBuildsItselfBuildCallThatFillsBuilder() async throws {
		// `Root` and `Holder` both build `screen`, and `Holder` builds itself through `holderBuilder`, so its function takes the
		// places entered: the call written in `Root`'s body reads `mock()`'s overrides, and the one in `Holder`'s function the
		// configuration that function was entered with.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen, holder: Holder) {
				        self.session = session
				        self.screen = screen
				        self.holder = holder
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				    @Instantiated let holder: Holder
				}

				@Instantiable
				public final class Holder: Instantiable {
				    public init(screen: Screen, holderBuilder: Instantiator<Holder>) {
				        self.screen = screen
				        self.holderBuilder = holderBuilder
				    }

				    @Instantiated let screen: Screen
				    @Instantiated let holderBuilder: Instantiator<Holder>
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init() {}
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init(),
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen,
		                holder: holder
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides,
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.session = session
		                self.screen = screen
		                self.holder = holder
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in
		                    let service: Service = DefaultService()
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        func __safeDI_holder(__safeDI_entered: __safeDI_Entered<Holder.SafeDIMockConfiguration>) -> Holder {
		            func __safeDI_screen() -> Screen {
		                func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                    .init(service: { _ in
		                        let service: Service = DefaultService()
		                        return service
		                    })
		                }
		                _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: __safeDI_entered.configuration.screen)
		            }
		            let screen: Screen = __safeDI_screen()
		            let holderBuilder = Instantiator<Holder> { __safeDI_holder(__safeDI_entered: __safeDI_entered.entering(0, Holder.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen, holderBuilder) } else { Holder(screen: screen, holderBuilder: holderBuilder) }
		        }
		        let holder: Holder = __safeDI_holder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.holder))
		        return Root(session: session, screen: screen, holder: holder)
		    }
		}
		#endif

		#if DEBUG
		extension Holder {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: Screen.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Screen, Instantiator<Holder>) -> Holder)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen, Instantiator<Holder>) -> Holder)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides,
		                safeDIBuilder: ((Screen, Instantiator<Holder>) -> Holder)?
		            ) {
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: Screen.SafeDIOverrides
		            let safeDIBuilder: ((Screen, Instantiator<Holder>) -> Holder)?
		        }
		    }
		}

		final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    lazy var configuration: Configuration = make()
		    let make: () -> Configuration
		}
		struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		        self.init(made: __safeDI_Made(configuration), top: top)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: found.made, top: place)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		    }
		    func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), above: top))
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutFillsTreeInItsBody_whenTypeThatFillsBuilderInstantiatesAnother() async throws {
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init(cache: Cache) {
				        self.cache = cache
				    }

				    @Instantiated let cache: Cache
				}

				@Instantiable
				public final class Cache: Instantiable {
				    public init() {}
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service(_ scope: Screen.SafeDIMockScope_Service.service_Values) -> Service {
		                func __safeDI_service() -> DefaultService {
		                    let cache = Cache()
		                    return DefaultService(cache: cache)
		                }
		                let service: Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { scope in __safeDI_serviceBuilder_Screen_service(scope) })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenFillReceivesValueOnlyIfAvailableThatCallerDeclares() async throws {
		// `DefaultService`, the fill, receives `session` only if available, which `Root` instantiates above the call: the
		// fill takes it from the caller's scope and passes it on, as the walk does.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init(session: Session?) {
				        self.session = session
				    }

				    @Received(onlyIfAvailable: true) let session: Session?
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { scope in
		                    let session = scope.session
		                    let service: Service = DefaultService(session: session)
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenTypeInsideFillReceivesValueOnlyIfAvailableThatCallerDeclares() async throws {
		// `Cache`, which the fill instantiates, receives `session` only if available, which `Root` instantiates above the
		// call: the fill takes it from the caller's scope and hands it to `Cache`, as the walk does.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init(cache: Cache) {
				        self.cache = cache
				    }

				    @Instantiated let cache: Cache
				}

				@Instantiable
				public final class Cache: Instantiable {
				    public init(session: Session?) {
				        self.session = session
				    }

				    @Received(onlyIfAvailable: true) let session: Session?
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service(_ scope: Screen.SafeDIMockScope_Service.service_Values) -> Service {
		                let session = scope.session
		                func __safeDI_service() -> DefaultService {
		                    let cache = Cache(session: session)
		                    return DefaultService(cache: cache)
		                }
		                let service: Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { scope in __safeDI_serviceBuilder_Screen_service(scope) })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutFromNodeRecords_whenFillReceivesValueOnlyIfAvailableCallerDeclaresAfterCall() async throws {
		// `Root` declares `session` after `screen`, and the fill receives it only if available: the records order the call
		// after what its fill reads only if available, as the tree builds `session` first for the fill to read, so the root
		// is laid out from its records with the tree's text.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true, receivesSession: false),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(screen: Screen, session: Session) {
				        self.screen = screen
				        self.session = session
				    }

				    @Instantiated let screen: Screen
				    @Instantiated let session: Session
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init(session: Session?) {
				        self.session = session
				    }

				    @Received(onlyIfAvailable: true) let session: Session?
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in
		                    let service: Service = DefaultService(session: session)
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_FB79DE634D3ED03A.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(screen: screen, session: session)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFillRootsOverrideBinding_whenFillReceivesValueOnlyIfAvailableNothingAboveDeclares(integration: MultiModuleIntegration) async throws {
		// `DefaultService`, the fill, receives `session` only if available, which nothing above the call declares and
		// `Screen`'s place carries no field of: the walk binds it at the root from an override, which the fill reads.
		let (output, reports) = try await mockOfRootUnderMockGateSwitches(
			feed: Self.screen(holdsService: true, receivesSession: false),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class DefaultService: Service, Instantiable {
			    public init(session: Session?) {
			        self.session = session
			    }

			    @Received(onlyIfAvailable: true) let session: Session?
			}
			""",
			integration: integration,
		)
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIOverrides = .init(),
		            session: Session? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		            self.session = session
		        }

		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        let session: Session?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session: Session? = safeDIOverrides.session
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in
		                    let service: Service = DefaultService(session: session)
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_FB79DE634D3ED03A.self // \(Self.guardComment(under: integration, moduleName: "Feed", typeName: "Screen"))
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(screen: screen)
		    }
		}
		#endif
		""")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFillRootsOverrideBinding_whenTypeInsideFillReceivesValueOnlyIfAvailableNothingAboveDeclares(integration: MultiModuleIntegration) async throws {
		// `Cache`, which the fill instantiates, receives `session` only if available, which nothing above the call declares:
		// the fill takes the root's binding of its override and hands it to `Cache`, as the walk does.
		let (output, reports) = try await mockOfRootUnderMockGateSwitches(
			feed: Self.screen(holdsService: true, receivesSession: false),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class DefaultService: Service, Instantiable {
			    public init(cache: Cache) {
			        self.cache = cache
			    }

			    @Instantiated let cache: Cache
			}

			@Instantiable
			public final class Cache: Instantiable {
			    public init(session: Session?) {
			        self.session = session
			    }

			    @Received(onlyIfAvailable: true) let session: Session?
			}
			""",
			integration: integration,
		)
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIOverrides = .init(),
		            session: Session? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		            self.session = session
		        }

		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        let session: Session?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session: Session? = safeDIOverrides.session
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service(_ scope: Screen.SafeDIMockScope_Service.service_Values) -> Service {
		                func __safeDI_service() -> DefaultService {
		                    let cache = Cache(session: session)
		                    return DefaultService(cache: cache)
		                }
		                let service: Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { scope in __safeDI_serviceBuilder_Screen_service(scope) })
		            }
		            _ = Screen.__safeDI_Screen_mock_FB79DE634D3ED03A.self // \(Self.guardComment(under: integration, moduleName: "Feed", typeName: "Screen"))
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(screen: screen)
		    }
		}
		#endif
		""")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFillRootsParameter_whenFillRequiresValueNothingAboveDeclares(integration: MultiModuleIntegration) async throws {
		// `DefaultService`, the fill, requires `session`, which nothing above the call declares: the root builds it with its
		// override before its nodes, and the fill reads it.
		let (output, reports) = try await mockOfRootUnderMockGateSwitches(
			feed: Self.screen(holdsService: true, receivesSession: false),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class DefaultService: Service, Instantiable {
			    public init(session: Session) {
			        self.session = session
			    }

			    @Received let session: Session
			}
			""",
			integration: integration,
		)
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in
		                    let service: Service = DefaultService(session: session)
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_FB79DE634D3ED03A.self // \(Self.guardComment(under: integration, moduleName: "Feed", typeName: "Screen"))
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(screen: screen)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenCallFillsPlaceBeneathTypeOfCalledMocksTree() async throws {
		// `Screen`'s place is `Row`'s, so the call's root level function's member for `row` calls the level function of
		// `Row`'s level, whose member holds the fill's body.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: """
				import SafeDI

				@Instantiable
				public final class Session: Instantiable {
				    public init() {}
				}

				public protocol Service {}

				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable {
				    init(session: Session, row: Row) {
				        self.session = session
				        self.row = row
				    }

				    @Received let session: Session
				    @Instantiated let row: Row
				}

				@Instantiable
				public final class Row: Instantiable {
				    init(service: Service) {
				        self.service = service
				    }

				    @Instantiated let service: Service
				}
				""",
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init() {}
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(row: { _ in __safeDI_serviceBuilder_Screen_Row_Scope() })
		            }
		            func __safeDI_serviceBuilder_Screen_Row_Scope() -> Screen.SafeDIMockScope_Service.Row_Scope.__safeDI_Builder<Service> {
		                .init(service: { _ in
		                    let service: Service = DefaultService()
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_56303558EB64841C.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideClosureFunctionOverFill_whenCallFillsBuilderOfMockThatTakesNoOverrides() async throws {
		// `Screen`'s mock takes no overrides, so `Root`'s hold a closure that builds `Screen`, which the call hands a function
		// over the fill of `service`, or the builder `mock()` takes in its place.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true, holdsAnalytics: false, receivesSession: false),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init() {}
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: ((@escaping () -> Service) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: ((@escaping () -> Service) -> Screen)? { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: ((@escaping () -> Service) -> Screen)?
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: ((@escaping () -> Service) -> Screen)?
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service() -> Service {
		                let service: Service = DefaultService()
		                return service
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in __safeDI_serviceBuilder_Screen_service() })
		            }
		            _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder({ if let serviceBuilder { serviceBuilder() } else { __safeDI_serviceBuilder_Screen_service() } }) } else { Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen()) }
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenCallFillsBuilderOfMockThatCallsHandWrittenMock() async throws {
		// `Screen`'s public mock builds it with its hand-written `preview(service:)`, which `App` cannot call: `Root` calls
		// the generated mock, which takes no overrides, and the call and its fill of `service` are laid out as for a called
		// mock that builds its type with the initializer.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screenWithHandWrittenMock,
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init() {}
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: ((@escaping () -> Service) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: ((@escaping () -> Service) -> Screen)? { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: ((@escaping () -> Service) -> Screen)?
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: ((@escaping () -> Service) -> Screen)?
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service() -> Service {
		                let service: Service = DefaultService()
		                return service
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in __safeDI_serviceBuilder_Screen_service() })
		            }
		            _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder({ if let serviceBuilder { serviceBuilder() } else { __safeDI_serviceBuilder_Screen_service() } }) } else { Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen()) }
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFillValueCallPassesCalledMock_whenFillOfMockThatTakesNoOverridesReadsValueCalledMockReceives() async throws {
		// `DefaultService` receives `session`, which `Screen`'s place carries: the function the override closure is handed
		// calls the fill with the `session` the call passes `Screen`'s mock.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: """
				import SafeDI

				public protocol Service {}

				public final class Session {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable {
				    init(session: Session, service: Service) {
				        self.session = session
				        self.service = service
				    }

				    @Received let session: Session
				    @Instantiated let service: Service
				}
				""",
				app: """
				@Instantiable
				extension Session: Instantiable {
				    public static func instantiate() -> Session {
				        Session()
				    }
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init(session: Session) {
				        self.session = session
				    }

				    @Received let session: Session
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: ((Session, @escaping () -> Service) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: ((Session, @escaping () -> Service) -> Screen)? { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: ((Session, @escaping () -> Service) -> Screen)?
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: ((Session, @escaping () -> Service) -> Screen)?
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session: Session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session.instantiate() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service(session: Session) -> Service {
		                let service: Service = DefaultService(session: session)
		                return service
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { values in __safeDI_serviceBuilder_Screen_service(session: values.session) })
		            }
		            _ = Screen.__safeDI_Screen_mock_88A3B715D4678DFE.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder(session, { if let serviceBuilder { serviceBuilder() } else { __safeDI_serviceBuilder_Screen_service(session: session) } }) } else { Screen.__safeDI_mock(session: session, serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen()) }
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesOverridesEmpty_whenFillOfMockThatTakesNoOverridesReadsValueCalledMockRenames() async throws {
		// `Detail` receives `mainSession` under the label `session`, which `Live`, the fill of its place, reads: no function
		// over the fill alone hands it that value, so `Root`'s overrides hold no closure that builds `Detail`, whose mock takes
		// no overrides of its own, and the call's record reads none.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: """
				import SafeDI

				public protocol Api: AnyObject {}

				public final class Session {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public final class Detail: Instantiable {
				    init(session: Session, api: any Api) {
				        self.session = session
				        self.api = api
				    }

				    @Received(fulfilledByDependencyNamed: "mainSession", ofType: Session.self) public let session: Session
				    @Instantiated public let api: any Api
				}
				""",
				app: """
				@Instantiable
				extension Session: Instantiable {
				    public static func instantiate() -> Session {
				        Session()
				    }
				}

				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public final class Live: Instantiable, Api {
				    public init(session: Session) {
				        self.session = session
				    }

				    @Received public let session: Session
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, mainSession: Session, detail: Detail) {
				        self.session = session
				        self.mainSession = mainSession
				        self.detail = detail
				    }

				    @Instantiated public let session: Session
				    @Instantiated public let mainSession: Session
				    @Instantiated public let detail: Detail
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            mainSession: (() -> Session)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                mainSession: mainSession
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var mainSession: (() -> Session)? { __safeDI_storage.mainSession }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                mainSession: (() -> Session)?
		            ) {
		                self.session = session
		                self.mainSession = mainSession
		            }

		            let session: (() -> Session)?
		            let mainSession: (() -> Session)?
		        }
		    }

		    static func mock(
		        apiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session: Session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session.instantiate() }
		        let mainSession: Session = if let safeDIBuilder = safeDIOverrides.mainSession { safeDIBuilder() } else { Session.instantiate() }
		        func __safeDI_detail() -> Detail {
		            func __safeDI_apiBuilder_Detail() -> Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		                .init(api: { scope in
		                    let session = scope.session
		                    let api: any Api = Live(session: session)
		                    return api
		                })
		            }
		            _ = Detail.__safeDI_Detail_mock_91637A16F1E1A69C.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Detail.__safeDI_mock(mainSession: mainSession, apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_Detail())
		        }
		        let detail: Detail = __safeDI_detail()
		        return Root(session: session, mainSession: mainSession, detail: detail)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_declaresEmptyOverrides_whenRootsOnlyNodeIsCallNothingConfigures() async throws {
		// `Root` builds only `detail`, a call nothing configures (`Live`, the fill of its place, reads the value `Detail`
		// renames, so no override closure is offered): `mock()` still declares its `SafeDIOverrides`, empty, as the walk does.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: """
				import SafeDI

				public protocol Api: AnyObject {}

				public final class Session {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public final class Detail: Instantiable {
				    init(session: Session, api: any Api) {
				        self.session = session
				        self.api = api
				    }

				    @Received(fulfilledByDependencyNamed: "mainSession", ofType: Session.self) public let session: Session
				    @Instantiated public let api: any Api
				}
				""",
				app: """
				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public final class Live: Instantiable, Api {
				    public init(session: Session) {
				        self.session = session
				    }

				    @Received public let session: Session
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(mainSession: Session, detail: Detail) {
				        self.mainSession = mainSession
				        self.detail = detail
				    }

				    @Received public let mainSession: Session
				    @Instantiated public let detail: Detail
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init() {}
		    }

		    static func mock(
		        apiBuilder: (() -> any Api)? = nil,
		        mainSession: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_detail() -> Detail {
		            func __safeDI_apiBuilder_Detail() -> Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		                .init(api: { scope in
		                    let session = scope.session
		                    let api: any Api = Live(session: session)
		                    return api
		                })
		            }
		            _ = Detail.__safeDI_Detail_mock_91637A16F1E1A69C.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Detail.__safeDI_mock(mainSession: mainSession, apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_Detail())
		        }
		        let detail: Detail = __safeDI_detail()
		        return Root(mainSession: mainSession, detail: detail)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenRecordsOfFilledCallsAreOnAndFillReadsValueOnlyMockTakes() async throws {
		// `DefaultService` receives `token`, which no type of `Root`'s tree declares: `mock()` takes it, and the fill, declared
		// in the mock's body, reads that parameter, as the walk's fill does.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				public final class Token {
				    public init() {}
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Received let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init(token: Token) {
				        self.token = token
				    }

				    @Received let token: Token
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        token: Token,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in
		                    let service: Service = DefaultService(token: token)
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenRecordsOfFilledCallsAreOnAndFillReadsValueCallIsForwarded() async throws {
		// `Root` holds `Screen` in an instantiator that forwards `id`, which `DefaultService` receives: the fill reads the `id`
		// the call's function takes, as the walk's fill does.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(forwardsID: true, holdsService: true, holdsAnalytics: false, receivesSession: false),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(screenBuilder: Instantiator<Screen>) {
				        self.screenBuilder = screenBuilder
				    }

				    @Instantiated let screenBuilder: Instantiator<Screen>
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init(id: Int) {
				        self.id = id
				    }

				    @Received let id: Int
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screenBuilder: ((Int, @escaping () -> Service) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder
		            )
		        }

		        var screenBuilder: ((Int, @escaping () -> Service) -> Screen)? { __safeDI_storage.screenBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: ((Int, @escaping () -> Service) -> Screen)?
		            ) {
		                self.screenBuilder = screenBuilder
		            }

		            let screenBuilder: ((Int, @escaping () -> Service) -> Screen)?
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_screenBuilder(id: Int) -> Screen {
		            func __safeDI_serviceBuilder_Screen_service(id: Int) -> Service {
		                let service: Service = DefaultService(id: id)
		                return service
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { values in __safeDI_serviceBuilder_Screen_service(id: values.id) })
		            }
		            _ = Screen.__safeDI_Screen_mock_56F837B14CBC11BA.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = safeDIOverrides.screenBuilder { safeDIBuilder(id, { if let serviceBuilder { serviceBuilder() } else { __safeDI_serviceBuilder_Screen_service(id: id) } }) } else { Screen.__safeDI_mock(id: id, serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen()) }
		        }
		        let screenBuilder = Instantiator<Screen> {
		            __safeDI_screenBuilder(id: $0)
		        }
		        return Root(screenBuilder: screenBuilder)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenRecordsOfFilledCallsAreOnAndFillReadsValueTypeAroundCallDeclares() async throws {
		// `DefaultService` receives `token`, which `Root` instantiates before `screen`: the call's place declares the
		// caller's `token` and hands it to the fill, as the walk does.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				@Instantiable
				public final class Token: Instantiable {
				    public init() {}
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, token: Token, screen: Screen) {
				        self.session = session
				        self.token = token
				        self.screen = screen
				    }

				    @Received let session: Session
				    @Instantiated let token: Token
				    @Instantiated let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init(token: Token) {
				        self.token = token
				    }

				    @Received let token: Token
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                session: session,
		                screen: screen
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.token = token
		                self.session = session
		                self.screen = screen
		            }

		            let token: (() -> Token)?
		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in
		                    let service: Service = DefaultService(token: token)
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, token: token, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_refusesCall_whenCallFillsBuilder() async throws {
		let (_, reports) = try await mockOfRoot(
			feed: Self.screen(holdsService: true),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, screen: Screen) {
			        self.session = session
			        self.screen = screen
			    }

			    @Instantiated let session: Session
			    @Instantiated let screen: Screen
			}

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class DefaultService: Service, Instantiable {
			    public init() {}
			}
			""",
		)
		// Records of a mock root's filled calls lay the call out.
		#expect(reports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_reportsNoBuilderPassedUp_whenCallFillsItsOnlyBuilder() async throws {
		// The call fills its one builder and passes none up: its world holds the refusal of its fills, and no builder counts
		// as passed up for want of the fills' records.
		let (_, reports) = try await mockOfRoot(
			feed: Self.screen(holdsService: true),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, screen: Screen) {
			        self.session = session
			        self.screen = screen
			    }

			    @Instantiated let session: Session
			    @Instantiated let screen: Screen
			}

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class DefaultService: Service, Instantiable {
			    public init() {}
			}
			""",
		)
		// Records of a mock root's filled calls lay the call's constant fill out, so nothing is refused.
		#expect(reports.map(\.everyRefusal) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenFillsTypeInstantiatesInstantiator() async throws {
		// The fill's tree holds an `Instantiator`, whose builder function the records lay out as the walk writes it.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable
				public final class Clock: Instantiable {
				    public init() {}
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init(clockBuilder: Instantiator<Clock>) {
				        self.clockBuilder = clockBuilder
				    }

				    @Instantiated let clockBuilder: Instantiator<Clock>
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service(_ scope: Screen.SafeDIMockScope_Service.service_Values) -> Service {
		                func __safeDI_service() -> DefaultService {
		                    func __safeDI_clockBuilder() -> Clock {
		                        Clock()
		                    }
		                    let clockBuilder = Instantiator<Clock>(__safeDI_clockBuilder)
		                    return DefaultService(clockBuilder: clockBuilder)
		                }
		                let service: Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { scope in __safeDI_serviceBuilder_Screen_service(scope) })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenFillsTypeInstantiatesErasedValue() async throws {
		// The fill's tree holds a value erased to the property's type, which the records wrap as the walk does.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				public protocol Ticking {}

				public struct AnyTicking: Ticking {
				    public init(_ ticking: any Ticking) {}
				}

				@Instantiable
				public final class Clock: Ticking, Instantiable {
				    public init() {}
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init(clock: AnyTicking) {
				        self.clock = clock
				    }

				    @Instantiated(fulfilledByType: "Clock", erasedToConcreteExistential: true) let clock: AnyTicking
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service(_ scope: Screen.SafeDIMockScope_Service.service_Values) -> Service {
		                func __safeDI_service() -> DefaultService {
		                    let clock = AnyTicking(Clock())
		                    return DefaultService(clock: clock)
		                }
		                let service: Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { scope in __safeDI_serviceBuilder_Screen_service(scope) })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenFillIsBuiltWithItsHandWrittenMock() async throws {
		// The fill's type has a hand-written mock, which the walk, as every mock's tree, builds it with.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init() {}

				    public static func mock() -> DefaultService {
				        DefaultService()
				    }
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in
		                    let service: Service = DefaultService.mock()
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenFillsTypeInstantiatesTypeWithHandWrittenMock() async throws {
		// A type the fill's tree builds has a hand-written mock, which the walk builds it with.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable
				public final class Clock: Instantiable {
				    public init() {}

				    public static func mock() -> Clock {
				        Clock()
				    }
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init(clock: Clock) {
				        self.clock = clock
				    }

				    @Instantiated let clock: Clock
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service(_ scope: Screen.SafeDIMockScope_Service.service_Values) -> Service {
		                func __safeDI_service() -> DefaultService {
		                    let clock = Clock.mock()
		                    return DefaultService(clock: clock)
		                }
		                let service: Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { scope in __safeDI_serviceBuilder_Screen_service(scope) })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenFilledPlaceIsErasedInstantiator() async throws {
		// The place is an erased instantiator, whose fill returns the wrapper's builder rather than a value it binds.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.instantiatorScreen,
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init() {}
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        defaultService_AnyServiceBuilder: (() -> AnyService)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_defaultService_AnyServiceBuilder_Screen_serviceBuilder() -> ErasedInstantiator<(), AnyService>.Builder {
		                func __safeDI_serviceBuilder() -> DefaultService {
		                    DefaultService()
		                }
		                return { _ in AnyService(__safeDI_serviceBuilder()) }
		            }
		            func __safeDI_defaultService_AnyServiceBuilder_Screen() -> Screen.SafeDIMockScope_DefaultService_AnyService.__safeDI_Builder<AnyService> {
		                .init(serviceBuilder: { _ in __safeDI_defaultService_AnyServiceBuilder_Screen_serviceBuilder() })
		            }
		            _ = Screen.__safeDI_Screen_mock_115332C7ADE54192.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(defaultService_AnyServiceBuilder: defaultService_AnyServiceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_defaultService_AnyServiceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_declaresSharedFillBodyOnce_whenTwoCallsFillHoleWithTypeThatInstantiatesValue() async throws {
		// `screen` and `secondScreen` are two calls of `Screen`’s public mock, whose fills build `DefaultService` alike: the
		// records declare the body the two fills share once, before the tree, as the walk does
		// (`MockLowering.Walk.declareFillBodies`), and each fill calls it.
		let (output, reports) = try await mockOfRootUnderMockGateSwitches(
			feed: Self.screen(holdsService: true),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, screen: Screen, secondScreen: Screen) {
			        self.secondScreen = secondScreen
			        self.session = session
			        self.screen = screen
			    }

			    @Instantiated let session: Session
			    @Instantiated let screen: Screen
			    @Instantiated let secondScreen: Screen
			}

			@Instantiable
			public final class Clock: Instantiable {
			    public init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class DefaultService: Service, Instantiable {
			    public init(clock: Clock) {
			        self.clock = clock
			    }

			    @Instantiated let clock: Clock
			}
			""",
		)
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init(),
		            secondScreen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen,
		                secondScreen: secondScreen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        var secondScreen: Screen.SafeDIOverrides { __safeDI_storage.secondScreen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides,
		                secondScreen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		                self.secondScreen = secondScreen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		            let secondScreen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_fillBody_2958CBCB13993AEF() -> Service {
		            func __safeDI_service() -> DefaultService {
		                let clock = Clock()
		                return DefaultService(clock: clock)
		            }
		            let service: Service = __safeDI_service()
		            return service
		        }
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service(_ scope: Screen.SafeDIMockScope_Service.service_Values) -> Service {
		                return __safeDI_fillBody_2958CBCB13993AEF()
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { scope in __safeDI_serviceBuilder_Screen_service(scope) })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        func __safeDI_secondScreen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service(_ scope: Screen.SafeDIMockScope_Service.service_Values) -> Service {
		                return __safeDI_fillBody_2958CBCB13993AEF()
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { scope in __safeDI_serviceBuilder_Screen_service(scope) })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.secondScreen)
		        }
		        let secondScreen: Screen = __safeDI_secondScreen()
		        return Root(session: session, screen: screen, secondScreen: secondScreen)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsFillInEachCall_whenTwoCallsFillHoleWithTypeThatInstantiatesNothing() async throws {
		// A fill that builds nothing beneath its type is held by its call’s level function in place of a function
		// (`FillInlining`), so the two calls share no body, and the records lay each call out as the walk does.
		let (output, reports) = try await mockOfRootUnderMockGateSwitches(
			feed: Self.screen(holdsService: true),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, screen: Screen, secondScreen: Screen) {
			        self.secondScreen = secondScreen
			        self.session = session
			        self.screen = screen
			    }

			    @Instantiated let session: Session
			    @Instantiated let screen: Screen
			    @Instantiated let secondScreen: Screen
			}

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class DefaultService: Service, Instantiable {
			    public init() {}
			}
			""",
		)
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIOverrides = .init(),
		            secondScreen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen,
		                secondScreen: secondScreen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        var secondScreen: Screen.SafeDIOverrides { __safeDI_storage.secondScreen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIOverrides,
		                secondScreen: Screen.SafeDIOverrides
		            ) {
		                self.session = session
		                self.screen = screen
		                self.secondScreen = secondScreen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIOverrides
		            let secondScreen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in
		                    let service: Service = DefaultService()
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        func __safeDI_secondScreen() -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in
		                    let service: Service = DefaultService()
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.secondScreen)
		        }
		        let secondScreen: Screen = __safeDI_secondScreen()
		        return Root(session: session, screen: screen, secondScreen: secondScreen)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesCall_whenRecordsOfFilledCallsAreOnAndFillsTreeBuildsTypeThatDeclaresPublicMock() async throws {
		// No override reaches a fill's tree, so `Clock`, whose type declares a public mock and has no place, is built by its
		// initializer, as production builds it, and the records make the call.
		let (_, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable(generateMock: .public)
				public final class Clock: Instantiable {
				    public init() {}
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init(clock: Clock) {
				        self.clock = clock
				    }

				    @Instantiated let clock: Clock
				}
				""",
			)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesCall_whenRecordsOfFilledCallsAreOnAndRootBuildsDeclarationOfFillsTree() async throws {
		// `Root` builds `clock` with its override where the fill's tree builds it with none: one declaration two ways. The fill's
		// tree, which only the fill writes, builds `clock` by its initializer, as production does, and the records make the call.
		let (_, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.screen(holdsService: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen, clock: Clock) {
				        self.clock = clock
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				    @Instantiated let clock: Clock
				}

				@Instantiable
				public final class Clock: Instantiable {
				    public init() {}
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init(clock: Clock) {
				        self.clock = clock
				    }

				    @Instantiated let clock: Clock
				}
				""",
			)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsFillsWrapperBuilderWithNothing_whenOverrideClosureOfMockThatTakesNoOverridesIsHandedErasedPlaceThatForwardsNothing() async throws {
		// `Screen`'s mock takes no overrides, so `Root`'s hold a closure that builds `Screen`, handed a function over the fill
		// of `serviceBuilder`, an erased instantiator that forwards nothing: the fill returns the wrapper's builder, which the
		// function calls with `()`, since `mock()` takes a builder that takes nothing.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.erasedPlaceScreen(forwardsID: false),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable(conformsElsewhere: true)
				extension Session {
				    public static func instantiate() -> Session {
				        Session()
				    }
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Instantiable, Service {
				    public init() {}
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: ((Session, @escaping () -> any Service) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: ((Session, @escaping () -> any Service) -> Screen)? { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: ((Session, @escaping () -> any Service) -> Screen)?
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: ((Session, @escaping () -> any Service) -> Screen)?
		        }
		    }

		    static func mock(
		        defaultService_ServiceBuilder: (() -> any Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session: Session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session.instantiate() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_defaultService_ServiceBuilder_Screen_serviceBuilder() -> ErasedInstantiator<(), any Service>.Builder {
		                func __safeDI_serviceBuilder() -> DefaultService {
		                    DefaultService()
		                }
		                return { _ in __safeDI_serviceBuilder() }
		            }
		            func __safeDI_defaultService_ServiceBuilder_Screen() -> Screen.SafeDIMockScope_DefaultService_Service.__safeDI_Builder<any Service> {
		                .init(serviceBuilder: { _ in __safeDI_defaultService_ServiceBuilder_Screen_serviceBuilder() })
		            }
		            _ = Screen.__safeDI_Screen_mock_C90054F0521BEA8F.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder(session, { if let defaultService_ServiceBuilder { defaultService_ServiceBuilder() } else { __safeDI_defaultService_ServiceBuilder_Screen_serviceBuilder()(()) } }) } else { Screen.__safeDI_mock(session: session, defaultService_ServiceBuilder: defaultService_ServiceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_defaultService_ServiceBuilder_Screen()) }
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFillsWrapperBuilder_whenOverrideClosureOfMockThatTakesNoOverridesIsHandedErasedPlaceThatForwardsValue() async throws {
		// As above, but the place forwards `id`, so `mock()` takes the wrapper's builder, which the function over the fill
		// returns as it is.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: Self.erasedPlaceScreen(forwardsID: true),
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(session: Session, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: Session
				    @Instantiated let screen: Screen
				}

				@Instantiable(conformsElsewhere: true)
				extension Session {
				    public static func instantiate() -> Session {
				        Session()
				    }
				}

				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Instantiable, Service {
				    public init(id: Int) {
				        self.id = id
				    }

				    @Forwarded let id: Int
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: ((Session, @escaping ErasedInstantiator<Int, any Service>.Builder) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: ((Session, @escaping ErasedInstantiator<Int, any Service>.Builder) -> Screen)? { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: ((Session, @escaping ErasedInstantiator<Int, any Service>.Builder) -> Screen)?
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: ((Session, @escaping ErasedInstantiator<Int, any Service>.Builder) -> Screen)?
		        }
		    }

		    static func mock(
		        defaultService_ServiceBuilder: ErasedInstantiator<Int, any Service>.Builder? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session: Session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session.instantiate() }
		        func __safeDI_screen() -> Screen {
		            func __safeDI_defaultService_ServiceBuilder_Screen_serviceBuilder() -> ErasedInstantiator<Int, any Service>.Builder {
		                func __safeDI_serviceBuilder(id: Int) -> DefaultService {
		                    DefaultService(id: id)
		                }
		                return { forwarded in __safeDI_serviceBuilder(id: forwarded) }
		            }
		            func __safeDI_defaultService_ServiceBuilder_Screen() -> Screen.SafeDIMockScope_DefaultService_Service.__safeDI_Builder<any Service> {
		                .init(serviceBuilder: { _ in __safeDI_defaultService_ServiceBuilder_Screen_serviceBuilder() })
		            }
		            _ = Screen.__safeDI_Screen_mock_42DF10D558761EAC.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder(session, defaultService_ServiceBuilder ?? __safeDI_defaultService_ServiceBuilder_Screen_serviceBuilder()) } else { Screen.__safeDI_mock(session: session, defaultService_ServiceBuilder: defaultService_ServiceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_defaultService_ServiceBuilder_Screen()) }
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenFilledPlaceIsErased() async throws {
		// The fill of `Screen`'s place wraps `DefaultUserService` in the eraser the place names.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await mockOfRoot(
				feed: """
				import SafeDI

				public protocol UserService {}

				public struct AnyUserService: UserService {
				    public init(_ userService: any UserService) {
				        self.userService = userService
				    }

				    public let userService: any UserService
				}

				@Instantiable
				public final class Analytics: Instantiable {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable {
				    init(analytics: Analytics, userService: AnyUserService) {
				        self.analytics = analytics
				        self.userService = userService
				    }

				    @Instantiated let analytics: Analytics
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
				app: """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(screen: Screen) {
				        self.screen = screen
				    }

				    @Instantiated let screen: Screen
				}

				@Instantiable
				public final class DefaultUserService: UserService, Instantiable {
				    public init() {}
				}
				""",
			)
		}
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		        }

		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        defaultUserService_AnyUserServiceBuilder: (() -> AnyUserService)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_screen() -> Screen {
		            func __safeDI_defaultUserService_AnyUserServiceBuilder_Screen() -> Screen.SafeDIMockScope_DefaultUserService_AnyUserService.__safeDI_Builder<AnyUserService> {
		                .init(userService: { _ in
		                    let userService = AnyUserService(DefaultUserService())
		                    return userService
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_6F2517AE3727DAA6.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(defaultUserService_AnyUserServiceBuilder: defaultUserService_AnyUserServiceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_defaultUserService_AnyUserServiceBuilder_Screen(), safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsCallersScopeOnEachRoute_whenCallFillsOnePlaceOnTwoRoutesAndFillReceivesValueOneRouteForwards() async throws {
		// `Screen` holds a place of `Service` and builds `Detail`, which forwards `id` and holds the same place: the call of
		// `Screen`'s public mock fills the place on two routes with `DefaultService`, which receives `id` only if available,
		// from `Detail`'s field on one route and from the root's override binding on the other, as the walk reads it.
		let (output, reports) = try await mockOfRootUnderMockGateSwitches(
			feed: """
			import SafeDI

			public protocol Service {}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(service: Service, detailBuilder: Instantiator<Detail>) {
			        self.service = service
			        self.detailBuilder = detailBuilder
			    }

			    @Instantiated let service: Service
			    @Instantiated let detailBuilder: Instantiator<Detail>
			}

			@Instantiable
			public final class Detail: Instantiable {
			    init(id: Int, service: Service) {
			        self.id = id
			        self.service = service
			    }

			    @Forwarded let id: Int
			    @Instantiated let service: Service
			}
			""",
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class DefaultService: Service, Instantiable {
			    public init(id: Int?) {
			        self.id = id
			    }

			    @Received(onlyIfAvailable: true) let id: Int?
			}
			""",
		)
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIOverrides = .init(),
		            id: Int? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		            self.id = id
		        }

		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        let id: Int?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let id: Int? = safeDIOverrides.id
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(
		                    service: { _ in
		                        let service: Service = DefaultService(id: id)
		                        return service
		                    },
		                    detailBuilder: { _ in __safeDI_serviceBuilder_Screen_Detail_Scope() }
		                )
		            }
		            func __safeDI_serviceBuilder_Screen_Detail_Scope() -> Screen.SafeDIMockScope_Service.Detail_Scope.__safeDI_Builder<Service> {
		                .init(service: { scope in
		                    let id = scope.id
		                    let service: Service = DefaultService(id: id)
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_E04C45B40F037944.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(screen: screen)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsReceiveAgainAfterGuard_whenFilledCallTakesLabelRootNamesApart() async throws {
		// `Root.mock()` promotes `user` in two forms, named apart, so the call of `F`'s public mock, which fills `api`, binds
		// `user` again in its function after the mock's guard, as the walk does, before the call passes it.
		let (output, reports) = try await mockOfRootUnderMockGateSwitches(
			feed: """
			import SafeDI

			public protocol Api {}

			@Instantiable
			public struct User: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public struct F: Instantiable {
			    init(user: User, api: any Api) {
			        self.user = user
			        self.api = api
			    }

			    @Received let user: User
			    @Instantiated let api: any Api
			}
			""",
			app: """
			@Instantiable(fulfillingAdditionalTypes: [Api.self])
			public struct Live: Api, Instantiable {
			    public init() {}
			}

			@Instantiable
			public struct Draft: Instantiable {
			    public init() {}
			}

			@Instantiable
			public struct G: Instantiable {
			    public init(user: Draft) {
			        self.user = user
			    }

			    @Received let user: Draft
			}

			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(f: F, g: G) {
			        self.f = f
			        self.g = g
			    }

			    @Instantiated let f: F
			    @Instantiated let g: G
			}
			""",
		)
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            user_User: (() -> User)? = nil,
		            f: F.SafeDIOverrides = .init(),
		            user_Draft: (() -> Draft)? = nil,
		            g: ((Draft) -> G)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                user_User: user_User,
		                f: f,
		                user_Draft: user_Draft,
		                g: g
		            )
		        }

		        var user_User: (() -> User)? { __safeDI_storage.user_User }
		        var f: F.SafeDIOverrides { __safeDI_storage.f }
		        var user_Draft: (() -> Draft)? { __safeDI_storage.user_Draft }
		        var g: ((Draft) -> G)? { __safeDI_storage.g }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                user_User: (() -> User)?,
		                f: F.SafeDIOverrides,
		                user_Draft: (() -> Draft)?,
		                g: ((Draft) -> G)?
		            ) {
		                self.user_User = user_User
		                self.f = f
		                self.user_Draft = user_Draft
		                self.g = g
		            }

		            let user_User: (() -> User)?
		            let f: F.SafeDIOverrides
		            let user_Draft: (() -> Draft)?
		            let g: ((Draft) -> G)?
		        }
		    }

		    static func mock(
		        apiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let user_User = if let safeDIBuilder = safeDIOverrides.user_User { safeDIBuilder() } else { User() }
		        func __safeDI_f() -> F {
		            func __safeDI_apiBuilder_F() -> F.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		                .init(api: { _ in
		                    let api: any Api = Live()
		                    return api
		                })
		            }
		            _ = F.__safeDI_F_mock_5CBE8C3D67CB9542.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let user: User? = user_User
		            return F.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_F(), user: user, safeDIOverrides: safeDIOverrides.f)
		        }
		        let f: F = __safeDI_f()
		        let user_Draft = if let safeDIBuilder = safeDIOverrides.user_Draft { safeDIBuilder() } else { Draft() }
		        func __safeDI_g() -> G {
		            let user: Draft = user_Draft
		            return if let safeDIBuilder = safeDIOverrides.g { safeDIBuilder(user) } else { G(user: user) }
		        }
		        let g: G = __safeDI_g()
		        return Root(f: f, g: g)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCall_whenCallReceivesValueOnlyIfAvailableNothingAboveDeclares() async throws {
		// `Screen`’s mock takes `session: Session? = nil`, which nothing in `Root`’s tree declares, so `Root.mock()` binds its
		// override of `session` before its nodes, and the call at the root’s level is passed that binding.
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(receivesSessionOnlyIfAvailable: true),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIOverrides = .init(),
		            session: Session? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		            self.session = session
		        }

		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        let session: Session?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session: Session? = safeDIOverrides.session
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let screen = Screen.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides.screen)
		        return Root(screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCall_whenCallReceivesValueOnlyIfAvailableRootTakesAsParameter() async throws {
		// `Root` receives `session`, a `Session` that no type builds, so `Root.mock()` takes it as a parameter and makes no
		// override of it, and the call at the root’s level, which receives `session` only if available, is passed the parameter.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public final class Session {
			    public init() {}
			}

			@Instantiable
			public final class Analytics: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(session: Session?, analytics: Analytics) {
			        self.session = session
			        self.analytics = analytics
			    }

			    @Received(onlyIfAvailable: true) let session: Session?
			    @Instantiated let analytics: Analytics
			}
			""",
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Session, screen: Screen) {
			        self.session = session
			        self.screen = screen
			    }

			    @Received let session: Session
			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		        }

		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let screen = Screen.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides.screen)
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesEachCallersValueToSharedFunctionTakingItAsOptional_whenOneCallIntoVariantPassesNilAndAnotherHandsDeclaration() async throws {
		// `First` builds `holder` before `middle`, while `Second`'s `holder` receives `middle` only if available, so `Second`
		// builds `middle` first: the call of `Screen`'s mock in `Middle`'s one body would be handed `holder` under `First`
		// and `nil` under `Second`: `Middle`'s one function takes `holder` as an optional parameter, which `First` hands its
		// `holder` and `Second` hands `nil`, the values the walk's two copies of the function read.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public protocol Holder {}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(holder: (any Holder)?) {
			        self.holder = holder
			    }

			    @Received(onlyIfAvailable: true) let holder: (any Holder)?
			}
			""",
			app: """
			@Instantiable
			public final class Middle: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}

			@Instantiable
			public final class PlainHolder: Holder, Instantiable {
			    public init() {}
			}

			@Instantiable
			public final class WatchingHolder: Holder, Instantiable {
			    public init(middle: Middle?) {
			        self.middle = middle
			    }

			    @Received(onlyIfAvailable: true) let middle: Middle?
			}

			@Instantiable
			public final class First: Instantiable {
			    public init(holder: any Holder, middle: Middle) {
			        self.holder = holder
			        self.middle = middle
			    }

			    @Instantiated(fulfilledByType: "PlainHolder") let holder: any Holder
			    @Instantiated let middle: Middle
			}

			@Instantiable
			public final class Second: Instantiable {
			    public init(holder: any Holder, middle: Middle) {
			        self.holder = holder
			        self.middle = middle
			    }

			    @Instantiated(fulfilledByType: "WatchingHolder") let holder: any Holder
			    @Instantiated let middle: Middle
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(first: First, second: Second) {
			        self.first = first
			        self.second = second
			    }

			    @Instantiated let first: First
			    @Instantiated let second: Second
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            first: First.SafeDIMockConfiguration = .init(),
		            second: Second.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                first: first,
		                second: second
		            )
		        }

		        var first: First.SafeDIMockConfiguration { __safeDI_storage.first }
		        var second: Second.SafeDIMockConfiguration { __safeDI_storage.second }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                first: First.SafeDIMockConfiguration,
		                second: Second.SafeDIMockConfiguration
		            ) {
		                self.first = first
		                self.second = second
		            }

		            let first: First.SafeDIMockConfiguration
		            let second: Second.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_middle(holder: (any Holder)?, safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            _ = Screen.__safeDI_Screen_mock_7DA295844564D49E.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let screen = if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder(holder) } else { Screen.__safeDI_mock(holder: holder) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen) } else { Middle(screen: screen) }
		        }
		        func __safeDI_first(safeDIOverrides: First.SafeDIMockConfiguration) -> First {
		            let holder: any Holder = if let safeDIBuilder = safeDIOverrides.holder { safeDIBuilder() } else { PlainHolder() }
		            let middle: Middle = __safeDI_middle(holder: holder, safeDIOverrides: safeDIOverrides.middle)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(holder, middle) } else { First(holder: holder, middle: middle) }
		        }
		        let first: First = __safeDI_first(safeDIOverrides: safeDIOverrides.first)
		        func __safeDI_second(safeDIOverrides: Second.SafeDIMockConfiguration) -> Second {
		            let middle: Middle = __safeDI_middle(holder: nil, safeDIOverrides: safeDIOverrides.middle)
		            let holder: any Holder = if let safeDIBuilder = safeDIOverrides.holder { safeDIBuilder(middle) } else { WatchingHolder(middle: middle) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(holder, middle) } else { Second(holder: holder, middle: middle) }
		        }
		        let second: Second = __safeDI_second(safeDIOverrides: safeDIOverrides.second)
		        return Root(first: first, second: second)
		    }
		}
		#endif

		#if DEBUG
		extension Middle {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: (((any Holder)?) -> Screen)? = nil,
		            _ safeDIBuilder: ((Screen) -> Middle)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: (((any Holder)?) -> Screen)? { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen) -> Middle)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: (((any Holder)?) -> Screen)?,
		                safeDIBuilder: ((Screen) -> Middle)?
		            ) {
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: (((any Holder)?) -> Screen)?
		            let safeDIBuilder: ((Screen) -> Middle)?
		        }
		    }
		}

		extension First {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            holder: (() -> any Holder)? = nil,
		            middle: Middle.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((any Holder, Middle) -> First)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder,
		                middle: middle,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var holder: (() -> any Holder)? { __safeDI_storage.holder }
		        var middle: Middle.SafeDIMockConfiguration { __safeDI_storage.middle }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((any Holder, Middle) -> First)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: (() -> any Holder)?,
		                middle: Middle.SafeDIMockConfiguration,
		                safeDIBuilder: ((any Holder, Middle) -> First)?
		            ) {
		                self.holder = holder
		                self.middle = middle
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let holder: (() -> any Holder)?
		            let middle: Middle.SafeDIMockConfiguration
		            let safeDIBuilder: ((any Holder, Middle) -> First)?
		        }
		    }
		}

		extension Second {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            middle: Middle.SafeDIMockConfiguration = .init(),
		            holder: ((Middle?) -> any Holder)? = nil,
		            _ safeDIBuilder: ((any Holder, Middle) -> Second)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                middle: middle,
		                holder: holder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var middle: Middle.SafeDIMockConfiguration { __safeDI_storage.middle }
		        var holder: ((Middle?) -> any Holder)? { __safeDI_storage.holder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((any Holder, Middle) -> Second)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                middle: Middle.SafeDIMockConfiguration,
		                holder: ((Middle?) -> any Holder)?,
		                safeDIBuilder: ((any Holder, Middle) -> Second)?
		            ) {
		                self.middle = middle
		                self.holder = holder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let middle: Middle.SafeDIMockConfiguration
		            let holder: ((Middle?) -> any Holder)?
		            let safeDIBuilder: ((any Holder, Middle) -> Second)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesFirstsHolderToCallAndSecondsNil_whenOneRouteToCallReachesRootTakingLabelOfAnotherType() async throws {
		// One variant of `Middle` serves `First` and `Second`. `First` hands the call of `Screen`’s mock its `holder`, while
		// `Second` hands on what the root’s body hands it, where `mock()` takes `holder` as a `Token` and the call receives it
		// only if available as `any Holder`, so that route passes `nil`, as 2.4.5 does. The record reads `holder`, and the
		// layout keeps `Middle`’s function apart on the route whose `holder` resolves to the `Token`, which writes `nil`.
		let (output, reports) = try await mockOfRoot(
			feed: Self.callReachingRootOfAnotherTypeFeed,
			app: Self.callReachingRootOfAnotherTypeApp,
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            first: First.SafeDIMockConfiguration = .init(),
		            second: Second.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                first: first,
		                second: second
		            )
		        }

		        var first: First.SafeDIMockConfiguration { __safeDI_storage.first }
		        var second: Second.SafeDIMockConfiguration { __safeDI_storage.second }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                first: First.SafeDIMockConfiguration,
		                second: Second.SafeDIMockConfiguration
		            ) {
		                self.first = first
		                self.second = second
		            }

		            let first: First.SafeDIMockConfiguration
		            let second: Second.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        holder: Token,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_middle(holder: (any Holder)?, safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            _ = Screen.__safeDI_Screen_mock_7DA295844564D49E.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let screen = if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder(holder) } else { Screen.__safeDI_mock(holder: holder) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen) } else { Middle(screen: screen) }
		        }
		        func __safeDI_first(safeDIOverrides: First.SafeDIMockConfiguration) -> First {
		            let holder: any Holder = if let safeDIBuilder = safeDIOverrides.holder { safeDIBuilder() } else { PlainHolder() }
		            let middle: Middle = __safeDI_middle(holder: holder, safeDIOverrides: safeDIOverrides.middle)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(holder, middle) } else { First(holder: holder, middle: middle) }
		        }
		        let first: First = __safeDI_first(safeDIOverrides: safeDIOverrides.first)
		        func __safeDI_middle_(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            _ = Screen.__safeDI_Screen_mock_7DA295844564D49E.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let screen = if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder(nil) } else { Screen.__safeDI_mock(holder: nil) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen) } else { Middle(screen: screen) }
		        }
		        func __safeDI_second(safeDIOverrides: Second.SafeDIMockConfiguration) -> Second {
		            let middle: Middle = __safeDI_middle_(safeDIOverrides: safeDIOverrides.middle)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(middle) } else { Second(middle: middle) }
		        }
		        let second: Second = __safeDI_second(safeDIOverrides: safeDIOverrides.second)
		        return Root(holder: holder, first: first, second: second)
		    }
		}
		#endif

		#if DEBUG
		extension Middle {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: (((any Holder)?) -> Screen)? = nil,
		            _ safeDIBuilder: ((Screen) -> Middle)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: (((any Holder)?) -> Screen)? { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen) -> Middle)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: (((any Holder)?) -> Screen)?,
		                safeDIBuilder: ((Screen) -> Middle)?
		            ) {
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: (((any Holder)?) -> Screen)?
		            let safeDIBuilder: ((Screen) -> Middle)?
		        }
		    }
		}

		extension First {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            holder: (() -> any Holder)? = nil,
		            middle: Middle.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((any Holder, Middle) -> First)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder,
		                middle: middle,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var holder: (() -> any Holder)? { __safeDI_storage.holder }
		        var middle: Middle.SafeDIMockConfiguration { __safeDI_storage.middle }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((any Holder, Middle) -> First)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: (() -> any Holder)?,
		                middle: Middle.SafeDIMockConfiguration,
		                safeDIBuilder: ((any Holder, Middle) -> First)?
		            ) {
		                self.holder = holder
		                self.middle = middle
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let holder: (() -> any Holder)?
		            let middle: Middle.SafeDIMockConfiguration
		            let safeDIBuilder: ((any Holder, Middle) -> First)?
		        }
		    }
		}

		extension Second {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            middle: Middle.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Middle) -> Second)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                middle: middle,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var middle: Middle.SafeDIMockConfiguration { __safeDI_storage.middle }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Middle) -> Second)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                middle: Middle.SafeDIMockConfiguration,
		                safeDIBuilder: ((Middle) -> Second)?
		            ) {
		                self.middle = middle
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let middle: Middle.SafeDIMockConfiguration
		            let safeDIBuilder: ((Middle) -> Second)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsScreenFirstsHolderAndSecondsNil_whenOneCallIntoSharedFunctionReachesRootTakingLabelOfAnotherType() async throws {
		// The values 2.4.5’s mock builds: `First`’s `Screen` holds `First`’s own `holder`, and `Second`’s holds `nil`.
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": Self.callReachingRootOfAnotherTypeFeed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + Self.callReachingRootOfAnotherTypeApp], dependencies: ["Feed"]),
		]
		var filesMade = [URL]()
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
		filesToDelete += filesMade
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(output: output, modules: modules),
			probes: [DifferentialValueProbe("Root.mock(holder: Token())")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe Root.mock(holder: Token())
		<1> Root
		  holder: <2> Token
		  first: <3> First
		    holder: <4> PlainHolder
		    middle: <5> Middle
		      screen: <6> Screen
		        holder: <4> PlainHolder (seen)
		  second: <7> Second
		    middle: <8> Middle
		      screen: <9> Screen
		        holder: nil

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCall_whenCallReceivesValueOnlyIfAvailablePublicMockRootTakesAsParameter() async throws {
		// `Root`, a public mock, builds `Feeder`, which receives `session`, a `Session` that no type builds, so `Root.mock()`
		// takes it as a parameter beside its overrides, and the call of `Screen`’s public mock, which receives `session` only if
		// available, is passed the parameter, as an internal mock’s call is passed its flat parameter.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public final class Session {
			    public init() {}
			}

			@Instantiable
			public final class Analytics: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(session: Session?, analytics: Analytics) {
			        self.session = session
			        self.analytics = analytics
			    }

			    @Received(onlyIfAvailable: true) let session: Session?
			    @Instantiated let analytics: Analytics
			}
			""",
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(screen: Screen, feeder: Feeder) {
			        self.screen = screen
			        self.feeder = feeder
			    }

			    @Instantiated let screen: Screen
			    @Instantiated let feeder: Feeder
			}

			@Instantiable
			public final class Feeder: Instantiable {
			    public init(session: Session) {
			        self.session = session
			    }

			    @Received let session: Session
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            screen: Screen.SafeDIOverrides = .init(),
		            feeder: ((Session) -> Feeder)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                feeder: feeder
		            )
		        }

		        public var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		        public var feeder: ((Session) -> Feeder)? { __safeDI_storage.feeder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides,
		                feeder: ((Session) -> Feeder)?
		            ) {
		                self.screen = screen
		                self.feeder = feeder
		            }

		            let screen: Screen.SafeDIOverrides
		            let feeder: ((Session) -> Feeder)?
		        }
		    }

		    public static func mock(
		        session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let screen = Screen.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides.screen)
		        let feeder = if let safeDIBuilder = safeDIOverrides.feeder { safeDIBuilder(session) } else { Feeder(session: session) }
		        return Root(screen: screen, feeder: feeder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_E645BF4743A7E085 {}
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallPassingNil_whenRootTakesCalledMockReceivesLabelAsParameterOfAnotherType() async throws {
		// `Root` receives `session` as a `Token`, which `Root.mock()` takes as a parameter, while the call at the root’s level
		// receives `session` only if available as a `Session`: the parameter is of another type, so the call is not passed
		// it, and the records pass `nil`, as the walk does.
		let (output, reports, treeSkips) = try await mockOfRootReportingTreeSkips(
			feed: """
			import SafeDI

			public final class Session {
			    public init() {}
			}

			@Instantiable
			public final class Analytics: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(session: Session?, analytics: Analytics) {
			        self.session = session
			        self.analytics = analytics
			    }

			    @Received(onlyIfAvailable: true) let session: Session?
			    @Instantiated let analytics: Analytics
			}
			""",
			app: """
			public final class Token {
			    public init() {}
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Token, screen: Screen) {
			        self.session = session
			        self.screen = screen
			    }

			    @Received let session: Token
			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		        }

		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        session: Token,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let screen = Screen.__safeDI_mock(session: nil, safeDIOverrides: safeDIOverrides.screen)
		        return Root(session: session, screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(treeSkips == [MockRootTreeSkipReport(root: "Root", outcome: MockRootTreeSkipReport.leftUnbuilt)])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallPassingNil_whenRootTakesLabelOfAnotherTypeAndCallIsHeldInInstantiator() async throws {
		// `Root.mock()` takes `session` as a `Token`, while the call of `Screen`’s public mock, which an `Instantiator`
		// holds, receives `session` only if available as a `Session`: the call’s function is passed `nil`, as the walk’s is.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public final class Session {
			    public init() {}
			}

			@Instantiable
			public final class Analytics: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(session: Session?, analytics: Analytics) {
			        self.session = session
			        self.analytics = analytics
			    }

			    @Received(onlyIfAvailable: true) let session: Session?
			    @Instantiated let analytics: Analytics
			}
			""",
			app: """
			public final class Token {
			    public init() {}
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(session: Token, screenBuilder: Instantiator<Screen>) {
			        self.session = session
			        self.screenBuilder = screenBuilder
			    }

			    @Received let session: Token
			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screenBuilder: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder
		            )
		        }

		        var screenBuilder: Screen.SafeDIOverrides { __safeDI_storage.screenBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: Screen.SafeDIOverrides
		            ) {
		                self.screenBuilder = screenBuilder
		            }

		            let screenBuilder: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        session: Token,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_screenBuilder() -> Screen {
		            Screen.__safeDI_mock(session: nil, safeDIOverrides: safeDIOverrides.screenBuilder)
		        }
		        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		        return Root(session: session, screenBuilder: screenBuilder)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallPassingNil_whenCallPassingHoleBuilderReceivesLabelOnlyIfAvailableInSendableFunction() async throws {
		// `Root` builds `Screen`’s call inside the `@Sendable` function of its `SendableInstantiator`, where the internal
		// mock takes no override of `session` and nothing above declares it. The call also passes a builder for `Screen`’s
		// hole `gadget`, which binds no `session`: the call is passed `nil`, as the walk’s is.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public final class Session {
			    public init() {}
			}

			public protocol Gadget {}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(session: Session?, gadget: any Gadget) {
			        self.session = session
			        self.gadget = gadget
			    }

			    @Received(onlyIfAvailable: true) let session: Session?
			    @Instantiated let gadget: any Gadget
			}
			""",
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(screenBuilder: SendableInstantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let screenBuilder: SendableInstantiator<Screen>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screenBuilder: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder
		            )
		        }

		        var screenBuilder: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)? { __safeDI_storage.screenBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                screenBuilder: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)?
		            ) {
		                self.screenBuilder = screenBuilder
		            }

		            let screenBuilder: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)?
		        }
		    }

		    static func mock(
		        gadgetSendableBuilder: @escaping @Sendable () -> any Gadget,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Screen.__safeDI_Screen_mock_2871F771F2CBBDCE.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let __safeDI_screenBuilder__safeDIBuilder = safeDIOverrides.screenBuilder
		        @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		            let gadgetBuilder: () -> any Gadget = gadgetSendableBuilder
		            return if let safeDIBuilder = __safeDI_screenBuilder__safeDIBuilder { safeDIBuilder(gadgetBuilder, nil) } else { Screen.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), session: nil) }
		        }
		        let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		        return Root(screenBuilder: screenBuilder)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesNoOverrideOfLabelCallReceivesOnlyIfAvailableInSendableFunction_whenAnotherMockRootBuildsTheCallsCaller() async throws {
		// `Shelf` builds `Screen`’s call inside the `@Sendable` function of its `SendableInstantiator`, passing a builder for
		// `Screen`’s hole `gadget`, and `Root` builds `Shelf`. With two mock roots the module names them from their worlds’
		// shared graphs, which read what only the calls pass from the promotion too: `Root.mock()` takes no override of
		// `session`, which that function could not capture, and the call is passed `nil`, as 2.4.5 writes it.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public final class Session {
			    public init() {}
			}

			public protocol Gadget {}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(session: Session?, gadget: any Gadget) {
			        self.session = session
			        self.gadget = gadget
			    }

			    @Received(onlyIfAvailable: true) let session: Session?
			    @Instantiated let gadget: any Gadget
			}
			""",
			app: """
			@Instantiable(generateMock: true)
			public final class Shelf: Instantiable {
			    public init(screenBuilder: SendableInstantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let screenBuilder: SendableInstantiator<Screen>
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(shelf: Shelf) {
			        self.shelf = shelf
			    }

			    @Instantiated let shelf: Shelf
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shelf: Shelf.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shelf: shelf
		            )
		        }

		        var shelf: Shelf.SafeDIMockConfiguration { __safeDI_storage.shelf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shelf: Shelf.SafeDIMockConfiguration
		            ) {
		                self.shelf = shelf
		            }

		            let shelf: Shelf.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        gadgetSendableBuilder: @escaping @Sendable () -> any Gadget,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        @Sendable nonisolated func __safeDI_screenBuilder(safeDIOverrides: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)?) -> Screen {
		            let gadgetBuilder: () -> any Gadget = gadgetSendableBuilder
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(gadgetBuilder, nil) } else { Screen.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), session: nil) }
		        }
		        func __safeDI_shelf(safeDIOverrides: Shelf.SafeDIMockConfiguration) -> Shelf {
		            _ = Screen.__safeDI_Screen_mock_2871F771F2CBBDCE.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let __safeDI_screenBuilder__safeDIBuilder = safeDIOverrides.screenBuilder
		            let screenBuilder = SendableInstantiator<Screen> {
		                __safeDI_screenBuilder(safeDIOverrides: __safeDI_screenBuilder__safeDIBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screenBuilder) } else { Shelf(screenBuilder: screenBuilder) }
		        }
		        let shelf: Shelf = __safeDI_shelf(safeDIOverrides: safeDIOverrides.shelf)
		        return Root(shelf: shelf)
		    }
		}
		#endif

		#if DEBUG
		extension Shelf {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screenBuilder: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder
		            )
		        }

		        var screenBuilder: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)? { __safeDI_storage.screenBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                screenBuilder: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)?
		            ) {
		                self.screenBuilder = screenBuilder
		            }

		            let screenBuilder: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)?
		        }
		    }

		    static func mock(
		        gadgetSendableBuilder: @escaping @Sendable () -> any Gadget,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Shelf {
		        _ = Screen.__safeDI_Screen_mock_2871F771F2CBBDCE.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let __safeDI_screenBuilder__safeDIBuilder = safeDIOverrides.screenBuilder
		        @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		            let gadgetBuilder: () -> any Gadget = gadgetSendableBuilder
		            return if let safeDIBuilder = __safeDI_screenBuilder__safeDIBuilder { safeDIBuilder(gadgetBuilder, nil) } else { Screen.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), session: nil) }
		        }
		        let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		        return Shelf(screenBuilder: screenBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Shelf {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screenBuilder: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)? = nil,
		            _ safeDIBuilder: ((SendableInstantiator<Screen>) -> Shelf)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screenBuilder: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)? { __safeDI_storage.screenBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((SendableInstantiator<Screen>) -> Shelf)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)?,
		                safeDIBuilder: ((SendableInstantiator<Screen>) -> Shelf)?
		            ) {
		                self.screenBuilder = screenBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screenBuilder: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)?
		            let safeDIBuilder: ((SendableInstantiator<Screen>) -> Shelf)?
		        }
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToEveryCallPassingHoleBuilder_whenOneCallReceivesLabelOnlyIfAvailableInSendableFunction() async throws {
		// `Root` builds `Screen`’s call twice, each passing a builder for `Screen`’s hole `gadget`: once beneath `Panel`, and
		// once inside the `@Sendable` function of its `SendableInstantiator`. `Root.mock()` takes no override of `session`,
		// which that function could not capture, so every call is passed `nil`, as 2.4.5 writes them.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public final class Session {
			    public init() {}
			}

			public protocol Gadget {}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(session: Session?, gadget: any Gadget) {
			        self.session = session
			        self.gadget = gadget
			    }

			    @Received(onlyIfAvailable: true) let session: Session?
			    @Instantiated let gadget: any Gadget
			}
			""",
			app: """
			@Instantiable(generateMock: true)
			public final class Panel: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(panel: Panel, screenBuilder: SendableInstantiator<Screen>) {
			        self.panel = panel
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let panel: Panel
			    @Instantiated let screenBuilder: SendableInstantiator<Screen>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Panel {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: ((@escaping () -> any Gadget, Session?) -> Screen)? = nil,
		            session: Session? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		            self.session = session
		        }

		        var screen: ((@escaping () -> any Gadget, Session?) -> Screen)? { __safeDI_storage.screen }
		        let session: Session?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: ((@escaping () -> any Gadget, Session?) -> Screen)?
		            ) {
		                self.screen = screen
		            }

		            let screen: ((@escaping () -> any Gadget, Session?) -> Screen)?
		        }
		    }

		    static func mock(
		        gadgetBuilder: @escaping () -> any Gadget,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        let __safeDI_gadgetBuilder = gadgetBuilder
		        let session: Session? = safeDIOverrides.session
		        _ = Screen.__safeDI_Screen_mock_2871F771F2CBBDCE.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_screen() -> Screen {
		            let gadgetBuilder: () -> any Gadget = __safeDI_gadgetBuilder
		            return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder(gadgetBuilder, session) } else { Screen.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), session: session) }
		        }
		        let screen: Screen = __safeDI_screen()
		        return Panel(screen: screen)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: ((@escaping () -> any Gadget, Session?) -> Screen)? = nil,
		            _ safeDIBuilder: ((Screen) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: ((@escaping () -> any Gadget, Session?) -> Screen)? { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: ((@escaping () -> any Gadget, Session?) -> Screen)?,
		                safeDIBuilder: ((Screen) -> Panel)?
		            ) {
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: ((@escaping () -> any Gadget, Session?) -> Screen)?
		            let safeDIBuilder: ((Screen) -> Panel)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init(),
		            screenBuilder: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                screenBuilder: screenBuilder
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }
		        var screenBuilder: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)? { __safeDI_storage.screenBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration,
		                screenBuilder: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)?
		            ) {
		                self.panel = panel
		                self.screenBuilder = screenBuilder
		            }

		            let panel: Panel.SafeDIMockConfiguration
		            let screenBuilder: (@Sendable (@escaping () -> any Gadget, Session?) -> Screen)?
		        }
		    }

		    static func mock(
		        gadgetSendableBuilder: @escaping @Sendable () -> any Gadget,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Screen.__safeDI_Screen_mock_2871F771F2CBBDCE.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_screen(safeDIOverrides: ((@escaping () -> any Gadget, Session?) -> Screen)?) -> Screen {
		            let gadgetBuilder: () -> any Gadget = gadgetSendableBuilder
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(gadgetBuilder, nil) } else { Screen.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), session: nil) }
		        }
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen) } else { Panel(screen: screen) }
		        }
		        let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		        _ = Screen.__safeDI_Screen_mock_2871F771F2CBBDCE.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let __safeDI_screenBuilder__safeDIBuilder = safeDIOverrides.screenBuilder
		        @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		            let gadgetBuilder: () -> any Gadget = gadgetSendableBuilder
		            return if let safeDIBuilder = __safeDI_screenBuilder__safeDIBuilder { safeDIBuilder(gadgetBuilder, nil) } else { Screen.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), session: nil) }
		        }
		        let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		        return Root(panel: panel, screenBuilder: screenBuilder)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallPassingNil_whenPublicMockRootTakesCalledMockReceivesLabelAsParameterOfAnotherType() async throws {
		// `Root`, a public mock, takes `session` as a `Token` beside its overrides, while the call of `Screen`’s public mock
		// receives `session` only if available as a `Session`: the call is passed `nil`, as the walk passes it.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public final class Session {
			    public init() {}
			}

			@Instantiable
			public final class Analytics: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(session: Session?, analytics: Analytics) {
			        self.session = session
			        self.analytics = analytics
			    }

			    @Received(onlyIfAvailable: true) let session: Session?
			    @Instantiated let analytics: Analytics
			}
			""",
			app: """
			public final class Token {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(session: Token, screen: Screen) {
			        self.session = session
			        self.screen = screen
			    }

			    @Received let session: Token
			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		        }

		        public var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    public static func mock(
		        session: Token,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(session: session, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        session: Token,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Screen.__safeDI_Screen_mock_53B5F60DA3BBE2A1.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let screen = Screen.__safeDI_mock(session: nil, safeDIOverrides: safeDIOverrides.screen)
		        return Root(session: session, screen: screen)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_C70D7C907245B1E2 {}
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCall_whenRootNamesApartLabelCalledMockReceives() async throws {
		// `Root`’s mock promotes `session` as a `Session` and as a `Token` and names the two apart, so the call’s function
		// binds the `Session` under its label before the call passes it, as the receive of any node named apart is bound
		// again (`mockNamesReadApart(in:)`), and the call reads that binding.
		let (_, reports) = try await mockOfRoot(
			feed: Self.screen(),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(plain: Plain, badge: Badge, screen: Screen) {
			        self.plain = plain
			        self.badge = badge
			        self.screen = screen
			    }

			    @Instantiated let plain: Plain
			    @Instantiated let badge: Badge
			    @Instantiated let screen: Screen
			}

			@Instantiable
			public final class Plain: Instantiable {
			    public init(session: Session) {
			        self.session = session
			    }

			    @Received let session: Session
			}

			@Instantiable
			public final class Badge: Instantiable {
			    public init(session: Token) {
			        self.session = session
			    }

			    @Received let session: Token
			}

			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		)
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	// MARK: Values

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsReceiveAgainAfterGuard_whenFilledCallReceivesLabelRootNamesApart() async throws {
		// `Root`’s mock names `session` apart, as a `Session` and as a `Token`, so the call of `Screen`’s public mock, which
		// fills `service`, binds the `Session` again under its label in its function after the mock's guard, as the walk does
		// (`publicMockFilledCallRecord`).
		let (output, reports) = try await mockOfRootUnderMockGateSwitches(
			feed: Self.screen(holdsService: true),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(plain: Plain, badge: Badge, screen: Screen) {
			        self.plain = plain
			        self.badge = badge
			        self.screen = screen
			    }

			    @Instantiated let plain: Plain
			    @Instantiated let badge: Badge
			    @Instantiated let screen: Screen
			}

			@Instantiable
			public final class Plain: Instantiable {
			    public init(session: Session) {
			        self.session = session
			    }

			    @Received let session: Session
			}

			@Instantiable
			public final class Badge: Instantiable {
			    public init(session: Token) {
			        self.session = session
			    }

			    @Received let session: Token
			}

			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class DefaultService: Service, Instantiable {
			    public init() {}
			}
			""",
		)
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session_Session: (() -> Session)? = nil,
		            plain: ((Session) -> Plain)? = nil,
		            session_Token: (() -> Token)? = nil,
		            badge: ((Token) -> Badge)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session_Session: session_Session,
		                plain: plain,
		                session_Token: session_Token,
		                badge: badge,
		                screen: screen
		            )
		        }

		        var session_Session: (() -> Session)? { __safeDI_storage.session_Session }
		        var plain: ((Session) -> Plain)? { __safeDI_storage.plain }
		        var session_Token: (() -> Token)? { __safeDI_storage.session_Token }
		        var badge: ((Token) -> Badge)? { __safeDI_storage.badge }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session_Session: (() -> Session)?,
		                plain: ((Session) -> Plain)?,
		                session_Token: (() -> Token)?,
		                badge: ((Token) -> Badge)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.session_Session = session_Session
		                self.plain = plain
		                self.session_Token = session_Token
		                self.badge = badge
		                self.screen = screen
		            }

		            let session_Session: (() -> Session)?
		            let plain: ((Session) -> Plain)?
		            let session_Token: (() -> Token)?
		            let badge: ((Token) -> Badge)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session_Session = if let safeDIBuilder = safeDIOverrides.session_Session { safeDIBuilder() } else { Session() }
		        func __safeDI_plain() -> Plain {
		            let session: Session = session_Session
		            return if let safeDIBuilder = safeDIOverrides.plain { safeDIBuilder(session) } else { Plain(session: session) }
		        }
		        let plain: Plain = __safeDI_plain()
		        let session_Token = if let safeDIBuilder = safeDIOverrides.session_Token { safeDIBuilder() } else { Token() }
		        func __safeDI_badge() -> Badge {
		            let session: Token = session_Token
		            return if let safeDIBuilder = safeDIOverrides.badge { safeDIBuilder(session) } else { Badge(session: session) }
		        }
		        let badge: Badge = __safeDI_badge()
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in
		                    let service: Service = DefaultService()
		                    return service
		                })
		            }
		            _ = Screen.__safeDI_Screen_mock_2F46B0DE7B1E5FE8.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let session: Session? = session_Session
		            return Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(), session: session, safeDIOverrides: safeDIOverrides.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(plain: plain, badge: badge, screen: screen)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsEveryOverride_whenEveryPlaceOfCallsBeneathRootAndAnotherNodeIsOverridden() async throws {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: Self.valueFeed),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: Self.valueApp, dependencies: ["Feed"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
		}
		filesToDelete += filesMade
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.isMockRoot && report.root == "Root" {
			reports.append(report)
		}
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		let overridden = """
		Root.mock(safeDIOverrides: .init(\
		session: { marked(Session(), "session") }, \
		panel: .init(analytics: { marked(Analytics(), "panel.analytics") }), \
		screenBuilder: .init(analytics: { marked(Analytics(), "screenBuilder.analytics") }), \
		middleBuilder: .init(screenBuilder: .init(analytics: { marked(Analytics(), "middleBuilder.screenBuilder.analytics") }))\
		))
		"""
		let overriddenMiddle = """
		Root.mock(safeDIOverrides: .init(\
		middleBuilder: .init({ marked(Middle(session: $0, screenBuilder: $1), "middleBuilder") })\
		))
		"""
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(output: output, modules: modules),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock().screenBuilder.instantiate(1)"),
				DifferentialValueProbe("Root.mock().middleBuilder.instantiate().screenBuilder.instantiate(2)"),
				DifferentialValueProbe(name: "overridden root", expression: overridden),
				DifferentialValueProbe(name: "overridden screenBuilder", expression: "\(overridden).screenBuilder.instantiate(1)"),
				DifferentialValueProbe(name: "overridden middleBuilder", expression: "\(overridden).middleBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden middleBuilder's screenBuilder", expression: "\(overridden).middleBuilder.instantiate().screenBuilder.instantiate(2)"),
				DifferentialValueProbe(name: "overridden middle", expression: "\(overriddenMiddle).middleBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden middle's screenBuilder", expression: "\(overriddenMiddle).middleBuilder.instantiate().screenBuilder.instantiate(3)"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// Every override was read: each marks the value its closure built.
		for marker in ["session", "panel.analytics", "screenBuilder.analytics", "middleBuilder.screenBuilder.analytics", "middleBuilder"] {
			#expect(description.contains("\"\(marker)\""), "No value is marked \(marker):\n\(description)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsEveryOverride_whenOverridesOfInstantiatorCallBeneathSendableConfigurationAreSet() async throws {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: Self.sendableValueFeed),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: Self.sendableValueApp, dependencies: ["Feed"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
		}
		filesToDelete += filesMade
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.isMockRoot && report.root == "Root" {
			reports.append(report)
		}
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		let overridden = """
		Root.mock(safeDIOverrides: .init(\
		middle: .init(screenBuilder: { .init(analytics: { marked(Analytics(), "middle.screenBuilder.analytics") }) })\
		))
		"""
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(output: output, modules: modules),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock().middle.screenBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden screenBuilder", expression: "\(overridden).middle.screenBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// The override was read: it marks the value its closure built.
		#expect(description.contains("\"middle.screenBuilder.analytics\""), "No value is marked middle.screenBuilder.analytics:\n\(description)")
	}

	// MARK: Fixtures

	/// `Feed` of the tests of a call reached on a route to a root that takes the label of another type: `Screen`’s public
	/// mock receives `holder` only if available.
	private static let callReachingRootOfAnotherTypeFeed = """
	import SafeDI

	public protocol Holder {}

	@Instantiable(generateMock: .public)
	public final class Screen: Instantiable {
	    init(holder: (any Holder)?) {
	        self.holder = holder
	    }

	    @Received(onlyIfAvailable: true) let holder: (any Holder)?
	}
	"""

	/// `App` of the tests of a call reached on a route to a root that takes the label of another type: `Middle`, which calls
	/// `Screen`’s mock, is built by `First`, which builds a `holder`, and by `Second`, which does not, beneath a `Root` that
	/// receives `holder` as a `Token`.
	private static let callReachingRootOfAnotherTypeApp = """
	public final class Token {
	    public init() {}
	}

	@Instantiable
	public final class Middle: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated let screen: Screen
	}

	@Instantiable
	public final class PlainHolder: Holder, Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class First: Instantiable {
	    public init(holder: any Holder, middle: Middle) {
	        self.holder = holder
	        self.middle = middle
	    }

	    @Instantiated(fulfilledByType: "PlainHolder") let holder: any Holder
	    @Instantiated let middle: Middle
	}

	@Instantiable
	public final class Second: Instantiable {
	    public init(middle: Middle) {
	        self.middle = middle
	    }

	    @Instantiated let middle: Middle
	}

	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
	    public init(holder: Token, first: First, second: Second) {
	        self.holder = holder
	        self.first = first
	        self.second = second
	    }

	    @Received let holder: Token
	    @Instantiated let first: First
	    @Instantiated let second: Second
	}
	"""

	/// `Feed`’s `Host`, whose hole `Root`’s mock fills, on a cycle with `Loop` that `Mid` and `MidTwin` each enter.
	private static let holeBeneathTwoEntriesFeed = """
	import SafeDI

	public protocol HoleProtocol: Sendable {}

	public struct AnyHole: HoleProtocol {
	    public init(_ value: any HoleProtocol) {
	        self.value = value
	    }

	    public let value: any HoleProtocol
	}

	public struct HoleMarker: HoleProtocol {
	    public init(_ name: String) {
	        self.name = name
	    }

	    public let name: String
	}

	@Instantiable
	public final class Host: Instantiable, Sendable {
	    public init(hole: AnyHole, loopBuilder: SendableInstantiator<Loop>) {
	        self.hole = hole
	        self.loopBuilder = loopBuilder
	    }

	    @Instantiated(fulfilledByType: "HoleFill", erasedToConcreteExistential: true) public let hole: AnyHole
	    @Instantiated public let loopBuilder: SendableInstantiator<Loop>
	}

	@Instantiable
	public final class Loop: Instantiable, Sendable {
	    public init(hostBuilder: SendableInstantiator<Host>) {
	        self.hostBuilder = hostBuilder
	    }

	    @Instantiated public let hostBuilder: SendableInstantiator<Host>
	}

	@Instantiable(generateMock: .public)
	public final class Mid: Instantiable, Sendable {
	    public init(hostBuilder: SendableInstantiator<Host>) {
	        self.hostBuilder = hostBuilder
	    }

	    @Instantiated public let hostBuilder: SendableInstantiator<Host>
	}

	@Instantiable(generateMock: .public)
	public final class MidTwin: Instantiable, Sendable {
	    public init(hostBuilder: SendableInstantiator<Host>) {
	        self.hostBuilder = hostBuilder
	    }

	    @Instantiated public let hostBuilder: SendableInstantiator<Host>
	}
	"""

	/// `Feed`’s types for a hole beneath a `@Sendable` cycle, `Host` and `Loop`, whose functions two parents enter: `Mid`
	/// enters `Host`’s and `MidTwin` enters `Loop`’s, which hands the places on to `Host`’s.
	private static let holeBeneathTwoFunctionsOfCycleFeed = """
	import SafeDI

	public protocol HoleProtocol: Sendable {}

	public struct AnyHole: HoleProtocol {
	    public init(_ value: any HoleProtocol) {
	        self.value = value
	    }

	    public let value: any HoleProtocol
	}

	public struct HoleMarker: HoleProtocol {
	    public init(_ name: String) {
	        self.name = name
	    }

	    public let name: String
	}

	@Instantiable
	public final class Host: Instantiable, Sendable {
	    public init(hole: AnyHole, loopBuilder: SendableInstantiator<Loop>) {
	        self.hole = hole
	        self.loopBuilder = loopBuilder
	    }

	    @Instantiated(fulfilledByType: "HoleFill", erasedToConcreteExistential: true) public let hole: AnyHole
	    @Instantiated public let loopBuilder: SendableInstantiator<Loop>
	}

	@Instantiable
	public final class Loop: Instantiable, Sendable {
	    public init(hostBuilder: SendableInstantiator<Host>) {
	        self.hostBuilder = hostBuilder
	    }

	    @Instantiated public let hostBuilder: SendableInstantiator<Host>
	}

	@Instantiable(generateMock: .public)
	public final class Mid: Instantiable, Sendable {
	    public init(hostBuilder: SendableInstantiator<Host>) {
	        self.hostBuilder = hostBuilder
	    }

	    @Instantiated public let hostBuilder: SendableInstantiator<Host>
	}

	@Instantiable(generateMock: .public)
	public final class MidTwin: Instantiable, Sendable {
	    public init(loopBuilder: SendableInstantiator<Loop>) {
	        self.loopBuilder = loopBuilder
	    }

	    @Instantiated public let loopBuilder: SendableInstantiator<Loop>
	}
	"""

	/// `Feed`’s `Screen`, whose public mock `App` calls, holding lazily a `Host` whose hole `App` fills, on a cycle with
	/// `Loop` of `Instantiator` and `LazilyInstantiated`, whose functions are not `@Sendable`.
	private static let holeBeneathLazyCycleFeed = """
	import SafeDI

	public protocol HoleProtocol: Sendable {}

	public struct AnyHole: HoleProtocol {
	    public init(_ value: any HoleProtocol) {
	        self.value = value
	    }

	    public let value: any HoleProtocol
	}

	public struct HoleMarker: HoleProtocol {
	    public init(_ name: String) {
	        self.name = name
	    }

	    public let name: String
	}

	@Instantiable
	public final class Host: Instantiable, @unchecked Sendable {
	    public init(hole: AnyHole, loopBuilder: Instantiator<Loop>) {
	        self.hole = hole
	        self.loopBuilder = loopBuilder
	    }

	    @Instantiated(fulfilledByType: "HoleFill", erasedToConcreteExistential: true) public let hole: AnyHole
	    @Instantiated public let loopBuilder: Instantiator<Loop>
	}

	@Instantiable
	public final class Loop: Instantiable, @unchecked Sendable {
	    public init(host: LazilyInstantiated<Host>) {
	        self.host = host
	    }

	    @Instantiated public let host: LazilyInstantiated<Host>
	}

	@Instantiable(generateMock: .public)
	public final class Screen: Instantiable, @unchecked Sendable {
	    public init(host: LazilyInstantiated<Host>) {
	        self.host = host
	    }

	    @Instantiated public let host: LazilyInstantiated<Host>
	}
	"""

	/// `App`’s `Root`, whose `@Sendable` function builds `Detail`, which builds `Feed`’s `Screen` twice.
	private static let sendableFunctionBuildingScreenTwiceApp = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(detailBuilder: SendableInstantiator<Detail>) {
	        self.detailBuilder = detailBuilder
	    }

	    @Instantiated public let detailBuilder: SendableInstantiator<Detail>
	}

	@Instantiable
	public final class Detail: Instantiable, Sendable {
	    public init(screen: Screen, screenTwin: Screen) {
	        self.screen = screen
	        self.screenTwin = screenTwin
	    }

	    @Instantiated public let screen: Screen
	    @Instantiated public let screenTwin: Screen
	}
	"""

	/// `App`’s `Root`, whose `@Sendable` function builds `Detail`, which builds `Mid` and `MidTwin`.
	private static let sendableFunctionBuildingTwoEntriesApp = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(detailBuilder: SendableInstantiator<Detail>) {
	        self.detailBuilder = detailBuilder
	    }

	    @Instantiated public let detailBuilder: SendableInstantiator<Detail>
	}

	@Instantiable
	public final class Detail: Instantiable, Sendable {
	    public init(mid: Mid, midTwin: MidTwin) {
	        self.mid = mid
	        self.midTwin = midTwin
	    }

	    @Instantiated public let mid: Mid
	    @Instantiated public let midTwin: MidTwin
	}
	"""

	/// `App`’s `Root`, which builds `Mid` and `MidTwin`.
	private static let holeBeneathTwoEntriesApp = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(mid: Mid, midTwin: MidTwin) {
	        self.mid = mid
	        self.midTwin = midTwin
	    }

	    @Instantiated public let mid: Mid
	    @Instantiated public let midTwin: MidTwin
	}
	"""

	/// `Feed`'s `Screen`, whose public mock `App` calls since its initializer is `internal`: it receives `session`, and
	/// instantiates `analytics`, so its mock takes `SafeDIOverrides`; with neither, its mock takes none.
	private static func screen(forwardsID: Bool = false, holdsService: Bool = false, receivesSessionOnlyIfAvailable: Bool = false, holdsAnalytics: Bool = true, receivesSession: Bool = true) -> String {
		var parameters = [String]()
		var assignments = [String]()
		var properties = [String]()
		if forwardsID {
			parameters.append("id: Int")
			assignments.append("self.id = id")
			properties.append("@Forwarded let id: Int")
		}
		if receivesSession {
			parameters.append(receivesSessionOnlyIfAvailable ? "session: Session?" : "session: Session")
			assignments.append("self.session = session")
			properties.append(receivesSessionOnlyIfAvailable ? "@Received(onlyIfAvailable: true) let session: Session?" : "@Received let session: Session")
		}
		if holdsAnalytics {
			parameters.append("analytics: Analytics")
			assignments.append("self.analytics = analytics")
			properties.append("@Instantiated let analytics: Analytics")
		}
		if holdsService {
			parameters.append("service: Service")
			assignments.append("self.service = service")
			properties.append("@Instantiated let service: Service")
		}
		return """
		import SafeDI

		@Instantiable
		public final class Session: Instantiable {
		    public init() {}
		}

		@Instantiable
		public final class Analytics: Instantiable {
		    public init() {}
		}
		\(holdsService ? "\npublic protocol Service {}\n" : "")
		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    init(\(parameters.joined(separator: ", "))) {
		        \(assignments.joined(separator: "\n        "))
		    }

		    \(properties.joined(separator: "\n    "))
		}
		"""
	}

	/// `Feed`'s `Screen`, which receives `session` of a type nothing builds and takes a default-valued parameter, and holds
	/// `analytics` where `holdsAnalytics` is set.
	private static func stampedScreen(holdsAnalytics: Bool) -> String {
		"""
		import SafeDI

		public final class Session: Sendable {
		    public init() {}
		}

		public final class Stamp: Sendable {
		    public init() {}
		}

		@Instantiable
		public final class Analytics: Instantiable {
		    public init() {}
		}

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    init(session: Session\(holdsAnalytics ? ", analytics: Analytics" : ""), stamp: Stamp = Stamp()) {
		        self.session = session\(holdsAnalytics ? "\n        self.analytics = analytics" : "")
		    }

		    @Received let session: Session\(holdsAnalytics ? "\n    @Instantiated let analytics: Analytics" : "")
		}
		"""
	}

	/// `App`'s `Root`, which builds `Holder`, which calls `Screen`'s public mock and builds itself through `holderBuilder`, and
	/// `Feed2`, which receives a `session` of another type than `Screen`'s.
	private static let holderBuildingItselfBesideFeedReceivingSessionOfAnotherType = """
	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
	    public init(holder: Holder, feed2: Feed2) {
	        self.holder = holder
	        self.feed2 = feed2
	    }

	    @Instantiated let holder: Holder
	    @Instantiated let feed2: Feed2
	}

	@Instantiable
	public final class Holder: Instantiable {
	    public init(screen: Screen, holderBuilder: Instantiator<Holder>) {
	        self.screen = screen
	        self.holderBuilder = holderBuilder
	    }

	    @Instantiated let screen: Screen
	    @Instantiated let holderBuilder: Instantiator<Holder>
	}

	@Instantiable
	public final class Marker: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Feed2: Instantiable {
	    public init(session: Marker) {
	        self.session = session
	    }

	    @Received let session: Marker
	}
	"""

	/// `Feed`'s `Screen`, which receives `session` and holds an erased instantiator of `AnyService` that forwards nothing,
	/// built by `DefaultService`, which nothing in `Feed` declares.
	private static let instantiatorScreen = """
	import SafeDI

	@Instantiable
	public final class Session: Instantiable {
	    public init() {}
	}

	public protocol Service {}

	public struct AnyService: Service {
	    public init(_ service: any Service) {}
	}

	@Instantiable(generateMock: .public)
	public final class Screen: Instantiable {
	    init(session: Session, serviceBuilder: ErasedInstantiator<(), AnyService>) {
	        self.session = session
	        self.serviceBuilder = serviceBuilder
	    }

	    @Received let session: Session
	    @Instantiated(fulfilledByType: "DefaultService", erasedToConcreteExistential: true) let serviceBuilder: ErasedInstantiator<(), AnyService>
	}
	"""

	/// `Feed`'s `Screen`, which receives `session` and holds `serviceBuilder`, an erased instantiator of `any Service` built
	/// by `DefaultService`, which nothing in `Feed` declares, forwarding `id` or nothing. `Session` is `@Instantiable` only
	/// in `App`, so `Screen`'s mock takes it and a builder for the place, and no overrides.
	private static func erasedPlaceScreen(forwardsID: Bool) -> String {
		let forwarded = forwardsID ? "Int" : "()"
		return """
		import SafeDI

		public final class Session: Instantiable {
		    public init() {}
		}

		public protocol Service {}

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    init(session: Session, serviceBuilder: ErasedInstantiator<\(forwarded), any Service>) {
		        self.session = session
		        self.serviceBuilder = serviceBuilder
		    }

		    @Received let session: Session
		    @Instantiated(fulfilledByType: "DefaultService") let serviceBuilder: ErasedInstantiator<\(forwarded), any Service>
		}
		"""
	}

	/// `Feed`'s `Screen`, whose public mock builds it with its hand-written mock `preview(service:)`, `internal` so that
	/// `App` calls the public mock, and takes a builder for `service`, which nothing in `Feed` fulfills.
	private static let screenWithHandWrittenMock = """
	import SafeDI

	@Instantiable
	public final class Session: Instantiable {
	    public init() {}
	}

	public protocol Service {}

	@Instantiable(generateMock: .public, customMockName: "preview")
	public final class Screen: Instantiable {
	    init(service: Service) {
	        self.service = service
	    }

	    static func preview(service: Service) -> Screen {
	        Screen(service: service)
	    }

	    @Instantiated let service: Service
	}
	"""

	/// `Feed`'s `Screen` with every type `Sendable`, so that `App` builds a call of its public mock inside a `@Sendable`
	/// function.
	private static let sendableScreen = """
	import SafeDI

	@Instantiable
	public final class Session: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Analytics: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable(generateMock: .public)
	public final class Screen: Instantiable, @unchecked Sendable {
	    init(session: Session, analytics: Analytics) {
	        self.session = session
	        self.analytics = analytics
	    }

	    @Received let session: Session
	    @Instantiated let analytics: Analytics
	}
	"""

	/// `Feed`'s `Screen`, whose public mock takes a builder of the places of `Service`, which `App` fills.
	private static let screenFillingService = """
	import SafeDI

	public protocol Service {}

	@Instantiable(generateMock: .public)
	public final class Screen: Instantiable {
	    init(service: Service) {
	        self.service = service
	    }

	    @Instantiated let service: Service
	}
	"""

	/// `App`'s `Root`, whose public mock calls `Screen`'s and fills its place of `Service` with `DefaultService`.
	private static let rootCallingScreenFillingService = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated let screen: Screen
	}

	@Instantiable(fulfillingAdditionalTypes: [Service.self])
	public final class DefaultService: Service, Instantiable {
	    public init() {}
	}
	"""

	/// `App`'s `Root`, whose public mock calls `Screen`'s and fills its place of `Service` with `DefaultService`, which
	/// builds a place of `Gadget` and takes a default-valued parameter, so that its configuration has a field.
	private static let rootCallingScreenFillingServiceThatBuildsPlace = """
	public protocol Gadget {}

	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated let screen: Screen
	}

	@Instantiable(fulfillingAdditionalTypes: [Service.self])
	public final class DefaultService: Service, Instantiable {
	    public init(gadget: Gadget, count: Int = 0) {
	        self.gadget = gadget
	    }

	    @Instantiated let gadget: Gadget
	}
	"""

	/// `Root`'s public mock of `rootCallingScreenFillingServiceThatBuildsPlace`.
	private static let rootCallingScreenFillingServiceThatBuildsPlaceMock = generatedFileHeader + """
	#if canImport(Feed)
	import Feed
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Root {
	    nonisolated public enum SafeDIMockScope_Gadget {
	        nonisolated public struct screen_serviceBuilder_Values {}

	        nonisolated public enum DefaultService_Scope {
	            nonisolated public struct gadget_Values {}

	            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
	                public let gadget: (gadget_Values) -> __safeDI_Built

	                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
	                    self.gadget = gadget
	                }

	                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
	                    self.init(gadget: { _ in __safeDI_builder() })
	                }
	            }
	        }

	        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
	            public let screen_serviceBuilder: (screen_serviceBuilder_Values) -> Screen.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

	            public init(screen_serviceBuilder: @escaping (screen_serviceBuilder_Values) -> Screen.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
	                self.screen_serviceBuilder = screen_serviceBuilder
	            }

	            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
	                self.init(screen_serviceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
	            }
	        }
	    }

	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init() {}
	    }

	    public static func mock(
	        gadgetBuilder: @escaping () -> Gadget,
	        serviceBuilder: (() -> Service)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        Root.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        gadgetBuilder __safeDI_gadgetBuilder: Root.SafeDIMockScope_Gadget.__safeDI_Builder<Gadget>,
	        serviceBuilder __safeDI_serviceBuilder: (() -> Service)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        let __safeDI_gadgetBuilder_screen_serviceBuilder = __safeDI_gadgetBuilder.screen_serviceBuilder(SafeDIMockScope_Gadget.screen_serviceBuilder_Values())
	        func __safeDI_screen() -> Screen {
	            func __safeDI_serviceBuilder_Screen_service(_ scope: Screen.SafeDIMockScope_Service.service_Values, __safeDI_screen_serviceBuilder: SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<Gadget>) -> Service {
	                func __safeDI_service() -> DefaultService {
	                    let gadget: Gadget = __safeDI_screen_serviceBuilder.gadget(SafeDIMockScope_Gadget.DefaultService_Scope.gadget_Values())
	                    return DefaultService(gadget: gadget)
	                }
	                let service: Service = __safeDI_service()
	                return service
	            }
	            func __safeDI_serviceBuilder_Screen(up: Screen.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<Gadget>>) -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
	                .init(service: { scope in __safeDI_serviceBuilder_Screen_service(scope, __safeDI_screen_serviceBuilder: up.service(scope)) })
	            }
	            _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
	            return Screen.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(up: __safeDI_gadgetBuilder_screen_serviceBuilder))
	        }
	        let screen: Screen = __safeDI_screen()
	        return Root(screen: screen)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_mock_62B1647049691391 {}
	}
	#endif
	"""

	/// `Feed`'s `Screen`, whose public mock takes a builder of the places of `Service`, and `Badge`, which declares a public
	/// mock and has no place.
	private static let screenFillingServiceAndBadge = """
	import SafeDI

	public protocol Service {}

	@Instantiable(generateMock: .public)
	public final class Screen: Instantiable {
	    init(service: Service) {
	        self.service = service
	    }

	    @Instantiated let service: Service
	}

	@Instantiable(generateMock: .public)
	public final class Badge: Instantiable {
	    public init() {}
	}
	"""

	/// `screenFillingServiceAndBadge` with a place of `Gadget` in `Badge`.
	private static let screenFillingServiceAndBadgeWithPlace = """
	import SafeDI

	public protocol Service {}
	public protocol Gadget {}

	@Instantiable(generateMock: .public)
	public final class Screen: Instantiable {
	    init(service: Service) {
	        self.service = service
	    }

	    @Instantiated let service: Service
	}

	@Instantiable(generateMock: .public)
	public final class Badge: Instantiable {
	    public init(gadget: Gadget) {
	        self.gadget = gadget
	    }

	    @Instantiated let gadget: Gadget
	}
	"""

	/// `App`'s `Root`, whose mock calls `Screen`'s and fills its place of `Service` with `DefaultService`, which builds `Badge`.
	private static let rootFillingServiceWithBadge = """
	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated let screen: Screen
	}

	@Instantiable(fulfillingAdditionalTypes: [Service.self])
	public final class DefaultService: Service, Instantiable {
	    public init(badge: Badge) {
	        self.badge = badge
	    }

	    @Instantiated let badge: Badge
	}
	"""

	/// `rootFillingServiceWithBadge` with `Root`'s mock public.
	private static let publicRootFillingServiceWithBadge = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated let screen: Screen
	}

	@Instantiable(fulfillingAdditionalTypes: [Service.self])
	public final class DefaultService: Service, Instantiable {
	    public init(badge: Badge) {
	        self.badge = badge
	    }

	    @Instantiated let badge: Badge
	}
	"""

	/// `App`'s generated mock of `Root` (`publicRootFillingServiceWithBadge`).
	private static let publicRootFillingServiceWithBadgeMock = generatedFileHeader + """
	#if canImport(Feed)
	import Feed
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            screen: ((@escaping () -> Service) -> Screen)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                screen: screen
	            )
	        }

	        public var screen: ((@escaping () -> Service) -> Screen)? { __safeDI_storage.screen }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                screen: ((@escaping () -> Service) -> Screen)?
	            ) {
	                self.screen = screen
	            }

	            let screen: ((@escaping () -> Service) -> Screen)?
	        }
	    }

	    public static func mock(
	        serviceBuilder: (() -> Service)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        Root.__safeDI_mock(serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        serviceBuilder __safeDI_serviceBuilder: (() -> Service)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        func __safeDI_screen() -> Screen {
	            func __safeDI_serviceBuilder_Screen_service() -> Service {
	                func __safeDI_service() -> DefaultService {
	                    let badge = Badge()
	                    return DefaultService(badge: badge)
	                }
	                let service: Service = __safeDI_service()
	                return service
	            }
	            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
	                .init(service: { _ in __safeDI_serviceBuilder_Screen_service() })
	            }
	            _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
	            return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder({ if let __safeDI_serviceBuilder { __safeDI_serviceBuilder() } else { __safeDI_serviceBuilder_Screen_service() } }) } else { Screen.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen()) }
	        }
	        let screen: Screen = __safeDI_screen()
	        return Root(screen: screen)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_mock_E1553F902C7FFA09 {}
	}
	#endif
	"""

	/// `App`'s generated mock of `Root` (`rootFillingServiceWithBadge`).
	private static let rootFillingServiceWithBadgeMock = generatedFileHeader + """
	#if canImport(Feed)
	import Feed
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            screen: ((@escaping () -> Service) -> Screen)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                screen: screen
	            )
	        }

	        var screen: ((@escaping () -> Service) -> Screen)? { __safeDI_storage.screen }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                screen: ((@escaping () -> Service) -> Screen)?
	            ) {
	                self.screen = screen
	            }

	            let screen: ((@escaping () -> Service) -> Screen)?
	        }
	    }

	    static func mock(
	        serviceBuilder: (() -> Service)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        func __safeDI_screen() -> Screen {
	            func __safeDI_serviceBuilder_Screen_service() -> Service {
	                func __safeDI_service() -> DefaultService {
	                    let badge = Badge()
	                    return DefaultService(badge: badge)
	                }
	                let service: Service = __safeDI_service()
	                return service
	            }
	            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
	                .init(service: { _ in __safeDI_serviceBuilder_Screen_service() })
	            }
	            _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
	            return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder({ if let serviceBuilder { serviceBuilder() } else { __safeDI_serviceBuilder_Screen_service() } }) } else { Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen()) }
	        }
	        let screen: Screen = __safeDI_screen()
	        return Root(screen: screen)
	    }
	}
	#endif
	"""

	/// `App`'s `Root`, whose public mock builds `Holder`, which calls `Screen`'s public mock and fills its place of `Service`
	/// with `DefaultService`.
	private static let rootBuildingHolderCallingScreenFillingService = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(holder: Holder) {
	        self.holder = holder
	    }

	    @Instantiated let holder: Holder
	}

	@Instantiable
	public final class Holder: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated let screen: Screen
	}

	@Instantiable(fulfillingAdditionalTypes: [Service.self])
	public final class DefaultService: Service, Instantiable {
	    public init() {}
	}
	"""

	/// `Feed`'s `Screen`, whose public mock takes builders of the places of `Service` and `Gadget` and which receives `Mark`
	/// again in `MarkReader`.
	private static let screenFillingServicePassingUpServiceSendableReceivingMark = """
	import SafeDI

	public protocol Service {}

	public protocol ServiceSendable {}

	@Instantiable(generateMock: .public)
	public struct Screen: Instantiable {
	    init(markReader: MarkReader, mark: Mark, service: any Service, serviceSendable: any ServiceSendable) {
	        self.markReader = markReader
	        self.mark = mark
	        self.service = service
	        self.serviceSendable = serviceSendable
	    }

	    @Instantiated let markReader: MarkReader
	    @Instantiated let mark: Mark
	    @Instantiated public let service: any Service
	    @Instantiated public let serviceSendable: any ServiceSendable
	}

	@Instantiable
	public final class Mark: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class MarkReader: Instantiable {
	    public init(mark: Mark) {
	        self.mark = mark
	    }

	    @Received let mark: Mark
	}
	"""

	/// `App`'s `Root`, whose mock calls `Screen`'s and fills its place of `Service` with `LiveService`.
	private static let rootCallingScreenFillingServiceWithLive = """
	@Instantiable(fulfillingAdditionalTypes: [Service.self])
	public struct LiveService: Service, Instantiable {
	    public init() {}
	}

	@Instantiable(generateMock: true)
	public struct Root: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated public let screen: Screen
	}
	"""

	/// `App`'s generated mock of `Root` (`rootCallingScreenFillingService`).
	private static let rootCallingScreenFillingServiceMock = generatedFileHeader + """
	#if canImport(Feed)
	import Feed
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            screen: ((@escaping () -> Service) -> Screen)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                screen: screen
	            )
	        }

	        public var screen: ((@escaping () -> Service) -> Screen)? { __safeDI_storage.screen }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                screen: ((@escaping () -> Service) -> Screen)?
	            ) {
	                self.screen = screen
	            }

	            let screen: ((@escaping () -> Service) -> Screen)?
	        }
	    }

	    public static func mock(
	        serviceBuilder: (() -> Service)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        Root.__safeDI_mock(serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        serviceBuilder __safeDI_serviceBuilder: (() -> Service)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        func __safeDI_screen() -> Screen {
	            func __safeDI_serviceBuilder_Screen_service() -> Service {
	                let service: Service = DefaultService()
	                return service
	            }
	            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
	                .init(service: { _ in __safeDI_serviceBuilder_Screen_service() })
	            }
	            _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
	            return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder({ if let __safeDI_serviceBuilder { __safeDI_serviceBuilder() } else { __safeDI_serviceBuilder_Screen_service() } }) } else { Screen.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen()) }
	        }
	        let screen: Screen = __safeDI_screen()
	        return Root(screen: screen)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_mock_E1553F902C7FFA09 {}
	}
	#endif
	"""

	/// `Feed`'s `Service`, whose public mock `App` calls since `Session`, which it instantiates, is `package`, and which
	/// `App` reaches erased to `AnyServicing`.
	private static let erasedService = """
	import SafeDI

	@Instantiable
	public final class Analytics: Instantiable {
	    public init() {}
	}

	@Instantiable
	package final class Session: Instantiable {
	    package init() {}
	}

	@Instantiable(generateMock: .public)
	public final class Service: Instantiable {
	    package init(analytics: Analytics, session: Session) {
	        self.analytics = analytics
	        self.session = session
	    }

	    @Received let analytics: Analytics
	    @Instantiated let session: Session
	}

	public protocol Servicing {}

	extension Service: Servicing {}

	public struct AnyServicing: Servicing {
	    public init(_ servicing: any Servicing) {}
	}
	"""

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenPublicMockCallIsMemberOfLoopOfBuilders() async throws {
		// `Node`’s tree receives `nodeBuilder`, so `Root`’s mock promotes it, a loop of one builder whose function calls
		// `Node`’s public mock, passing up the `apiBuilder` nothing in `App` fulfills: the function first makes itself again,
		// and the call passes that builder, as the walk writes it.
		let app = """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(node: Node) { self.node = node }
		    @Instantiated let node: Node
		}
		"""
		let walkOutput = try await walkMockOfRoot(feed: Self.loopingNode, app: app)
		let (output, reports) = try await mockOfRoot(feed: Self.loopingNode, app: app)
		#expect(output == walkOutput)
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenPublicMockCallThatFillsPlaceIsMemberOfLoopOfBuilders() async throws {
		// As above, with `Live` in `App` fulfilling `Api`, so the call fills `Node`’s place of `Api` and is spelled in its
		// function, after the builder it makes again.
		let app = """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(node: Node) { self.node = node }
		    @Instantiated let node: Node
		}

		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public final class Live: Instantiable, Api {
		    public init() {}
		}
		"""
		let walkOutput = try await walkMockOfRoot(feed: Self.loopingNode, app: app)
		let (output, reports) = try await mockOfRoot(feed: Self.loopingNode, app: app)
		#expect(output == walkOutput)
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	/// `Feed`'s `Node`, a public mock whose `Step` receives a builder of `Node` that nothing in `Node`'s tree builds.
	private static let loopingNode = """
	import SafeDI

	public protocol Api {}

	@Instantiable(generateMock: .public)
	public final class Node: Instantiable {
	    init(api: any Api, step: Step) {
	        self.api = api
	        self.step = step
	    }

	    @Instantiated let api: any Api
	    @Instantiated let step: Step
	}

	@Instantiable
	public final class Step: Instantiable {
	    public init(nodeBuilder: Instantiator<Node>) {
	        self.nodeBuilder = nodeBuilder
	    }

	    @Received let nodeBuilder: Instantiator<Node>
	}
	"""

	/// `App`'s generated mock file as the walk writes it, from the modules `mockOfRoot(feed:app:)` generates.
	private mutating func walkMockOfRoot(feed: String, app: String) async throws -> String? {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await generatingMocksByTheWalk {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
		}
		return output.modules["App"]?.generatedFiles.values.first
	}

	/// `mockOfRoot(feed:app:)` under the four switches the mock gate runs with (mock layout, filled calls, shared mock worlds
	/// and homes).
	private mutating func mockOfRootUnderMockGateSwitches(feed: String, app: String, integration: MultiModuleIntegration = .moduleInfo) async throws -> (output: String?, reports: [NodeRecordsReport]) {
		try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
					try await mockOfRoot(feed: feed, app: app, integration: integration)
				}
			}
		}
	}

	/// `mockOfRoot(feed:app:)`, with what became of `Root` where the mock worlds’ pre-pass left its tree unbuilt
	/// (`MockRootTreeSkipReport`): laid out from its own lowering’s records, or built after they refused.
	private mutating func mockOfRootReportingTreeSkips(feed: String, app: String) async throws -> (output: String?, reports: [NodeRecordsReport], treeSkips: [MockRootTreeSkipReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: MockRootTreeSkipReport.self)
		let (output, reports) = try await MockRootTreeSkipObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await mockOfRoot(feed: feed, app: app)
		}
		continuation.finish()
		var treeSkips = [MockRootTreeSkipReport]()
		for await report in stream where report.root == "Root" {
			treeSkips.append(report)
		}
		return (output, reports, treeSkips)
	}

	/// The comment on a generated line that names the guard enum of `typeName`, declared in module `moduleName`, under
	/// `integration`.
	private static func guardComment(under integration: MultiModuleIntegration, moduleName: String, typeName: String) -> String {
		switch integration {
		case .moduleInfo:
			"If this line does not compile, compile the code SafeDI generates for module \(moduleName) into \(moduleName): under Bazel, add \(moduleName)’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes."
		case .swiftPackagePlugin:
			"If this line does not compile, add the SafeDI plugin to the target that declares \(typeName)."
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsFillsOwnDialReadingNoOverride_whenFillOfPublicMockCallBuildsTypeTheRootBuildsToo() async throws {
		// `Router` calls `Feed`'s public mock `Panel`, whose `Hub` takes `any Navigator`, which `App` fills with
		// `LiveNavigator`; the fill builds `Dial`, which `Root` builds too and which builds a child. The fill's tree builds its
		// own `Dial`, reading no override, as 2.4.5 builds it, while the root's reads `safeDIOverrides.dial`.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			@Instantiable
			public final class Stage: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    init(stage: Stage, hub: Hub) { self.stage = stage; self.hub = hub }
			    @Instantiated public let stage: Stage
			    @Instantiated public let hub: Hub
			}

			public protocol Navigator: AnyObject {}

			@Instantiable
			public final class Hub: Instantiable {
			    init(navigator: any Navigator) { self.navigator = navigator }
			    @Instantiated public let navigator: any Navigator
			}
			""",
			app: """
			@Instantiable
			final class Meter: Instantiable {
			    init() {}
			}

			@Instantiable
			final class Dial: Instantiable {
			    init(meter: Meter) { self.meter = meter }
			    @Instantiated let meter: Meter
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Navigator).self])
			final class LiveNavigator: Navigator, Instantiable {
			    init(dial: Dial) { self.dial = dial }
			    @Instantiated let dial: Dial
			}

			@Instantiable
			final class Router: Instantiable {
			    init(panel: Panel) { self.panel = panel }
			    @Instantiated let panel: Panel
			}

			@Instantiable(generateMock: true)
			final class Root: Instantiable {
			    init(router: Router, dial: Dial) { self.router = router; self.dial = dial }
			    @Instantiated let router: Router
			    @Instantiated let dial: Dial
			}
			""",
		)
		#expect(reports.map(\.everyRefusal) == [[]])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            router: Router.SafeDIMockConfiguration = .init(),
		            dial: Dial.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                router: router,
		                dial: dial
		            )
		        }

		        var router: Router.SafeDIMockConfiguration { __safeDI_storage.router }
		        var dial: Dial.SafeDIMockConfiguration { __safeDI_storage.dial }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                router: Router.SafeDIMockConfiguration,
		                dial: Dial.SafeDIMockConfiguration
		            ) {
		                self.router = router
		                self.dial = dial
		            }

		            let router: Router.SafeDIMockConfiguration
		            let dial: Dial.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        navigatorBuilder: (() -> any Navigator)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_router(safeDIOverrides: Router.SafeDIMockConfiguration) -> Router {
		            func __safeDI_panel() -> Panel {
		                func __safeDI_navigatorBuilder_Panel_Hub_Scope_navigator(_ scope: Panel.SafeDIMockScope_Navigator.Hub_Scope.navigator_Values) -> any Navigator {
		                    func __safeDI_navigator() -> LiveNavigator {
		                        func __safeDI_dial() -> Dial {
		                            let meter = Meter()
		                            return Dial(meter: meter)
		                        }
		                        let dial: Dial = __safeDI_dial()
		                        return LiveNavigator(dial: dial)
		                    }
		                    let navigator: any Navigator = __safeDI_navigator()
		                    return navigator
		                }
		                func __safeDI_navigatorBuilder_Panel() -> Panel.SafeDIMockScope_Navigator.__safeDI_Builder<any Navigator> {
		                    .init(hub: { _ in __safeDI_navigatorBuilder_Panel_Hub_Scope() })
		                }
		                func __safeDI_navigatorBuilder_Panel_Hub_Scope() -> Panel.SafeDIMockScope_Navigator.Hub_Scope.__safeDI_Builder<any Navigator> {
		                    .init(navigator: { scope in __safeDI_navigatorBuilder_Panel_Hub_Scope_navigator(scope) })
		                }
		                _ = Panel.__safeDI_Panel_mock_38126D1977C07E35.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Panel.__safeDI_mock(navigatorBuilder: navigatorBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_navigatorBuilder_Panel(), safeDIOverrides: safeDIOverrides.panel)
		            }
		            let panel: Panel = __safeDI_panel()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Router(panel: panel) }
		        }
		        let router: Router = __safeDI_router(safeDIOverrides: safeDIOverrides.router)
		        func __safeDI_dial(safeDIOverrides: Dial.SafeDIMockConfiguration) -> Dial {
		            let meter = if let safeDIBuilder = safeDIOverrides.meter { safeDIBuilder() } else { Meter() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(meter) } else { Dial(meter: meter) }
		        }
		        let dial: Dial = __safeDI_dial(safeDIOverrides: safeDIOverrides.dial)
		        return Root(router: router, dial: dial)
		    }
		}
		#endif

		#if DEBUG
		extension Router {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Panel) -> Router)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIOverrides { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Router)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIOverrides,
		                safeDIBuilder: ((Panel) -> Router)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIOverrides
		            let safeDIBuilder: ((Panel) -> Router)?
		        }
		    }
		}

		extension Dial {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            meter: (() -> Meter)? = nil,
		            _ safeDIBuilder: ((Meter) -> Dial)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                meter: meter,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var meter: (() -> Meter)? { __safeDI_storage.meter }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Meter) -> Dial)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                meter: (() -> Meter)?,
		                safeDIBuilder: ((Meter) -> Dial)?
		            ) {
		                self.meter = meter
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let meter: (() -> Meter)?
		            let safeDIBuilder: ((Meter) -> Dial)?
		        }
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsCallAgainBeneathItsFillReadingNoOverride_whenFillOfPublicMockCallBuildsTypeAroundTheCallAgain() async throws {
		// `Router` calls `Feed`'s public mock `Panel`, whose `Hub` takes `any Navigator`, which `App` fills with
		// `LiveNavigator`; the fill's `Dial` builds `Router` again, so the call is built both inside its own fill's tree and
		// outside the fills. The call outside reads `Router`'s overrides; beneath the fill, a copy of `Router` calls `Panel`
		// again reading none, as 2.4.5 builds it.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			@Instantiable
			public final class Stage: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    init(stage: Stage, hub: Hub) { self.stage = stage; self.hub = hub }
			    @Instantiated public let stage: Stage
			    @Instantiated public let hub: Hub
			}

			public protocol Navigator: AnyObject {}

			@Instantiable
			public final class Hub: Instantiable {
			    init(navigator: any Navigator) { self.navigator = navigator }
			    @Instantiated public let navigator: any Navigator
			}
			""",
			app: """
			@Instantiable
			final class Dial: Instantiable {
			    init(routerBuilder: Instantiator<Router>) { self.routerBuilder = routerBuilder }
			    @Instantiated let routerBuilder: Instantiator<Router>
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Navigator).self])
			final class LiveNavigator: Navigator, Instantiable {
			    init(dial: Dial) { self.dial = dial }
			    @Instantiated let dial: Dial
			}

			@Instantiable
			final class Router: Instantiable {
			    init(panel: Panel) { self.panel = panel }
			    @Instantiated let panel: Panel
			}

			@Instantiable(generateMock: true)
			final class Root: Instantiable {
			    init(router: Router) { self.router = router }
			    @Instantiated let router: Router
			}
			""",
		)
		#expect(reports.map(\.refusal) == [nil])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            router: Router.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                router: router
		            )
		        }

		        var router: Router.SafeDIMockConfiguration { __safeDI_storage.router }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                router: Router.SafeDIMockConfiguration
		            ) {
		                self.router = router
		            }

		            let router: Router.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        navigatorBuilder: (() -> any Navigator)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_router(safeDIOverrides: Router.SafeDIMockConfiguration) -> Router {
		            func __safeDI_panel() -> Panel {
		                func __safeDI_navigatorBuilder_Panel_Hub_Scope_navigator(_ scope: Panel.SafeDIMockScope_Navigator.Hub_Scope.navigator_Values) -> any Navigator {
		                    func __safeDI_navigator() -> LiveNavigator {
		                        func __safeDI_dial() -> Dial {
		                            func __safeDI_routerBuilder() -> Router {
		                                func __safeDI_panel() -> Panel {
		                                    Panel.__safeDI_mock(navigatorBuilder: navigatorBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_navigatorBuilder_Panel())
		                                }
		                                let panel: Panel = __safeDI_panel()
		                                return Router(panel: panel)
		                            }
		                            let routerBuilder = Instantiator<Router>(__safeDI_routerBuilder)
		                            return Dial(routerBuilder: routerBuilder)
		                        }
		                        let dial: Dial = __safeDI_dial()
		                        return LiveNavigator(dial: dial)
		                    }
		                    let navigator: any Navigator = __safeDI_navigator()
		                    return navigator
		                }
		                func __safeDI_navigatorBuilder_Panel() -> Panel.SafeDIMockScope_Navigator.__safeDI_Builder<any Navigator> {
		                    .init(hub: { _ in __safeDI_navigatorBuilder_Panel_Hub_Scope() })
		                }
		                func __safeDI_navigatorBuilder_Panel_Hub_Scope() -> Panel.SafeDIMockScope_Navigator.Hub_Scope.__safeDI_Builder<any Navigator> {
		                    .init(navigator: { scope in __safeDI_navigatorBuilder_Panel_Hub_Scope_navigator(scope) })
		                }
		                _ = Panel.__safeDI_Panel_mock_38126D1977C07E35.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Panel.__safeDI_mock(navigatorBuilder: navigatorBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_navigatorBuilder_Panel(), safeDIOverrides: safeDIOverrides.panel)
		            }
		            let panel: Panel = __safeDI_panel()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Router(panel: panel) }
		        }
		        let router: Router = __safeDI_router(safeDIOverrides: safeDIOverrides.router)
		        return Root(router: router)
		    }
		}
		#endif

		#if DEBUG
		extension Router {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Panel) -> Router)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIOverrides { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Router)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIOverrides,
		                safeDIBuilder: ((Panel) -> Router)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIOverrides
		            let safeDIBuilder: ((Panel) -> Router)?
		        }
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsLoopInsideFillWithItsOwnDefaults_whenLoopOfBuildersInsideFillOfPublicMockCallHoldsTypeTheRootBuildsToo() async throws {
		// The fill `LiveNavigator` of `Panel`'s place builds `Dial`, whose builder of `Meter` builds `Dial` again, and `Root`
		// builds `Dial` too: the fill enters the loop left out, so each lap builds `Dial` and `Meter` with their own
		// defaults, as 2.4.5 builds them, while `Root`'s `Dial` reads its overrides.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			@Instantiable
			public final class Stage: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    init(stage: Stage, hub: Hub) { self.stage = stage; self.hub = hub }
			    @Instantiated public let stage: Stage
			    @Instantiated public let hub: Hub
			}

			public protocol Navigator: AnyObject {}

			@Instantiable
			public final class Hub: Instantiable {
			    init(navigator: any Navigator) { self.navigator = navigator }
			    @Instantiated public let navigator: any Navigator
			}
			""",
			app: """
			final class Tag {
			    init() {}
			}

			@Instantiable
			final class Dial: Instantiable {
			    init(meterBuilder: Instantiator<Meter>, tag: Tag = Tag()) { self.meterBuilder = meterBuilder; self.tag = tag }
			    @Instantiated let meterBuilder: Instantiator<Meter>
			    let tag: Tag
			}

			@Instantiable
			final class Meter: Instantiable {
			    init(dial: Dial, tag: Tag = Tag()) { self.dial = dial; self.tag = tag }
			    @Instantiated let dial: Dial
			    let tag: Tag
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Navigator).self])
			final class LiveNavigator: Navigator, Instantiable {
			    init(dial: Dial) { self.dial = dial }
			    @Instantiated let dial: Dial
			}

			@Instantiable
			final class Router: Instantiable {
			    init(panel: Panel) { self.panel = panel }
			    @Instantiated let panel: Panel
			}

			@Instantiable(generateMock: true)
			final class Root: Instantiable {
			    init(router: Router, dial: Dial) { self.router = router; self.dial = dial }
			    @Instantiated let router: Router
			    @Instantiated let dial: Dial
			}
			""",
		)
		#expect(reports.map(\.refusal) == [nil])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            router: Router.SafeDIMockConfiguration = .init(),
		            dial: Dial.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                router: router,
		                dial: dial
		            )
		        }

		        var router: Router.SafeDIMockConfiguration { __safeDI_storage.router }
		        var dial: Dial.SafeDIMockConfiguration { __safeDI_storage.dial }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                router: Router.SafeDIMockConfiguration,
		                dial: Dial.SafeDIMockConfiguration
		            ) {
		                self.router = router
		                self.dial = dial
		            }

		            let router: Router.SafeDIMockConfiguration
		            let dial: Dial.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        navigatorBuilder: (() -> any Navigator)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_router(safeDIOverrides: Router.SafeDIMockConfiguration) -> Router {
		            func __safeDI_panel() -> Panel {
		                func __safeDI_navigatorBuilder_Panel_Hub_Scope_navigator(_ scope: Panel.SafeDIMockScope_Navigator.Hub_Scope.navigator_Values) -> any Navigator {
		                    func __safeDI_navigator() -> LiveNavigator {
		                        func __safeDI_dial(__safeDI_entered: __safeDI_Entered<Dial.SafeDIMockConfiguration>) -> Dial {
		                            func __safeDI_meterBuilder(__safeDI_entered: __safeDI_Entered<Meter.SafeDIMockConfiguration>) -> Meter {
		                                let dial: Dial = __safeDI_dial(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Dial.SafeDIMockConfiguration()))
		                                return if __safeDI_entered.isLeftOut { Meter(dial: dial) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(dial, __safeDI_entered.configuration.tag) } else { Meter(dial: dial, tag: __safeDI_entered.configuration.tag) }
		                            }
		                            let meterBuilder = Instantiator<Meter> { __safeDI_meterBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? Meter.SafeDIMockConfiguration() : __safeDI_entered.configuration.meterBuilder)) }
		                            return if __safeDI_entered.isLeftOut { Dial(meterBuilder: meterBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(meterBuilder, __safeDI_entered.configuration.tag) } else { Dial(meterBuilder: meterBuilder, tag: __safeDI_entered.configuration.tag) }
		                        }
		                        let dial: Dial = __safeDI_dial(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Dial.SafeDIMockConfiguration()))
		                        return LiveNavigator(dial: dial)
		                    }
		                    let navigator: any Navigator = __safeDI_navigator()
		                    return navigator
		                }
		                func __safeDI_navigatorBuilder_Panel() -> Panel.SafeDIMockScope_Navigator.__safeDI_Builder<any Navigator> {
		                    .init(hub: { _ in __safeDI_navigatorBuilder_Panel_Hub_Scope() })
		                }
		                func __safeDI_navigatorBuilder_Panel_Hub_Scope() -> Panel.SafeDIMockScope_Navigator.Hub_Scope.__safeDI_Builder<any Navigator> {
		                    .init(navigator: { scope in __safeDI_navigatorBuilder_Panel_Hub_Scope_navigator(scope) })
		                }
		                _ = Panel.__safeDI_Panel_mock_38126D1977C07E35.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Panel.__safeDI_mock(navigatorBuilder: navigatorBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_navigatorBuilder_Panel(), safeDIOverrides: safeDIOverrides.panel)
		            }
		            let panel: Panel = __safeDI_panel()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Router(panel: panel) }
		        }
		        let router: Router = __safeDI_router(safeDIOverrides: safeDIOverrides.router)
		        func __safeDI_dial(__safeDI_entered: __safeDI_Entered<Dial.SafeDIMockConfiguration>) -> Dial {
		            let meterBuilder = Instantiator<Meter> { __safeDI_meterBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? Meter.SafeDIMockConfiguration() : __safeDI_entered.configuration.meterBuilder)) }
		            return if __safeDI_entered.isLeftOut { Dial(meterBuilder: meterBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(meterBuilder, __safeDI_entered.configuration.tag) } else { Dial(meterBuilder: meterBuilder, tag: __safeDI_entered.configuration.tag) }
		        }
		        func __safeDI_meterBuilder(__safeDI_entered: __safeDI_Entered<Meter.SafeDIMockConfiguration>) -> Meter {
		            let dial: Dial = __safeDI_dial(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Dial.SafeDIMockConfiguration()))
		            return if __safeDI_entered.isLeftOut { Meter(dial: dial) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(dial, __safeDI_entered.configuration.tag) } else { Meter(dial: dial, tag: __safeDI_entered.configuration.tag) }
		        }
		        let dial: Dial = __safeDI_dial(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.dial))
		        return Root(router: router, dial: dial)
		    }
		}
		#endif

		#if DEBUG
		extension Router {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Panel) -> Router)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIOverrides { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Router)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIOverrides,
		                safeDIBuilder: ((Panel) -> Router)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIOverrides
		            let safeDIBuilder: ((Panel) -> Router)?
		        }
		    }
		}

		extension Meter {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            tag: Tag = Tag(),
		            _ safeDIBuilder: ((Dial, Tag) -> Meter)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                tag: tag,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var tag: Tag { __safeDI_storage.tag }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Dial, Tag) -> Meter)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                tag: Tag,
		                safeDIBuilder: ((Dial, Tag) -> Meter)?
		            ) {
		                self.tag = tag
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let tag: Tag
		            let safeDIBuilder: ((Dial, Tag) -> Meter)?
		        }
		    }
		}

		extension Dial {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            meterBuilder: Meter.SafeDIMockConfiguration = .init(),
		            tag: Tag = Tag(),
		            _ safeDIBuilder: ((Instantiator<Meter>, Tag) -> Dial)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                meterBuilder: meterBuilder,
		                tag: tag,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var meterBuilder: Meter.SafeDIMockConfiguration { __safeDI_storage.meterBuilder }
		        var tag: Tag { __safeDI_storage.tag }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Meter>, Tag) -> Dial)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                meterBuilder: Meter.SafeDIMockConfiguration,
		                tag: Tag,
		                safeDIBuilder: ((Instantiator<Meter>, Tag) -> Dial)?
		            ) {
		                self.meterBuilder = meterBuilder
		                self.tag = tag
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let meterBuilder: Meter.SafeDIMockConfiguration
		            let tag: Tag
		            let safeDIBuilder: ((Instantiator<Meter>, Tag) -> Dial)?
		        }
		    }
		}

		final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    lazy var configuration: Configuration = make()
		    let make: () -> Configuration
		}
		struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let isLeftOut: Bool
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        self.isLeftOut = isLeftOut
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		        self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		        self.made = made
		        self.top = top
		        self.isLeftOut = isLeftOut
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    let isLeftOut: Bool
		    var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: place.isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsLoopThroughFillWithItsOwnDefaults_whenLoopOfBuildersThroughFillOfPublicMockCallHoldsTypeTheRootBuildsToo() async throws {
		// The fill `LiveNavigator` builds `Dial`, whose builder of `LiveNavigator` closes the loop through the fill itself, and
		// `Root` builds `Dial` too: the fill enters its own place left out, so no lap reads a configuration another stored,
		// as where the loop lies beneath the fill.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			@Instantiable
			public final class Stage: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    init(stage: Stage, hub: Hub) { self.stage = stage; self.hub = hub }
			    @Instantiated public let stage: Stage
			    @Instantiated public let hub: Hub
			}

			public protocol Navigator: AnyObject {}

			@Instantiable
			public final class Hub: Instantiable {
			    init(navigator: any Navigator) { self.navigator = navigator }
			    @Instantiated public let navigator: any Navigator
			}
			""",
			app: """
			final class Tag {
			    init() {}
			}

			@Instantiable
			final class Dial: Instantiable {
			    init(navigatorBuilder: Instantiator<LiveNavigator>, tag: Tag = Tag()) { self.navigatorBuilder = navigatorBuilder; self.tag = tag }
			    @Instantiated let navigatorBuilder: Instantiator<LiveNavigator>
			    let tag: Tag
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Navigator).self])
			final class LiveNavigator: Navigator, Instantiable {
			    init(dial: Dial, tag: Tag = Tag()) { self.dial = dial; self.tag = tag }
			    @Instantiated let dial: Dial
			    let tag: Tag
			}

			@Instantiable
			final class Router: Instantiable {
			    init(panel: Panel) { self.panel = panel }
			    @Instantiated let panel: Panel
			}

			@Instantiable(generateMock: true)
			final class Root: Instantiable {
			    init(router: Router, dial: Dial) { self.router = router; self.dial = dial }
			    @Instantiated let router: Router
			    @Instantiated let dial: Dial
			}
			""",
		)
		#expect(reports.map(\.refusal) == [nil])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            router: Router.SafeDIMockConfiguration = .init(),
		            dial: Dial.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                router: router,
		                dial: dial
		            )
		        }

		        var router: Router.SafeDIMockConfiguration { __safeDI_storage.router }
		        var dial: Dial.SafeDIMockConfiguration { __safeDI_storage.dial }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                router: Router.SafeDIMockConfiguration,
		                dial: Dial.SafeDIMockConfiguration
		            ) {
		                self.router = router
		                self.dial = dial
		            }

		            let router: Router.SafeDIMockConfiguration
		            let dial: Dial.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        navigatorBuilder: (() -> any Navigator)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_navigatorBuilder_ = navigatorBuilder
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_router(safeDIOverrides: Router.SafeDIMockConfiguration) -> Router {
		            func __safeDI_panel() -> Panel {
		                func __safeDI_navigatorBuilder_Panel_Hub_Scope_navigator(_ scope: Panel.SafeDIMockScope_Navigator.Hub_Scope.navigator_Values) -> any Navigator {
		                    func __safeDI_navigator(__safeDI_entered: __safeDI_Entered<LiveNavigator.SafeDIMockConfiguration>) -> LiveNavigator {
		                        func __safeDI_dial(__safeDI_entered: __safeDI_Entered<Dial.SafeDIMockConfiguration>) -> Dial {
		                            func __safeDI_navigatorBuilder(__safeDI_entered: __safeDI_Entered<LiveNavigator.SafeDIMockConfiguration>) -> LiveNavigator {
		                                let dial: Dial = __safeDI_dial(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Dial.SafeDIMockConfiguration()))
		                                return if __safeDI_entered.isLeftOut { LiveNavigator(dial: dial) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(dial, __safeDI_entered.configuration.tag) } else { LiveNavigator(dial: dial, tag: __safeDI_entered.configuration.tag) }
		                            }
		                            let navigatorBuilder = Instantiator<LiveNavigator> { __safeDI_navigatorBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? LiveNavigator.SafeDIMockConfiguration() : __safeDI_entered.configuration.navigatorBuilder, nearestOfType: true)) }
		                            return if __safeDI_entered.isLeftOut { Dial(navigatorBuilder: navigatorBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(navigatorBuilder, __safeDI_entered.configuration.tag) } else { Dial(navigatorBuilder: navigatorBuilder, tag: __safeDI_entered.configuration.tag) }
		                        }
		                        let dial: Dial = __safeDI_dial(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Dial.SafeDIMockConfiguration()))
		                        return LiveNavigator(dial: dial)
		                    }
		                    let navigator: any Navigator = __safeDI_navigator(__safeDI_entered: __safeDI_entered.leavingOut.enteringNearest(LiveNavigator.SafeDIMockConfiguration()))
		                    return navigator
		                }
		                func __safeDI_navigatorBuilder_Panel() -> Panel.SafeDIMockScope_Navigator.__safeDI_Builder<any Navigator> {
		                    .init(hub: { _ in __safeDI_navigatorBuilder_Panel_Hub_Scope() })
		                }
		                func __safeDI_navigatorBuilder_Panel_Hub_Scope() -> Panel.SafeDIMockScope_Navigator.Hub_Scope.__safeDI_Builder<any Navigator> {
		                    .init(navigator: { scope in __safeDI_navigatorBuilder_Panel_Hub_Scope_navigator(scope) })
		                }
		                _ = Panel.__safeDI_Panel_mock_38126D1977C07E35.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Panel.__safeDI_mock(navigatorBuilder: __safeDI_navigatorBuilder_.map { .init(__safeDI_noScope: $0) } ?? __safeDI_navigatorBuilder_Panel(), safeDIOverrides: safeDIOverrides.panel)
		            }
		            let panel: Panel = __safeDI_panel()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Router(panel: panel) }
		        }
		        let router: Router = __safeDI_router(safeDIOverrides: safeDIOverrides.router)
		        func __safeDI_dial(__safeDI_entered: __safeDI_Entered<Dial.SafeDIMockConfiguration>) -> Dial {
		            let navigatorBuilder = Instantiator<LiveNavigator> { __safeDI_navigatorBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? LiveNavigator.SafeDIMockConfiguration() : __safeDI_entered.configuration.navigatorBuilder, nearestOfType: true)) }
		            return if __safeDI_entered.isLeftOut { Dial(navigatorBuilder: navigatorBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(navigatorBuilder, __safeDI_entered.configuration.tag) } else { Dial(navigatorBuilder: navigatorBuilder, tag: __safeDI_entered.configuration.tag) }
		        }
		        func __safeDI_navigatorBuilder(__safeDI_entered: __safeDI_Entered<LiveNavigator.SafeDIMockConfiguration>) -> LiveNavigator {
		            let dial: Dial = __safeDI_dial(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Dial.SafeDIMockConfiguration()))
		            return if __safeDI_entered.isLeftOut { LiveNavigator(dial: dial) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(dial, __safeDI_entered.configuration.tag) } else { LiveNavigator(dial: dial, tag: __safeDI_entered.configuration.tag) }
		        }
		        let dial: Dial = __safeDI_dial(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.dial))
		        return Root(router: router, dial: dial)
		    }
		}
		#endif

		#if DEBUG
		extension Router {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Panel) -> Router)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIOverrides { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Router)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIOverrides,
		                safeDIBuilder: ((Panel) -> Router)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIOverrides
		            let safeDIBuilder: ((Panel) -> Router)?
		        }
		    }
		}

		extension LiveNavigator {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            tag: Tag = Tag(),
		            _ safeDIBuilder: ((Dial, Tag) -> LiveNavigator)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                tag: tag,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var tag: Tag { __safeDI_storage.tag }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Dial, Tag) -> LiveNavigator)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                tag: Tag,
		                safeDIBuilder: ((Dial, Tag) -> LiveNavigator)?
		            ) {
		                self.tag = tag
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let tag: Tag
		            let safeDIBuilder: ((Dial, Tag) -> LiveNavigator)?
		        }
		    }
		}

		extension Dial {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            navigatorBuilder: LiveNavigator.SafeDIMockConfiguration = .init(),
		            tag: Tag = Tag(),
		            _ safeDIBuilder: ((Instantiator<LiveNavigator>, Tag) -> Dial)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                navigatorBuilder: navigatorBuilder,
		                tag: tag,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var navigatorBuilder: LiveNavigator.SafeDIMockConfiguration { __safeDI_storage.navigatorBuilder }
		        var tag: Tag { __safeDI_storage.tag }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<LiveNavigator>, Tag) -> Dial)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                navigatorBuilder: LiveNavigator.SafeDIMockConfiguration,
		                tag: Tag,
		                safeDIBuilder: ((Instantiator<LiveNavigator>, Tag) -> Dial)?
		            ) {
		                self.navigatorBuilder = navigatorBuilder
		                self.tag = tag
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let navigatorBuilder: LiveNavigator.SafeDIMockConfiguration
		            let tag: Tag
		            let safeDIBuilder: ((Instantiator<LiveNavigator>, Tag) -> Dial)?
		        }
		    }
		}

		final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    lazy var configuration: Configuration = make()
		    let make: () -> Configuration
		}
		struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let isLeftOut: Bool
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        self.isLeftOut = isLeftOut
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		        self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		        self.made = made
		        self.top = top
		        self.isLeftOut = isLeftOut
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    let isLeftOut: Bool
		    var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: place.isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsOverrideOnlyInCallOutsideFills_whenFillOfPublicMockCallBuildsTypeAroundTheCallAgain() async throws {
		// The fill's `Dial` builds `Router` again, which calls `Panel` beneath its own fill: the call outside the fills reads
		// the override of `Router`'s `panel`, and the call `routerBuilder` builds beneath the fill reads none, as 2.4.5
		// builds them.
		let (description, isLaidOutFromNodeRecords) = try await descriptionOfMockOfRoot(
			feed: """
			import SafeDI

			@Instantiable
			public final class Stage: Instantiable {
			    public init() {}
			    public var marker = ""
			}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    init(stage: Stage, hub: Hub) { self.stage = stage; self.hub = hub }
			    @Instantiated public let stage: Stage
			    @Instantiated public let hub: Hub
			}

			public protocol Navigator: AnyObject {}

			@Instantiable
			public final class Hub: Instantiable {
			    init(navigator: any Navigator) { self.navigator = navigator }
			    @Instantiated public let navigator: any Navigator
			}
			""",
			app: """
			@Instantiable
			final class Dial: Instantiable {
			    init(routerBuilder: Instantiator<Router>) { self.routerBuilder = routerBuilder }
			    @Instantiated let routerBuilder: Instantiator<Router>
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Navigator).self])
			final class LiveNavigator: Navigator, Instantiable {
			    init(dial: Dial) { self.dial = dial }
			    @Instantiated let dial: Dial
			}

			@Instantiable
			final class Router: Instantiable {
			    init(panel: Panel) { self.panel = panel }
			    @Instantiated let panel: Panel
			}

			@Instantiable(generateMock: true)
			final class Root: Instantiable {
			    init(router: Router) { self.router = router }
			    @Instantiated let router: Router
			}
			""",
			probes: [
				DifferentialValueProbe(name: "Root’s router.panel.stage", expression: #"Root.mock(safeDIOverrides: .init(router: .init(panel: .init(stage: { let stage = Stage(); stage.marker = "router.panel.stage"; return stage })))).router.panel.stage"#),
				DifferentialValueProbe(name: "The router routerBuilder builds", expression: #"(Root.mock(safeDIOverrides: .init(router: .init(panel: .init(stage: { let stage = Stage(); stage.marker = "beneath the fill"; return stage })))).router.panel.hub.navigator as! LiveNavigator).dial.routerBuilder.instantiate().panel.stage"#),
			],
		)
		#expect(isLaidOutFromNodeRecords == [true])
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description.contains("\"router.panel.stage\""), "The call outside the fills reads no override:\n\(description)")
		#expect(!description.contains("\"beneath the fill\""), "The call beneath the fill reads an override:\n\(description)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachLapsOwnDefaults_whenLoopOfBuildersInsideFillOfPublicMockCallHoldsTypeTheRootBuildsToo() async throws {
		// Each lap of the loop of `Dial` and `Meter` inside `Panel`'s fill builds its `Tag` of its own, as 2.4.5 does, and so
		// does each `Meter` the fill's `meterBuilder` builds.
		let (description, isLaidOutFromNodeRecords) = try await descriptionOfMockOfRoot(
			feed: """
			import SafeDI

			@Instantiable
			public final class Stage: Instantiable {
			    public init() {}
			    public var marker = ""
			}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    init(stage: Stage, hub: Hub) { self.stage = stage; self.hub = hub }
			    @Instantiated public let stage: Stage
			    @Instantiated public let hub: Hub
			}

			public protocol Navigator: AnyObject {}

			@Instantiable
			public final class Hub: Instantiable {
			    init(navigator: any Navigator) { self.navigator = navigator }
			    @Instantiated public let navigator: any Navigator
			}
			""",
			app: """
			final class Tag {
			    init() {}
			}

			@Instantiable
			final class Dial: Instantiable {
			    init(meterBuilder: Instantiator<Meter>, tag: Tag = Tag()) { self.meterBuilder = meterBuilder; self.tag = tag }
			    @Instantiated let meterBuilder: Instantiator<Meter>
			    let tag: Tag
			}

			@Instantiable
			final class Meter: Instantiable {
			    init(dial: Dial, tag: Tag = Tag()) { self.dial = dial; self.tag = tag }
			    @Instantiated let dial: Dial
			    let tag: Tag
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Navigator).self])
			final class LiveNavigator: Navigator, Instantiable {
			    init(dial: Dial) { self.dial = dial }
			    @Instantiated let dial: Dial
			}

			@Instantiable
			final class Router: Instantiable {
			    init(panel: Panel) { self.panel = panel }
			    @Instantiated let panel: Panel
			}

			@Instantiable(generateMock: true)
			final class Root: Instantiable {
			    init(router: Router, dial: Dial) { self.router = router; self.dial = dial }
			    @Instantiated let router: Router
			    @Instantiated let dial: Dial
			}
			""",
			probes: [
				DifferentialValueProbe(name: "The fill’s Dial", expression: "(Root.mock().router.panel.hub.navigator as! LiveNavigator).dial"),
			],
		)
		#expect(isLaidOutFromNodeRecords == [true])
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(!description.contains("Tag (seen)"), "Two laps share a default:\n\(description)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_copiesTypeBeneathFill_whenTypeTheRootBuildsTooHoldsTwoChildrenThatBuildOneType() async throws {
		// `Panel`'s fill `LiveNavigator` builds `Holder`, which `Root` builds too: the fill's tree builds a copy of `Holder`
		// reading no override, whose `Gauge` and `Meter` each build a `Part`, as 2.4.5 builds it.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			@Instantiable
			public final class Stage: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    init(stage: Stage, hub: Hub) { self.stage = stage; self.hub = hub }
			    @Instantiated public let stage: Stage
			    @Instantiated public let hub: Hub
			}

			public protocol Navigator: AnyObject {}

			@Instantiable
			public final class Hub: Instantiable {
			    init(navigator: any Navigator) { self.navigator = navigator }
			    @Instantiated public let navigator: any Navigator
			}
			""",
			app: """
			@Instantiable
			final class Part: Instantiable {
			    init() {}
			}

			@Instantiable
			final class Gauge: Instantiable {
			    init(part: Part) { self.part = part }
			    @Instantiated let part: Part
			}

			@Instantiable
			final class Meter: Instantiable {
			    init(part: Part) { self.part = part }
			    @Instantiated let part: Part
			}

			@Instantiable
			final class Holder: Instantiable {
			    init(gauge: Gauge, meter: Meter) { self.gauge = gauge; self.meter = meter }
			    @Instantiated let gauge: Gauge
			    @Instantiated let meter: Meter
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Navigator).self])
			final class LiveNavigator: Navigator, Instantiable {
			    init(holder: Holder) { self.holder = holder }
			    @Instantiated let holder: Holder
			}

			@Instantiable
			final class Router: Instantiable {
			    init(panel: Panel) { self.panel = panel }
			    @Instantiated let panel: Panel
			}

			@Instantiable(generateMock: true)
			final class Root: Instantiable {
			    init(router: Router, holder: Holder) { self.router = router; self.holder = holder }
			    @Instantiated let router: Router
			    @Instantiated let holder: Holder
			}
			""",
		)
		#expect(reports.map(\.refusal) == [nil])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            router: Router.SafeDIMockConfiguration = .init(),
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                router: router,
		                holder: holder
		            )
		        }

		        var router: Router.SafeDIMockConfiguration { __safeDI_storage.router }
		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                router: Router.SafeDIMockConfiguration,
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.router = router
		                self.holder = holder
		            }

		            let router: Router.SafeDIMockConfiguration
		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        navigatorBuilder: (() -> any Navigator)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_router(safeDIOverrides: Router.SafeDIMockConfiguration) -> Router {
		            func __safeDI_panel() -> Panel {
		                func __safeDI_navigatorBuilder_Panel_Hub_Scope_navigator(_ scope: Panel.SafeDIMockScope_Navigator.Hub_Scope.navigator_Values) -> any Navigator {
		                    func __safeDI_navigator() -> LiveNavigator {
		                        func __safeDI_holder() -> Holder {
		                            func __safeDI_gauge() -> Gauge {
		                                let part = Part()
		                                return Gauge(part: part)
		                            }
		                            let gauge: Gauge = __safeDI_gauge()
		                            func __safeDI_meter() -> Meter {
		                                let part = Part()
		                                return Meter(part: part)
		                            }
		                            let meter: Meter = __safeDI_meter()
		                            return Holder(gauge: gauge, meter: meter)
		                        }
		                        let holder: Holder = __safeDI_holder()
		                        return LiveNavigator(holder: holder)
		                    }
		                    let navigator: any Navigator = __safeDI_navigator()
		                    return navigator
		                }
		                func __safeDI_navigatorBuilder_Panel() -> Panel.SafeDIMockScope_Navigator.__safeDI_Builder<any Navigator> {
		                    .init(hub: { _ in __safeDI_navigatorBuilder_Panel_Hub_Scope() })
		                }
		                func __safeDI_navigatorBuilder_Panel_Hub_Scope() -> Panel.SafeDIMockScope_Navigator.Hub_Scope.__safeDI_Builder<any Navigator> {
		                    .init(navigator: { scope in __safeDI_navigatorBuilder_Panel_Hub_Scope_navigator(scope) })
		                }
		                _ = Panel.__safeDI_Panel_mock_38126D1977C07E35.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Panel.__safeDI_mock(navigatorBuilder: navigatorBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_navigatorBuilder_Panel(), safeDIOverrides: safeDIOverrides.panel)
		            }
		            let panel: Panel = __safeDI_panel()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Router(panel: panel) }
		        }
		        let router: Router = __safeDI_router(safeDIOverrides: safeDIOverrides.router)
		        func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            let part = if let safeDIBuilder = safeDIOverrides.part { safeDIBuilder() } else { Part() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(part) } else { Gauge(part: part) }
		        }
		        func __safeDI_meter(safeDIOverrides: Meter.SafeDIMockConfiguration) -> Meter {
		            let part = if let safeDIBuilder = safeDIOverrides.part { safeDIBuilder() } else { Part() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(part) } else { Meter(part: part) }
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let meter: Meter = __safeDI_meter(safeDIOverrides: safeDIOverrides.meter)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, meter) } else { Holder(gauge: gauge, meter: meter) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(router: router, holder: holder)
		    }
		}
		#endif

		#if DEBUG
		extension Router {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Panel) -> Router)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIOverrides { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Router)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIOverrides,
		                safeDIBuilder: ((Panel) -> Router)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIOverrides
		            let safeDIBuilder: ((Panel) -> Router)?
		        }
		    }
		}

		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            part: (() -> Part)? = nil,
		            _ safeDIBuilder: ((Part) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                part: part,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var part: (() -> Part)? { __safeDI_storage.part }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Part) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                part: (() -> Part)?,
		                safeDIBuilder: ((Part) -> Gauge)?
		            ) {
		                self.part = part
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let part: (() -> Part)?
		            let safeDIBuilder: ((Part) -> Gauge)?
		        }
		    }
		}

		extension Meter {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            part: (() -> Part)? = nil,
		            _ safeDIBuilder: ((Part) -> Meter)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                part: part,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var part: (() -> Part)? { __safeDI_storage.part }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Part) -> Meter)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                part: (() -> Part)?,
		                safeDIBuilder: ((Part) -> Meter)?
		            ) {
		                self.part = part
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let part: (() -> Part)?
		            let safeDIBuilder: ((Part) -> Meter)?
		        }
		    }
		}

		extension Holder {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            meter: Meter.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Gauge, Meter) -> Holder)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                meter: meter,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var meter: Meter.SafeDIMockConfiguration { __safeDI_storage.meter }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Gauge, Meter) -> Holder)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                meter: Meter.SafeDIMockConfiguration,
		                safeDIBuilder: ((Gauge, Meter) -> Holder)?
		            ) {
		                self.gauge = gauge
		                self.meter = meter
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let meter: Meter.SafeDIMockConfiguration
		            let safeDIBuilder: ((Gauge, Meter) -> Holder)?
		        }
		    }
		}
		#endif

		""")
	}

	/// What `probes` of the mock of `Root` of `feed` and `app` build, laid out from node records, or `nil` where compile
	/// verification is off, and whether each mock of `Root` is laid out from node records.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func descriptionOfMockOfRoot(feed: String, app: String, probes: [DifferentialValueProbe]) async throws -> (String?, [Bool]) {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
		}
		filesToDelete += filesMade
		continuation.finish()
		var isLaidOutFromNodeRecords = [Bool]()
		for await report in stream where report.isMockRoot && report.root == "Root" {
			isLaidOutFromNodeRecords.append(report.isLaidOutFromNodeRecords)
		}
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(output: output, modules: modules),
			probes: probes,
			filesToDelete: &filesToDelete,
		)
		return (description, isLaidOutFromNodeRecords)
	}

	/// `App`'s generated mock file under `integration`, and the report of each mock root of `App`.
	/// The message of each error generating `Root`’s modules reports, after its location, where `generate` refuses them.
	private mutating func errorMessagesOfMockOfRoot(feed: String, app: String) async -> [String] {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			_ = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
			}
			return []
		} catch {
			return "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsChildTheRootsOverrides_whenChildsTreeHoldsPublicMockCallWhoseFillsACycleReentersReadRootsValue() async throws {
		// `Router`'s place holds `Panel`'s fill functions, which the root's body declares; its call reads `Router`'s
		// configuration of the root's overrides, as every other place of a child of the root does.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public protocol ApiService: AnyObject {}

			@Instantiable
			public final class Logger: Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable
			public final class Stage: Instantiable {
			    init(apiServiceBuilder: ErasedInstantiator<Int, any ApiService>) { self.apiServiceBuilder = apiServiceBuilder }
			    @Instantiated(fulfilledByType: "LiveApi") public let apiServiceBuilder: ErasedInstantiator<Int, any ApiService>
			}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    init(stage: Stage, hub: Hub) { self.stage = stage; self.hub = hub }
			    @Instantiated public let stage: Stage
			    @Instantiated public let hub: Hub
			}

			public protocol Navigator: AnyObject {}

			@Instantiable
			public final class Hub: Instantiable {
			    init(navigator: any Navigator) { self.navigator = navigator }
			    @Instantiated public let navigator: any Navigator
			}
			""",
			app: """
			@Instantiable
			final class LiveApi: ApiService, Instantiable {
			    init(id: Int, logger: Logger) { self.id = id; self.logger = logger }
			    @Forwarded let id: Int
			    @Received let logger: Logger
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Navigator).self])
			final class LiveNavigator: Navigator, Instantiable {
			    init(logger: Logger, panelBuilder: Instantiator<Panel>) { self.logger = logger; self.panelBuilder = panelBuilder }
			    @Instantiated let logger: Logger
			    @Instantiated let panelBuilder: Instantiator<Panel>
			}

			@Instantiable
			final class Router: Instantiable {
			    init(panel: Panel) { self.panel = panel }
			    @Instantiated let panel: Panel
			}

			@Instantiable(generateMock: true)
			final class Root: Instantiable {
			    init(logger: Logger, router: Router) { self.logger = logger; self.router = router }
			    @Instantiated let logger: Logger
			    @Instantiated let router: Router
			}
			""",
		)
		#expect(reports.map(\.refusal) == [nil])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            logger: (() -> Logger)? = nil,
		            router: Router.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                logger: logger,
		                router: router
		            )
		        }

		        var logger: (() -> Logger)? { __safeDI_storage.logger }
		        var router: Router.SafeDIMockConfiguration { __safeDI_storage.router }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                logger: (() -> Logger)?,
		                router: Router.SafeDIMockConfiguration
		            ) {
		                self.logger = logger
		                self.router = router
		            }

		            let logger: (() -> Logger)?
		            let router: Router.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        liveApi_ApiServiceBuilder: ErasedInstantiator<Int, any ApiService>.Builder? = nil,
		        navigatorBuilder: (() -> any Navigator)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let logger = if let safeDIBuilder = safeDIOverrides.logger { safeDIBuilder() } else { Logger() }
		        func __safeDI_router(safeDIOverrides: Router.SafeDIMockConfiguration) -> Router {
		            func __safeDI_panel() -> Panel {
		                func __safeDI_liveApi_ApiServiceBuilder_Panel_Stage_Scope_apiServiceBuilder(logger: Logger) -> ErasedInstantiator<Int, any ApiService>.Builder {
		                    func __safeDI_apiServiceBuilder(id: Int) -> LiveApi {
		                        LiveApi(id: id, logger: logger)
		                    }
		                    return { forwarded in __safeDI_apiServiceBuilder(id: forwarded) }
		                }
		                func __safeDI_navigatorBuilder_Panel_Hub_Scope_navigator(_ scope: Panel.SafeDIMockScope_Navigator.Hub_Scope.navigator_Values) -> any Navigator {
		                    func __safeDI_navigator() -> LiveNavigator {
		                        let logger = Logger()
		                        func __safeDI_panelBuilder() -> Panel {
		                            Panel.__safeDI_mock(liveApi_ApiServiceBuilder: liveApi_ApiServiceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_liveApi_ApiServiceBuilder_Panel(logger: logger), navigatorBuilder: navigatorBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_navigatorBuilder_Panel())
		                        }
		                        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                        return LiveNavigator(logger: logger, panelBuilder: panelBuilder)
		                    }
		                    let navigator: any Navigator = __safeDI_navigator()
		                    return navigator
		                }
		                func __safeDI_liveApi_ApiServiceBuilder_Panel(logger: Logger) -> Panel.SafeDIMockScope_LiveApi_ApiService.__safeDI_Builder<any ApiService> {
		                    .init(stage: { _ in __safeDI_liveApi_ApiServiceBuilder_Panel_Stage_Scope(logger: logger) })
		                }
		                func __safeDI_liveApi_ApiServiceBuilder_Panel_Stage_Scope(logger: Logger) -> Panel.SafeDIMockScope_LiveApi_ApiService.Stage_Scope.__safeDI_Builder<any ApiService> {
		                    .init(apiServiceBuilder: { _ in __safeDI_liveApi_ApiServiceBuilder_Panel_Stage_Scope_apiServiceBuilder(logger: logger) })
		                }
		                func __safeDI_navigatorBuilder_Panel() -> Panel.SafeDIMockScope_Navigator.__safeDI_Builder<any Navigator> {
		                    .init(hub: { _ in __safeDI_navigatorBuilder_Panel_Hub_Scope() })
		                }
		                func __safeDI_navigatorBuilder_Panel_Hub_Scope() -> Panel.SafeDIMockScope_Navigator.Hub_Scope.__safeDI_Builder<any Navigator> {
		                    .init(navigator: { scope in __safeDI_navigatorBuilder_Panel_Hub_Scope_navigator(scope) })
		                }
		                _ = Panel.__safeDI_Panel_mock_1667AF15705F64FE.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Panel.__safeDI_mock(liveApi_ApiServiceBuilder: liveApi_ApiServiceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_liveApi_ApiServiceBuilder_Panel(logger: logger), navigatorBuilder: navigatorBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_navigatorBuilder_Panel(), safeDIOverrides: safeDIOverrides.panel)
		            }
		            let panel: Panel = __safeDI_panel()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Router(panel: panel) }
		        }
		        let router: Router = __safeDI_router(safeDIOverrides: safeDIOverrides.router)
		        return Root(logger: logger, router: router)
		    }
		}
		#endif

		#if DEBUG
		extension Router {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((Panel) -> Router)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIOverrides { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Router)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIOverrides,
		                safeDIBuilder: ((Panel) -> Router)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIOverrides
		            let safeDIBuilder: ((Panel) -> Router)?
		        }
		    }
		}
		#endif

		""")
	}

	private mutating func mockOfRoot(feed: String, app: String, integration: MultiModuleIntegration = .moduleInfo) async throws -> (String?, [NodeRecordsReport]) {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, filesToDelete: &filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.isMockRoot && report.root == "Root" {
			reports.append(report)
		}
		// The SwiftPM plugin writes a file per mocked type, where every other integration writes one file per module.
		let generatedFiles = output.modules["App"]?.generatedFiles
		switch integration {
		case .moduleInfo:
			return (generatedFiles?.values.first, reports)
		case .swiftPackagePlugin:
			return (generatedFiles?["Root+SafeDIMock.swift"], reports)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsEachParentsOverrideOfCall_whenSendableFunctionsOfRootAndOfNestedParentBuildCallOfAnotherModulesPublicMock() async throws {
		// `Root`’s mock calls `Card`’s public mock in `cardBuilder`’s `@Sendable` function, and again in the one `Panel`’s
		// `cardBuilder` builds inside `panelBuilder`’s. The call inside `Panel` reads its override from a local `Panel`’s body
		// binds of `Panel`’s own overrides, never the root’s local of the same name, as 2.4.5’s copy reads
		// `safeDIOverrides.panelBuilder.cardBuilder`.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public protocol Source: AnyObject, Sendable {}

			@Instantiable(generateMock: .public)
			public final class Card: Instantiable, Sendable {
			    init(source: any Source) {
			        self.source = source
			    }

			    @Instantiated public let source: any Source
			}
			""",
			app: """
			@Instantiable(fulfillingAdditionalTypes: [(any Source).self])
			public final class DefaultSource: Source, Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable, Sendable {
			    public init(cardBuilder: SendableInstantiator<Card>, panelBuilder: SendableInstantiator<Panel>) {
			        self.cardBuilder = cardBuilder
			        self.panelBuilder = panelBuilder
			    }

			    @Instantiated let cardBuilder: SendableInstantiator<Card>
			    @Instantiated let panelBuilder: SendableInstantiator<Panel>
			}

			@Instantiable
			public final class Panel: Instantiable, Sendable {
			    public init(cardBuilder: SendableInstantiator<Card>) {
			        self.cardBuilder = cardBuilder
			    }

			    @Instantiated let cardBuilder: SendableInstantiator<Card>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cardBuilder: (@Sendable (@escaping () -> any Source) -> Card)? = nil,
		            panelBuilder: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cardBuilder: cardBuilder,
		                panelBuilder: panelBuilder
		            )
		        }

		        var cardBuilder: (@Sendable (@escaping () -> any Source) -> Card)? { __safeDI_storage.cardBuilder }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                cardBuilder: (@Sendable (@escaping () -> any Source) -> Card)?,
		                panelBuilder: Panel.SafeDIMockConfiguration
		            ) {
		                self.cardBuilder = cardBuilder
		                self.panelBuilder = panelBuilder
		            }

		            let cardBuilder: (@Sendable (@escaping () -> any Source) -> Card)?
		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_cardBuilder__safeDIBuilder = safeDIOverrides.cardBuilder
		        @Sendable nonisolated func __safeDI_cardBuilder() -> Card {
		            func __safeDI_sourceBuilder_Card_source() -> any Source {
		                let source: any Source = DefaultSource()
		                return source
		            }
		            func __safeDI_sourceBuilder_Card() -> Card.SafeDIMockScope_Source.__safeDI_Builder<any Source> {
		                .init(source: { _ in __safeDI_sourceBuilder_Card_source() })
		            }
		            _ = Card.__safeDI_Card_mock_4BB9C3C136C16C10.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = __safeDI_cardBuilder__safeDIBuilder { safeDIBuilder({ if let sourceSendableBuilder { sourceSendableBuilder() } else { __safeDI_sourceBuilder_Card_source() } }) } else { Card.__safeDI_mock(sourceBuilder: sourceSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_sourceBuilder_Card()) }
		        }
		        let cardBuilder = SendableInstantiator<Card>(__safeDI_cardBuilder)
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
		            let __safeDI_cardBuilder__safeDIBuilder = __safeDI_panelBuilder__overrides.cardBuilder
		            @Sendable nonisolated func __safeDI_cardBuilder() -> Card {
		                func __safeDI_sourceBuilder_Card_source() -> any Source {
		                    let source: any Source = DefaultSource()
		                    return source
		                }
		                func __safeDI_sourceBuilder_Card() -> Card.SafeDIMockScope_Source.__safeDI_Builder<any Source> {
		                    .init(source: { _ in __safeDI_sourceBuilder_Card_source() })
		                }
		                _ = Card.__safeDI_Card_mock_4BB9C3C136C16C10.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return if let safeDIBuilder = __safeDI_cardBuilder__safeDIBuilder { safeDIBuilder({ if let sourceSendableBuilder { sourceSendableBuilder() } else { __safeDI_sourceBuilder_Card_source() } }) } else { Card.__safeDI_mock(sourceBuilder: sourceSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_sourceBuilder_Card()) }
		            }
		            let cardBuilder = SendableInstantiator<Card>(__safeDI_cardBuilder)
		            return if let safeDIBuilder = __safeDI_panelBuilder__overrides.safeDIBuilder { safeDIBuilder(cardBuilder) } else { Panel(cardBuilder: cardBuilder) }
		        }
		        let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		        return Root(cardBuilder: cardBuilder, panelBuilder: panelBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            cardBuilder: (@Sendable (@escaping () -> any Source) -> Card)? = nil,
		            _ safeDIBuilder: (@Sendable (SendableInstantiator<Card>) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cardBuilder: cardBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var cardBuilder: (@Sendable (@escaping () -> any Source) -> Card)? { __safeDI_storage.cardBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableInstantiator<Card>) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                cardBuilder: (@Sendable (@escaping () -> any Source) -> Card)?,
		                safeDIBuilder: (@Sendable (SendableInstantiator<Card>) -> Panel)?
		            ) {
		                self.cardBuilder = cardBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let cardBuilder: (@Sendable (@escaping () -> any Source) -> Card)?
		            let safeDIBuilder: (@Sendable (SendableInstantiator<Card>) -> Panel)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsExtractionLocalOfCall_whenPublicMocksSendableFunctionsOfRootAndOfNestedParentBuildCallOfAnotherModulesPublicMock() async throws {
		// As above, in `Root`’s public mock: `Panel`’s body holds no overrides, only the locals of `panelBuilder`’s
		// extraction, so the call inside it binds its override local of the extraction’s local for its path.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public protocol Source: AnyObject, Sendable {}

			@Instantiable(generateMock: .public)
			public final class Card: Instantiable, Sendable {
			    init(source: any Source) {
			        self.source = source
			    }

			    @Instantiated public let source: any Source
			}
			""",
			app: """
			@Instantiable(fulfillingAdditionalTypes: [(any Source).self])
			public final class DefaultSource: Source, Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, Sendable {
			    public init(cardBuilder: SendableInstantiator<Card>, panelBuilder: SendableInstantiator<Panel>) {
			        self.cardBuilder = cardBuilder
			        self.panelBuilder = panelBuilder
			    }

			    @Instantiated let cardBuilder: SendableInstantiator<Card>
			    @Instantiated let panelBuilder: SendableInstantiator<Panel>
			}

			@Instantiable
			public final class Panel: Instantiable, Sendable {
			    public init(cardBuilder: SendableInstantiator<Card>) {
			        self.cardBuilder = cardBuilder
			    }

			    @Instantiated let cardBuilder: SendableInstantiator<Card>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            cardBuilder: (@Sendable (@escaping () -> any Source) -> Card)? = nil,
		            panelBuilder: __safeDI_App_Panel_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cardBuilder: cardBuilder,
		                panelBuilder: panelBuilder
		            )
		        }

		        public var cardBuilder: (@Sendable (@escaping () -> any Source) -> Card)? { __safeDI_storage.cardBuilder }
		        public var panelBuilder: __safeDI_App_Panel_MockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cardBuilder: (@Sendable (@escaping () -> any Source) -> Card)?,
		                panelBuilder: __safeDI_App_Panel_MockConfiguration
		            ) {
		                self.cardBuilder = cardBuilder
		                self.panelBuilder = panelBuilder
		            }

		            let cardBuilder: (@Sendable (@escaping () -> any Source) -> Card)?
		            let panelBuilder: __safeDI_App_Panel_MockConfiguration
		        }
		    }

		    public static func mock(
		        sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(sourceSendableBuilder: sourceSendableBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        sourceSendableBuilder __safeDI_sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_cardBuilder__safeDIBuilder = safeDIOverrides.cardBuilder
		        @Sendable nonisolated func __safeDI_cardBuilder() -> Card {
		            func __safeDI_sourceBuilder_Card_source() -> any Source {
		                let source: any Source = DefaultSource()
		                return source
		            }
		            func __safeDI_sourceBuilder_Card() -> Card.SafeDIMockScope_Source.__safeDI_Builder<any Source> {
		                .init(source: { _ in __safeDI_sourceBuilder_Card_source() })
		            }
		            _ = Card.__safeDI_Card_mock_4BB9C3C136C16C10.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = __safeDI_cardBuilder__safeDIBuilder { safeDIBuilder({ if let __safeDI_sourceSendableBuilder { __safeDI_sourceSendableBuilder() } else { __safeDI_sourceBuilder_Card_source() } }) } else { Card.__safeDI_mock(sourceBuilder: __safeDI_sourceSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_sourceBuilder_Card()) }
		        }
		        let cardBuilder = SendableInstantiator<Card>(__safeDI_cardBuilder)
		        let __safeDI_panelBuilder__panelBuilder_cardBuilder_safeDIBuilder = safeDIOverrides.panelBuilder.cardBuilder
		        let __safeDI_panelBuilder__safeDIBuilder = safeDIOverrides.panelBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
		            let __safeDI_cardBuilder__safeDIBuilder = __safeDI_panelBuilder__panelBuilder_cardBuilder_safeDIBuilder
		            @Sendable nonisolated func __safeDI_cardBuilder() -> Card {
		                func __safeDI_sourceBuilder_Card_source() -> any Source {
		                    let source: any Source = DefaultSource()
		                    return source
		                }
		                func __safeDI_sourceBuilder_Card() -> Card.SafeDIMockScope_Source.__safeDI_Builder<any Source> {
		                    .init(source: { _ in __safeDI_sourceBuilder_Card_source() })
		                }
		                _ = Card.__safeDI_Card_mock_4BB9C3C136C16C10.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return if let safeDIBuilder = __safeDI_cardBuilder__safeDIBuilder { safeDIBuilder({ if let __safeDI_sourceSendableBuilder { __safeDI_sourceSendableBuilder() } else { __safeDI_sourceBuilder_Card_source() } }) } else { Card.__safeDI_mock(sourceBuilder: __safeDI_sourceSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_sourceBuilder_Card()) }
		            }
		            let cardBuilder = SendableInstantiator<Card>(__safeDI_cardBuilder)
		            return Panel.__safeDI_init(cardBuilder: cardBuilder, safeDIBuilder: __safeDI_panelBuilder__safeDIBuilder)
		        }
		        let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		        return Root(cardBuilder: cardBuilder, panelBuilder: panelBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_E7ED9B92474E9FDF {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Panel` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Panel_MockConfiguration: Sendable {
		    public init(
		        cardBuilder: (@Sendable (@escaping () -> any Source) -> Card)? = nil,
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Card>) -> Panel)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            cardBuilder: cardBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var cardBuilder: (@Sendable (@escaping () -> any Source) -> Card)? { __safeDI_storage.cardBuilder }
		    /// Overrides how `Panel` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Card>) -> Panel)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            cardBuilder: (@Sendable (@escaping () -> any Source) -> Card)?,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Card>) -> Panel)?
		        ) {
		            self.cardBuilder = cardBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let cardBuilder: (@Sendable (@escaping () -> any Source) -> Card)?
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Card>) -> Panel)?
		    }
		}

		extension Panel {
		    static func __safeDI_init(cardBuilder: SendableInstantiator<Card>, safeDIBuilder: (@Sendable (SendableInstantiator<Card>) -> Panel)?) -> Panel {
		        if let safeDIBuilder { safeDIBuilder(cardBuilder) } else { Panel(cardBuilder: cardBuilder) }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsExtractionLocalOfCall_whenPublicMocksRootAndSendableFunctionOfChildBuildCallOfAnotherModulesPublicMock() async throws {
		// `Card` is called by `Root`’s body and by `Mid`’s, which `midBuilder`’s `@Sendable` function builds. `Mid`’s body
		// holds no overrides, only the locals of `midBuilder`’s extraction, so its call reads the override closure of the
		// extraction’s local for its path, as 2.4.5 does, never the root’s overrides.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public protocol Source: AnyObject, Sendable {}

			@Instantiable(generateMock: .public)
			public final class Card: Instantiable, Sendable {
			    init(source: any Source) {
			        self.source = source
			    }

			    @Instantiated public let source: any Source
			}
			""",
			app: """
			@Instantiable(fulfillingAdditionalTypes: [(any Source).self])
			public final class DefaultSource: Source, Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, Sendable {
			    public init(card: Card, midBuilder: SendableInstantiator<Mid>) {
			        self.card = card
			        self.midBuilder = midBuilder
			    }

			    @Instantiated let card: Card
			    @Instantiated let midBuilder: SendableInstantiator<Mid>
			}

			@Instantiable
			public final class Mid: Instantiable, Sendable {
			    public init(card: Card) {
			        self.card = card
			    }

			    @Instantiated let card: Card
			}
			""",
		)
		#expect(reports.map { "\($0.refusal ?? "-") \($0.isLaidOutFromNodeRecords)" } == ["- true"])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            card: ((@escaping () -> any Source) -> Card)? = nil,
		            midBuilder: __safeDI_App_Mid_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                card: card,
		                midBuilder: midBuilder
		            )
		        }

		        public var card: ((@escaping () -> any Source) -> Card)? { __safeDI_storage.card }
		        public var midBuilder: __safeDI_App_Mid_MockConfiguration { __safeDI_storage.midBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                card: ((@escaping () -> any Source) -> Card)?,
		                midBuilder: __safeDI_App_Mid_MockConfiguration
		            ) {
		                self.card = card
		                self.midBuilder = midBuilder
		            }

		            let card: ((@escaping () -> any Source) -> Card)?
		            let midBuilder: __safeDI_App_Mid_MockConfiguration
		        }
		    }

		    public static func mock(
		        sourceBuilder: (() -> any Source)? = nil,
		        sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(sourceBuilder: sourceBuilder, sourceSendableBuilder: sourceSendableBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        sourceBuilder __safeDI_sourceBuilder: (() -> any Source)? = nil,
		        sourceSendableBuilder __safeDI_sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_card() -> Card {
		            func __safeDI_sourceBuilder_Card_source() -> any Source {
		                let source: any Source = DefaultSource()
		                return source
		            }
		            func __safeDI_sourceBuilder_Card() -> Card.SafeDIMockScope_Source.__safeDI_Builder<any Source> {
		                .init(source: { _ in __safeDI_sourceBuilder_Card_source() })
		            }
		            _ = Card.__safeDI_Card_mock_4BB9C3C136C16C10.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = safeDIOverrides.card { safeDIBuilder({ if let __safeDI_sourceBuilder { __safeDI_sourceBuilder() } else { __safeDI_sourceBuilder_Card_source() } }) } else { Card.__safeDI_mock(sourceBuilder: __safeDI_sourceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_sourceBuilder_Card()) }
		        }
		        let card: Card = __safeDI_card()
		        let __safeDI_midBuilder__midBuilder_card_safeDIBuilder = safeDIOverrides.midBuilder.card
		        let __safeDI_midBuilder__safeDIBuilder = safeDIOverrides.midBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_midBuilder() -> Mid {
		            func __safeDI_card() -> Card {
		                func __safeDI_sourceBuilder_Card_source() -> any Source {
		                    let source: any Source = DefaultSource()
		                    return source
		                }
		                func __safeDI_sourceBuilder_Card() -> Card.SafeDIMockScope_Source.__safeDI_Builder<any Source> {
		                    .init(source: { _ in __safeDI_sourceBuilder_Card_source() })
		                }
		                _ = Card.__safeDI_Card_mock_4BB9C3C136C16C10.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return if let safeDIBuilder = __safeDI_midBuilder__midBuilder_card_safeDIBuilder { safeDIBuilder({ if let __safeDI_sourceSendableBuilder { __safeDI_sourceSendableBuilder() } else { __safeDI_sourceBuilder_Card_source() } }) } else { Card.__safeDI_mock(sourceBuilder: __safeDI_sourceSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_sourceBuilder_Card()) }
		            }
		            let card: Card = __safeDI_card()
		            return Mid.__safeDI_init(card: card, safeDIBuilder: __safeDI_midBuilder__safeDIBuilder)
		        }
		        let midBuilder = SendableInstantiator<Mid>(__safeDI_midBuilder)
		        return Root(card: card, midBuilder: midBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_9B2200D69C597BEE {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Mid` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Mid_MockConfiguration: Sendable {
		    public init(
		        card: (@Sendable (@escaping () -> any Source) -> Card)? = nil,
		        _ safeDIBuilder: (@Sendable (Card) -> Mid)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            card: card,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var card: (@Sendable (@escaping () -> any Source) -> Card)? { __safeDI_storage.card }
		    /// Overrides how `Mid` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Card) -> Mid)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            card: (@Sendable (@escaping () -> any Source) -> Card)?,
		            safeDIBuilder: (@Sendable (Card) -> Mid)?
		        ) {
		            self.card = card
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let card: (@Sendable (@escaping () -> any Source) -> Card)?
		        let safeDIBuilder: (@Sendable (Card) -> Mid)?
		    }
		}

		extension Mid {
		    static func __safeDI_init(card: Card, safeDIBuilder: (@Sendable (Card) -> Mid)?) -> Mid {
		        if let safeDIBuilder { safeDIBuilder(card) } else { Mid(card: card) }
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsExtractionLocalOfCall_whenFirstParentBuildingCallOfAnotherModulesPublicMockIsBuiltInSendableFunction() async throws {
		// `Card` is called by `Kid`’s body, which `kidBuilder`’s `@Sendable` function builds, and by `Other`’s. `Kid` is the
		// call’s first parent, whose place the record is resolved for: `Kid`’s body holds no overrides, only the locals of
		// `kidBuilder`’s extraction, so its call reads the extraction’s local for its path, as 2.4.5 does.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public protocol Source: AnyObject, Sendable {}

			@Instantiable(generateMock: .public)
			public final class Card: Instantiable, Sendable {
			    init(source: any Source) {
			        self.source = source
			    }

			    @Instantiated public let source: any Source
			}
			""",
			app: """
			@Instantiable(fulfillingAdditionalTypes: [(any Source).self])
			public final class DefaultSource: Source, Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(kidBuilder: SendableInstantiator<Kid>, otherBuilder: Instantiator<Other>) {
			        self.kidBuilder = kidBuilder
			        self.otherBuilder = otherBuilder
			    }

			    @Instantiated let kidBuilder: SendableInstantiator<Kid>
			    @Instantiated let otherBuilder: Instantiator<Other>
			}

			@Instantiable
			public final class Kid: Instantiable, Sendable {
			    public init(card: Card) {
			        self.card = card
			    }

			    @Instantiated let card: Card
			}

			@Instantiable
			public final class Other: Instantiable, Sendable {
			    public init(card: Card) {
			        self.card = card
			    }

			    @Instantiated let card: Card
			}
			""",
		)
		#expect(reports.map { "\($0.refusal ?? "-") \($0.isLaidOutFromNodeRecords)" } == ["- true"])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            kidBuilder: __safeDI_App_Kid_MockConfiguration = .init(),
		            otherBuilder: __safeDI_App_Other_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                kidBuilder: kidBuilder,
		                otherBuilder: otherBuilder
		            )
		        }

		        public var kidBuilder: __safeDI_App_Kid_MockConfiguration { __safeDI_storage.kidBuilder }
		        public var otherBuilder: __safeDI_App_Other_MockConfiguration { __safeDI_storage.otherBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                kidBuilder: __safeDI_App_Kid_MockConfiguration,
		                otherBuilder: __safeDI_App_Other_MockConfiguration
		            ) {
		                self.kidBuilder = kidBuilder
		                self.otherBuilder = otherBuilder
		            }

		            let kidBuilder: __safeDI_App_Kid_MockConfiguration
		            let otherBuilder: __safeDI_App_Other_MockConfiguration
		        }
		    }

		    public static func mock(
		        sourceBuilder: (() -> any Source)? = nil,
		        sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(sourceBuilder: sourceBuilder, sourceSendableBuilder: sourceSendableBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        sourceBuilder __safeDI_sourceBuilder: (() -> any Source)? = nil,
		        sourceSendableBuilder __safeDI_sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_kidBuilder__kidBuilder_card_safeDIBuilder = safeDIOverrides.kidBuilder.card
		        let __safeDI_kidBuilder__safeDIBuilder = safeDIOverrides.kidBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_kidBuilder() -> Kid {
		            func __safeDI_card() -> Card {
		                func __safeDI_sourceBuilder_Card_source() -> any Source {
		                    let source: any Source = DefaultSource()
		                    return source
		                }
		                func __safeDI_sourceBuilder_Card() -> Card.SafeDIMockScope_Source.__safeDI_Builder<any Source> {
		                    .init(source: { _ in __safeDI_sourceBuilder_Card_source() })
		                }
		                _ = Card.__safeDI_Card_mock_4BB9C3C136C16C10.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return if let safeDIBuilder = __safeDI_kidBuilder__kidBuilder_card_safeDIBuilder { safeDIBuilder({ if let __safeDI_sourceSendableBuilder { __safeDI_sourceSendableBuilder() } else { __safeDI_sourceBuilder_Card_source() } }) } else { Card.__safeDI_mock(sourceBuilder: __safeDI_sourceSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_sourceBuilder_Card()) }
		            }
		            let card: Card = __safeDI_card()
		            return Kid.__safeDI_init(card: card, safeDIBuilder: __safeDI_kidBuilder__safeDIBuilder)
		        }
		        let kidBuilder = SendableInstantiator<Kid>(__safeDI_kidBuilder)
		        func __safeDI_otherBuilder(safeDIOverrides: __safeDI_App_Other_MockConfiguration) -> Other {
		            func __safeDI_card() -> Card {
		                func __safeDI_sourceBuilder_Card_source() -> any Source {
		                    let source: any Source = DefaultSource()
		                    return source
		                }
		                func __safeDI_sourceBuilder_Card() -> Card.SafeDIMockScope_Source.__safeDI_Builder<any Source> {
		                    .init(source: { _ in __safeDI_sourceBuilder_Card_source() })
		                }
		                _ = Card.__safeDI_Card_mock_4BB9C3C136C16C10.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return if let safeDIBuilder = safeDIOverrides.card { safeDIBuilder({ if let __safeDI_sourceBuilder { __safeDI_sourceBuilder() } else { __safeDI_sourceBuilder_Card_source() } }) } else { Card.__safeDI_mock(sourceBuilder: __safeDI_sourceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_sourceBuilder_Card()) }
		            }
		            let card: Card = __safeDI_card()
		            return Other.__safeDI_init(card: card, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let otherBuilder = Instantiator<Other> {
		            __safeDI_otherBuilder(safeDIOverrides: safeDIOverrides.otherBuilder)
		        }
		        return Root(kidBuilder: kidBuilder, otherBuilder: otherBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_9B2200D69C597BEE {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Kid` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Kid_MockConfiguration: Sendable {
		    public init(
		        card: (@Sendable (@escaping () -> any Source) -> Card)? = nil,
		        _ safeDIBuilder: (@Sendable (Card) -> Kid)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            card: card,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var card: (@Sendable (@escaping () -> any Source) -> Card)? { __safeDI_storage.card }
		    /// Overrides how `Kid` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Card) -> Kid)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            card: (@Sendable (@escaping () -> any Source) -> Card)?,
		            safeDIBuilder: (@Sendable (Card) -> Kid)?
		        ) {
		            self.card = card
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let card: (@Sendable (@escaping () -> any Source) -> Card)?
		        let safeDIBuilder: (@Sendable (Card) -> Kid)?
		    }
		}

		extension Kid {
		    static func __safeDI_init(card: Card, safeDIBuilder: (@Sendable (Card) -> Kid)?) -> Kid {
		        if let safeDIBuilder { safeDIBuilder(card) } else { Kid(card: card) }
		    }
		}

		/// Configuration for how `Other` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Other_MockConfiguration {
		    public init(
		        card: ((@escaping () -> any Source) -> Card)? = nil,
		        _ safeDIBuilder: ((Card) -> Other)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            card: card,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var card: ((@escaping () -> any Source) -> Card)? { __safeDI_storage.card }
		    /// Overrides how `Other` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Card) -> Other)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            card: ((@escaping () -> any Source) -> Card)?,
		            safeDIBuilder: ((Card) -> Other)?
		        ) {
		            self.card = card
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let card: ((@escaping () -> any Source) -> Card)?
		        let safeDIBuilder: ((Card) -> Other)?
		    }
		}

		extension Other {
		    static func __safeDI_init(card: Card, safeDIBuilder: ((Card) -> Other)?) -> Other {
		        if let safeDIBuilder { safeDIBuilder(card) } else { Other(card: card) }
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_triesNoValueMockTakesFirst_whenSendableFunctionOfChildBuildsCallOfAnotherModulesPublicMockRootPromotes() async throws {
		// `Root` receives `card`, which its public mock promotes, and `Kid`, which `kidBuilder`’s `@Sendable` function builds,
		// calls `Card` too. Only the root’s place tries the value `mock()` takes first: `Kid` builds its own `Card`, reading
		// the extraction’s local for its override, as 2.4.5 does.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public protocol Source: AnyObject, Sendable {}

			@Instantiable(generateMock: .public)
			public final class Card: Instantiable, Sendable {
			    init(source: any Source) {
			        self.source = source
			    }

			    @Instantiated public let source: any Source
			}
			""",
			app: """
			@Instantiable(fulfillingAdditionalTypes: [(any Source).self])
			public final class DefaultSource: Source, Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, Sendable {
			    public init(card: Card, kidBuilder: SendableInstantiator<Kid>) {
			        self.card = card
			        self.kidBuilder = kidBuilder
			    }

			    @Received let card: Card
			    @Instantiated let kidBuilder: SendableInstantiator<Kid>
			}

			@Instantiable
			public final class Kid: Instantiable, Sendable {
			    public init(card: Card) {
			        self.card = card
			    }

			    @Instantiated let card: Card
			}
			""",
		)
		#expect(reports.map { "\($0.refusal ?? "-") \($0.isLaidOutFromNodeRecords)" } == ["- true"])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            kidBuilder: __safeDI_App_Kid_MockConfiguration = .init(),
		            card: ((@escaping () -> any Source) -> Card)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                kidBuilder: kidBuilder,
		                card: card
		            )
		        }

		        public var kidBuilder: __safeDI_App_Kid_MockConfiguration { __safeDI_storage.kidBuilder }
		        public var card: ((@escaping () -> any Source) -> Card)? { __safeDI_storage.card }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                kidBuilder: __safeDI_App_Kid_MockConfiguration,
		                card: ((@escaping () -> any Source) -> Card)?
		            ) {
		                self.kidBuilder = kidBuilder
		                self.card = card
		            }

		            let kidBuilder: __safeDI_App_Kid_MockConfiguration
		            let card: ((@escaping () -> any Source) -> Card)?
		        }
		    }

		    public static func mock(
		        sourceBuilder: (() -> any Source)? = nil,
		        sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        card: Card? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(sourceBuilder: sourceBuilder, sourceSendableBuilder: sourceSendableBuilder, card: card, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        sourceBuilder __safeDI_sourceBuilder: (() -> any Source)? = nil,
		        sourceSendableBuilder __safeDI_sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        card: Card? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_kidBuilder__kidBuilder_card_safeDIBuilder = safeDIOverrides.kidBuilder.card
		        let __safeDI_kidBuilder__safeDIBuilder = safeDIOverrides.kidBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_kidBuilder() -> Kid {
		            func __safeDI_card() -> Card {
		                func __safeDI_sourceBuilder_Card_source() -> any Source {
		                    let source: any Source = DefaultSource()
		                    return source
		                }
		                func __safeDI_sourceBuilder_Card() -> Card.SafeDIMockScope_Source.__safeDI_Builder<any Source> {
		                    .init(source: { _ in __safeDI_sourceBuilder_Card_source() })
		                }
		                _ = Card.__safeDI_Card_mock_4BB9C3C136C16C10.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return if let safeDIBuilder = __safeDI_kidBuilder__kidBuilder_card_safeDIBuilder { safeDIBuilder({ if let __safeDI_sourceSendableBuilder { __safeDI_sourceSendableBuilder() } else { __safeDI_sourceBuilder_Card_source() } }) } else { Card.__safeDI_mock(sourceBuilder: __safeDI_sourceSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_sourceBuilder_Card()) }
		            }
		            let card: Card = __safeDI_card()
		            return Kid.__safeDI_init(card: card, safeDIBuilder: __safeDI_kidBuilder__safeDIBuilder)
		        }
		        let kidBuilder = SendableInstantiator<Kid>(__safeDI_kidBuilder)
		        func __safeDI_card() -> Card {
		            func __safeDI_sourceBuilder_Card_source() -> any Source {
		                let source: any Source = DefaultSource()
		                return source
		            }
		            func __safeDI_sourceBuilder_Card() -> Card.SafeDIMockScope_Source.__safeDI_Builder<any Source> {
		                .init(source: { _ in __safeDI_sourceBuilder_Card_source() })
		            }
		            _ = Card.__safeDI_Card_mock_4BB9C3C136C16C10.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let card { card } else if let safeDIBuilder = safeDIOverrides.card { safeDIBuilder({ if let __safeDI_sourceBuilder { __safeDI_sourceBuilder() } else { __safeDI_sourceBuilder_Card_source() } }) } else { Card.__safeDI_mock(sourceBuilder: __safeDI_sourceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_sourceBuilder_Card()) }
		        }
		        let card: Card = __safeDI_card()
		        return Root(card: card, kidBuilder: kidBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_C6637B7DAEFCA949 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Kid` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Kid_MockConfiguration: Sendable {
		    public init(
		        card: (@Sendable (@escaping () -> any Source) -> Card)? = nil,
		        _ safeDIBuilder: (@Sendable (Card) -> Kid)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            card: card,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var card: (@Sendable (@escaping () -> any Source) -> Card)? { __safeDI_storage.card }
		    /// Overrides how `Kid` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Card) -> Kid)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            card: (@Sendable (@escaping () -> any Source) -> Card)?,
		            safeDIBuilder: (@Sendable (Card) -> Kid)?
		        ) {
		            self.card = card
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let card: (@Sendable (@escaping () -> any Source) -> Card)?
		        let safeDIBuilder: (@Sendable (Card) -> Kid)?
		    }
		}

		extension Kid {
		    static func __safeDI_init(card: Card, safeDIBuilder: (@Sendable (Card) -> Kid)?) -> Kid {
		        if let safeDIBuilder { safeDIBuilder(card) } else { Kid(card: card) }
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesEachPathsMemberCallOfCall_whenRootAndSendableFunctionOfNestedParentBuildCallWhoseFillBuildsRootsPlace() async throws {
		// `Root`’s public mock builds `Card`, a call of another module’s public mock whose fill builds a place of `Root`’s
		// (`meter`), in `cardBuilder`’s `@Sendable` function and in that of `Mid`, which `midBuilder`’s builds. Each
		// path’s function makes the member call of its own route’s builder struct, as 2.4.5 writes it on each path.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public protocol Source: AnyObject, Sendable {}

			@Instantiable(generateMock: .public)
			public final class Card: Instantiable, Sendable {
			    init(source: any Source) {
			        self.source = source
			    }

			    @Instantiated public let source: any Source
			}
			""",
			app: """
			public protocol Meter: AnyObject, Sendable {}

			@Instantiable(fulfillingAdditionalTypes: [(any Source).self])
			public final class DefaultSource: Source, Instantiable, Sendable {
			    public init(meter: any Meter) {
			        self.meter = meter
			    }

			    @Instantiated let meter: any Meter
			}

			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, Sendable {
			    public init(cardBuilder: SendableInstantiator<Card>, midBuilder: SendableInstantiator<Mid>) {
			        self.cardBuilder = cardBuilder
			        self.midBuilder = midBuilder
			    }

			    @Instantiated let cardBuilder: SendableInstantiator<Card>
			    @Instantiated let midBuilder: SendableInstantiator<Mid>
			}

			@Instantiable
			public final class Mid: Instantiable, Sendable {
			    public init(cardBuilder: SendableInstantiator<Card>) {
			        self.cardBuilder = cardBuilder
			    }

			    @Instantiated let cardBuilder: SendableInstantiator<Card>
			}
			""",
		)
		#expect(reports.map(\.refusal) == [nil])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    nonisolated public enum SafeDIMockScope_Meter {
		        nonisolated public enum DefaultSource_Scope {
		            nonisolated public struct meter_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let meter: (meter_Values) -> __safeDI_Built

		                public init(meter: @escaping (meter_Values) -> __safeDI_Built) {
		                    self.meter = meter
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(meter: { _ in __safeDI_builder() })
		                }
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableMockScope_Meter {
		        nonisolated public struct cardBuilder_sourceBuilder_Values: Sendable {}

		        nonisolated public struct midBuilder_Sendable_Values: Sendable {}

		        nonisolated public enum Mid_Scope {
		            nonisolated public struct cardBuilder_sourceBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let cardBuilder_sourceBuilder: @Sendable (cardBuilder_sourceBuilder_Values) -> Card.SafeDIMockScope_Source.__safeDI_Builder<SafeDIMockScope_Meter.DefaultSource_Scope.__safeDI_Builder<__safeDI_Built>>

		                public init(cardBuilder_sourceBuilder: @escaping @Sendable (cardBuilder_sourceBuilder_Values) -> Card.SafeDIMockScope_Source.__safeDI_Builder<SafeDIMockScope_Meter.DefaultSource_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                    self.cardBuilder_sourceBuilder = cardBuilder_sourceBuilder
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(cardBuilder_sourceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let cardBuilder_sourceBuilder: @Sendable (cardBuilder_sourceBuilder_Values) -> Card.SafeDIMockScope_Source.__safeDI_Builder<SafeDIMockScope_Meter.DefaultSource_Scope.__safeDI_Builder<__safeDI_Built>>
		            public let midBuilder_Sendable: @Sendable (midBuilder_Sendable_Values) -> SafeDISendableMockScope_Meter.Mid_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(cardBuilder_sourceBuilder: @escaping @Sendable (cardBuilder_sourceBuilder_Values) -> Card.SafeDIMockScope_Source.__safeDI_Builder<SafeDIMockScope_Meter.DefaultSource_Scope.__safeDI_Builder<__safeDI_Built>>, midBuilder_Sendable: @escaping @Sendable (midBuilder_Sendable_Values) -> SafeDISendableMockScope_Meter.Mid_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.cardBuilder_sourceBuilder = cardBuilder_sourceBuilder
		                self.midBuilder_Sendable = midBuilder_Sendable
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                self.init(cardBuilder_sourceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) }, midBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            midBuilder: __safeDI_App_Mid_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                midBuilder: midBuilder
		            )
		        }

		        public var midBuilder: __safeDI_App_Mid_MockConfiguration { __safeDI_storage.midBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                midBuilder: __safeDI_App_Mid_MockConfiguration
		            ) {
		                self.midBuilder = midBuilder
		            }

		            let midBuilder: __safeDI_App_Mid_MockConfiguration
		        }
		    }

		    public static func mock(
		        meterSendableBuilder: @escaping @Sendable () -> any Meter,
		        sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(meterSendableBuilder: .init(__safeDI_noScope: meterSendableBuilder), sourceSendableBuilder: sourceSendableBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        meterSendableBuilder __safeDI_meterSendableBuilder: Root.SafeDISendableMockScope_Meter.__safeDI_Builder<any Meter>,
		        sourceSendableBuilder __safeDI_sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_meterSendableBuilder_cardBuilder_sourceBuilder_level = __safeDI_meterSendableBuilder
		        @Sendable nonisolated func __safeDI_cardBuilder() -> Card {
		            let __safeDI_meterSendableBuilder_cardBuilder_sourceBuilder = __safeDI_meterSendableBuilder_cardBuilder_sourceBuilder_level.cardBuilder_sourceBuilder(.init())
		            func __safeDI_sourceBuilder_Card_source(_ scope: Card.SafeDIMockScope_Source.source_Values, __safeDI_cardBuilder_sourceBuilder: SafeDIMockScope_Meter.DefaultSource_Scope.__safeDI_Builder<any Meter>) -> any Source {
		                func __safeDI_source() -> DefaultSource {
		                    let meter: any Meter = __safeDI_cardBuilder_sourceBuilder.meter(SafeDIMockScope_Meter.DefaultSource_Scope.meter_Values())
		                    return DefaultSource(meter: meter)
		                }
		                let source: any Source = __safeDI_source()
		                return source
		            }
		            func __safeDI_sourceBuilder_Card(up: Card.SafeDIMockScope_Source.__safeDI_Builder<SafeDIMockScope_Meter.DefaultSource_Scope.__safeDI_Builder<any Meter>>) -> Card.SafeDIMockScope_Source.__safeDI_Builder<any Source> {
		                .init(source: { scope in __safeDI_sourceBuilder_Card_source(scope, __safeDI_cardBuilder_sourceBuilder: up.source(scope)) })
		            }
		            _ = Card.__safeDI_Card_mock_4BB9C3C136C16C10.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Card.__safeDI_mock(sourceBuilder: __safeDI_sourceSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_sourceBuilder_Card(up: __safeDI_meterSendableBuilder_cardBuilder_sourceBuilder))
		        }
		        let cardBuilder = SendableInstantiator<Card>(__safeDI_cardBuilder)
		        let __safeDI_midBuilder__safeDIBuilder = safeDIOverrides.midBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_midBuilder() -> Mid {
		            let __safeDI_meterSendableBuilder_midBuilder_Sendable = __safeDI_meterSendableBuilder.midBuilder_Sendable(SafeDISendableMockScope_Meter.midBuilder_Sendable_Values())
		            let __safeDI_meterSendableBuilder_cardBuilder_sourceBuilder_level = __safeDI_meterSendableBuilder_midBuilder_Sendable
		            @Sendable nonisolated func __safeDI_cardBuilder() -> Card {
		                let __safeDI_meterSendableBuilder_cardBuilder_sourceBuilder = __safeDI_meterSendableBuilder_cardBuilder_sourceBuilder_level.cardBuilder_sourceBuilder(.init())
		                func __safeDI_sourceBuilder_Card_source(_ scope: Card.SafeDIMockScope_Source.source_Values, __safeDI_cardBuilder_sourceBuilder: SafeDIMockScope_Meter.DefaultSource_Scope.__safeDI_Builder<any Meter>) -> any Source {
		                    func __safeDI_source() -> DefaultSource {
		                        let meter: any Meter = __safeDI_cardBuilder_sourceBuilder.meter(SafeDIMockScope_Meter.DefaultSource_Scope.meter_Values())
		                        return DefaultSource(meter: meter)
		                    }
		                    let source: any Source = __safeDI_source()
		                    return source
		                }
		                func __safeDI_sourceBuilder_Card(up: Card.SafeDIMockScope_Source.__safeDI_Builder<SafeDIMockScope_Meter.DefaultSource_Scope.__safeDI_Builder<any Meter>>) -> Card.SafeDIMockScope_Source.__safeDI_Builder<any Source> {
		                    .init(source: { scope in __safeDI_sourceBuilder_Card_source(scope, __safeDI_cardBuilder_sourceBuilder: up.source(scope)) })
		                }
		                _ = Card.__safeDI_Card_mock_4BB9C3C136C16C10.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Card.__safeDI_mock(sourceBuilder: __safeDI_sourceSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_sourceBuilder_Card(up: __safeDI_meterSendableBuilder_cardBuilder_sourceBuilder))
		            }
		            let cardBuilder = SendableInstantiator<Card>(__safeDI_cardBuilder)
		            return Mid.__safeDI_init(cardBuilder: cardBuilder, safeDIBuilder: __safeDI_midBuilder__safeDIBuilder)
		        }
		        let midBuilder = SendableInstantiator<Mid>(__safeDI_midBuilder)
		        return Root(cardBuilder: cardBuilder, midBuilder: midBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_2D01CFFC0279222A {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Mid` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Mid_MockConfiguration: Sendable {
		    public init(
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Card>) -> Mid)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    /// Overrides how `Mid` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Card>) -> Mid)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            safeDIBuilder: (@Sendable (SendableInstantiator<Card>) -> Mid)?
		        ) {
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let safeDIBuilder: (@Sendable (SendableInstantiator<Card>) -> Mid)?
		    }
		}

		extension Mid {
		    static func __safeDI_init(cardBuilder: SendableInstantiator<Card>, safeDIBuilder: (@Sendable (SendableInstantiator<Card>) -> Mid)?) -> Mid {
		        if let safeDIBuilder { safeDIBuilder(cardBuilder) } else { Mid(cardBuilder: cardBuilder) }
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEachPathsStructToFillOfCall_whenRootAndSendableFunctionOfNestedParentBuildCallWhoseFillBuildsRootsPlace() async throws {
		// As above, with `card` built in place beside `Root` and in `Mid`: each path’s call hands its fill the struct
		// its own route binds, `@Sendable` inside `midBuilder`’s function, as 2.4.5 hands it.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public protocol Source: AnyObject, Sendable {}

			@Instantiable(generateMock: .public)
			public final class Card: Instantiable, Sendable {
			    init(source: any Source) {
			        self.source = source
			    }

			    @Instantiated public let source: any Source
			}
			""",
			app: """
			public protocol Meter: AnyObject, Sendable {}

			@Instantiable(fulfillingAdditionalTypes: [(any Source).self])
			public final class DefaultSource: Source, Instantiable, Sendable {
			    public init(meter: any Meter) {
			        self.meter = meter
			    }

			    @Instantiated let meter: any Meter
			}

			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, Sendable {
			    public init(card: Card, midBuilder: SendableInstantiator<Mid>) {
			        self.card = card
			        self.midBuilder = midBuilder
			    }

			    @Instantiated let card: Card
			    @Instantiated let midBuilder: SendableInstantiator<Mid>
			}

			@Instantiable
			public final class Mid: Instantiable, Sendable {
			    public init(card: Card) {
			        self.card = card
			    }

			    @Instantiated let card: Card
			}
			""",
		)
		#expect(reports.map(\.refusal) == [nil])
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    nonisolated public enum SafeDIMockScope_Meter {
		        nonisolated public struct card_sourceBuilder_Values {}

		        nonisolated public enum DefaultSource_Scope {
		            nonisolated public struct meter_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let meter: (meter_Values) -> __safeDI_Built

		                public init(meter: @escaping (meter_Values) -> __safeDI_Built) {
		                    self.meter = meter
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(meter: { _ in __safeDI_builder() })
		                }
		            }
		        }

		        nonisolated public enum Mid_Scope {
		            nonisolated public struct card_sourceBuilder_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let card_sourceBuilder: (card_sourceBuilder_Values) -> Card.SafeDIMockScope_Source.__safeDI_Builder<SafeDIMockScope_Meter.DefaultSource_Scope.__safeDI_Builder<__safeDI_Built>>

		                public init(card_sourceBuilder: @escaping (card_sourceBuilder_Values) -> Card.SafeDIMockScope_Source.__safeDI_Builder<SafeDIMockScope_Meter.DefaultSource_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                    self.card_sourceBuilder = card_sourceBuilder
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(card_sourceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let card_sourceBuilder: (card_sourceBuilder_Values) -> Card.SafeDIMockScope_Source.__safeDI_Builder<SafeDIMockScope_Meter.DefaultSource_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(card_sourceBuilder: @escaping (card_sourceBuilder_Values) -> Card.SafeDIMockScope_Source.__safeDI_Builder<SafeDIMockScope_Meter.DefaultSource_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.card_sourceBuilder = card_sourceBuilder
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                self.init(card_sourceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableMockScope_Meter {
		        nonisolated public struct midBuilder_Values: Sendable {}

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let midBuilder: @Sendable (midBuilder_Values) -> SafeDIMockScope_Meter.Mid_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(midBuilder: @escaping @Sendable (midBuilder_Values) -> SafeDIMockScope_Meter.Mid_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.midBuilder = midBuilder
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                self.init(midBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            midBuilder: __safeDI_App_Mid_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                midBuilder: midBuilder
		            )
		        }

		        public var midBuilder: __safeDI_App_Mid_MockConfiguration { __safeDI_storage.midBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                midBuilder: __safeDI_App_Mid_MockConfiguration
		            ) {
		                self.midBuilder = midBuilder
		            }

		            let midBuilder: __safeDI_App_Mid_MockConfiguration
		        }
		    }

		    public static func mock(
		        meterBuilder: @escaping () -> any Meter,
		        meterSendableBuilder: @escaping @Sendable () -> any Meter,
		        sourceBuilder: (() -> any Source)? = nil,
		        sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(meterBuilder: .init(__safeDI_noScope: meterBuilder), meterSendableBuilder: .init(__safeDI_noScope: meterSendableBuilder), sourceBuilder: sourceBuilder, sourceSendableBuilder: sourceSendableBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        meterBuilder __safeDI_meterBuilder: Root.SafeDIMockScope_Meter.__safeDI_Builder<any Meter>,
		        meterSendableBuilder __safeDI_meterSendableBuilder: Root.SafeDISendableMockScope_Meter.__safeDI_Builder<any Meter>,
		        sourceBuilder __safeDI_sourceBuilder: (() -> any Source)? = nil,
		        sourceSendableBuilder __safeDI_sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_meterBuilder_card_sourceBuilder = __safeDI_meterBuilder.card_sourceBuilder(SafeDIMockScope_Meter.card_sourceBuilder_Values())
		        func __safeDI_card() -> Card {
		            func __safeDI_sourceBuilder_Card_source(_ scope: Card.SafeDIMockScope_Source.source_Values, __safeDI_card_sourceBuilder: SafeDIMockScope_Meter.DefaultSource_Scope.__safeDI_Builder<any Meter>) -> any Source {
		                func __safeDI_source() -> DefaultSource {
		                    let meter: any Meter = __safeDI_card_sourceBuilder.meter(SafeDIMockScope_Meter.DefaultSource_Scope.meter_Values())
		                    return DefaultSource(meter: meter)
		                }
		                let source: any Source = __safeDI_source()
		                return source
		            }
		            func __safeDI_sourceBuilder_Card(up: Card.SafeDIMockScope_Source.__safeDI_Builder<SafeDIMockScope_Meter.DefaultSource_Scope.__safeDI_Builder<any Meter>>) -> Card.SafeDIMockScope_Source.__safeDI_Builder<any Source> {
		                .init(source: { scope in __safeDI_sourceBuilder_Card_source(scope, __safeDI_card_sourceBuilder: up.source(scope)) })
		            }
		            _ = Card.__safeDI_Card_mock_4BB9C3C136C16C10.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Card.__safeDI_mock(sourceBuilder: __safeDI_sourceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_sourceBuilder_Card(up: __safeDI_meterBuilder_card_sourceBuilder))
		        }
		        let card: Card = __safeDI_card()
		        let __safeDI_midBuilder__safeDIBuilder = safeDIOverrides.midBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_midBuilder() -> Mid {
		            let __safeDI_meterSendableBuilder_midBuilder = __safeDI_meterSendableBuilder.midBuilder(SafeDISendableMockScope_Meter.midBuilder_Values())
		            let __safeDI_meterSendableBuilder_card_sourceBuilder = __safeDI_meterSendableBuilder_midBuilder.card_sourceBuilder(SafeDIMockScope_Meter.Mid_Scope.card_sourceBuilder_Values())
		            func __safeDI_card() -> Card {
		                func __safeDI_sourceBuilder_Card_source(_ scope: Card.SafeDIMockScope_Source.source_Values, __safeDI_card_sourceBuilder: SafeDIMockScope_Meter.DefaultSource_Scope.__safeDI_Builder<any Meter>) -> any Source {
		                    func __safeDI_source() -> DefaultSource {
		                        let meter: any Meter = __safeDI_card_sourceBuilder.meter(SafeDIMockScope_Meter.DefaultSource_Scope.meter_Values())
		                        return DefaultSource(meter: meter)
		                    }
		                    let source: any Source = __safeDI_source()
		                    return source
		                }
		                func __safeDI_sourceBuilder_Card(up: Card.SafeDIMockScope_Source.__safeDI_Builder<SafeDIMockScope_Meter.DefaultSource_Scope.__safeDI_Builder<any Meter>>) -> Card.SafeDIMockScope_Source.__safeDI_Builder<any Source> {
		                    .init(source: { scope in __safeDI_sourceBuilder_Card_source(scope, __safeDI_card_sourceBuilder: up.source(scope)) })
		                }
		                _ = Card.__safeDI_Card_mock_4BB9C3C136C16C10.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Card.__safeDI_mock(sourceBuilder: __safeDI_sourceSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_sourceBuilder_Card(up: __safeDI_meterSendableBuilder_card_sourceBuilder))
		            }
		            let card: Card = __safeDI_card()
		            return Mid.__safeDI_init(card: card, safeDIBuilder: __safeDI_midBuilder__safeDIBuilder)
		        }
		        let midBuilder = SendableInstantiator<Mid>(__safeDI_midBuilder)
		        return Root(card: card, midBuilder: midBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_8FC440276DFFEC58 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Mid` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Mid_MockConfiguration: Sendable {
		    public init(
		        _ safeDIBuilder: (@Sendable (Card) -> Mid)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    /// Overrides how `Mid` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Card) -> Mid)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            safeDIBuilder: (@Sendable (Card) -> Mid)?
		        ) {
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let safeDIBuilder: (@Sendable (Card) -> Mid)?
		    }
		}

		extension Mid {
		    static func __safeDI_init(card: Card, safeDIBuilder: (@Sendable (Card) -> Mid)?) -> Mid {
		        if let safeDIBuilder { safeDIBuilder(card) } else { Mid(card: card) }
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesItsSendableBuilderUpFromSendableFunction_whenPublicMocksSendableInstantiatorBuildsCallThatPassesPlaceUp() async throws {
		// `Page`’s public mock has a place nothing `App` sees fulfills, which `Root`’s public mock passes up: the call is built
		// in `pageBuilder`’s `@Sendable` function, which captures the builder `__safeDI_mock` takes, a struct of `Root`’s
		// `@Sendable` family, which is `Sendable`. The call has no override, so nothing reads one into a local.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public protocol Service: AnyObject {}

			@Instantiable(generateMock: .public)
			public final class Page: Instantiable {
			    init(service: any Service) { self.service = service }
			    @Instantiated public let service: any Service
			}
			""",
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    init(pageBuilder: SendableInstantiator<Page>) { self.pageBuilder = pageBuilder }
			    @Instantiated public let pageBuilder: SendableInstantiator<Page>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    nonisolated public enum SafeDISendableMockScope_Service {
		        nonisolated public struct pageBuilder_Values: Sendable {}

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let pageBuilder: @Sendable (pageBuilder_Values) -> Page.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built>

		            public init(pageBuilder: @escaping @Sendable (pageBuilder_Values) -> Page.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built>) {
		                self.pageBuilder = pageBuilder
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                self.init(pageBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init() {}
		    }

		    public static func mock(
		        serviceSendableBuilder: @escaping @Sendable () -> any Service,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(serviceSendableBuilder: .init(__safeDI_noScope: serviceSendableBuilder), safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        serviceSendableBuilder __safeDI_serviceSendableBuilder: Root.SafeDISendableMockScope_Service.__safeDI_Builder<any Service>,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Page.__safeDI_Page_mock_4A57B09DFB8A9D2C.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        @Sendable nonisolated func __safeDI_pageBuilder() -> Page {
		            Page.__safeDI_mock(serviceBuilder: __safeDI_serviceSendableBuilder.pageBuilder(SafeDISendableMockScope_Service.pageBuilder_Values()))
		        }
		        let pageBuilder = SendableInstantiator<Page>(__safeDI_pageBuilder)
		        return Root(pageBuilder: pageBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_848939FF44AE2F7C {}
		}
		#endif
		""", "Unexpected output \(output ?? "")")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsNoLocalOfCall_whenPublicMocksSendableInstantiatorBuildsCallThatPassesPlaceUpAndTakesDefault() async throws {
		// `Page`’s construction takes a default, a field of its configuration in `Page`’s own mock, but `Root`’s call of that
		// mock, which passes a place up, has no override, so `Root`’s body binds no local of it before `pageBuilder`’s
		// `@Sendable` function.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public protocol Service: AnyObject {}

			public final class Stamp: Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Page: Instantiable {
			    init(service: any Service, stamp: Stamp = Stamp()) {
			        self.service = service
			        self.stamp = stamp
			    }

			    @Instantiated public let service: any Service
			    public let stamp: Stamp
			}
			""",
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    init(pageBuilder: SendableInstantiator<Page>) { self.pageBuilder = pageBuilder }
			    @Instantiated public let pageBuilder: SendableInstantiator<Page>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    nonisolated public enum SafeDISendableMockScope_Service {
		        nonisolated public struct pageBuilder_Values: Sendable {}

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let pageBuilder: @Sendable (pageBuilder_Values) -> Page.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built>

		            public init(pageBuilder: @escaping @Sendable (pageBuilder_Values) -> Page.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built>) {
		                self.pageBuilder = pageBuilder
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                self.init(pageBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init() {}
		    }

		    public static func mock(
		        serviceSendableBuilder: @escaping @Sendable () -> any Service,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(serviceSendableBuilder: .init(__safeDI_noScope: serviceSendableBuilder), safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        serviceSendableBuilder __safeDI_serviceSendableBuilder: Root.SafeDISendableMockScope_Service.__safeDI_Builder<any Service>,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Page.__safeDI_Page_mock_680811B8A2097B51.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        @Sendable nonisolated func __safeDI_pageBuilder() -> Page {
		            Page.__safeDI_mock(serviceBuilder: __safeDI_serviceSendableBuilder.pageBuilder(SafeDISendableMockScope_Service.pageBuilder_Values()))
		        }
		        let pageBuilder = SendableInstantiator<Page>(__safeDI_pageBuilder)
		        return Root(pageBuilder: pageBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_848939FF44AE2F7C {}
		}
		#endif
		""", "Unexpected output \(output ?? "")")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsCalledMocksOverridesFromLocal_whenPublicMocksSendableInstantiatorBuildsCallOfAnotherModulesPublicMock() async throws {
		// `Worker` is built inside `workerBuilder`’s `@Sendable` function, which reads each override it needs into a local
		// before the function, since a public mock’s `SafeDIOverrides` is not `Sendable`: the call of `Feed`’s public mock reads
		// its overrides, of the `@Sendable` form its configuration holds them in, from the local named as a builder is.
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(receivesSession: false),
			app: """
			@Instantiable
			public final class Worker: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}

			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(workerBuilder: SendableInstantiator<Worker>) {
			        self.workerBuilder = workerBuilder
			    }

			    @Instantiated let workerBuilder: SendableInstantiator<Worker>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            workerBuilder: __safeDI_App_Worker_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                workerBuilder: workerBuilder
		            )
		        }

		        public var workerBuilder: __safeDI_App_Worker_MockConfiguration { __safeDI_storage.workerBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                workerBuilder: __safeDI_App_Worker_MockConfiguration
		            ) {
		                self.workerBuilder = workerBuilder
		            }

		            let workerBuilder: __safeDI_App_Worker_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_workerBuilder__workerBuilder_screen_safeDIBuilder = safeDIOverrides.workerBuilder.screen
		        let __safeDI_workerBuilder__safeDIBuilder = safeDIOverrides.workerBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_workerBuilder() -> Worker {
		            _ = Screen.__safeDI_Screen_mock_51799E6AA5E7B634.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let screen = Screen.__safeDI_mock(safeDIOverrides: __safeDI_workerBuilder__workerBuilder_screen_safeDIBuilder?() ?? .init())
		            return Worker.__safeDI_init(screen: screen, safeDIBuilder: __safeDI_workerBuilder__safeDIBuilder)
		        }
		        let workerBuilder = SendableInstantiator<Worker>(__safeDI_workerBuilder)
		        return Root(workerBuilder: workerBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Worker` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Worker_MockConfiguration: Sendable {
		    public init(
		        screen: (@Sendable () -> Screen.SafeDIOverrides)? = nil,
		        _ safeDIBuilder: (@Sendable (Screen) -> Worker)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            screen: screen,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var screen: (@Sendable () -> Screen.SafeDIOverrides)? { __safeDI_storage.screen }
		    /// Overrides how `Worker` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Screen) -> Worker)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            screen: (@Sendable () -> Screen.SafeDIOverrides)?,
		            safeDIBuilder: (@Sendable (Screen) -> Worker)?
		        ) {
		            self.screen = screen
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let screen: (@Sendable () -> Screen.SafeDIOverrides)?
		        let safeDIBuilder: (@Sendable (Screen) -> Worker)?
		    }
		}

		extension Worker {
		    static func __safeDI_init(screen: Screen, safeDIBuilder: (@Sendable (Screen) -> Worker)?) -> Worker {
		        if let safeDIBuilder { safeDIBuilder(screen) } else { Worker(screen: screen) }
		    }
		}
		#endif

		""", "Unexpected output \(output ?? "")")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_declaresPublicConfigurationsSendable_whenCycleHandsThemIntoSendableFunction() async throws {
		// `A` and `B` close a cycle through `bBuilder`’s `@Sendable` function, so the places the cycle’s functions enter hold
		// their configurations, which must be `Sendable`: each module-level configuration declares it, `B`’s too, which holds
		// the call of `Feed`’s public mock as a `@Sendable` closure returning its overrides.
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(receivesSession: false),
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			}

			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: SendableInstantiator<B>) {
			        self.bBuilder = bBuilder
			    }

			    @Instantiated let bBuilder: SendableInstantiator<B>
			}

			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>, screen: Screen) {
			        self.aBuilder = aBuilder
			        self.screen = screen
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            aBuilder: __safeDI_App_A_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder
		            )
		        }

		        public var aBuilder: __safeDI_App_A_MockConfiguration { __safeDI_storage.aBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: __safeDI_App_A_MockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		            }

		            let aBuilder: __safeDI_App_A_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_A_MockConfiguration>) -> A {
		            let bBuilder = SendableInstantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.bBuilder)) }
		            return A.__safeDI_init(bBuilder: bBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_B_MockConfiguration>) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_A_MockConfiguration()))
		            }
		            _ = Screen.__safeDI_Screen_mock_51799E6AA5E7B634.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let screen = Screen.__safeDI_mock(safeDIOverrides: __safeDI_entered.configuration.screen?() ?? .init())
		            return B.__safeDI_init(aBuilder: aBuilder, screen: screen, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder))
		        }
		        return Root(aBuilder: aBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `B` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_B_MockConfiguration: Sendable {
		    public init(
		        screen: (@Sendable () -> Screen.SafeDIOverrides)? = nil,
		        _ safeDIBuilder: (@Sendable (Instantiator<A>, Screen) -> B)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            screen: screen,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var screen: (@Sendable () -> Screen.SafeDIOverrides)? { __safeDI_storage.screen }
		    /// Overrides how `B` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Instantiator<A>, Screen) -> B)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            screen: (@Sendable () -> Screen.SafeDIOverrides)?,
		            safeDIBuilder: (@Sendable (Instantiator<A>, Screen) -> B)?
		        ) {
		            self.screen = screen
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let screen: (@Sendable () -> Screen.SafeDIOverrides)?
		        let safeDIBuilder: (@Sendable (Instantiator<A>, Screen) -> B)?
		    }
		}

		extension B {
		    static func __safeDI_init(aBuilder: Instantiator<A>, screen: Screen, safeDIBuilder: (@Sendable (Instantiator<A>, Screen) -> B)?) -> B {
		        if let safeDIBuilder { safeDIBuilder(aBuilder, screen) } else { B(aBuilder: aBuilder, screen: screen) }
		    }
		}

		/// Configuration for how `A` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_A_MockConfiguration: Sendable {
		    public init(
		        bBuilder: __safeDI_App_B_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<B>) -> A)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            bBuilder: bBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var bBuilder: __safeDI_App_B_MockConfiguration { __safeDI_storage.bBuilder }
		    /// Overrides how `A` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<B>) -> A)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            bBuilder: __safeDI_App_B_MockConfiguration,
		            safeDIBuilder: (@Sendable (SendableInstantiator<B>) -> A)?
		        ) {
		            self.bBuilder = bBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let bBuilder: __safeDI_App_B_MockConfiguration
		        let safeDIBuilder: (@Sendable (SendableInstantiator<B>) -> A)?
		    }
		}

		extension A {
		    static func __safeDI_init(bBuilder: SendableInstantiator<B>, safeDIBuilder: (@Sendable (SendableInstantiator<B>) -> A)?) -> A {
		        if let safeDIBuilder { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
		    }
		}
		#endif

		""", "Unexpected output \(output ?? "")")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_declaresNoPublicConfigurationSendable_whenNestedConfigurationHoldsAnotherModulesOverrides() async throws {
		// `Inner`’s configuration holds the overrides of `Feed`’s public mock, which are not `Sendable`, so it is not
		// `Sendable`, and nor is `Holder`’s, which nests it.
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(receivesSession: false),
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(holder: Holder) {
			        self.holder = holder
			    }

			    @Instantiated let holder: Holder
			}

			@Instantiable
			public final class Holder: Instantiable {
			    public init(inner: Inner) {
			        self.inner = inner
			    }

			    @Instantiated let inner: Inner
			}

			@Instantiable
			public final class Inner: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            holder: __safeDI_App_Holder_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder
		            )
		        }

		        public var holder: __safeDI_App_Holder_MockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: __safeDI_App_Holder_MockConfiguration
		            ) {
		                self.holder = holder
		            }

		            let holder: __safeDI_App_Holder_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_inner(safeDIOverrides: __safeDI_App_Inner_MockConfiguration) -> Inner {
		            _ = Screen.__safeDI_Screen_mock_51799E6AA5E7B634.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let screen = Screen.__safeDI_mock(safeDIOverrides: safeDIOverrides.screen)
		            return Inner.__safeDI_init(screen: screen, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        func __safeDI_holder(safeDIOverrides: __safeDI_App_Holder_MockConfiguration) -> Holder {
		            let inner: Inner = __safeDI_inner(safeDIOverrides: safeDIOverrides.inner)
		            return Holder.__safeDI_init(inner: inner, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(holder: holder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Inner` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Inner_MockConfiguration {
		    public init(
		        screen: Screen.SafeDIOverrides = .init(),
		        _ safeDIBuilder: ((Screen) -> Inner)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            screen: screen,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }
		    /// Overrides how `Inner` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Screen) -> Inner)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            screen: Screen.SafeDIOverrides,
		            safeDIBuilder: ((Screen) -> Inner)?
		        ) {
		            self.screen = screen
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let screen: Screen.SafeDIOverrides
		        let safeDIBuilder: ((Screen) -> Inner)?
		    }
		}

		extension Inner {
		    static func __safeDI_init(screen: Screen, safeDIBuilder: ((Screen) -> Inner)?) -> Inner {
		        if let safeDIBuilder { safeDIBuilder(screen) } else { Inner(screen: screen) }
		    }
		}

		/// Configuration for how `Holder` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Holder_MockConfiguration {
		    public init(
		        inner: __safeDI_App_Inner_MockConfiguration = .init(),
		        _ safeDIBuilder: ((Inner) -> Holder)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            inner: inner,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var inner: __safeDI_App_Inner_MockConfiguration { __safeDI_storage.inner }
		    /// Overrides how `Holder` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Inner) -> Holder)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            inner: __safeDI_App_Inner_MockConfiguration,
		            safeDIBuilder: ((Inner) -> Holder)?
		        ) {
		            self.inner = inner
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let inner: __safeDI_App_Inner_MockConfiguration
		        let safeDIBuilder: ((Inner) -> Holder)?
		    }
		}

		extension Holder {
		    static func __safeDI_init(inner: Inner, safeDIBuilder: ((Inner) -> Holder)?) -> Holder {
		        if let safeDIBuilder { safeDIBuilder(inner) } else { Holder(inner: inner) }
		    }
		}
		#endif

		""", "Unexpected output \(output ?? "")")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsConfigurationOfEnteredPlaces_whenSendableFunctionStartingExtractionTakesPlaces() async throws {
		// `Model`’s `@Sendable` function starts an extraction and is the place the cycle `secondBuilder` closes on, so it takes
		// the places, which must be `Sendable`: it reads its builder and its default-valued `value` of the configuration it
		// is entered with, as `Leaf`, built beneath it, reads its own of `Model`’s, since `First`’s body binds no local of the
		// extraction. The call that closes the cycle finds the configuration `Model`’s place was entered with, which the
		// walk’s function reads again of the locals it captures.
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(receivesSession: false),
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(first: First) {
			        self.first = first
			    }

			    @Instantiated let first: First
			}

			@Instantiable
			public final class First: Instantiable {
			    public init(model: SendableLazilyInstantiated<Model>) {
			        self.model = model
			    }

			    @Instantiated let model: SendableLazilyInstantiated<Model>
			}

			@Instantiable
			public final class Model: Instantiable, Sendable {
			    public init(secondBuilder: SendableInstantiator<Second>, value: Int = 1, leaf: Leaf) {
			        self.secondBuilder = secondBuilder
			        self.value = value
			        self.leaf = leaf
			    }

			    @Instantiated let secondBuilder: SendableInstantiator<Second>
			    let value: Int
			    @Instantiated let leaf: Leaf
			}

			@Instantiable
			public final class Second: Instantiable {
			    public init(model: Model) {
			        self.model = model
			    }

			    @Instantiated let model: Model
			}

			@Instantiable
			public final class Leaf: Instantiable, Sendable {
			    public init(count: Int = 2) {
			        self.count = count
			    }

			    let count: Int
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            first: __safeDI_App_First_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                first: first
		            )
		        }

		        public var first: __safeDI_App_First_MockConfiguration { __safeDI_storage.first }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                first: __safeDI_App_First_MockConfiguration
		            ) {
		                self.first = first
		            }

		            let first: __safeDI_App_First_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let isLeftOut: Bool
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, isLeftOut: Bool, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                self.isLeftOut = isLeftOut
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            var isLeftOut = false
		            var leavingOut: __safeDI_Entered<Configuration> { .init(configuration: configuration, top: top, isLeftOut: true) }
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: place.isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), isLeftOut: false, above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func passing<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: top, isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_model(__safeDI_entered: __safeDI_Entered<__safeDI_App_Model_MockConfiguration>) -> Model {
		            let secondBuilder = SendableInstantiator<Second> { __safeDI_secondBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? __safeDI_App_Second_MockConfiguration() : __safeDI_entered.configuration.secondBuilder)) }
		            let leaf: Leaf = __safeDI_leaf(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? __safeDI_App_Leaf_MockConfiguration() : __safeDI_entered.configuration.leaf))
		            return Model.__safeDI_init(secondBuilder: secondBuilder, value: __safeDI_entered.configuration.value(), leaf: leaf, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_secondBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_Second_MockConfiguration>) -> Second {
		            let model: Model = __safeDI_model(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, __safeDI_App_Model_MockConfiguration()))
		            return Second.__safeDI_init(model: model, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_leaf(__safeDI_entered: __safeDI_Entered<__safeDI_App_Leaf_MockConfiguration>) -> Leaf {
		            return Leaf.__safeDI_init(count: __safeDI_entered.configuration.count(), safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_first(safeDIOverrides: __safeDI_App_First_MockConfiguration) -> First {
		            let __safeDI_model__overrides = safeDIOverrides.model
		            let model = SendableLazilyInstantiated<Model> { __safeDI_model(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_model__overrides)) }
		            return First.__safeDI_init(model: model, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let first: First = __safeDI_first(safeDIOverrides: safeDIOverrides.first)
		        return Root(first: first)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Second` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Second_MockConfiguration: Sendable {
		    public init(
		        _ safeDIBuilder: (@Sendable (Model) -> Second)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    /// Overrides how `Second` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Model) -> Second)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            safeDIBuilder: (@Sendable (Model) -> Second)?
		        ) {
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let safeDIBuilder: (@Sendable (Model) -> Second)?
		    }
		}

		extension Second {
		    static func __safeDI_init(model: Model, safeDIBuilder: (@Sendable (Model) -> Second)?) -> Second {
		        if let safeDIBuilder { safeDIBuilder(model) } else { Second(model: model) }
		    }
		}

		/// Configuration for how `Leaf` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Leaf_MockConfiguration: Sendable {
		    public init(
		        count: @autoclosure @escaping @Sendable () -> Int? = nil,
		        _ safeDIBuilder: (@Sendable (Int) -> Leaf)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            count: count,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    /// `nil` keeps the default of `Leaf`’s `count`.
		    public var count: @Sendable () -> Int? { __safeDI_storage.count }
		    /// Overrides how `Leaf` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Int) -> Leaf)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            count: @escaping @Sendable () -> Int?,
		            safeDIBuilder: (@Sendable (Int) -> Leaf)?
		        ) {
		            self.count = count
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let count: @Sendable () -> Int?
		        let safeDIBuilder: (@Sendable (Int) -> Leaf)?
		    }
		}

		extension Leaf {
		    static func __safeDI_init(count: Int?, safeDIBuilder: (@Sendable (Int) -> Leaf)?) -> Leaf {
		        let count = count ?? (2)
		        return if let safeDIBuilder { safeDIBuilder(count) } else { Leaf(count: count) }
		    }
		}

		/// Configuration for how `Model` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Model_MockConfiguration: Sendable {
		    public init(
		        secondBuilder: __safeDI_App_Second_MockConfiguration = .init(),
		        leaf: __safeDI_App_Leaf_MockConfiguration = .init(),
		        value: @autoclosure @escaping @Sendable () -> Int? = nil,
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Second>, Int, Leaf) -> Model)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            secondBuilder: secondBuilder,
		            leaf: leaf,
		            value: value,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var secondBuilder: __safeDI_App_Second_MockConfiguration { __safeDI_storage.secondBuilder }
		    public var leaf: __safeDI_App_Leaf_MockConfiguration { __safeDI_storage.leaf }
		    /// `nil` keeps the default of `Model`’s `value`.
		    public var value: @Sendable () -> Int? { __safeDI_storage.value }
		    /// Overrides how `Model` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Second>, Int, Leaf) -> Model)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            secondBuilder: __safeDI_App_Second_MockConfiguration,
		            leaf: __safeDI_App_Leaf_MockConfiguration,
		            value: @escaping @Sendable () -> Int?,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Second>, Int, Leaf) -> Model)?
		        ) {
		            self.secondBuilder = secondBuilder
		            self.leaf = leaf
		            self.value = value
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let secondBuilder: __safeDI_App_Second_MockConfiguration
		        let leaf: __safeDI_App_Leaf_MockConfiguration
		        let value: @Sendable () -> Int?
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Second>, Int, Leaf) -> Model)?
		    }
		}

		extension Model {
		    static func __safeDI_init(secondBuilder: SendableInstantiator<Second>, value: Int?, leaf: Leaf, safeDIBuilder: (@Sendable (SendableInstantiator<Second>, Int, Leaf) -> Model)?) -> Model {
		        let value = value ?? (1)
		        return if let safeDIBuilder { safeDIBuilder(secondBuilder, value, leaf) } else { Model(secondBuilder: secondBuilder, value: value, leaf: leaf) }
		    }
		}

		/// Configuration for how `First` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_First_MockConfiguration {
		    public init(
		        model: __safeDI_App_Model_MockConfiguration = .init(),
		        _ safeDIBuilder: ((SendableLazilyInstantiated<Model>) -> First)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            model: model,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var model: __safeDI_App_Model_MockConfiguration { __safeDI_storage.model }
		    /// Overrides how `First` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((SendableLazilyInstantiated<Model>) -> First)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            model: __safeDI_App_Model_MockConfiguration,
		            safeDIBuilder: ((SendableLazilyInstantiated<Model>) -> First)?
		        ) {
		            self.model = model
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let model: __safeDI_App_Model_MockConfiguration
		        let safeDIBuilder: ((SendableLazilyInstantiated<Model>) -> First)?
		    }
		}

		extension First {
		    static func __safeDI_init(model: SendableLazilyInstantiated<Model>, safeDIBuilder: ((SendableLazilyInstantiated<Model>) -> First)?) -> First {
		        if let safeDIBuilder { safeDIBuilder(model) } else { First(model: model) }
		    }
		}
		#endif

		""", "Unexpected output \(output ?? "")")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_refusesMockActor_whenActorsSendableCycleSharesPlacesWithCycleBeneathNoActor() async {
		// `Store`, an actor, is sent `A`, whose `@Sendable` cycle enters places, so the places take their `Sendable` form;
		// `C` and `D`, beneath no actor, are on another cycle of the mock and hand the places a configuration of the plain
		// form: the `Sendable` places cannot hold it, so the world stays refused.
		let messages = await errorMessagesOfMockOfRoot(
			feed: Self.screen(receivesSession: false),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(store: Store, cBuilder: Instantiator<C>) {
			        self.store = store
			        self.cBuilder = cBuilder
			    }

			    @Instantiated let store: Store
			    @Instantiated let cBuilder: Instantiator<C>
			}

			@Instantiable
			public actor Store: Instantiable {
			    public init(aBuilder: SendableInstantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Instantiated let aBuilder: SendableInstantiator<A>
			}

			@Instantiable
			public final class A: Instantiable, Sendable {
			    public init(again: SendableInstantiator<A>, leaf: Leaf) {
			        self.again = again
			        self.leaf = leaf
			    }

			    @Instantiated let again: SendableInstantiator<A>
			    @Instantiated let leaf: Leaf
			}

			@Instantiable
			public final class C: Instantiable {
			    public init(dBuilder: Instantiator<D>, leaf: Leaf) {
			        self.dBuilder = dBuilder
			        self.leaf = leaf
			    }

			    @Instantiated let dBuilder: Instantiator<D>
			    @Instantiated let leaf: Leaf
			}

			@Instantiable
			public final class D: Instantiable {
			    public init(cBuilder: Instantiator<C>) {
			        self.cBuilder = cBuilder
			    }

			    @Instantiated let cBuilder: Instantiator<C>
			}

			@Instantiable
			public final class Leaf: Instantiable, Sendable {
			    public init(value: Int = 3) {
			        self.value = value
			    }

			    let value: Int
			}
			""",
		)
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: mock built after records refused (mockActor). Please file an issue with this graph."])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsSendableCycleFunctionTheStructOfEachParentsRoute_whenHoleIsBuiltBeneathFunctionThatTwoParentsEnter() async throws {
		// `Host`’s function takes the `Sendable` places of its cycle with `Loop`, and `Mid` and `MidTwin` each enter it: the
		// function is declared once, so it takes a closure that makes the member call of the hole’s route on the struct of
		// the route it was entered by, which each parent hands of its own route and `Loop` hands on.
		let (output, reports) = try await mockOfRoot(feed: Self.holeBeneathTwoEntriesFeed, app: Self.holeBeneathTwoEntriesApp)
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    nonisolated public enum SafeDIMockScope_HoleFill_AnyHole {
		        nonisolated public enum Host_Scope {
		            nonisolated public struct hole_Values {
		                public let loopBuilder: SendableInstantiator<Loop>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let hole: (hole_Values) -> __safeDI_Built

		                public init(hole: @escaping (hole_Values) -> __safeDI_Built) {
		                    self.hole = hole
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(hole: { _ in __safeDI_builder() })
		                }
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableMockScope_HoleFill_AnyHole {
		        nonisolated public struct mid_Sendable_Values: Sendable {}

		        nonisolated public struct midTwin_Sendable_Values: Sendable {}

		        nonisolated public enum Mid_Scope {
		            nonisolated public struct hostBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let hostBuilder: @Sendable (hostBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(hostBuilder: @escaping @Sendable (hostBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.hostBuilder = hostBuilder
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(hostBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum MidTwin_Scope {
		            nonisolated public struct hostBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let hostBuilder: @Sendable (hostBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(hostBuilder: @escaping @Sendable (hostBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.hostBuilder = hostBuilder
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(hostBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let mid_Sendable: @Sendable (mid_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.Mid_Scope.__safeDI_Builder<__safeDI_Built>
		            public let midTwin_Sendable: @Sendable (midTwin_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.MidTwin_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(mid_Sendable: @escaping @Sendable (mid_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.Mid_Scope.__safeDI_Builder<__safeDI_Built>, midTwin_Sendable: @escaping @Sendable (midTwin_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.MidTwin_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.mid_Sendable = mid_Sendable
		                self.midTwin_Sendable = midTwin_Sendable
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                self.init(mid_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) }, midTwin_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            mid: __safeDI_App_Mid_MockConfiguration = .init(),
		            midTwin: __safeDI_App_MidTwin_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mid: mid,
		                midTwin: midTwin
		            )
		        }

		        public var mid: __safeDI_App_Mid_MockConfiguration { __safeDI_storage.mid }
		        public var midTwin: __safeDI_App_MidTwin_MockConfiguration { __safeDI_storage.midTwin }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mid: __safeDI_App_Mid_MockConfiguration,
		                midTwin: __safeDI_App_MidTwin_MockConfiguration
		            ) {
		                self.mid = mid
		                self.midTwin = midTwin
		            }

		            let mid: __safeDI_App_Mid_MockConfiguration
		            let midTwin: __safeDI_App_MidTwin_MockConfiguration
		        }
		    }

		    public static func mock(
		        holeFill_AnyHoleSendableBuilder: @escaping @Sendable () -> AnyHole,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(holeFill_AnyHoleSendableBuilder: .init(__safeDI_noScope: holeFill_AnyHoleSendableBuilder), safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        holeFill_AnyHoleSendableBuilder __safeDI_holeFill_AnyHoleSendableBuilder: Root.SafeDISendableMockScope_HoleFill_AnyHole.__safeDI_Builder<AnyHole>,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_holeFill_AnyHoleSendableBuilder_mid_Sendable = __safeDI_holeFill_AnyHoleSendableBuilder.mid_Sendable(SafeDISendableMockScope_HoleFill_AnyHole.mid_Sendable_Values())
		        @Sendable nonisolated func __safeDI_hostBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_Host_MockConfiguration>, __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: @escaping @Sendable () -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<AnyHole>) -> Host {
		            let __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder = __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route()
		            let loopBuilder = SendableInstantiator<Loop> { __safeDI_loopBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.loopBuilder), __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route) }
		            let hole: AnyHole = __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder.hole(SafeDIMockScope_HoleFill_AnyHole.Host_Scope.hole_Values(loopBuilder: loopBuilder))
		            return Host.__safeDI_init(hole: hole, loopBuilder: loopBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_loopBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_Loop_MockConfiguration>, __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: @escaping @Sendable () -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<AnyHole>) -> Loop {
		            let hostBuilder = SendableInstantiator<Host> { __safeDI_hostBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_Host_MockConfiguration(), nearestOfType: true), __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route) }
		            return Loop.__safeDI_init(hostBuilder: hostBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_mid(safeDIOverrides: __safeDI_App_Mid_MockConfiguration) -> Mid {
		            let __safeDI_hostBuilder__overrides = safeDIOverrides.hostBuilder
		            let hostBuilder = SendableInstantiator<Host> { __safeDI_hostBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_hostBuilder__overrides, nearestOfType: true), __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: { __safeDI_holeFill_AnyHoleSendableBuilder_mid_Sendable.hostBuilder(.init()) }) }
		            return Mid.__safeDI_init(hostBuilder: hostBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let mid: Mid = __safeDI_mid(safeDIOverrides: safeDIOverrides.mid)
		        let __safeDI_holeFill_AnyHoleSendableBuilder_midTwin_Sendable = __safeDI_holeFill_AnyHoleSendableBuilder.midTwin_Sendable(SafeDISendableMockScope_HoleFill_AnyHole.midTwin_Sendable_Values())
		        func __safeDI_midTwin(safeDIOverrides: __safeDI_App_MidTwin_MockConfiguration) -> MidTwin {
		            let __safeDI_hostBuilder__overrides = safeDIOverrides.hostBuilder
		            let hostBuilder = SendableInstantiator<Host> { __safeDI_hostBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_hostBuilder__overrides, nearestOfType: true), __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: { __safeDI_holeFill_AnyHoleSendableBuilder_midTwin_Sendable.hostBuilder(.init()) }) }
		            return MidTwin.__safeDI_init(hostBuilder: hostBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let midTwin: MidTwin = __safeDI_midTwin(safeDIOverrides: safeDIOverrides.midTwin)
		        return Root(mid: mid, midTwin: midTwin)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_9CE8FEDA5B6272F1 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Loop` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Loop_MockConfiguration: Sendable {
		    public init(
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Loop)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    /// Overrides how `Loop` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Loop)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Loop)?
		        ) {
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Loop)?
		    }
		}

		extension Loop {
		    static func __safeDI_init(hostBuilder: SendableInstantiator<Host>, safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Loop)?) -> Loop {
		        if let safeDIBuilder { safeDIBuilder(hostBuilder) } else { Loop(hostBuilder: hostBuilder) }
		    }
		}

		/// Configuration for how `Host` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Host_MockConfiguration: Sendable {
		    public init(
		        loopBuilder: __safeDI_App_Loop_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (AnyHole, SendableInstantiator<Loop>) -> Host)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            loopBuilder: loopBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var loopBuilder: __safeDI_App_Loop_MockConfiguration { __safeDI_storage.loopBuilder }
		    /// Overrides how `Host` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (AnyHole, SendableInstantiator<Loop>) -> Host)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            loopBuilder: __safeDI_App_Loop_MockConfiguration,
		            safeDIBuilder: (@Sendable (AnyHole, SendableInstantiator<Loop>) -> Host)?
		        ) {
		            self.loopBuilder = loopBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let loopBuilder: __safeDI_App_Loop_MockConfiguration
		        let safeDIBuilder: (@Sendable (AnyHole, SendableInstantiator<Loop>) -> Host)?
		    }
		}

		extension Host {
		    static func __safeDI_init(hole: AnyHole, loopBuilder: SendableInstantiator<Loop>, safeDIBuilder: (@Sendable (AnyHole, SendableInstantiator<Loop>) -> Host)?) -> Host {
		        if let safeDIBuilder { safeDIBuilder(hole, loopBuilder) } else { Host(hole: hole, loopBuilder: loopBuilder) }
		    }
		}

		/// Configuration for how `Mid` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Mid_MockConfiguration {
		    public init(
		        hostBuilder: __safeDI_App_Host_MockConfiguration = .init(),
		        _ safeDIBuilder: ((SendableInstantiator<Host>) -> Mid)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            hostBuilder: hostBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var hostBuilder: __safeDI_App_Host_MockConfiguration { __safeDI_storage.hostBuilder }
		    /// Overrides how `Mid` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((SendableInstantiator<Host>) -> Mid)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            hostBuilder: __safeDI_App_Host_MockConfiguration,
		            safeDIBuilder: ((SendableInstantiator<Host>) -> Mid)?
		        ) {
		            self.hostBuilder = hostBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let hostBuilder: __safeDI_App_Host_MockConfiguration
		        let safeDIBuilder: ((SendableInstantiator<Host>) -> Mid)?
		    }
		}

		extension Mid {
		    static func __safeDI_init(hostBuilder: SendableInstantiator<Host>, safeDIBuilder: ((SendableInstantiator<Host>) -> Mid)?) -> Mid {
		        if let safeDIBuilder { safeDIBuilder(hostBuilder) } else { Mid(hostBuilder: hostBuilder) }
		    }
		}

		/// Configuration for how `MidTwin` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_MidTwin_MockConfiguration {
		    public init(
		        hostBuilder: __safeDI_App_Host_MockConfiguration = .init(),
		        _ safeDIBuilder: ((SendableInstantiator<Host>) -> MidTwin)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            hostBuilder: hostBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var hostBuilder: __safeDI_App_Host_MockConfiguration { __safeDI_storage.hostBuilder }
		    /// Overrides how `MidTwin` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((SendableInstantiator<Host>) -> MidTwin)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            hostBuilder: __safeDI_App_Host_MockConfiguration,
		            safeDIBuilder: ((SendableInstantiator<Host>) -> MidTwin)?
		        ) {
		            self.hostBuilder = hostBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let hostBuilder: __safeDI_App_Host_MockConfiguration
		        let safeDIBuilder: ((SendableInstantiator<Host>) -> MidTwin)?
		    }
		}

		extension MidTwin {
		    static func __safeDI_init(hostBuilder: SendableInstantiator<Host>, safeDIBuilder: ((SendableInstantiator<Host>) -> MidTwin)?) -> MidTwin {
		        if let safeDIBuilder { safeDIBuilder(hostBuilder) } else { MidTwin(hostBuilder: hostBuilder) }
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachParentsHoleWithItsOwnRoutesBuilder_whenHoleIsBuiltBeneathSendableCycleFunctionThatTwoParentsEnter() async throws {
		// The struct `Root`’s mock is handed builds each route’s hole of a builder of its own: `Mid`’s host, and the host its
		// loop enters again, hold the hole `Mid`’s route builds, and `MidTwin`’s the one `MidTwin`’s route builds.
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": Self.holeBeneathTwoEntriesFeed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + Self.holeBeneathTwoEntriesApp], dependencies: ["Feed"]),
		]
		var filesMade = [URL]()
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
		filesToDelete += filesMade
		func route(_ name: String) -> String {
			"{ _ in .init(hostBuilder: { _ in .init(hole: { _ in AnyHole(HoleMarker(\"\(name)\")) }) }) }"
		}
		let root = "Root.__safeDI_mock(holeFill_AnyHoleSendableBuilder: .init(mid_Sendable: \(route("mid")), midTwin_Sendable: \(route("midTwin"))))"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(output: output, modules: modules),
			probes: [
				DifferentialValueProbe(name: "mid", expression: "\(root).mid.hostBuilder.instantiate().hole"),
				DifferentialValueProbe(name: "midTwin", expression: "\(root).midTwin.hostBuilder.instantiate().hole"),
				DifferentialValueProbe(name: "mid entered again", expression: "\(root).mid.hostBuilder.instantiate().loopBuilder.instantiate().hostBuilder.instantiate().hole"),
				DifferentialValueProbe(name: "midTwin entered again", expression: "\(root).midTwin.hostBuilder.instantiate().loopBuilder.instantiate().hostBuilder.instantiate().hole"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe mid
		AnyHole
		  value: HoleMarker
		    name: String "mid"
		probe midTwin
		AnyHole
		  value: HoleMarker
		    name: String "midTwin"
		probe mid entered again
		AnyHole
		  value: HoleMarker
		    name: String "mid"
		probe midTwin entered again
		AnyHole
		  value: HoleMarker
		    name: String "midTwin"

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEachFunctionOfSendableCycleTheStructOfEachParentsRoute_whenParentsEnterTwoFunctionsOfCycleAboveHole() async throws {
		// `Mid` enters `Host`’s function and `MidTwin` enters `Loop`’s, which hands the places on to `Host`’s. Both functions
		// take a closure that makes `Host`’s member call on the struct of the route they were entered by: `Mid` hands its
		// own route’s, and `MidTwin` makes `Loop`’s member call on its route’s first, as the function it enters would.
		let (output, reports) = try await mockOfRoot(feed: Self.holeBeneathTwoFunctionsOfCycleFeed, app: Self.holeBeneathTwoEntriesApp)
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    nonisolated public enum SafeDIMockScope_HoleFill_AnyHole {
		        nonisolated public enum Host_Scope {
		            nonisolated public struct hole_Values {}

		            nonisolated public struct loopBuilder_Values {
		                public let hole: AnyHole
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let hole: (hole_Values) -> __safeDI_Built
		                public let loopBuilder: (loopBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Loop_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(hole: @escaping (hole_Values) -> __safeDI_Built, loopBuilder: @escaping (loopBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Loop_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.hole = hole
		                    self.loopBuilder = loopBuilder
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(hole: { _ in __safeDI_builder() }, loopBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum Loop_Scope {
		            nonisolated public struct hostBuilder_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let hostBuilder: (hostBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(hostBuilder: @escaping (hostBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.hostBuilder = hostBuilder
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(hostBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableMockScope_HoleFill_AnyHole {
		        nonisolated public struct mid_Sendable_Values: Sendable {}

		        nonisolated public struct midTwin_Sendable_Values: Sendable {}

		        nonisolated public enum Mid_Scope {
		            nonisolated public struct hostBuilder_Values: Sendable {}

		            nonisolated public struct hostBuilder_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let hostBuilder: @Sendable (hostBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>
		                public let hostBuilder_Sendable: @Sendable (hostBuilder_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(hostBuilder: @escaping @Sendable (hostBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>, hostBuilder_Sendable: @escaping @Sendable (hostBuilder_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.hostBuilder = hostBuilder
		                    self.hostBuilder_Sendable = hostBuilder_Sendable
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(hostBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) }, hostBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum MidTwin_Scope {
		            nonisolated public struct loopBuilder_Values: Sendable {}

		            nonisolated public struct loopBuilder_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let loopBuilder: @Sendable (loopBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Loop_Scope.__safeDI_Builder<__safeDI_Built>
		                public let loopBuilder_Sendable: @Sendable (loopBuilder_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.Loop_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(loopBuilder: @escaping @Sendable (loopBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Loop_Scope.__safeDI_Builder<__safeDI_Built>, loopBuilder_Sendable: @escaping @Sendable (loopBuilder_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.Loop_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.loopBuilder = loopBuilder
		                    self.loopBuilder_Sendable = loopBuilder_Sendable
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(loopBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) }, loopBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum Host_Scope {
		            nonisolated public struct loopBuilder_Values: Sendable {}

		            nonisolated public struct loopBuilder_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let loopBuilder: @Sendable (loopBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Loop_Scope.__safeDI_Builder<__safeDI_Built>
		                public let loopBuilder_Sendable: @Sendable (loopBuilder_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.Loop_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(loopBuilder: @escaping @Sendable (loopBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Loop_Scope.__safeDI_Builder<__safeDI_Built>, loopBuilder_Sendable: @escaping @Sendable (loopBuilder_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.Loop_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.loopBuilder = loopBuilder
		                    self.loopBuilder_Sendable = loopBuilder_Sendable
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(loopBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) }, loopBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum Loop_Scope {
		            nonisolated public struct hostBuilder_Values: Sendable {}

		            nonisolated public struct hostBuilder_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let hostBuilder: @Sendable (hostBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>
		                public let hostBuilder_Sendable: @Sendable (hostBuilder_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(hostBuilder: @escaping @Sendable (hostBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>, hostBuilder_Sendable: @escaping @Sendable (hostBuilder_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.hostBuilder = hostBuilder
		                    self.hostBuilder_Sendable = hostBuilder_Sendable
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(hostBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) }, hostBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let mid_Sendable: @Sendable (mid_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.Mid_Scope.__safeDI_Builder<__safeDI_Built>
		            public let midTwin_Sendable: @Sendable (midTwin_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.MidTwin_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(mid_Sendable: @escaping @Sendable (mid_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.Mid_Scope.__safeDI_Builder<__safeDI_Built>, midTwin_Sendable: @escaping @Sendable (midTwin_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.MidTwin_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.mid_Sendable = mid_Sendable
		                self.midTwin_Sendable = midTwin_Sendable
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                self.init(mid_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) }, midTwin_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            mid: __safeDI_App_Mid_MockConfiguration = .init(),
		            midTwin: __safeDI_App_MidTwin_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mid: mid,
		                midTwin: midTwin
		            )
		        }

		        public var mid: __safeDI_App_Mid_MockConfiguration { __safeDI_storage.mid }
		        public var midTwin: __safeDI_App_MidTwin_MockConfiguration { __safeDI_storage.midTwin }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mid: __safeDI_App_Mid_MockConfiguration,
		                midTwin: __safeDI_App_MidTwin_MockConfiguration
		            ) {
		                self.mid = mid
		                self.midTwin = midTwin
		            }

		            let mid: __safeDI_App_Mid_MockConfiguration
		            let midTwin: __safeDI_App_MidTwin_MockConfiguration
		        }
		    }

		    public static func mock(
		        holeFill_AnyHoleSendableBuilder: @escaping @Sendable () -> AnyHole,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(holeFill_AnyHoleSendableBuilder: .init(__safeDI_noScope: holeFill_AnyHoleSendableBuilder), safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        holeFill_AnyHoleSendableBuilder __safeDI_holeFill_AnyHoleSendableBuilder: Root.SafeDISendableMockScope_HoleFill_AnyHole.__safeDI_Builder<AnyHole>,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_holeFill_AnyHoleSendableBuilder_mid_Sendable = __safeDI_holeFill_AnyHoleSendableBuilder.mid_Sendable(SafeDISendableMockScope_HoleFill_AnyHole.mid_Sendable_Values())
		        @Sendable nonisolated func __safeDI_hostBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_Host_MockConfiguration>, __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: @escaping @Sendable () -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<AnyHole>) -> Host {
		            let __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder = __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route()
		            let hole: AnyHole = __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder.hole(SafeDIMockScope_HoleFill_AnyHole.Host_Scope.hole_Values())
		            let loopBuilder = SendableInstantiator<Loop> { __safeDI_loopBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.loopBuilder), __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route) }
		            return Host.__safeDI_init(hole: hole, loopBuilder: loopBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_loopBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_Loop_MockConfiguration>, __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: @escaping @Sendable () -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<AnyHole>) -> Loop {
		            let hostBuilder = SendableInstantiator<Host> { __safeDI_hostBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_Host_MockConfiguration(), nearestOfType: true), __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route) }
		            return Loop.__safeDI_init(hostBuilder: hostBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_mid(safeDIOverrides: __safeDI_App_Mid_MockConfiguration) -> Mid {
		            let __safeDI_hostBuilder__overrides = safeDIOverrides.hostBuilder
		            let hostBuilder = SendableInstantiator<Host> { __safeDI_hostBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_hostBuilder__overrides, nearestOfType: true), __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: { __safeDI_holeFill_AnyHoleSendableBuilder_mid_Sendable.hostBuilder(.init()) }) }
		            return Mid.__safeDI_init(hostBuilder: hostBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let mid: Mid = __safeDI_mid(safeDIOverrides: safeDIOverrides.mid)
		        let __safeDI_holeFill_AnyHoleSendableBuilder_midTwin_Sendable = __safeDI_holeFill_AnyHoleSendableBuilder.midTwin_Sendable(SafeDISendableMockScope_HoleFill_AnyHole.midTwin_Sendable_Values())
		        func __safeDI_midTwin(safeDIOverrides: __safeDI_App_MidTwin_MockConfiguration) -> MidTwin {
		            let __safeDI_loopBuilder__overrides = safeDIOverrides.loopBuilder
		            let loopBuilder = SendableInstantiator<Loop> { __safeDI_loopBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_loopBuilder__overrides), __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: { __safeDI_holeFill_AnyHoleSendableBuilder_midTwin_Sendable.loopBuilder_Sendable(.init()).hostBuilder(.init()) }) }
		            return MidTwin.__safeDI_init(loopBuilder: loopBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let midTwin: MidTwin = __safeDI_midTwin(safeDIOverrides: safeDIOverrides.midTwin)
		        return Root(mid: mid, midTwin: midTwin)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_4538A727FE64A8E9 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Loop` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Loop_MockConfiguration: Sendable {
		    public init(
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Loop)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    /// Overrides how `Loop` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Loop)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Loop)?
		        ) {
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Loop)?
		    }
		}

		extension Loop {
		    static func __safeDI_init(hostBuilder: SendableInstantiator<Host>, safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Loop)?) -> Loop {
		        if let safeDIBuilder { safeDIBuilder(hostBuilder) } else { Loop(hostBuilder: hostBuilder) }
		    }
		}

		/// Configuration for how `Host` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Host_MockConfiguration: Sendable {
		    public init(
		        loopBuilder: __safeDI_App_Loop_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (AnyHole, SendableInstantiator<Loop>) -> Host)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            loopBuilder: loopBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var loopBuilder: __safeDI_App_Loop_MockConfiguration { __safeDI_storage.loopBuilder }
		    /// Overrides how `Host` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (AnyHole, SendableInstantiator<Loop>) -> Host)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            loopBuilder: __safeDI_App_Loop_MockConfiguration,
		            safeDIBuilder: (@Sendable (AnyHole, SendableInstantiator<Loop>) -> Host)?
		        ) {
		            self.loopBuilder = loopBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let loopBuilder: __safeDI_App_Loop_MockConfiguration
		        let safeDIBuilder: (@Sendable (AnyHole, SendableInstantiator<Loop>) -> Host)?
		    }
		}

		extension Host {
		    static func __safeDI_init(hole: AnyHole, loopBuilder: SendableInstantiator<Loop>, safeDIBuilder: (@Sendable (AnyHole, SendableInstantiator<Loop>) -> Host)?) -> Host {
		        if let safeDIBuilder { safeDIBuilder(hole, loopBuilder) } else { Host(hole: hole, loopBuilder: loopBuilder) }
		    }
		}

		/// Configuration for how `Mid` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Mid_MockConfiguration {
		    public init(
		        hostBuilder: __safeDI_App_Host_MockConfiguration = .init(),
		        _ safeDIBuilder: ((SendableInstantiator<Host>) -> Mid)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            hostBuilder: hostBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var hostBuilder: __safeDI_App_Host_MockConfiguration { __safeDI_storage.hostBuilder }
		    /// Overrides how `Mid` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((SendableInstantiator<Host>) -> Mid)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            hostBuilder: __safeDI_App_Host_MockConfiguration,
		            safeDIBuilder: ((SendableInstantiator<Host>) -> Mid)?
		        ) {
		            self.hostBuilder = hostBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let hostBuilder: __safeDI_App_Host_MockConfiguration
		        let safeDIBuilder: ((SendableInstantiator<Host>) -> Mid)?
		    }
		}

		extension Mid {
		    static func __safeDI_init(hostBuilder: SendableInstantiator<Host>, safeDIBuilder: ((SendableInstantiator<Host>) -> Mid)?) -> Mid {
		        if let safeDIBuilder { safeDIBuilder(hostBuilder) } else { Mid(hostBuilder: hostBuilder) }
		    }
		}

		/// Configuration for how `MidTwin` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_MidTwin_MockConfiguration {
		    public init(
		        loopBuilder: __safeDI_App_Loop_MockConfiguration = .init(),
		        _ safeDIBuilder: ((SendableInstantiator<Loop>) -> MidTwin)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            loopBuilder: loopBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var loopBuilder: __safeDI_App_Loop_MockConfiguration { __safeDI_storage.loopBuilder }
		    /// Overrides how `MidTwin` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((SendableInstantiator<Loop>) -> MidTwin)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            loopBuilder: __safeDI_App_Loop_MockConfiguration,
		            safeDIBuilder: ((SendableInstantiator<Loop>) -> MidTwin)?
		        ) {
		            self.loopBuilder = loopBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let loopBuilder: __safeDI_App_Loop_MockConfiguration
		        let safeDIBuilder: ((SendableInstantiator<Loop>) -> MidTwin)?
		    }
		}

		extension MidTwin {
		    static func __safeDI_init(loopBuilder: SendableInstantiator<Loop>, safeDIBuilder: ((SendableInstantiator<Loop>) -> MidTwin)?) -> MidTwin {
		        if let safeDIBuilder { safeDIBuilder(loopBuilder) } else { MidTwin(loopBuilder: loopBuilder) }
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachParentsHoleWithItsOwnRoutesBuilder_whenParentsEnterTwoFunctionsOfSendableCycleAboveHole() async throws {
		// The struct `Root`’s mock is handed builds each route’s hole of a builder of its own: `Mid`’s host, and the host its
		// loop enters again, hold the hole `Mid`’s route builds, and the hosts `MidTwin`’s loop builds the one `MidTwin`’s
		// route builds.
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": Self.holeBeneathTwoFunctionsOfCycleFeed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + Self.holeBeneathTwoEntriesApp], dependencies: ["Feed"]),
		]
		var filesMade = [URL]()
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
		filesToDelete += filesMade
		func route(_ name: String) -> String {
			"{ _ in .init(__safeDI_noScope: { AnyHole(HoleMarker(\"\(name)\")) }) }"
		}
		let root = "Root.__safeDI_mock(holeFill_AnyHoleSendableBuilder: .init(mid_Sendable: \(route("mid")), midTwin_Sendable: \(route("midTwin"))))"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(output: output, modules: modules),
			probes: [
				DifferentialValueProbe(name: "mid", expression: "\(root).mid.hostBuilder.instantiate().hole"),
				DifferentialValueProbe(name: "midTwin", expression: "\(root).midTwin.loopBuilder.instantiate().hostBuilder.instantiate().hole"),
				DifferentialValueProbe(name: "mid entered again", expression: "\(root).mid.hostBuilder.instantiate().loopBuilder.instantiate().hostBuilder.instantiate().hole"),
				DifferentialValueProbe(name: "midTwin entered again", expression: "\(root).midTwin.loopBuilder.instantiate().hostBuilder.instantiate().loopBuilder.instantiate().hostBuilder.instantiate().hole"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe mid
		AnyHole
		  value: HoleMarker
		    name: String "mid"
		probe midTwin
		AnyHole
		  value: HoleMarker
		    name: String "midTwin"
		probe mid entered again
		AnyHole
		  value: HoleMarker
		    name: String "mid"
		probe midTwin entered again
		AnyHole
		  value: HoleMarker
		    name: String "midTwin"

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEachScreensHostTheStructOfItsOwnPath_whenSendableFunctionBuildsTypeTwiceThatHoldsCycleOfPlainFunctionsOverHoleLazily() async throws {
		// `Detail`’s `@Sendable` function builds `Screen` twice, and each `Screen` holds lazily a `Host` on a cycle whose
		// functions are not `@Sendable` and make no member call of their own: each `Screen` makes `Host`’s member call on
		// its own path’s struct and hands it to `Host`’s function, which hands it on to `Loop`’s.
		let (output, reports) = try await mockOfRoot(feed: Self.holeBeneathLazyCycleFeed, app: Self.sendableFunctionBuildingScreenTwiceApp)
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    nonisolated public enum SafeDIMockScope_HoleFill_AnyHole {
		        nonisolated public enum Detail_Scope {
		            nonisolated public struct screen_Values {}

		            nonisolated public struct screenTwin_Values {
		                public let screen: Screen
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let screen: (screen_Values) -> SafeDIMockScope_HoleFill_AnyHole.Screen_Scope.__safeDI_Builder<__safeDI_Built>
		                public let screenTwin: (screenTwin_Values) -> SafeDIMockScope_HoleFill_AnyHole.Screen_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(screen: @escaping (screen_Values) -> SafeDIMockScope_HoleFill_AnyHole.Screen_Scope.__safeDI_Builder<__safeDI_Built>, screenTwin: @escaping (screenTwin_Values) -> SafeDIMockScope_HoleFill_AnyHole.Screen_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.screen = screen
		                    self.screenTwin = screenTwin
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(screen: { _ in .init(__safeDI_noScope: __safeDI_builder) }, screenTwin: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum Screen_Scope {
		            nonisolated public struct host_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let host: (host_Values) -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(host: @escaping (host_Values) -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.host = host
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(host: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum Host_Scope {
		            nonisolated public struct hole_Values {
		                public let loopBuilder: Instantiator<Loop>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let hole: (hole_Values) -> __safeDI_Built

		                public init(hole: @escaping (hole_Values) -> __safeDI_Built) {
		                    self.hole = hole
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(hole: { _ in __safeDI_builder() })
		                }
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableMockScope_HoleFill_AnyHole {
		        nonisolated public struct detailBuilder_Values: Sendable {}

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let detailBuilder: @Sendable (detailBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Detail_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(detailBuilder: @escaping @Sendable (detailBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Detail_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.detailBuilder = detailBuilder
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                self.init(detailBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            detailBuilder: __safeDI_App_Detail_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detailBuilder: detailBuilder
		            )
		        }

		        public var detailBuilder: __safeDI_App_Detail_MockConfiguration { __safeDI_storage.detailBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                detailBuilder: __safeDI_App_Detail_MockConfiguration
		            ) {
		                self.detailBuilder = detailBuilder
		            }

		            let detailBuilder: __safeDI_App_Detail_MockConfiguration
		        }
		    }

		    public static func mock(
		        holeFill_AnyHoleSendableBuilder: @escaping @Sendable () -> AnyHole,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(holeFill_AnyHoleSendableBuilder: .init(__safeDI_noScope: holeFill_AnyHoleSendableBuilder), safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        holeFill_AnyHoleSendableBuilder __safeDI_holeFill_AnyHoleSendableBuilder: Root.SafeDISendableMockScope_HoleFill_AnyHole.__safeDI_Builder<AnyHole>,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_detailBuilder__detailBuilder_screen_safeDIBuilder = safeDIOverrides.detailBuilder.screen.safeDIBuilder
		        let __safeDI_detailBuilder__detailBuilder_screen_host = safeDIOverrides.detailBuilder.screen.host
		        let __safeDI_detailBuilder__detailBuilder_screenTwin_safeDIBuilder = safeDIOverrides.detailBuilder.screenTwin.safeDIBuilder
		        let __safeDI_detailBuilder__detailBuilder_screenTwin_host = safeDIOverrides.detailBuilder.screenTwin.host
		        let __safeDI_detailBuilder__safeDIBuilder = safeDIOverrides.detailBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_screen(__safeDI_holeFill_AnyHoleSendableBuilder_screen: SafeDIMockScope_HoleFill_AnyHole.Screen_Scope.__safeDI_Builder<AnyHole>) -> Screen {
		            let __safeDI_holeFill_AnyHoleSendableBuilder_host = __safeDI_holeFill_AnyHoleSendableBuilder_screen.host(SafeDIMockScope_HoleFill_AnyHole.Screen_Scope.host_Values())
		            let host = LazilyInstantiated<Host> { __safeDI_host(__safeDI_holeFill_AnyHoleSendableBuilder_host: __safeDI_holeFill_AnyHoleSendableBuilder_host, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_detailBuilder__detailBuilder_screen_host, nearestOfType: true)) }
		            return Screen.__safeDI_init(host: host, safeDIBuilder: __safeDI_detailBuilder__detailBuilder_screen_safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_host(__safeDI_holeFill_AnyHoleSendableBuilder_host: SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<AnyHole>, __safeDI_entered: __safeDI_Entered<__safeDI_App_Host_MockConfiguration>) -> Host {
		            let loopBuilder = Instantiator<Loop> { __safeDI_loopBuilder(__safeDI_holeFill_AnyHoleSendableBuilder_host: __safeDI_holeFill_AnyHoleSendableBuilder_host, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.loopBuilder)) }
		            let hole: AnyHole = __safeDI_holeFill_AnyHoleSendableBuilder_host.hole(SafeDIMockScope_HoleFill_AnyHole.Host_Scope.hole_Values(loopBuilder: loopBuilder))
		            return Host.__safeDI_init(hole: hole, loopBuilder: loopBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_loopBuilder(__safeDI_holeFill_AnyHoleSendableBuilder_host: SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<AnyHole>, __safeDI_entered: __safeDI_Entered<__safeDI_App_Loop_MockConfiguration>) -> Loop {
		            let host = LazilyInstantiated<Host> { __safeDI_host(__safeDI_holeFill_AnyHoleSendableBuilder_host: __safeDI_holeFill_AnyHoleSendableBuilder_host, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_Host_MockConfiguration(), nearestOfType: true)) }
		            return Loop.__safeDI_init(host: host, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_screenTwin(__safeDI_holeFill_AnyHoleSendableBuilder_screenTwin: SafeDIMockScope_HoleFill_AnyHole.Screen_Scope.__safeDI_Builder<AnyHole>) -> Screen {
		            let __safeDI_holeFill_AnyHoleSendableBuilder_host = __safeDI_holeFill_AnyHoleSendableBuilder_screenTwin.host(SafeDIMockScope_HoleFill_AnyHole.Screen_Scope.host_Values())
		            let host = LazilyInstantiated<Host> { __safeDI_host(__safeDI_holeFill_AnyHoleSendableBuilder_host: __safeDI_holeFill_AnyHoleSendableBuilder_host, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_detailBuilder__detailBuilder_screenTwin_host, nearestOfType: true)) }
		            return Screen.__safeDI_init(host: host, safeDIBuilder: __safeDI_detailBuilder__detailBuilder_screenTwin_safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_detailBuilder() -> Detail {
		            let __safeDI_holeFill_AnyHoleSendableBuilder_detailBuilder = __safeDI_holeFill_AnyHoleSendableBuilder.detailBuilder(SafeDISendableMockScope_HoleFill_AnyHole.detailBuilder_Values())
		            let __safeDI_holeFill_AnyHoleSendableBuilder_screen = __safeDI_holeFill_AnyHoleSendableBuilder_detailBuilder.screen(SafeDIMockScope_HoleFill_AnyHole.Detail_Scope.screen_Values())
		            let screen: Screen = __safeDI_screen(__safeDI_holeFill_AnyHoleSendableBuilder_screen: __safeDI_holeFill_AnyHoleSendableBuilder_screen)
		            let __safeDI_holeFill_AnyHoleSendableBuilder_screenTwin = __safeDI_holeFill_AnyHoleSendableBuilder_detailBuilder.screenTwin(SafeDIMockScope_HoleFill_AnyHole.Detail_Scope.screenTwin_Values(screen: screen))
		            let screenTwin: Screen = __safeDI_screenTwin(__safeDI_holeFill_AnyHoleSendableBuilder_screenTwin: __safeDI_holeFill_AnyHoleSendableBuilder_screenTwin)
		            return Detail.__safeDI_init(screen: screen, screenTwin: screenTwin, safeDIBuilder: __safeDI_detailBuilder__safeDIBuilder)
		        }
		        let detailBuilder = SendableInstantiator<Detail>(__safeDI_detailBuilder)
		        return Root(detailBuilder: detailBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_A19693362FBFBDF8 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Loop` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Loop_MockConfiguration: Sendable {
		    public init(
		        _ safeDIBuilder: (@Sendable (LazilyInstantiated<Host>) -> Loop)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    /// Overrides how `Loop` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (LazilyInstantiated<Host>) -> Loop)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            safeDIBuilder: (@Sendable (LazilyInstantiated<Host>) -> Loop)?
		        ) {
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let safeDIBuilder: (@Sendable (LazilyInstantiated<Host>) -> Loop)?
		    }
		}

		extension Loop {
		    static func __safeDI_init(host: LazilyInstantiated<Host>, safeDIBuilder: (@Sendable (LazilyInstantiated<Host>) -> Loop)?) -> Loop {
		        if let safeDIBuilder { safeDIBuilder(host) } else { Loop(host: host) }
		    }
		}

		/// Configuration for how `Host` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Host_MockConfiguration: Sendable {
		    public init(
		        loopBuilder: __safeDI_App_Loop_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (AnyHole, Instantiator<Loop>) -> Host)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            loopBuilder: loopBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var loopBuilder: __safeDI_App_Loop_MockConfiguration { __safeDI_storage.loopBuilder }
		    /// Overrides how `Host` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (AnyHole, Instantiator<Loop>) -> Host)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            loopBuilder: __safeDI_App_Loop_MockConfiguration,
		            safeDIBuilder: (@Sendable (AnyHole, Instantiator<Loop>) -> Host)?
		        ) {
		            self.loopBuilder = loopBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let loopBuilder: __safeDI_App_Loop_MockConfiguration
		        let safeDIBuilder: (@Sendable (AnyHole, Instantiator<Loop>) -> Host)?
		    }
		}

		extension Host {
		    static func __safeDI_init(hole: AnyHole, loopBuilder: Instantiator<Loop>, safeDIBuilder: (@Sendable (AnyHole, Instantiator<Loop>) -> Host)?) -> Host {
		        if let safeDIBuilder { safeDIBuilder(hole, loopBuilder) } else { Host(hole: hole, loopBuilder: loopBuilder) }
		    }
		}

		/// Configuration for how `Screen` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Screen_MockConfiguration: Sendable {
		    public init(
		        host: __safeDI_App_Host_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (LazilyInstantiated<Host>) -> Screen)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            host: host,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var host: __safeDI_App_Host_MockConfiguration { __safeDI_storage.host }
		    /// Overrides how `Screen` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (LazilyInstantiated<Host>) -> Screen)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            host: __safeDI_App_Host_MockConfiguration,
		            safeDIBuilder: (@Sendable (LazilyInstantiated<Host>) -> Screen)?
		        ) {
		            self.host = host
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let host: __safeDI_App_Host_MockConfiguration
		        let safeDIBuilder: (@Sendable (LazilyInstantiated<Host>) -> Screen)?
		    }
		}

		extension Screen {
		    static func __safeDI_init(host: LazilyInstantiated<Host>, safeDIBuilder: (@Sendable (LazilyInstantiated<Host>) -> Screen)?) -> Screen {
		        if let safeDIBuilder { safeDIBuilder(host) } else { Screen(host: host) }
		    }
		}

		/// Configuration for how `Detail` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Detail_MockConfiguration: Sendable {
		    public init(
		        screen: __safeDI_App_Screen_MockConfiguration = .init(),
		        screenTwin: __safeDI_App_Screen_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (Screen, Screen) -> Detail)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            screen: screen,
		            screenTwin: screenTwin,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var screen: __safeDI_App_Screen_MockConfiguration { __safeDI_storage.screen }
		    public var screenTwin: __safeDI_App_Screen_MockConfiguration { __safeDI_storage.screenTwin }
		    /// Overrides how `Detail` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Screen, Screen) -> Detail)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            screen: __safeDI_App_Screen_MockConfiguration,
		            screenTwin: __safeDI_App_Screen_MockConfiguration,
		            safeDIBuilder: (@Sendable (Screen, Screen) -> Detail)?
		        ) {
		            self.screen = screen
		            self.screenTwin = screenTwin
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let screen: __safeDI_App_Screen_MockConfiguration
		        let screenTwin: __safeDI_App_Screen_MockConfiguration
		        let safeDIBuilder: (@Sendable (Screen, Screen) -> Detail)?
		    }
		}

		extension Detail {
		    static func __safeDI_init(screen: Screen, screenTwin: Screen, safeDIBuilder: (@Sendable (Screen, Screen) -> Detail)?) -> Detail {
		        if let safeDIBuilder { safeDIBuilder(screen, screenTwin) } else { Detail(screen: screen, screenTwin: screenTwin) }
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachScreensHoleWithItsOwnPathsBuilder_whenSendableFunctionBuildsTypeTwiceThatHoldsCycleOfPlainFunctionsOverHoleLazily() async throws {
		// Each `Screen`’s host, and the host its loop builds again, hold the hole of that `Screen`’s path.
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": Self.holeBeneathLazyCycleFeed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + Self.sendableFunctionBuildingScreenTwiceApp], dependencies: ["Feed"]),
		]
		var filesMade = [URL]()
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
		filesToDelete += filesMade
		func path(_ name: String) -> String {
			"{ _ in .init(host: { _ in .init(hole: { _ in AnyHole(HoleMarker(\"\(name)\")) }) }) }"
		}
		let root = "Root.__safeDI_mock(holeFill_AnyHoleSendableBuilder: .init(detailBuilder: { _ in .init(screen: \(path("screen")), screenTwin: \(path("screenTwin"))) }))"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(output: output, modules: modules),
			probes: [
				DifferentialValueProbe(name: "screen", expression: "\(root).detailBuilder.instantiate().screen.host.instance.hole"),
				DifferentialValueProbe(name: "screenTwin", expression: "\(root).detailBuilder.instantiate().screenTwin.host.instance.hole"),
				DifferentialValueProbe(name: "screen built again", expression: "\(root).detailBuilder.instantiate().screen.host.instance.loopBuilder.instantiate().host.instance.hole"),
				DifferentialValueProbe(name: "screenTwin built again", expression: "\(root).detailBuilder.instantiate().screenTwin.host.instance.loopBuilder.instantiate().host.instance.hole"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe screen
		AnyHole
		  value: HoleMarker
		    name: String "screen"
		probe screenTwin
		AnyHole
		  value: HoleMarker
		    name: String "screenTwin"
		probe screen built again
		AnyHole
		  value: HoleMarker
		    name: String "screen"
		probe screenTwin built again
		AnyHole
		  value: HoleMarker
		    name: String "screenTwin"

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsHostsFunctionTheStructOfEachParentsRoute_whenSendableFunctionBuildsParentsThatEnterSendableCycleAboveHole() async throws {
		// `Detail`’s `@Sendable` function builds `Mid` and `MidTwin`, each handed the struct of its own route, and each enters
		// `Host`’s function, shared by both: each call hands a closure that makes `Host`’s member call on the struct its own
		// function was handed, which that function therefore takes.
		let (output, reports) = try await mockOfRoot(feed: Self.holeBeneathTwoEntriesFeed, app: Self.sendableFunctionBuildingTwoEntriesApp)
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    nonisolated public enum SafeDIMockScope_HoleFill_AnyHole {
		        nonisolated public enum Host_Scope {
		            nonisolated public struct hole_Values {
		                public let loopBuilder: SendableInstantiator<Loop>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let hole: (hole_Values) -> __safeDI_Built

		                public init(hole: @escaping (hole_Values) -> __safeDI_Built) {
		                    self.hole = hole
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(hole: { _ in __safeDI_builder() })
		                }
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableMockScope_HoleFill_AnyHole {
		        nonisolated public struct detailBuilder_Sendable_Values: Sendable {}

		        nonisolated public enum Detail_Scope {
		            nonisolated public struct mid_Sendable_Values: Sendable {}

		            nonisolated public struct midTwin_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let mid_Sendable: @Sendable (mid_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.Mid_Scope.__safeDI_Builder<__safeDI_Built>
		                public let midTwin_Sendable: @Sendable (midTwin_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.MidTwin_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(mid_Sendable: @escaping @Sendable (mid_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.Mid_Scope.__safeDI_Builder<__safeDI_Built>, midTwin_Sendable: @escaping @Sendable (midTwin_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.MidTwin_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.mid_Sendable = mid_Sendable
		                    self.midTwin_Sendable = midTwin_Sendable
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(mid_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) }, midTwin_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum Mid_Scope {
		            nonisolated public struct hostBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let hostBuilder: @Sendable (hostBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(hostBuilder: @escaping @Sendable (hostBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.hostBuilder = hostBuilder
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(hostBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum MidTwin_Scope {
		            nonisolated public struct hostBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let hostBuilder: @Sendable (hostBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(hostBuilder: @escaping @Sendable (hostBuilder_Values) -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.hostBuilder = hostBuilder
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(hostBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let detailBuilder_Sendable: @Sendable (detailBuilder_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.Detail_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(detailBuilder_Sendable: @escaping @Sendable (detailBuilder_Sendable_Values) -> SafeDISendableMockScope_HoleFill_AnyHole.Detail_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.detailBuilder_Sendable = detailBuilder_Sendable
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                self.init(detailBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            detailBuilder: __safeDI_App_Detail_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detailBuilder: detailBuilder
		            )
		        }

		        public var detailBuilder: __safeDI_App_Detail_MockConfiguration { __safeDI_storage.detailBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                detailBuilder: __safeDI_App_Detail_MockConfiguration
		            ) {
		                self.detailBuilder = detailBuilder
		            }

		            let detailBuilder: __safeDI_App_Detail_MockConfiguration
		        }
		    }

		    public static func mock(
		        holeFill_AnyHoleSendableBuilder: @escaping @Sendable () -> AnyHole,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(holeFill_AnyHoleSendableBuilder: .init(__safeDI_noScope: holeFill_AnyHoleSendableBuilder), safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        holeFill_AnyHoleSendableBuilder __safeDI_holeFill_AnyHoleSendableBuilder: Root.SafeDISendableMockScope_HoleFill_AnyHole.__safeDI_Builder<AnyHole>,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_detailBuilder__detailBuilder_mid_safeDIBuilder = safeDIOverrides.detailBuilder.mid.safeDIBuilder
		        let __safeDI_detailBuilder__detailBuilder_mid_hostBuilder = safeDIOverrides.detailBuilder.mid.hostBuilder
		        let __safeDI_detailBuilder__detailBuilder_midTwin_safeDIBuilder = safeDIOverrides.detailBuilder.midTwin.safeDIBuilder
		        let __safeDI_detailBuilder__detailBuilder_midTwin_hostBuilder = safeDIOverrides.detailBuilder.midTwin.hostBuilder
		        let __safeDI_detailBuilder__safeDIBuilder = safeDIOverrides.detailBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_mid(__safeDI_holeFill_AnyHoleSendableBuilder_mid_Sendable: SafeDISendableMockScope_HoleFill_AnyHole.Mid_Scope.__safeDI_Builder<AnyHole>) -> Mid {
		            let hostBuilder = SendableInstantiator<Host> { __safeDI_hostBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_detailBuilder__detailBuilder_mid_hostBuilder, nearestOfType: true), __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: { __safeDI_holeFill_AnyHoleSendableBuilder_mid_Sendable.hostBuilder(.init()) }) }
		            return Mid.__safeDI_init(hostBuilder: hostBuilder, safeDIBuilder: __safeDI_detailBuilder__detailBuilder_mid_safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_hostBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_Host_MockConfiguration>, __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: @escaping @Sendable () -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<AnyHole>) -> Host {
		            let __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder = __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route()
		            let loopBuilder = SendableInstantiator<Loop> { __safeDI_loopBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.loopBuilder), __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route) }
		            let hole: AnyHole = __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder.hole(SafeDIMockScope_HoleFill_AnyHole.Host_Scope.hole_Values(loopBuilder: loopBuilder))
		            return Host.__safeDI_init(hole: hole, loopBuilder: loopBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_loopBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_Loop_MockConfiguration>, __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: @escaping @Sendable () -> SafeDIMockScope_HoleFill_AnyHole.Host_Scope.__safeDI_Builder<AnyHole>) -> Loop {
		            let hostBuilder = SendableInstantiator<Host> { __safeDI_hostBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_Host_MockConfiguration(), nearestOfType: true), __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route) }
		            return Loop.__safeDI_init(hostBuilder: hostBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_midTwin(__safeDI_holeFill_AnyHoleSendableBuilder_midTwin_Sendable: SafeDISendableMockScope_HoleFill_AnyHole.MidTwin_Scope.__safeDI_Builder<AnyHole>) -> MidTwin {
		            let hostBuilder = SendableInstantiator<Host> { __safeDI_hostBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_detailBuilder__detailBuilder_midTwin_hostBuilder, nearestOfType: true), __safeDI_holeFill_AnyHoleSendableBuilder_hostBuilder_route: { __safeDI_holeFill_AnyHoleSendableBuilder_midTwin_Sendable.hostBuilder(.init()) }) }
		            return MidTwin.__safeDI_init(hostBuilder: hostBuilder, safeDIBuilder: __safeDI_detailBuilder__detailBuilder_midTwin_safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_detailBuilder() -> Detail {
		            let __safeDI_holeFill_AnyHoleSendableBuilder_detailBuilder_Sendable = __safeDI_holeFill_AnyHoleSendableBuilder.detailBuilder_Sendable(SafeDISendableMockScope_HoleFill_AnyHole.detailBuilder_Sendable_Values())
		            let __safeDI_holeFill_AnyHoleSendableBuilder_mid_Sendable = __safeDI_holeFill_AnyHoleSendableBuilder_detailBuilder_Sendable.mid_Sendable(SafeDISendableMockScope_HoleFill_AnyHole.Detail_Scope.mid_Sendable_Values())
		            let mid: Mid = __safeDI_mid(__safeDI_holeFill_AnyHoleSendableBuilder_mid_Sendable: __safeDI_holeFill_AnyHoleSendableBuilder_mid_Sendable)
		            let __safeDI_holeFill_AnyHoleSendableBuilder_midTwin_Sendable = __safeDI_holeFill_AnyHoleSendableBuilder_detailBuilder_Sendable.midTwin_Sendable(SafeDISendableMockScope_HoleFill_AnyHole.Detail_Scope.midTwin_Sendable_Values())
		            let midTwin: MidTwin = __safeDI_midTwin(__safeDI_holeFill_AnyHoleSendableBuilder_midTwin_Sendable: __safeDI_holeFill_AnyHoleSendableBuilder_midTwin_Sendable)
		            return Detail.__safeDI_init(mid: mid, midTwin: midTwin, safeDIBuilder: __safeDI_detailBuilder__safeDIBuilder)
		        }
		        let detailBuilder = SendableInstantiator<Detail>(__safeDI_detailBuilder)
		        return Root(detailBuilder: detailBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_0E9C49F3E0FFE231 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Loop` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Loop_MockConfiguration: Sendable {
		    public init(
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Loop)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    /// Overrides how `Loop` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Loop)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Loop)?
		        ) {
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Loop)?
		    }
		}

		extension Loop {
		    static func __safeDI_init(hostBuilder: SendableInstantiator<Host>, safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Loop)?) -> Loop {
		        if let safeDIBuilder { safeDIBuilder(hostBuilder) } else { Loop(hostBuilder: hostBuilder) }
		    }
		}

		/// Configuration for how `Host` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Host_MockConfiguration: Sendable {
		    public init(
		        loopBuilder: __safeDI_App_Loop_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (AnyHole, SendableInstantiator<Loop>) -> Host)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            loopBuilder: loopBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var loopBuilder: __safeDI_App_Loop_MockConfiguration { __safeDI_storage.loopBuilder }
		    /// Overrides how `Host` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (AnyHole, SendableInstantiator<Loop>) -> Host)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            loopBuilder: __safeDI_App_Loop_MockConfiguration,
		            safeDIBuilder: (@Sendable (AnyHole, SendableInstantiator<Loop>) -> Host)?
		        ) {
		            self.loopBuilder = loopBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let loopBuilder: __safeDI_App_Loop_MockConfiguration
		        let safeDIBuilder: (@Sendable (AnyHole, SendableInstantiator<Loop>) -> Host)?
		    }
		}

		extension Host {
		    static func __safeDI_init(hole: AnyHole, loopBuilder: SendableInstantiator<Loop>, safeDIBuilder: (@Sendable (AnyHole, SendableInstantiator<Loop>) -> Host)?) -> Host {
		        if let safeDIBuilder { safeDIBuilder(hole, loopBuilder) } else { Host(hole: hole, loopBuilder: loopBuilder) }
		    }
		}

		/// Configuration for how `Mid` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Mid_MockConfiguration: Sendable {
		    public init(
		        hostBuilder: __safeDI_App_Host_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Mid)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            hostBuilder: hostBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var hostBuilder: __safeDI_App_Host_MockConfiguration { __safeDI_storage.hostBuilder }
		    /// Overrides how `Mid` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Mid)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            hostBuilder: __safeDI_App_Host_MockConfiguration,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Mid)?
		        ) {
		            self.hostBuilder = hostBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let hostBuilder: __safeDI_App_Host_MockConfiguration
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Mid)?
		    }
		}

		extension Mid {
		    static func __safeDI_init(hostBuilder: SendableInstantiator<Host>, safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> Mid)?) -> Mid {
		        if let safeDIBuilder { safeDIBuilder(hostBuilder) } else { Mid(hostBuilder: hostBuilder) }
		    }
		}

		/// Configuration for how `MidTwin` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_MidTwin_MockConfiguration: Sendable {
		    public init(
		        hostBuilder: __safeDI_App_Host_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> MidTwin)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            hostBuilder: hostBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var hostBuilder: __safeDI_App_Host_MockConfiguration { __safeDI_storage.hostBuilder }
		    /// Overrides how `MidTwin` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> MidTwin)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            hostBuilder: __safeDI_App_Host_MockConfiguration,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> MidTwin)?
		        ) {
		            self.hostBuilder = hostBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let hostBuilder: __safeDI_App_Host_MockConfiguration
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> MidTwin)?
		    }
		}

		extension MidTwin {
		    static func __safeDI_init(hostBuilder: SendableInstantiator<Host>, safeDIBuilder: (@Sendable (SendableInstantiator<Host>) -> MidTwin)?) -> MidTwin {
		        if let safeDIBuilder { safeDIBuilder(hostBuilder) } else { MidTwin(hostBuilder: hostBuilder) }
		    }
		}

		/// Configuration for how `Detail` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Detail_MockConfiguration: Sendable {
		    public init(
		        mid: __safeDI_App_Mid_MockConfiguration = .init(),
		        midTwin: __safeDI_App_MidTwin_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (Mid, MidTwin) -> Detail)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            mid: mid,
		            midTwin: midTwin,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var mid: __safeDI_App_Mid_MockConfiguration { __safeDI_storage.mid }
		    public var midTwin: __safeDI_App_MidTwin_MockConfiguration { __safeDI_storage.midTwin }
		    /// Overrides how `Detail` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Mid, MidTwin) -> Detail)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            mid: __safeDI_App_Mid_MockConfiguration,
		            midTwin: __safeDI_App_MidTwin_MockConfiguration,
		            safeDIBuilder: (@Sendable (Mid, MidTwin) -> Detail)?
		        ) {
		            self.mid = mid
		            self.midTwin = midTwin
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let mid: __safeDI_App_Mid_MockConfiguration
		        let midTwin: __safeDI_App_MidTwin_MockConfiguration
		        let safeDIBuilder: (@Sendable (Mid, MidTwin) -> Detail)?
		    }
		}

		extension Detail {
		    static func __safeDI_init(mid: Mid, midTwin: MidTwin, safeDIBuilder: (@Sendable (Mid, MidTwin) -> Detail)?) -> Detail {
		        if let safeDIBuilder { safeDIBuilder(mid, midTwin) } else { Detail(mid: mid, midTwin: midTwin) }
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachParentsHoleWithItsOwnRoutesBuilder_whenSendableFunctionBuildsParentsThatEnterSendableCycleAboveHole() async throws {
		// `Mid`’s host, and the host its loop enters again, hold the hole `Mid`’s route builds, and `MidTwin`’s the one
		// `MidTwin`’s route builds.
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": Self.holeBeneathTwoEntriesFeed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + Self.sendableFunctionBuildingTwoEntriesApp], dependencies: ["Feed"]),
		]
		var filesMade = [URL]()
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
		filesToDelete += filesMade
		func route(_ name: String) -> String {
			"{ _ in .init(__safeDI_noScope: { AnyHole(HoleMarker(\"\(name)\")) }) }"
		}
		let detail = "Root.__safeDI_mock(holeFill_AnyHoleSendableBuilder: .init(detailBuilder_Sendable: { _ in .init(mid_Sendable: \(route("mid")), midTwin_Sendable: \(route("midTwin"))) })).detailBuilder.instantiate()"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(output: output, modules: modules),
			probes: [
				DifferentialValueProbe(name: "mid", expression: "\(detail).mid.hostBuilder.instantiate().hole"),
				DifferentialValueProbe(name: "midTwin", expression: "\(detail).midTwin.hostBuilder.instantiate().hole"),
				DifferentialValueProbe(name: "mid entered again", expression: "\(detail).mid.hostBuilder.instantiate().loopBuilder.instantiate().hostBuilder.instantiate().hole"),
				DifferentialValueProbe(name: "midTwin entered again", expression: "\(detail).midTwin.hostBuilder.instantiate().loopBuilder.instantiate().hostBuilder.instantiate().hole"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe mid
		AnyHole
		  value: HoleMarker
		    name: String "mid"
		probe midTwin
		AnyHole
		  value: HoleMarker
		    name: String "midTwin"
		probe mid entered again
		AnyHole
		  value: HoleMarker
		    name: String "mid"
		probe midTwin entered again
		AnyHole
		  value: HoleMarker
		    name: String "midTwin"

		""")
	}

	/// A `Feed` whose `@Sendable` cycle of `Host` and `Loop` holds a hole: `Host`’s function holds the hole and builds
	/// `Loop`, whose lazily held `Host` closes the cycle, and `MidTwin`, a public mock, enters it at `Loop`.
	private static let holeBeneathSendableCycleEnteredAtLoopFeed = """
	import SafeDI

	public protocol HoleProtocol: Sendable {}

	public struct AnyHole: HoleProtocol {
	    public init(_ value: any HoleProtocol) {
	        self.value = value
	    }

	    public let value: any HoleProtocol
	}

	public struct HoleMarker: HoleProtocol {
	    public init(_ name: String) {
	        self.name = name
	    }

	    public let name: String
	}

	@Instantiable
	public final class Host: Instantiable, @unchecked Sendable {
	    public init(hole: AnyHole, loopBuilder: SendableInstantiator<Loop>) {
	        self.hole = hole
	        self.loopBuilder = loopBuilder
	    }

	    @Instantiated(fulfilledByType: "HoleFill", erasedToConcreteExistential: true) public let hole: AnyHole
	    @Instantiated public let loopBuilder: SendableInstantiator<Loop>
	}

	@Instantiable
	public final class Loop: Instantiable, @unchecked Sendable {
	    public init(host: LazilyInstantiated<Host>) {
	        self.host = host
	    }

	    @Instantiated public let host: LazilyInstantiated<Host>
	}

	@Instantiable(generateMock: .public)
	public final class MidTwin: Instantiable, @unchecked Sendable {
	    public init(loopBuilder: SendableInstantiator<Loop>) {
	        self.loopBuilder = loopBuilder
	    }

	    @Instantiated public let loopBuilder: SendableInstantiator<Loop>
	}
	"""

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_refusesSendable_whenOneParentEntersSendableCycleAboveHoleAtHostAndAnotherAtLoop() async {
		// `Detail` enters the cycle at `Host`, whose function holds the hole, and `MidTwin` at `Loop`, which only hands the
		// places on: `Loop`’s function would make the member call on `MidTwin`’s route that no body hands it, and `Host`’s
		// would read `Detail`’s route for the host `MidTwin`’s loop builds, so the world stays refused.
		let messages = await errorMessagesOfMockOfRoot(
			feed: Self.holeBeneathSendableCycleEnteredAtLoopFeed,
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(detailBuilder: Instantiator<Detail>) {
			        self.detailBuilder = detailBuilder
			    }

			    @Instantiated let detailBuilder: Instantiator<Detail>
			}

			@Instantiable
			public final class Detail: Instantiable, @unchecked Sendable {
			    public init(host: LazilyInstantiated<Host>, midTwin: MidTwin) {
			        self.host = host
			        self.midTwin = midTwin
			    }

			    @Instantiated let host: LazilyInstantiated<Host>
			    @Instantiated let midTwin: MidTwin
			}
			""",
		)
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: mock built after records refused (sendable). Please file an issue with this graph."])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachRoutesHoleWithItsOwnBuilder_whenParentHoldsSendableBuildersOfBothMembersOfCycleOverHole() async throws {
		// `Detail` builds `Loop` and `Host`, the two members of a `@Sendable` cycle over a hole, each with a `@Sendable`
		// builder of its own: the `Host` each builder builds holds the hole of that builder’s route.
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": """
			import SafeDI

			public protocol HoleProtocol: Sendable {}

			public struct AnyHole: HoleProtocol {
			    public init(_ value: any HoleProtocol) {
			        self.value = value
			    }

			    public let value: any HoleProtocol
			}

			public struct HoleMarker: HoleProtocol {
			    public init(_ name: String) {
			        self.name = name
			    }

			    public let name: String
			}

			@Instantiable
			public final class Host: Instantiable, @unchecked Sendable {
			    public init(hole: AnyHole, loopBuilder: SendableInstantiator<Loop>) {
			        self.hole = hole
			        self.loopBuilder = loopBuilder
			    }

			    @Instantiated(fulfilledByType: "HoleFill", erasedToConcreteExistential: true) public let hole: AnyHole
			    @Instantiated public let loopBuilder: SendableInstantiator<Loop>
			}

			@Instantiable
			public final class Loop: Instantiable, @unchecked Sendable {
			    public init(host: Instantiator<Host>) {
			        self.host = host
			    }

			    @Instantiated public let host: Instantiator<Host>
			}
			"""]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": """
			import Feed
			import SafeDI

			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(detailBuilder: Instantiator<Detail>) {
			        self.detailBuilder = detailBuilder
			    }

			    @Instantiated let detailBuilder: Instantiator<Detail>
			}

			@Instantiable
			public final class Detail: Instantiable, @unchecked Sendable {
			    public init(loopBuilder: SendableInstantiator<Loop>, hostBuilder: SendableInstantiator<Host>) {
			        self.loopBuilder = loopBuilder
			        self.hostBuilder = hostBuilder
			    }

			    @Instantiated let loopBuilder: SendableInstantiator<Loop>
			    @Instantiated let hostBuilder: SendableInstantiator<Host>
			}
			"""], dependencies: ["Feed"]),
		]
		var filesMade = [URL]()
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
		filesToDelete += filesMade
		func route(_ name: String) -> String {
			"{ _ in .init(__safeDI_noScope: { AnyHole(HoleMarker(\"\(name)\")) }) }"
		}
		let routes = ".init(loopBuilder: { _ in .init(host: \(route("loop"))) }, hostBuilder: \(route("host")), hostBuilder_Sendable: { _ in .init(loopBuilder: { _ in .init(host: \(route("hostLoop"))) }) })"
		let detail = "Root.__safeDI_mock(holeFill_AnyHoleSendableBuilder: .init(detailBuilder_Sendable: { _ in \(routes) })).detailBuilder.instantiate()"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(output: output, modules: modules),
			probes: [
				DifferentialValueProbe(name: "host", expression: "\(detail).hostBuilder.instantiate().hole"),
				DifferentialValueProbe(name: "loop", expression: "\(detail).loopBuilder.instantiate().host.instantiate().hole"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe host
		AnyHole
		  value: HoleMarker
		    name: String "host"
		probe loop
		AnyHole
		  value: HoleMarker
		    name: String "loop"

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutFromNodeRecords_whenNodeBeneathSendableFunctionStartingExtractionTakesPlacesItDoesNot() async throws {
		// `Holder`’s `@Sendable` function starts an extraction off every cycle and enters no place, so its body reads the
		// extraction’s locals, while `Model`, beneath it, takes the places. `Holder`’s body has no configuration of `Model`
		// to hand it with them, so the extraction binds `Model`’s whole configuration, which `Holder`’s body hands it.
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(receivesSession: false),
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(first: First) {
			        self.first = first
			    }

			    @Instantiated let first: First
			}

			@Instantiable
			public final class First: Instantiable {
			    public init(holder: SendableLazilyInstantiated<Holder>) {
			        self.holder = holder
			    }

			    @Instantiated let holder: SendableLazilyInstantiated<Holder>
			}

			@Instantiable
			public final class Holder: Instantiable, Sendable {
			    public init(model: Model) {
			        self.model = model
			    }

			    @Instantiated let model: Model
			}

			@Instantiable
			public final class Model: Instantiable, Sendable {
			    public init(secondBuilder: SendableInstantiator<Second>, value: Int = 1) {
			        self.secondBuilder = secondBuilder
			        self.value = value
			    }

			    @Instantiated let secondBuilder: SendableInstantiator<Second>
			    let value: Int
			}

			@Instantiable
			public final class Second: Instantiable {
			    public init(model: Model) {
			        self.model = model
			    }

			    @Instantiated let model: Model
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            first: __safeDI_App_First_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                first: first
		            )
		        }

		        public var first: __safeDI_App_First_MockConfiguration { __safeDI_storage.first }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                first: __safeDI_App_First_MockConfiguration
		            ) {
		                self.first = first
		            }

		            let first: __safeDI_App_First_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let isLeftOut: Bool
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, isLeftOut: Bool, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                self.isLeftOut = isLeftOut
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            var isLeftOut = false
		            var leavingOut: __safeDI_Entered<Configuration> { .init(configuration: configuration, top: top, isLeftOut: true) }
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: place.isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), isLeftOut: false, above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_holder(__safeDI_holder__safeDIBuilder: (@Sendable (Model) -> Holder)?, __safeDI_holder__first_holder_model: __safeDI_App_Model_MockConfiguration) -> Holder {
		            let model: Model = __safeDI_model(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_holder__first_holder_model))
		            return Holder.__safeDI_init(model: model, safeDIBuilder: __safeDI_holder__safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_model(__safeDI_entered: __safeDI_Entered<__safeDI_App_Model_MockConfiguration>) -> Model {
		            let secondBuilder = SendableInstantiator<Second> { __safeDI_secondBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? __safeDI_App_Second_MockConfiguration() : __safeDI_entered.configuration.secondBuilder)) }
		            return Model.__safeDI_init(secondBuilder: secondBuilder, value: __safeDI_entered.configuration.value(), safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_secondBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_Second_MockConfiguration>) -> Second {
		            let model: Model = __safeDI_model(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, __safeDI_App_Model_MockConfiguration()))
		            return Second.__safeDI_init(model: model, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_first(safeDIOverrides: __safeDI_App_First_MockConfiguration) -> First {
		            let __safeDI_holder__first_holder_model = safeDIOverrides.holder.model
		            let __safeDI_holder__safeDIBuilder = safeDIOverrides.holder.safeDIBuilder
		            let holder = SendableLazilyInstantiated<Holder> {
		                __safeDI_holder(__safeDI_holder__safeDIBuilder: __safeDI_holder__safeDIBuilder, __safeDI_holder__first_holder_model: __safeDI_holder__first_holder_model)
		            }
		            return First.__safeDI_init(holder: holder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let first: First = __safeDI_first(safeDIOverrides: safeDIOverrides.first)
		        return Root(first: first)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Second` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Second_MockConfiguration: Sendable {
		    public init(
		        _ safeDIBuilder: (@Sendable (Model) -> Second)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    /// Overrides how `Second` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Model) -> Second)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            safeDIBuilder: (@Sendable (Model) -> Second)?
		        ) {
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let safeDIBuilder: (@Sendable (Model) -> Second)?
		    }
		}

		extension Second {
		    static func __safeDI_init(model: Model, safeDIBuilder: (@Sendable (Model) -> Second)?) -> Second {
		        if let safeDIBuilder { safeDIBuilder(model) } else { Second(model: model) }
		    }
		}

		/// Configuration for how `Model` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Model_MockConfiguration: Sendable {
		    public init(
		        secondBuilder: __safeDI_App_Second_MockConfiguration = .init(),
		        value: @autoclosure @escaping @Sendable () -> Int? = nil,
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Second>, Int) -> Model)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            secondBuilder: secondBuilder,
		            value: value,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var secondBuilder: __safeDI_App_Second_MockConfiguration { __safeDI_storage.secondBuilder }
		    /// `nil` keeps the default of `Model`’s `value`.
		    public var value: @Sendable () -> Int? { __safeDI_storage.value }
		    /// Overrides how `Model` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Second>, Int) -> Model)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            secondBuilder: __safeDI_App_Second_MockConfiguration,
		            value: @escaping @Sendable () -> Int?,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Second>, Int) -> Model)?
		        ) {
		            self.secondBuilder = secondBuilder
		            self.value = value
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let secondBuilder: __safeDI_App_Second_MockConfiguration
		        let value: @Sendable () -> Int?
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Second>, Int) -> Model)?
		    }
		}

		extension Model {
		    static func __safeDI_init(secondBuilder: SendableInstantiator<Second>, value: Int?, safeDIBuilder: (@Sendable (SendableInstantiator<Second>, Int) -> Model)?) -> Model {
		        let value = value ?? (1)
		        return if let safeDIBuilder { safeDIBuilder(secondBuilder, value) } else { Model(secondBuilder: secondBuilder, value: value) }
		    }
		}

		/// Configuration for how `Holder` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Holder_MockConfiguration: Sendable {
		    public init(
		        model: __safeDI_App_Model_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (Model) -> Holder)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            model: model,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var model: __safeDI_App_Model_MockConfiguration { __safeDI_storage.model }
		    /// Overrides how `Holder` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Model) -> Holder)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            model: __safeDI_App_Model_MockConfiguration,
		            safeDIBuilder: (@Sendable (Model) -> Holder)?
		        ) {
		            self.model = model
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let model: __safeDI_App_Model_MockConfiguration
		        let safeDIBuilder: (@Sendable (Model) -> Holder)?
		    }
		}

		extension Holder {
		    static func __safeDI_init(model: Model, safeDIBuilder: (@Sendable (Model) -> Holder)?) -> Holder {
		        if let safeDIBuilder { safeDIBuilder(model) } else { Holder(model: model) }
		    }
		}

		/// Configuration for how `First` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_First_MockConfiguration {
		    public init(
		        holder: __safeDI_App_Holder_MockConfiguration = .init(),
		        _ safeDIBuilder: ((SendableLazilyInstantiated<Holder>) -> First)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            holder: holder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var holder: __safeDI_App_Holder_MockConfiguration { __safeDI_storage.holder }
		    /// Overrides how `First` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((SendableLazilyInstantiated<Holder>) -> First)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            holder: __safeDI_App_Holder_MockConfiguration,
		            safeDIBuilder: ((SendableLazilyInstantiated<Holder>) -> First)?
		        ) {
		            self.holder = holder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let holder: __safeDI_App_Holder_MockConfiguration
		        let safeDIBuilder: ((SendableLazilyInstantiated<Holder>) -> First)?
		    }
		}

		extension First {
		    static func __safeDI_init(holder: SendableLazilyInstantiated<Holder>, safeDIBuilder: ((SendableLazilyInstantiated<Holder>) -> First)?) -> First {
		        if let safeDIBuilder { safeDIBuilder(holder) } else { First(holder: holder) }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsCallsOverridesWhole_whenRootBuildsCallOfPublicMockTakingDefaultValuedParameterInSendableFunction() async throws {
		// `Root`’s public mock builds the call of `Screen`’s public mock in a `@Sendable` function. `mock()`’s own overrides
		// hold the call’s override as a `@Sendable` closure, which the function reads whole: `Screen`’s default-valued
		// `stamp` is no field of that override, which builds `Screen`, so no local reads it.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public struct Stamp: Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable, Sendable {
			    init(stamp: Stamp = Stamp()) {
			        self.stamp = stamp
			    }

			    let stamp: Stamp
			}
			""",
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, Sendable {
			    init(screenBuilder: SendableInstantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let screenBuilder: SendableInstantiator<Screen>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            screenBuilder: (@Sendable () -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder
		            )
		        }

		        public var screenBuilder: (@Sendable () -> Screen)? { __safeDI_storage.screenBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: (@Sendable () -> Screen)?
		            ) {
		                self.screenBuilder = screenBuilder
		            }

		            let screenBuilder: (@Sendable () -> Screen)?
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Screen.__safeDI_Screen_mock_0558899C30106948.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let __safeDI_screenBuilder__safeDIBuilder = safeDIOverrides.screenBuilder
		        @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		            if let safeDIBuilder = __safeDI_screenBuilder__safeDIBuilder { safeDIBuilder() } else { Screen.__safeDI_mock() }
		        }
		        let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		        return Root(screenBuilder: screenBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilForValueOnlyIfAvailable_whenRootBuildsCallOfPublicMockReceivingItInSendableFunction() async throws {
		// `Root` builds `Cache` in a `SendableInstantiator`'s `@Sendable` function, and `Cache`'s public mock takes `filter`,
		// which nothing in `Root`'s world fulfills: the call passes `nil` inside the function, which could not capture an
		// override, as 2.4.5 does, while `Log` outside it reads `mock()`'s override of `token`.
		let (output, reports) = try await mockOfRoot(
			feed: """
			import SafeDI

			public protocol FilterProtocol {}
			public final class Token {}

			@Instantiable(generateMock: .public)
			public struct Cache: Instantiable {
			    package init(tokenCache: TokenCache) {
			        self.tokenCache = tokenCache
			    }

			    @Instantiated let tokenCache: TokenCache
			}

			@Instantiable
			package struct TokenCache: Instantiable {
			    package init(filter: (any FilterProtocol)?) {
			        self.filter = filter
			    }

			    @Received(onlyIfAvailable: true) let filter: (any FilterProtocol)?
			}
			""",
			app: """
			@Instantiable
			public struct Log: Instantiable {
			    public init(token: Token?) {
			        self.token = token
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			}

			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(cacheBuilder: SendableInstantiator<Cache>, log: Log) {
			        self.cacheBuilder = cacheBuilder
			        self.log = log
			    }

			    @Instantiated let cacheBuilder: SendableInstantiator<Cache>
			    @Instantiated let log: Log
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cacheBuilder: (@Sendable () -> Cache.SafeDIOverrides)? = nil,
		            log: ((Token?) -> Log)? = nil,
		            token: Token? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cacheBuilder: cacheBuilder,
		                log: log
		            )
		            self.token = token
		        }

		        var cacheBuilder: (@Sendable () -> Cache.SafeDIOverrides)? { __safeDI_storage.cacheBuilder }
		        var log: ((Token?) -> Log)? { __safeDI_storage.log }
		        let token: Token?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cacheBuilder: (@Sendable () -> Cache.SafeDIOverrides)?,
		                log: ((Token?) -> Log)?
		            ) {
		                self.cacheBuilder = cacheBuilder
		                self.log = log
		            }

		            let cacheBuilder: (@Sendable () -> Cache.SafeDIOverrides)?
		            let log: ((Token?) -> Log)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let token: Token? = safeDIOverrides.token
		        _ = Cache.__safeDI_Cache_mock_215B449271BCAB93.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let __safeDI_cacheBuilder__safeDIBuilder = safeDIOverrides.cacheBuilder
		        @Sendable nonisolated func __safeDI_cacheBuilder() -> Cache {
		            Cache.__safeDI_mock(filter: nil, safeDIOverrides: __safeDI_cacheBuilder__safeDIBuilder?() ?? .init())
		        }
		        let cacheBuilder = SendableInstantiator<Cache>(__safeDI_cacheBuilder)
		        let log = if let safeDIBuilder = safeDIOverrides.log { safeDIBuilder(token) } else { Log(token: token) }
		        return Root(cacheBuilder: cacheBuilder, log: log)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutFromNodeRecords_whenNodeBeneathSendableFunctionStartingExtractionIsReachedFromTwoStartsOnCycle() async throws {
		// `Root`’s public mock builds `First` and `Second` in `@Sendable` functions. `First` builds `Model`, whose
		// `secondBuilder` closes the cycle `Second` → `Model` → `Second` that `Second`’s lazy `model` enters, so `Model` is
		// built beneath both extractions and takes the places that cycle enters, while `First`’s start does not. Each
		// extraction hands `Model` what it reads, so the mock compiles and gives 2.4.5’s values.
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(receivesSession: false),
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, Sendable {
			    init(secondBuilder: SendableInstantiator<Second>, firstBuilder: SendableInstantiator<First>) {
			        self.secondBuilder = secondBuilder
			        self.firstBuilder = firstBuilder
			    }

			    @Instantiated let secondBuilder: SendableInstantiator<Second>
			    @Instantiated let firstBuilder: SendableInstantiator<First>
			}

			@Instantiable
			public final class First: Instantiable, Sendable {
			    public init(model: Model) {
			        self.model = model
			    }

			    @Instantiated let model: Model
			}

			@Instantiable
			public final class Second: Instantiable, Sendable {
			    public init(model: SendableLazilyInstantiated<Model>) {
			        self.model = model
			    }

			    @Instantiated let model: SendableLazilyInstantiated<Model>
			}

			@Instantiable
			public final class Model: Instantiable, Sendable {
			    public init(secondBuilder: SendableInstantiator<Second>) {
			        self.secondBuilder = secondBuilder
			    }

			    @Instantiated let secondBuilder: SendableInstantiator<Second>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            secondBuilder: __safeDI_App_Second_MockConfiguration = .init(),
		            firstBuilder: __safeDI_App_First_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                secondBuilder: secondBuilder,
		                firstBuilder: firstBuilder
		            )
		        }

		        public var secondBuilder: __safeDI_App_Second_MockConfiguration { __safeDI_storage.secondBuilder }
		        public var firstBuilder: __safeDI_App_First_MockConfiguration { __safeDI_storage.firstBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                secondBuilder: __safeDI_App_Second_MockConfiguration,
		                firstBuilder: __safeDI_App_First_MockConfiguration
		            ) {
		                self.secondBuilder = secondBuilder
		                self.firstBuilder = firstBuilder
		            }

		            let secondBuilder: __safeDI_App_Second_MockConfiguration
		            let firstBuilder: __safeDI_App_First_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_secondBuilder__overrides = safeDIOverrides.secondBuilder
		        @Sendable nonisolated func __safeDI_secondBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_Second_MockConfiguration>) -> Second {
		            let model = SendableLazilyInstantiated<Model> { __safeDI_model(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_App_Model_MockConfiguration())) }
		            return Second.__safeDI_init(model: model, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_model(__safeDI_entered: __safeDI_Entered<__safeDI_App_Model_MockConfiguration>) -> Model {
		            let secondBuilder = SendableInstantiator<Second> { __safeDI_secondBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.secondBuilder)) }
		            return Model.__safeDI_init(secondBuilder: secondBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let secondBuilder = SendableInstantiator<Second> { __safeDI_secondBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_secondBuilder__overrides)) }
		        let __safeDI_firstBuilder__firstBuilder_model = safeDIOverrides.firstBuilder.model
		        let __safeDI_firstBuilder__safeDIBuilder = safeDIOverrides.firstBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_firstBuilder() -> First {
		            let model: Model = __safeDI_model(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_firstBuilder__firstBuilder_model))
		            return First.__safeDI_init(model: model, safeDIBuilder: __safeDI_firstBuilder__safeDIBuilder)
		        }
		        let firstBuilder = SendableInstantiator<First>(__safeDI_firstBuilder)
		        return Root(secondBuilder: secondBuilder, firstBuilder: firstBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Model` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Model_MockConfiguration: Sendable {
		    public init(
		        secondBuilder: __safeDI_App_Second_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Second>) -> Model)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            secondBuilder: secondBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var secondBuilder: __safeDI_App_Second_MockConfiguration { __safeDI_storage.secondBuilder }
		    /// Overrides how `Model` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Second>) -> Model)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            secondBuilder: __safeDI_App_Second_MockConfiguration,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Second>) -> Model)?
		        ) {
		            self.secondBuilder = secondBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let secondBuilder: __safeDI_App_Second_MockConfiguration
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Second>) -> Model)?
		    }
		}

		extension Model {
		    static func __safeDI_init(secondBuilder: SendableInstantiator<Second>, safeDIBuilder: (@Sendable (SendableInstantiator<Second>) -> Model)?) -> Model {
		        if let safeDIBuilder { safeDIBuilder(secondBuilder) } else { Model(secondBuilder: secondBuilder) }
		    }
		}

		/// Configuration for how `Second` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Second_MockConfiguration: Sendable {
		    public init(
		        _ safeDIBuilder: (@Sendable (SendableLazilyInstantiated<Model>) -> Second)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    /// Overrides how `Second` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableLazilyInstantiated<Model>) -> Second)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            safeDIBuilder: (@Sendable (SendableLazilyInstantiated<Model>) -> Second)?
		        ) {
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let safeDIBuilder: (@Sendable (SendableLazilyInstantiated<Model>) -> Second)?
		    }
		}

		extension Second {
		    static func __safeDI_init(model: SendableLazilyInstantiated<Model>, safeDIBuilder: (@Sendable (SendableLazilyInstantiated<Model>) -> Second)?) -> Second {
		        if let safeDIBuilder { safeDIBuilder(model) } else { Second(model: model) }
		    }
		}

		/// Configuration for how `First` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_First_MockConfiguration: Sendable {
		    public init(
		        model: __safeDI_App_Model_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (Model) -> First)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            model: model,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var model: __safeDI_App_Model_MockConfiguration { __safeDI_storage.model }
		    /// Overrides how `First` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Model) -> First)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            model: __safeDI_App_Model_MockConfiguration,
		            safeDIBuilder: (@Sendable (Model) -> First)?
		        ) {
		            self.model = model
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let model: __safeDI_App_Model_MockConfiguration
		        let safeDIBuilder: (@Sendable (Model) -> First)?
		    }
		}

		extension First {
		    static func __safeDI_init(model: Model, safeDIBuilder: (@Sendable (Model) -> First)?) -> First {
		        if let safeDIBuilder { safeDIBuilder(model) } else { First(model: model) }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutFromNodeRecords_whenNodeTakingPlacesIsBuiltBeneathNodeBeneathExtractionStart() async throws {
		// As `mock_laysOutFromNodeRecords_whenNodeBeneathSendableFunctionStartingExtractionIsReachedFromTwoStartsOnCycle`, with
		// `Middle` between the start, `First`, and `Model`: the extraction binds `Model`’s configuration along the path
		// through `Middle`, whose body hands it with the places.
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(receivesSession: false),
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, Sendable {
			    init(secondBuilder: SendableInstantiator<Second>, firstBuilder: SendableInstantiator<First>) {
			        self.secondBuilder = secondBuilder
			        self.firstBuilder = firstBuilder
			    }

			    @Instantiated let secondBuilder: SendableInstantiator<Second>
			    @Instantiated let firstBuilder: SendableInstantiator<First>
			}

			@Instantiable
			public final class First: Instantiable, Sendable {
			    public init(middle: Middle) {
			        self.middle = middle
			    }

			    @Instantiated let middle: Middle
			}

			@Instantiable
			public final class Middle: Instantiable, Sendable {
			    public init(model: Model) {
			        self.model = model
			    }

			    @Instantiated let model: Model
			}

			@Instantiable
			public final class Second: Instantiable, Sendable {
			    public init(model: SendableLazilyInstantiated<Model>) {
			        self.model = model
			    }

			    @Instantiated let model: SendableLazilyInstantiated<Model>
			}

			@Instantiable
			public final class Model: Instantiable, Sendable {
			    public init(secondBuilder: SendableInstantiator<Second>) {
			        self.secondBuilder = secondBuilder
			    }

			    @Instantiated let secondBuilder: SendableInstantiator<Second>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            secondBuilder: __safeDI_App_Second_MockConfiguration = .init(),
		            firstBuilder: __safeDI_App_First_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                secondBuilder: secondBuilder,
		                firstBuilder: firstBuilder
		            )
		        }

		        public var secondBuilder: __safeDI_App_Second_MockConfiguration { __safeDI_storage.secondBuilder }
		        public var firstBuilder: __safeDI_App_First_MockConfiguration { __safeDI_storage.firstBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                secondBuilder: __safeDI_App_Second_MockConfiguration,
		                firstBuilder: __safeDI_App_First_MockConfiguration
		            ) {
		                self.secondBuilder = secondBuilder
		                self.firstBuilder = firstBuilder
		            }

		            let secondBuilder: __safeDI_App_Second_MockConfiguration
		            let firstBuilder: __safeDI_App_First_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_secondBuilder__overrides = safeDIOverrides.secondBuilder
		        @Sendable nonisolated func __safeDI_secondBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_Second_MockConfiguration>) -> Second {
		            let model = SendableLazilyInstantiated<Model> { __safeDI_model(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_App_Model_MockConfiguration())) }
		            return Second.__safeDI_init(model: model, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_model(__safeDI_entered: __safeDI_Entered<__safeDI_App_Model_MockConfiguration>) -> Model {
		            let secondBuilder = SendableInstantiator<Second> { __safeDI_secondBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.secondBuilder)) }
		            return Model.__safeDI_init(secondBuilder: secondBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let secondBuilder = SendableInstantiator<Second> { __safeDI_secondBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_secondBuilder__overrides)) }
		        let __safeDI_firstBuilder__firstBuilder_middle_safeDIBuilder = safeDIOverrides.firstBuilder.middle.safeDIBuilder
		        let __safeDI_firstBuilder__firstBuilder_middle_model = safeDIOverrides.firstBuilder.middle.model
		        let __safeDI_firstBuilder__safeDIBuilder = safeDIOverrides.firstBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_middle() -> Middle {
		            let model: Model = __safeDI_model(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_firstBuilder__firstBuilder_middle_model))
		            return Middle.__safeDI_init(model: model, safeDIBuilder: __safeDI_firstBuilder__firstBuilder_middle_safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_firstBuilder() -> First {
		            let middle: Middle = __safeDI_middle()
		            return First.__safeDI_init(middle: middle, safeDIBuilder: __safeDI_firstBuilder__safeDIBuilder)
		        }
		        let firstBuilder = SendableInstantiator<First>(__safeDI_firstBuilder)
		        return Root(secondBuilder: secondBuilder, firstBuilder: firstBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Model` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Model_MockConfiguration: Sendable {
		    public init(
		        secondBuilder: __safeDI_App_Second_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Second>) -> Model)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            secondBuilder: secondBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var secondBuilder: __safeDI_App_Second_MockConfiguration { __safeDI_storage.secondBuilder }
		    /// Overrides how `Model` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Second>) -> Model)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            secondBuilder: __safeDI_App_Second_MockConfiguration,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Second>) -> Model)?
		        ) {
		            self.secondBuilder = secondBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let secondBuilder: __safeDI_App_Second_MockConfiguration
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Second>) -> Model)?
		    }
		}

		extension Model {
		    static func __safeDI_init(secondBuilder: SendableInstantiator<Second>, safeDIBuilder: (@Sendable (SendableInstantiator<Second>) -> Model)?) -> Model {
		        if let safeDIBuilder { safeDIBuilder(secondBuilder) } else { Model(secondBuilder: secondBuilder) }
		    }
		}

		/// Configuration for how `Second` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Second_MockConfiguration: Sendable {
		    public init(
		        _ safeDIBuilder: (@Sendable (SendableLazilyInstantiated<Model>) -> Second)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    /// Overrides how `Second` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableLazilyInstantiated<Model>) -> Second)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            safeDIBuilder: (@Sendable (SendableLazilyInstantiated<Model>) -> Second)?
		        ) {
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let safeDIBuilder: (@Sendable (SendableLazilyInstantiated<Model>) -> Second)?
		    }
		}

		extension Second {
		    static func __safeDI_init(model: SendableLazilyInstantiated<Model>, safeDIBuilder: (@Sendable (SendableLazilyInstantiated<Model>) -> Second)?) -> Second {
		        if let safeDIBuilder { safeDIBuilder(model) } else { Second(model: model) }
		    }
		}

		/// Configuration for how `Middle` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Middle_MockConfiguration: Sendable {
		    public init(
		        model: __safeDI_App_Model_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (Model) -> Middle)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            model: model,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var model: __safeDI_App_Model_MockConfiguration { __safeDI_storage.model }
		    /// Overrides how `Middle` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Model) -> Middle)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            model: __safeDI_App_Model_MockConfiguration,
		            safeDIBuilder: (@Sendable (Model) -> Middle)?
		        ) {
		            self.model = model
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let model: __safeDI_App_Model_MockConfiguration
		        let safeDIBuilder: (@Sendable (Model) -> Middle)?
		    }
		}

		extension Middle {
		    static func __safeDI_init(model: Model, safeDIBuilder: (@Sendable (Model) -> Middle)?) -> Middle {
		        if let safeDIBuilder { safeDIBuilder(model) } else { Middle(model: model) }
		    }
		}

		/// Configuration for how `First` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_First_MockConfiguration: Sendable {
		    public init(
		        middle: __safeDI_App_Middle_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (Middle) -> First)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            middle: middle,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var middle: __safeDI_App_Middle_MockConfiguration { __safeDI_storage.middle }
		    /// Overrides how `First` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Middle) -> First)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            middle: __safeDI_App_Middle_MockConfiguration,
		            safeDIBuilder: (@Sendable (Middle) -> First)?
		        ) {
		            self.middle = middle
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let middle: __safeDI_App_Middle_MockConfiguration
		        let safeDIBuilder: (@Sendable (Middle) -> First)?
		    }
		}

		extension First {
		    static func __safeDI_init(middle: Middle, safeDIBuilder: (@Sendable (Middle) -> First)?) -> First {
		        if let safeDIBuilder { safeDIBuilder(middle) } else { First(middle: middle) }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPageItsConfigurationLocal_whenNodeReadingExtractionLocalsThatBuildsChildIsAlsoBuiltByParentTakingPlaces() async throws {
		// `Page` builds `Panel`, so it has a function. `First`’s `@Sendable` function starts an extraction that takes no
		// places, while `Second`, which the cycle `Second` → `Model` → `Second` enters, builds `Page` too and hands it its
		// configuration of the places. `Page`’s function reads the configuration each parent hands it: the extraction
		// binds `Page`’s configuration whole, as it binds `Model`’s, and `First`’s function hands that local.
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(receivesSession: false),
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, Sendable {
			    init(secondBuilder: SendableInstantiator<Second>, firstBuilder: SendableInstantiator<First>) {
			        self.secondBuilder = secondBuilder
			        self.firstBuilder = firstBuilder
			    }

			    @Instantiated let secondBuilder: SendableInstantiator<Second>
			    @Instantiated let firstBuilder: SendableInstantiator<First>
			}

			@Instantiable
			public final class First: Instantiable, Sendable {
			    public init(page: Page, model: Model) {
			        self.page = page
			        self.model = model
			    }

			    @Instantiated let page: Page
			    @Instantiated let model: Model
			}

			@Instantiable
			public final class Second: Instantiable, Sendable {
			    public init(page: Page, model: SendableLazilyInstantiated<Model>) {
			        self.page = page
			        self.model = model
			    }

			    @Instantiated let page: Page
			    @Instantiated let model: SendableLazilyInstantiated<Model>
			}

			@Instantiable
			public final class Model: Instantiable, Sendable {
			    public init(secondBuilder: SendableInstantiator<Second>) {
			        self.secondBuilder = secondBuilder
			    }

			    @Instantiated let secondBuilder: SendableInstantiator<Second>
			}

			@Instantiable
			public final class Page: Instantiable, Sendable {
			    public init(panel: Panel, model: Model) {
			        self.panel = panel
			        self.model = model
			    }

			    @Instantiated let panel: Panel
			    @Received let model: Model
			}

			@Instantiable
			public final class Panel: Instantiable, Sendable {
			    public init(model: Model) {
			        self.model = model
			    }

			    @Received let model: Model
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            secondBuilder: __safeDI_App_Second_MockConfiguration = .init(),
		            firstBuilder: __safeDI_App_First_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                secondBuilder: secondBuilder,
		                firstBuilder: firstBuilder
		            )
		        }

		        public var secondBuilder: __safeDI_App_Second_MockConfiguration { __safeDI_storage.secondBuilder }
		        public var firstBuilder: __safeDI_App_First_MockConfiguration { __safeDI_storage.firstBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                secondBuilder: __safeDI_App_Second_MockConfiguration,
		                firstBuilder: __safeDI_App_First_MockConfiguration
		            ) {
		                self.secondBuilder = secondBuilder
		                self.firstBuilder = firstBuilder
		            }

		            let secondBuilder: __safeDI_App_Second_MockConfiguration
		            let firstBuilder: __safeDI_App_First_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_secondBuilder__overrides = safeDIOverrides.secondBuilder
		        @Sendable nonisolated func __safeDI_secondBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_Second_MockConfiguration>) -> Second {
		            let model = SendableLazilyInstantiated<Model> { __safeDI_model(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_App_Model_MockConfiguration())) }
		            let page: Page = __safeDI_page(model: model, safeDIOverrides: __safeDI_entered.configuration.page)
		            return Second.__safeDI_init(page: page, model: model, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_model(__safeDI_entered: __safeDI_Entered<__safeDI_App_Model_MockConfiguration>) -> Model {
		            let secondBuilder = SendableInstantiator<Second> { __safeDI_secondBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.secondBuilder)) }
		            return Model.__safeDI_init(secondBuilder: secondBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_page(model: SendableLazilyInstantiated<Model>, safeDIOverrides: __safeDI_App_Page_MockConfiguration) -> Page {
		            let panel = if let safeDIBuilder = safeDIOverrides.panel { safeDIBuilder(model.instance) } else { Panel(model: model.instance) }
		            return Page.__safeDI_init(panel: panel, model: model.instance, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let secondBuilder = SendableInstantiator<Second> { __safeDI_secondBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_secondBuilder__overrides)) }
		        let __safeDI_firstBuilder__firstBuilder_page = safeDIOverrides.firstBuilder.page
		        let __safeDI_firstBuilder__firstBuilder_model = safeDIOverrides.firstBuilder.model
		        let __safeDI_firstBuilder__safeDIBuilder = safeDIOverrides.firstBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_page_(model: Model, safeDIOverrides: __safeDI_App_Page_MockConfiguration) -> Page {
		            let panel = if let safeDIBuilder = safeDIOverrides.panel { safeDIBuilder(model) } else { Panel(model: model) }
		            return Page.__safeDI_init(panel: panel, model: model, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_firstBuilder() -> First {
		            let model: Model = __safeDI_model(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_firstBuilder__firstBuilder_model))
		            let page: Page = __safeDI_page_(model: model, safeDIOverrides: __safeDI_firstBuilder__firstBuilder_page)
		            return First.__safeDI_init(page: page, model: model, safeDIBuilder: __safeDI_firstBuilder__safeDIBuilder)
		        }
		        let firstBuilder = SendableInstantiator<First>(__safeDI_firstBuilder)
		        return Root(secondBuilder: secondBuilder, firstBuilder: firstBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Model` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Model_MockConfiguration: Sendable {
		    public init(
		        secondBuilder: __safeDI_App_Second_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Second>) -> Model)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            secondBuilder: secondBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var secondBuilder: __safeDI_App_Second_MockConfiguration { __safeDI_storage.secondBuilder }
		    /// Overrides how `Model` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Second>) -> Model)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            secondBuilder: __safeDI_App_Second_MockConfiguration,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Second>) -> Model)?
		        ) {
		            self.secondBuilder = secondBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let secondBuilder: __safeDI_App_Second_MockConfiguration
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Second>) -> Model)?
		    }
		}

		extension Model {
		    static func __safeDI_init(secondBuilder: SendableInstantiator<Second>, safeDIBuilder: (@Sendable (SendableInstantiator<Second>) -> Model)?) -> Model {
		        if let safeDIBuilder { safeDIBuilder(secondBuilder) } else { Model(secondBuilder: secondBuilder) }
		    }
		}

		/// Configuration for how `Page` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Page_MockConfiguration: Sendable {
		    public init(
		        panel: (@Sendable (Model) -> Panel)? = nil,
		        _ safeDIBuilder: (@Sendable (Panel, Model) -> Page)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            panel: panel,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var panel: (@Sendable (Model) -> Panel)? { __safeDI_storage.panel }
		    /// Overrides how `Page` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Panel, Model) -> Page)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            panel: (@Sendable (Model) -> Panel)?,
		            safeDIBuilder: (@Sendable (Panel, Model) -> Page)?
		        ) {
		            self.panel = panel
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let panel: (@Sendable (Model) -> Panel)?
		        let safeDIBuilder: (@Sendable (Panel, Model) -> Page)?
		    }
		}

		extension Page {
		    static func __safeDI_init(panel: Panel, model: Model, safeDIBuilder: (@Sendable (Panel, Model) -> Page)?) -> Page {
		        if let safeDIBuilder { safeDIBuilder(panel, model) } else { Page(panel: panel, model: model) }
		    }
		}

		/// Configuration for how `Second` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Second_MockConfiguration: Sendable {
		    public init(
		        page: __safeDI_App_Page_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (Page, SendableLazilyInstantiated<Model>) -> Second)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            page: page,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var page: __safeDI_App_Page_MockConfiguration { __safeDI_storage.page }
		    /// Overrides how `Second` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Page, SendableLazilyInstantiated<Model>) -> Second)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            page: __safeDI_App_Page_MockConfiguration,
		            safeDIBuilder: (@Sendable (Page, SendableLazilyInstantiated<Model>) -> Second)?
		        ) {
		            self.page = page
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let page: __safeDI_App_Page_MockConfiguration
		        let safeDIBuilder: (@Sendable (Page, SendableLazilyInstantiated<Model>) -> Second)?
		    }
		}

		extension Second {
		    static func __safeDI_init(page: Page, model: SendableLazilyInstantiated<Model>, safeDIBuilder: (@Sendable (Page, SendableLazilyInstantiated<Model>) -> Second)?) -> Second {
		        if let safeDIBuilder { safeDIBuilder(page, model) } else { Second(page: page, model: model) }
		    }
		}

		/// Configuration for how `First` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_First_MockConfiguration: Sendable {
		    public init(
		        model: __safeDI_App_Model_MockConfiguration = .init(),
		        page: __safeDI_App_Page_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (Page, Model) -> First)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            model: model,
		            page: page,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var model: __safeDI_App_Model_MockConfiguration { __safeDI_storage.model }
		    public var page: __safeDI_App_Page_MockConfiguration { __safeDI_storage.page }
		    /// Overrides how `First` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Page, Model) -> First)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            model: __safeDI_App_Model_MockConfiguration,
		            page: __safeDI_App_Page_MockConfiguration,
		            safeDIBuilder: (@Sendable (Page, Model) -> First)?
		        ) {
		            self.model = model
		            self.page = page
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let model: __safeDI_App_Model_MockConfiguration
		        let page: __safeDI_App_Page_MockConfiguration
		        let safeDIBuilder: (@Sendable (Page, Model) -> First)?
		    }
		}

		extension First {
		    static func __safeDI_init(page: Page, model: Model, safeDIBuilder: (@Sendable (Page, Model) -> First)?) -> First {
		        if let safeDIBuilder { safeDIBuilder(page, model) } else { First(page: page, model: model) }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsNoLocalOfCallsPlace_whenSendableFunctionCallsPublicMockWhosePlaceCallerFills() async throws {
		// `Page`’s `@Sendable` function calls `Panel`’s public mock, whose place `hole` `Root`’s module fills. The call
		// reads its member of the extraction whole, and nothing beneath it reads a local: binding one of `hole` read
		// `safeDIOverrides.pageBuilder.first.hole` of the call’s closure, which does not compile.
		let (output, reports) = try await mockOfRoot(feed: Self.panelWithFilledPlace, app: Self.pageBuildingPanels(["first"]))
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            holeContext: (() -> HoleContext)? = nil,
		            pageBuilder: __safeDI_App_Page_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holeContext: holeContext,
		                pageBuilder: pageBuilder
		            )
		        }

		        public var holeContext: (() -> HoleContext)? { __safeDI_storage.holeContext }
		        public var pageBuilder: __safeDI_App_Page_MockConfiguration { __safeDI_storage.pageBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holeContext: (() -> HoleContext)?,
		                pageBuilder: __safeDI_App_Page_MockConfiguration
		            ) {
		                self.holeContext = holeContext
		                self.pageBuilder = pageBuilder
		            }

		            let holeContext: (() -> HoleContext)?
		            let pageBuilder: __safeDI_App_Page_MockConfiguration
		        }
		    }

		    public static func mock(
		        holeFill_AnyHoleSendableBuilder: (@Sendable () -> AnyHole)? = nil,
		        holeContext: HoleContext? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(holeFill_AnyHoleSendableBuilder: holeFill_AnyHoleSendableBuilder, holeContext: holeContext, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        holeFill_AnyHoleSendableBuilder __safeDI_holeFill_AnyHoleSendableBuilder: (@Sendable () -> AnyHole)? = nil,
		        holeContext: HoleContext? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let holeContext = if let holeContext { holeContext } else if let safeDIBuilder = safeDIOverrides.holeContext { safeDIBuilder() } else { HoleContext() }
		        let __safeDI_pageBuilder__pageBuilder_first_safeDIBuilder = safeDIOverrides.pageBuilder.first
		        let __safeDI_pageBuilder__safeDIBuilder = safeDIOverrides.pageBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_pageBuilder() -> Page {
		            func __safeDI_first() -> Panel {
		                func __safeDI_holeFill_AnyHoleBuilder_Panel_hole() -> AnyHole {
		                    let hole = AnyHole(HoleFill(holeContext: holeContext))
		                    return hole
		                }
		                func __safeDI_holeFill_AnyHoleBuilder_Panel() -> Panel.SafeDIMockScope_HoleFill_AnyHole.__safeDI_Builder<AnyHole> {
		                    .init(hole: { _ in __safeDI_holeFill_AnyHoleBuilder_Panel_hole() })
		                }
		                _ = Panel.__safeDI_Panel_mock_C7C32F3F0ECD7F58.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return if let safeDIBuilder = __safeDI_pageBuilder__pageBuilder_first_safeDIBuilder { safeDIBuilder({ if let __safeDI_holeFill_AnyHoleSendableBuilder { __safeDI_holeFill_AnyHoleSendableBuilder() } else { __safeDI_holeFill_AnyHoleBuilder_Panel_hole() } }) } else { Panel.__safeDI_mock(holeFill_AnyHoleBuilder: __safeDI_holeFill_AnyHoleSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_holeFill_AnyHoleBuilder_Panel()) }
		            }
		            let first: Panel = __safeDI_first()
		            return Page.__safeDI_init(first: first, safeDIBuilder: __safeDI_pageBuilder__safeDIBuilder)
		        }
		        let pageBuilder = SendableInstantiator<Page>(__safeDI_pageBuilder)
		        return Root(pageBuilder: pageBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_DD224B855F765A32 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Page` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Page_MockConfiguration: Sendable {
		    public init(
		        first: (@Sendable (@escaping () -> AnyHole) -> Panel)? = nil,
		        _ safeDIBuilder: (@Sendable (Panel) -> Page)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            first: first,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var first: (@Sendable (@escaping () -> AnyHole) -> Panel)? { __safeDI_storage.first }
		    /// Overrides how `Page` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Panel) -> Page)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            first: (@Sendable (@escaping () -> AnyHole) -> Panel)?,
		            safeDIBuilder: (@Sendable (Panel) -> Page)?
		        ) {
		            self.first = first
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let first: (@Sendable (@escaping () -> AnyHole) -> Panel)?
		        let safeDIBuilder: (@Sendable (Panel) -> Page)?
		    }
		}

		extension Page {
		    static func __safeDI_init(first: Panel, safeDIBuilder: (@Sendable (Panel) -> Page)?) -> Page {
		        if let safeDIBuilder { safeDIBuilder(first) } else { Page(first: first) }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutEachCallsFill_whenSendableFunctionCallsPublicMockWhosePlaceCallerFillsTwice() async throws {
		// `Page`’s `@Sendable` function calls `Panel`’s public mock twice. The place each call fills is a node of both
		// calls, but each call’s fill builds it of the caller’s scope, reading no local of the extraction, so the node’s
		// two parents inside the extraction hand it no path’s overrides.
		let (output, reports) = try await mockOfRoot(feed: Self.panelWithFilledPlace, app: Self.pageBuildingPanels(["first", "second"]))
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            holeContext: (() -> HoleContext)? = nil,
		            pageBuilder: __safeDI_App_Page_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holeContext: holeContext,
		                pageBuilder: pageBuilder
		            )
		        }

		        public var holeContext: (() -> HoleContext)? { __safeDI_storage.holeContext }
		        public var pageBuilder: __safeDI_App_Page_MockConfiguration { __safeDI_storage.pageBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holeContext: (() -> HoleContext)?,
		                pageBuilder: __safeDI_App_Page_MockConfiguration
		            ) {
		                self.holeContext = holeContext
		                self.pageBuilder = pageBuilder
		            }

		            let holeContext: (() -> HoleContext)?
		            let pageBuilder: __safeDI_App_Page_MockConfiguration
		        }
		    }

		    public static func mock(
		        holeFill_AnyHoleSendableBuilder: (@Sendable () -> AnyHole)? = nil,
		        holeContext: HoleContext? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(holeFill_AnyHoleSendableBuilder: holeFill_AnyHoleSendableBuilder, holeContext: holeContext, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        holeFill_AnyHoleSendableBuilder __safeDI_holeFill_AnyHoleSendableBuilder: (@Sendable () -> AnyHole)? = nil,
		        holeContext: HoleContext? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let holeContext = if let holeContext { holeContext } else if let safeDIBuilder = safeDIOverrides.holeContext { safeDIBuilder() } else { HoleContext() }
		        let __safeDI_pageBuilder__pageBuilder_first_safeDIBuilder = safeDIOverrides.pageBuilder.first
		        let __safeDI_pageBuilder__pageBuilder_second_safeDIBuilder = safeDIOverrides.pageBuilder.second
		        let __safeDI_pageBuilder__safeDIBuilder = safeDIOverrides.pageBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_pageBuilder() -> Page {
		            func __safeDI_first() -> Panel {
		                func __safeDI_holeFill_AnyHoleBuilder_Panel_hole() -> AnyHole {
		                    let hole = AnyHole(HoleFill(holeContext: holeContext))
		                    return hole
		                }
		                func __safeDI_holeFill_AnyHoleBuilder_Panel() -> Panel.SafeDIMockScope_HoleFill_AnyHole.__safeDI_Builder<AnyHole> {
		                    .init(hole: { _ in __safeDI_holeFill_AnyHoleBuilder_Panel_hole() })
		                }
		                _ = Panel.__safeDI_Panel_mock_C7C32F3F0ECD7F58.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return if let safeDIBuilder = __safeDI_pageBuilder__pageBuilder_first_safeDIBuilder { safeDIBuilder({ if let __safeDI_holeFill_AnyHoleSendableBuilder { __safeDI_holeFill_AnyHoleSendableBuilder() } else { __safeDI_holeFill_AnyHoleBuilder_Panel_hole() } }) } else { Panel.__safeDI_mock(holeFill_AnyHoleBuilder: __safeDI_holeFill_AnyHoleSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_holeFill_AnyHoleBuilder_Panel()) }
		            }
		            let first: Panel = __safeDI_first()
		            func __safeDI_second() -> Panel {
		                func __safeDI_holeFill_AnyHoleBuilder_Panel_hole() -> AnyHole {
		                    let hole = AnyHole(HoleFill(holeContext: holeContext))
		                    return hole
		                }
		                func __safeDI_holeFill_AnyHoleBuilder_Panel() -> Panel.SafeDIMockScope_HoleFill_AnyHole.__safeDI_Builder<AnyHole> {
		                    .init(hole: { _ in __safeDI_holeFill_AnyHoleBuilder_Panel_hole() })
		                }
		                _ = Panel.__safeDI_Panel_mock_C7C32F3F0ECD7F58.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return if let safeDIBuilder = __safeDI_pageBuilder__pageBuilder_second_safeDIBuilder { safeDIBuilder({ if let __safeDI_holeFill_AnyHoleSendableBuilder { __safeDI_holeFill_AnyHoleSendableBuilder() } else { __safeDI_holeFill_AnyHoleBuilder_Panel_hole() } }) } else { Panel.__safeDI_mock(holeFill_AnyHoleBuilder: __safeDI_holeFill_AnyHoleSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_holeFill_AnyHoleBuilder_Panel()) }
		            }
		            let second: Panel = __safeDI_second()
		            return Page.__safeDI_init(first: first, second: second, safeDIBuilder: __safeDI_pageBuilder__safeDIBuilder)
		        }
		        let pageBuilder = SendableInstantiator<Page>(__safeDI_pageBuilder)
		        return Root(pageBuilder: pageBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_DD224B855F765A32 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Page` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Page_MockConfiguration: Sendable {
		    public init(
		        first: (@Sendable (@escaping () -> AnyHole) -> Panel)? = nil,
		        second: (@Sendable (@escaping () -> AnyHole) -> Panel)? = nil,
		        _ safeDIBuilder: (@Sendable (Panel, Panel) -> Page)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            first: first,
		            second: second,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var first: (@Sendable (@escaping () -> AnyHole) -> Panel)? { __safeDI_storage.first }
		    public var second: (@Sendable (@escaping () -> AnyHole) -> Panel)? { __safeDI_storage.second }
		    /// Overrides how `Page` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Panel, Panel) -> Page)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            first: (@Sendable (@escaping () -> AnyHole) -> Panel)?,
		            second: (@Sendable (@escaping () -> AnyHole) -> Panel)?,
		            safeDIBuilder: (@Sendable (Panel, Panel) -> Page)?
		        ) {
		            self.first = first
		            self.second = second
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let first: (@Sendable (@escaping () -> AnyHole) -> Panel)?
		        let second: (@Sendable (@escaping () -> AnyHole) -> Panel)?
		        let safeDIBuilder: (@Sendable (Panel, Panel) -> Page)?
		    }
		}

		extension Page {
		    static func __safeDI_init(first: Panel, second: Panel, safeDIBuilder: (@Sendable (Panel, Panel) -> Page)?) -> Page {
		        if let safeDIBuilder { safeDIBuilder(first, second) } else { Page(first: first, second: second) }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	/// A public mock whose place `hole` the caller’s module fills with `HoleFill`.
	private static let panelWithFilledPlace = """
	import SafeDI

	public protocol HoleProtocol: Sendable {}

	public struct AnyHole: HoleProtocol {
	    public init(_ value: any HoleProtocol) {
	        self.value = value
	    }

	    public let value: any HoleProtocol
	}

	@Instantiable
	public final class HoleContext: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable(generateMock: .public)
	public final class Panel: Instantiable, Sendable {
	    init(hole: AnyHole) {
	        self.hole = hole
	    }

	    @Instantiated(fulfilledByType: "HoleFill", erasedToConcreteExistential: true) let hole: AnyHole
	}
	"""

	/// `Root`, whose `@Sendable` builder builds a `Page` that builds a `Panel` under each of `labels`, and the `HoleFill`
	/// that fills each `Panel`’s place.
	private static func pageBuildingPanels(_ labels: [String]) -> String {
		"""
		@Instantiable
		public final class HoleFill: Instantiable, HoleProtocol, Sendable {
		    public init(holeContext: HoleContext) {
		        self.holeContext = holeContext
		    }

		    @Received let holeContext: HoleContext
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable, Sendable {
		    public init(pageBuilder: SendableInstantiator<Page>) {
		        self.pageBuilder = pageBuilder
		    }

		    @Instantiated let pageBuilder: SendableInstantiator<Page>
		}

		@Instantiable
		public final class Page: Instantiable, Sendable {
		    public init(\(labels.map { "\($0): Panel" }.joined(separator: ", "))) {
		\(labels.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
		    }

		\(labels.map { "    @Instantiated let \($0): Panel" }.joined(separator: "\n"))
		}
		"""
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsCalledMocksOverridesFromSendableLocal_whenSendableInstantiatorBuildsCallOfMockTakingOverrides() async throws {
		// `screenBuilder`’s `@Sendable` function builds `Feed`’s public mock, which takes its own `SafeDIOverrides`. Those are
		// not `Sendable`, so `mock()`’s field holds a `@Sendable` closure that makes them, `nil` by default, which `mock()`
		// reads into a local before the function, and the call makes the overrides of inside it, as the walk writes it.
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(receivesSession: false),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(screenBuilder: SendableInstantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let screenBuilder: SendableInstantiator<Screen>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder
		            )
		        }

		        var screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)? { __safeDI_storage.screenBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)?
		            ) {
		                self.screenBuilder = screenBuilder
		            }

		            let screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Screen.__safeDI_Screen_mock_51799E6AA5E7B634.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        let __safeDI_screenBuilder__safeDIBuilder = safeDIOverrides.screenBuilder
		        @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		            Screen.__safeDI_mock(safeDIOverrides: __safeDI_screenBuilder__safeDIBuilder?() ?? .init())
		        }
		        let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		        return Root(screenBuilder: screenBuilder)
		    }
		}
		#endif
		""", "Unexpected output \(output ?? "")")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFunctionOverridesItsCallMakes_whenSendableInstantiatorBeneathRootsChildBuildsCallOfMockTakingOverrides() async throws {
		// As in `mock_readsCalledMocksOverridesFromSendableLocal_whenSendableInstantiatorBuildsCallOfMockTakingOverrides`, with
		// `Holder`, not the root, building `screenBuilder`: the call’s function is handed the overrides, which each call of it
		// makes from the field’s `@Sendable` closure, so its parameter takes `Screen.SafeDIOverrides`.
		let (output, reports) = try await mockOfRoot(
			feed: Self.screen(receivesSession: false),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(holder: Holder) {
			        self.holder = holder
			    }

			    @Instantiated let holder: Holder
			}

			@Instantiable
			public final class Holder: Instantiable {
			    public init(screenBuilder: SendableInstantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let screenBuilder: SendableInstantiator<Screen>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.holder = holder
		            }

		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        @Sendable nonisolated func __safeDI_screenBuilder(safeDIOverrides: Screen.SafeDIOverrides) -> Screen {
		            Screen.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            _ = Screen.__safeDI_Screen_mock_51799E6AA5E7B634.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let __safeDI_screenBuilder__safeDIBuilder = safeDIOverrides.screenBuilder
		            let screenBuilder = SendableInstantiator<Screen> {
		                __safeDI_screenBuilder(safeDIOverrides: __safeDI_screenBuilder__safeDIBuilder?() ?? .init())
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screenBuilder) } else { Holder(screenBuilder: screenBuilder) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(holder: holder)
		    }
		}
		#endif

		#if DEBUG
		extension Holder {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)? = nil,
		            _ safeDIBuilder: ((SendableInstantiator<Screen>) -> Holder)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)? { __safeDI_storage.screenBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((SendableInstantiator<Screen>) -> Holder)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)?,
		                safeDIBuilder: ((SendableInstantiator<Screen>) -> Holder)?
		            ) {
		                self.screenBuilder = screenBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)?
		            let safeDIBuilder: ((SendableInstantiator<Screen>) -> Holder)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsOverridesItsCallMakes_whenSendableInstantiatorBeneathRootsChildBuildsCallOfMockTakingOverridesThatFillsPlace() async throws {
		// As in `mock_handsFunctionOverridesItsCallMakes_whenSendableInstantiatorBeneathRootsChildBuildsCallOfMockTakingOverrides`,
		// with `Screen`’s place of `GadgetApi`, which only `App` fulfills, filled by the call.
		let (output, reports) = try await mockOfRoot(
			feed: """
			public protocol GadgetApi {}

			@Instantiable
			public final class Part: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(part: Part, gadget: any GadgetApi) {
			        self.part = part
			        self.gadget = gadget
			    }

			    @Instantiated let part: Part
			    @Instantiated let gadget: any GadgetApi
			}
			""",
			app: """
			@Instantiable(fulfillingAdditionalTypes: [GadgetApi.self])
			public final class GadgetImpl: Instantiable, GadgetApi {
			    public init() {}
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(holder: Holder) {
			        self.holder = holder
			    }

			    @Instantiated let holder: Holder
			}

			@Instantiable
			public final class Holder: Instantiable {
			    public init(screenBuilder: SendableInstantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let screenBuilder: SendableInstantiator<Screen>
			}
			""",
		)
		#expect(output == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.holder = holder
		            }

		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        gadgetApiSendableBuilder: (@Sendable () -> any GadgetApi)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let __safeDI_screenBuilder__safeDIBuilder = safeDIOverrides.screenBuilder
		            @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		                func __safeDI_gadgetApiBuilder_Screen() -> Screen.SafeDIMockScope_GadgetApi.__safeDI_Builder<any GadgetApi> {
		                    .init(gadget: { _ in
		                        let gadget: any GadgetApi = GadgetImpl()
		                        return gadget
		                    })
		                }
		                _ = Screen.__safeDI_Screen_mock_241B7724684EE061.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Screen.__safeDI_mock(gadgetApiBuilder: gadgetApiSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetApiBuilder_Screen(), safeDIOverrides: __safeDI_screenBuilder__safeDIBuilder?() ?? .init())
		            }
		            let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screenBuilder) } else { Holder(screenBuilder: screenBuilder) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(holder: holder)
		    }
		}
		#endif

		#if DEBUG
		extension Holder {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)? = nil,
		            _ safeDIBuilder: ((SendableInstantiator<Screen>) -> Holder)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)? { __safeDI_storage.screenBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((SendableInstantiator<Screen>) -> Holder)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)?,
		                safeDIBuilder: ((SendableInstantiator<Screen>) -> Holder)?
		            ) {
		                self.screenBuilder = screenBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screenBuilder: (@Sendable () -> Screen.SafeDIOverrides)?
		            let safeDIBuilder: ((SendableInstantiator<Screen>) -> Holder)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCallBuiltInsideSendableFunctionTakesSendableBuilderAndOverride() async throws {
		// `Second` builds `Hub`, which calls `F`’s public mock, inside `hubBuilder`’s `@Sendable` function, so `mock()`’s
		// builder for the places `F` fills is of the `@Sendable` family (`apiSendableBuilder`), and `hubBuilder.f` is handed a
		// function that prefers it. `First` builds the same call outside any `@Sendable` function, from `apiBuilder`.
		let (comparison, reports) = try await sendableCallComparison(
			roots: ["First", "Second"],
			probes: [
				DifferentialValueProbe("First.mock().hub.f.api"),
				DifferentialValueProbe(name: "First’s apiBuilder", expression: #"First.mock(apiBuilder: { marked(Made(), "First.apiBuilder") }).hub.f.api"#),
				DifferentialValueProbe(name: "First’s hub.f", expression: #"First.mock(safeDIOverrides: .init(hub: .init(f: { marked(F.mock(apiBuilder: $0), "First.hub.f") }))).hub.f"#),
				DifferentialValueProbe(name: "First’s hub.f and apiBuilder", expression: #"First.mock(apiBuilder: { marked(Made(), "First.both.apiBuilder") }, safeDIOverrides: .init(hub: .init(f: { marked(F.mock(apiBuilder: $0), "First.both.hub.f") }))).hub.f"#),
				DifferentialValueProbe("Second.mock().hubBuilder.instantiate().f.api"),
				DifferentialValueProbe(name: "Second’s apiSendableBuilder", expression: #"Second.mock(apiSendableBuilder: { marked(Made(), "Second.apiSendableBuilder") }).hubBuilder.instantiate().f.api"#),
				DifferentialValueProbe(name: "Second’s hubBuilder.f", expression: #"Second.mock(safeDIOverrides: .init(hubBuilder: .init(f: { marked(F.mock(apiBuilder: $0), "Second.hubBuilder.f") }))).hubBuilder.instantiate().f"#),
				DifferentialValueProbe(name: "Second’s hubBuilder.f and apiSendableBuilder", expression: #"Second.mock(apiSendableBuilder: { marked(Made(), "Second.both.apiSendableBuilder") }, safeDIOverrides: .init(hubBuilder: .init(f: { marked(F.mock(apiBuilder: $0), "Second.both.hubBuilder.f") }))).hubBuilder.instantiate().f"#),
			],
		)
		#expect(reports == ["First": [true], "Second": [true]])
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
		// Every override was read: each marks the value its closure built.
		for marker in ["First.apiBuilder", "First.hub.f", "First.both.apiBuilder", "First.both.hub.f", "Second.apiSendableBuilder", "Second.hubBuilder.f", "Second.both.apiSendableBuilder", "Second.both.hubBuilder.f"] {
			#expect(comparison.featureDescription.contains("\"\(marker)\""), "No value is marked \(marker):\n\(comparison.featureDescription)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenCallIsBuiltInsideAndOutsideSendableFunction() async throws {
		// `Third` builds `Hub` both as a constant and inside `hubBuilder`’s `@Sendable` function, so `F`’s call is reached on
		// two routes: each has records of its own, with `mock()`’s builder of its family, and each parent’s body reads the
		// call’s override of its own configuration, `hubBuilder`’s of the local its `@Sendable` function captures.
		let (comparison, reports) = try await sendableCallComparison(
			roots: ["Third"],
			probes: [
				DifferentialValueProbe(name: "Third’s apiBuilder", expression: #"Third.mock(apiBuilder: { marked(Made(), "Third.apiBuilder") }).hub.f.api"#),
				DifferentialValueProbe(name: "Third’s apiSendableBuilder", expression: #"Third.mock(apiSendableBuilder: { marked(Made(), "Third.apiSendableBuilder") }).hubBuilder.instantiate().f.api"#),
				DifferentialValueProbe(name: "Third’s hub.f", expression: #"Third.mock(safeDIOverrides: .init(hub: .init(f: { marked(F.mock(apiBuilder: $0), "Third.hub.f") }))).hub.f"#),
				DifferentialValueProbe(name: "Third’s hubBuilder.f", expression: #"Third.mock(safeDIOverrides: .init(hubBuilder: .init(f: { marked(F.mock(apiBuilder: $0), "Third.hubBuilder.f") }))).hubBuilder.instantiate().f"#),
			],
		)
		#expect(reports == ["Third": [true]])
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
		for marker in ["Third.apiBuilder", "Third.apiSendableBuilder", "Third.hub.f", "Third.hubBuilder.f"] {
			#expect(comparison.featureDescription.contains("\"\(marker)\""), "No value is marked \(marker):\n\(comparison.featureDescription)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCallIsBeneathPlaceSendableCycleClosesOn() async throws {
		// `Screen` builds `Middle`, which builds `Hub`, which calls `F`’s public mock, and builds itself again through a
		// `SendableInstantiator`, a cycle that closes on `Screen`: `Root` builds the first `Screen` outside any `@Sendable`
		// function and each one after inside one, and `SendableRoot` builds every one inside one.
		let overrideF = #"{ builder in marked(F.mock(apiBuilder: builder), "f(" + ((builder() as? Made)?.marker ?? "built") + ")") }"#
		let (comparison, reports) = try await sendableCallComparison(
			roots: ["Root", "SendableRoot"],
			app: Self.sendableCycleApp,
			probes: [
				DifferentialValueProbe("Root.mock().screen.screenBuilder.instantiate().screenBuilder.instantiate().middle.hub.f"),
				DifferentialValueProbe(name: "Root’s builders", expression: #"Root.mock(apiBuilder: { marked(Made(), "Root.apiBuilder") }, apiSendableBuilder: { marked(Made(), "Root.apiSendableBuilder") }).screen"#),
				DifferentialValueProbe(name: "Root’s builders, entered again", expression: #"Root.mock(apiBuilder: { marked(Made(), "Root.apiBuilder") }, apiSendableBuilder: { marked(Made(), "Root.apiSendableBuilder") }).screen.screenBuilder.instantiate().screenBuilder.instantiate().middle.hub.f"#),
				DifferentialValueProbe(name: "Root’s screen.middle.hub.f", expression: "Root.mock(apiBuilder: { marked(Made(), \"Root.both.apiBuilder\") }, apiSendableBuilder: { marked(Made(), \"Root.both.apiSendableBuilder\") }, safeDIOverrides: .init(screen: .init(middle: .init(hub: .init(f: \(overrideF)))))).screen"),
				DifferentialValueProbe(name: "Root’s screen.middle.hub.f, entered again", expression: "Root.mock(apiBuilder: { marked(Made(), \"Root.both.apiBuilder\") }, apiSendableBuilder: { marked(Made(), \"Root.both.apiSendableBuilder\") }, safeDIOverrides: .init(screen: .init(middle: .init(hub: .init(f: \(overrideF)))))).screen.screenBuilder.instantiate().screenBuilder.instantiate().middle.hub.f"),
				DifferentialValueProbe("SendableRoot.mock().screenBuilder.instantiate().screenBuilder.instantiate().middle.hub.f"),
				DifferentialValueProbe(name: "SendableRoot’s builder", expression: #"SendableRoot.mock(apiSendableBuilder: { marked(Made(), "SendableRoot.apiSendableBuilder") }).screenBuilder.instantiate().screenBuilder.instantiate().middle.hub.f"#),
				DifferentialValueProbe(name: "SendableRoot’s screenBuilder.middle.hub.f", expression: "SendableRoot.mock(apiSendableBuilder: { marked(Made(), \"SendableRoot.both.apiSendableBuilder\") }, safeDIOverrides: .init(screenBuilder: .init(middle: .init(hub: .init(f: \(overrideF)))))).screenBuilder.instantiate().screenBuilder.instantiate().middle.hub.f"),
			],
		)
		// `Root` reaches the call on two routes, one inside a `@Sendable` function, whose records are made per route, and
		// `SendableRoot` reaches it inside one alone: both are laid out from records.
		#expect(reports == ["Root": [true], "SendableRoot": [true]])
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
		for marker in ["Root.apiBuilder", "Root.apiSendableBuilder", "f(Root.both.apiBuilder)", "f(Root.both.apiSendableBuilder)", "SendableRoot.apiSendableBuilder", "f(SendableRoot.both.apiSendableBuilder)"] {
			#expect(comparison.featureDescription.contains("\"\(marker)\""), "No value is marked \(marker):\n\(comparison.featureDescription)")
		}
	}

	/// The values of `probes` of the mocks of the roots of `sendableCallFeed` and `app` laid out from node records,
	/// compared with the walk’s, and whether each of `roots` is laid out from node records.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func sendableCallComparison(roots: Set<String>, app: [String: String] = Self.sendableCallApp, probes: [DifferentialValueProbe]) async throws -> (DifferentialValueComparison?, [String: [Bool]]) {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: Self.sendableCallFeed),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: app, dependencies: ["Feed"]),
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete) }
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
		}
		filesToDelete += filesMade
		continuation.finish()
		var reports = [String: [Bool]]()
		for await report in stream where report.isMockRoot && roots.contains(report.root) {
			reports[report.root, default: []].append(report.isLaidOutFromNodeRecords)
		}
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: walkOutput, modules: modules),
			probes: probes,
			filesToDelete: &filesToDelete,
		)
		return (comparison, reports)
	}

	/// `Feed` of the `@Sendable` call tests: `F`’s public mock, which `App` calls, instantiates `api`.
	private static let sendableCallFeed: [String: String] = [
		"F.swift": """
		import SafeDI

		public protocol Marked: AnyObject {
		    var marker: String { get set }
		}

		public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
		    value.marker = marker
		    return value
		}

		public protocol Api: Marked, Sendable {}

		public final class Made: Api, @unchecked Sendable {
		    public init() {}

		    public var marker = "made"
		}

		@Instantiable(generateMock: .public)
		public final class F: Instantiable, Marked, @unchecked Sendable {
		    init(api: any Api) {
		        self.api = api
		    }

		    @Instantiated public let api: any Api
		    public var marker = "built"
		}
		""",
	]

	/// `App` of the `@Sendable` call tests: `First` builds `Hub`, which calls `F`’s public mock, outside any `@Sendable`
	/// function, `Second` inside one, and `Third` both.
	private static let sendableCallApp: [String: String] = [
		"Roots.swift": """
		import Feed
		import SafeDI

		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public final class Live: Api, Instantiable, @unchecked Sendable {
		    public init() {}

		    public var marker = "built"
		}

		@Instantiable
		public final class Hub: Instantiable, @unchecked Sendable {
		    public init(f: F) {
		        self.f = f
		    }

		    @Instantiated public let f: F
		}

		@Instantiable(generateMock: true)
		public final class First: Instantiable {
		    public init(hub: Hub) {
		        self.hub = hub
		    }

		    @Instantiated public let hub: Hub
		}

		@Instantiable(generateMock: true)
		public final class Second: Instantiable {
		    public init(hubBuilder: SendableInstantiator<Hub>) {
		        self.hubBuilder = hubBuilder
		    }

		    @Instantiated public let hubBuilder: SendableInstantiator<Hub>
		}

		@Instantiable(generateMock: true)
		public final class Third: Instantiable {
		    public init(hub: Hub, hubBuilder: SendableInstantiator<Hub>) {
		        self.hub = hub
		        self.hubBuilder = hubBuilder
		    }

		    @Instantiated public let hub: Hub
		    @Instantiated public let hubBuilder: SendableInstantiator<Hub>
		}
		""",
	]

	/// `App` of the `@Sendable` cycle test: `Screen` builds itself again through a `SendableInstantiator`, and `Middle`, an
	/// unmocked type, between it and `Hub`, which calls `F`’s public mock.
	private static let sendableCycleApp: [String: String] = [
		"Roots.swift": """
		import Feed
		import SafeDI

		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public final class Live: Api, Instantiable, @unchecked Sendable {
		    public init() {}

		    public var marker = "built"
		}

		@Instantiable
		public final class Hub: Instantiable, @unchecked Sendable {
		    public init(f: F) {
		        self.f = f
		    }

		    @Instantiated public let f: F
		}

		@Instantiable
		public final class Middle: Instantiable, @unchecked Sendable {
		    public init(hub: Hub) {
		        self.hub = hub
		    }

		    @Instantiated public let hub: Hub
		}

		@Instantiable
		public final class Screen: Instantiable, @unchecked Sendable {
		    public init(middle: Middle, screenBuilder: SendableInstantiator<Screen>) {
		        self.middle = middle
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated public let middle: Middle
		    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
		}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated public let screen: Screen
		}

		@Instantiable(generateMock: true)
		public final class SendableRoot: Instantiable {
		    public init(screenBuilder: SendableInstantiator<Screen>) {
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
		}
		""",
	]

	/// `Feed` of the value test: `Panel` and `Screen`, whose public mocks `App` calls, each receive `session` and instantiate
	/// `analytics`, and `Screen` forwards `id`. Each type carries a marker an override's closure sets.
	private static let valueFeed: [String: String] = [
		"Marked.swift": """
		public protocol Marked: AnyObject {
		    var marker: String { get set }
		}

		public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
		    value.marker = marker
		    return value
		}
		""",
		"Screen.swift": """
		import SafeDI

		@Instantiable
		public final class Session: Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}

		@Instantiable
		public final class Analytics: Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}

		@Instantiable(generateMock: .public)
		public final class Panel: Instantiable, Marked {
		    init(session: Session, analytics: Analytics) {
		        self.session = session
		        self.analytics = analytics
		    }

		    @Received let session: Session
		    @Instantiated let analytics: Analytics
		    public var marker = "built"
		}

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable, Marked {
		    init(id: Int, session: Session, analytics: Analytics) {
		        self.id = id
		        self.session = session
		        self.analytics = analytics
		    }

		    @Forwarded let id: Int
		    @Received let session: Session
		    @Instantiated let analytics: Analytics
		    public var marker = "built"
		}
		""",
	]

	/// `App` of the value test: `Root` calls `Panel`'s public mock as a constant, and `Screen`'s from an `Instantiator` and
	/// from an `Instantiator` inside `Middle`'s.
	private static let valueApp: [String: String] = [
		"Root.swift": """
		import Feed
		import SafeDI

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(session: Session, panel: Panel, screenBuilder: Instantiator<Screen>, middleBuilder: Instantiator<Middle>) {
		        self.session = session
		        self.panel = panel
		        self.screenBuilder = screenBuilder
		        self.middleBuilder = middleBuilder
		    }

		    @Instantiated let session: Session
		    @Instantiated let panel: Panel
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    @Instantiated let middleBuilder: Instantiator<Middle>
		}

		@Instantiable
		public final class Middle: Instantiable, Marked {
		    public init(session: Session, screenBuilder: Instantiator<Screen>) {
		        self.session = session
		        self.screenBuilder = screenBuilder
		    }

		    @Received let session: Session
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    public var marker = "built"
		}
		""",
	]

	/// `Feed` of the value test of a `Sendable` configuration: `Screen`, whose public mock `App` calls, receives `session`
	/// and instantiates `analytics`. Each type carries a marker an override's closure sets.
	private static let sendableValueFeed: [String: String] = [
		"Marked.swift": """
		public protocol Marked: AnyObject {
		    var marker: String { get set }
		}

		public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
		    value.marker = marker
		    return value
		}
		""",
		"Screen.swift": """
		import SafeDI

		@Instantiable
		public final class Session: Instantiable, Marked, @unchecked Sendable {
		    public init() {}

		    public var marker = "built"
		}

		@Instantiable
		public final class Analytics: Instantiable, Marked, @unchecked Sendable {
		    public init() {}

		    public var marker = "built"
		}

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable, Marked, @unchecked Sendable {
		    init(session: Session, analytics: Analytics) {
		        self.session = session
		        self.analytics = analytics
		    }

		    @Received let session: Session
		    @Instantiated let analytics: Analytics
		    public var marker = "built"
		}
		""",
	]

	/// `App` of that test: `Root` builds `Middle` as a constant, whose configuration is `@Sendable`-typed since `Holder`
	/// builds it in a `SendableInstantiator`, and `Middle` calls `Screen`'s public mock from an `Instantiator`.
	private static let sendableValueApp: [String: String] = [
		"Root.swift": """
		import Feed
		import SafeDI

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(middle: Middle) {
		        self.middle = middle
		    }

		    @Instantiated let middle: Middle
		}

		@Instantiable(generateMock: true)
		public final class Holder: Instantiable, Sendable {
		    public init(middleBuilder: SendableInstantiator<Middle>) {
		        self.middleBuilder = middleBuilder
		    }

		    @Instantiated let middleBuilder: SendableInstantiator<Middle>
		}

		@Instantiable
		public final class Middle: Instantiable, Marked, @unchecked Sendable {
		    public init(session: Session, screenBuilder: Instantiator<Screen>) {
		        self.session = session
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated let session: Session
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    public var marker = "built"
		}
		""",
	]

	private var filesToDelete: [URL]
}
