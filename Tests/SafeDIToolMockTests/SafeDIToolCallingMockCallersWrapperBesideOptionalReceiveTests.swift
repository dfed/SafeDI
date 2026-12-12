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

/// A calling mock whose fill of a called public mock’s place reads, by value, a label a type between the caller’s
/// declaration and the call receives only if available as an optional `LazilyInstantiated`. That receive binds nothing of
/// its own, so the fill reads the caller’s declaration, a non-optional `LazilyInstantiated`, and takes its instance, as
/// 2.4.6 does.
struct SafeDIToolCallingMockCallersWrapperBesideOptionalReceiveTests: ~Copyable {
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
	mutating func generate_readsInstanceOfCallersWrapper_whenTypeBetweenReceivesItOnlyIfAvailableAsOptionalWrapper() async throws {
		// `Root` instantiates `session: LazilyInstantiated<Session>` and `screen: Screen`, which receives `session` only if
		// available as `LazilyInstantiated<Session>?` and instantiates `Shelf`, another module’s public mock that receives it
		// so too and passes up the place `row: any Row` of `Feed`, a third module’s public mock beneath it, which requires
		// `session: Session`. `DefaultRow` fills the place, and its `Reader` requires `session: Session`.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Shelf)
		import Shelf
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        rowBuilder: (() -> any Row)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_session() -> Session {
		            if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        }
		        let session = LazilyInstantiated<Session>(__safeDI_session)
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            func __safeDI_shelf() -> Shelf {
		                func __safeDI_rowBuilder_Feed_Page_Scope_row(_ scope: Feed.SafeDIMockScope_Row.Page_Scope.row_Values) -> any Row {
		                    func __safeDI_row() -> DefaultRow {
		                        let reader = Reader(session: session.instance)
		                        return DefaultRow(reader: reader)
		                    }
		                    let row: any Row = __safeDI_row()
		                    return row
		                }
		                func __safeDI_rowBuilder_Shelf() -> Shelf.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                    .init(feedBuilder: { _ in __safeDI_rowBuilder_Feed() })
		                }
		                func __safeDI_rowBuilder_Feed() -> Feed.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                    .init(pagesBuilder: { _ in __safeDI_rowBuilder_Feed_Pages_Scope() })
		                }
		                func __safeDI_rowBuilder_Feed_Pages_Scope() -> Feed.SafeDIMockScope_Row.Pages_Scope.__safeDI_Builder<any Row> {
		                    .init(pageBuilder: { _ in __safeDI_rowBuilder_Feed_Page_Scope() })
		                }
		                func __safeDI_rowBuilder_Feed_Page_Scope() -> Feed.SafeDIMockScope_Row.Page_Scope.__safeDI_Builder<any Row> {
		                    .init(row: { scope in __safeDI_rowBuilder_Feed_Page_Scope_row(scope) })
		                }
		                _ = Shelf.__safeDI_Shelf_mock_D2C57928CB44C7A0.self // If this line does not compile, compile the code SafeDI generates for module Shelf into Shelf: under Bazel, add Shelf’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Shelf.__safeDI_mock(rowBuilder: rowBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_rowBuilder_Shelf(), session: session, safeDIOverrides: safeDIOverrides.shelf)
		            }
		            let shelf: Shelf = __safeDI_shelf()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session, shelf) } else { Screen(session: session, shelf: shelf) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return Root(screen: screen, session: session)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            shelf: Shelf.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                shelf: shelf
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var shelf: Shelf.SafeDIOverrides { __safeDI_storage.shelf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                shelf: Shelf.SafeDIOverrides
		            ) {
		                self.session = session
		                self.shelf = shelf
		            }

		            let session: (() -> Session)?
		            let shelf: Shelf.SafeDIOverrides
		        }
		    }

		    static func mock(
		        rowBuilder: (() -> any Row)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_session() -> Session {
		            if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        }
		        let session = LazilyInstantiated<Session>(__safeDI_session)
		        func __safeDI_shelf() -> Shelf {
		            func __safeDI_rowBuilder_Feed_Page_Scope_row(_ scope: Feed.SafeDIMockScope_Row.Page_Scope.row_Values, session: Session) -> any Row {
		                func __safeDI_row() -> DefaultRow {
		                    let reader = Reader(session: session)
		                    return DefaultRow(reader: reader)
		                }
		                let row: any Row = __safeDI_row()
		                return row
		            }
		            func __safeDI_rowBuilder_Shelf() -> Shelf.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                .init(feedBuilder: { _ in __safeDI_rowBuilder_Feed() })
		            }
		            func __safeDI_rowBuilder_Feed() -> Feed.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                .init(pagesBuilder: { values in __safeDI_rowBuilder_Feed_Pages_Scope(session: values.session) })
		            }
		            func __safeDI_rowBuilder_Feed_Pages_Scope(session: Session) -> Feed.SafeDIMockScope_Row.Pages_Scope.__safeDI_Builder<any Row> {
		                .init(pageBuilder: { _ in __safeDI_rowBuilder_Feed_Page_Scope(session: session) })
		            }
		            func __safeDI_rowBuilder_Feed_Page_Scope(session: Session) -> Feed.SafeDIMockScope_Row.Page_Scope.__safeDI_Builder<any Row> {
		                .init(row: { scope in __safeDI_rowBuilder_Feed_Page_Scope_row(scope, session: session) })
		            }
		            _ = Shelf.__safeDI_Shelf_mock_D2C57928CB44C7A0.self // If this line does not compile, compile the code SafeDI generates for module Shelf into Shelf: under Bazel, add Shelf’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Shelf.__safeDI_mock(rowBuilder: rowBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_rowBuilder_Shelf(), session: session, safeDIOverrides: safeDIOverrides.shelf)
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        return Screen(session: session, shelf: shelf)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            shelf: Shelf.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shelf: shelf,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var shelf: Shelf.SafeDIOverrides { __safeDI_storage.shelf }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shelf: Shelf.SafeDIOverrides,
		                safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)?
		            ) {
		                self.shelf = shelf
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let shelf: Shelf.SafeDIOverrides
		            let safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)?
		        }
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsMockParameter_whenTypeBetweenReceivesItOnlyIfAvailableBesideWrapperMockBindsApart() async throws {
		// As above, but `Root` receives `session: LazilyInstantiated<Session>` and no mock builds `Session`, which forwards an
		// `id`: `mock()` takes `session: Session` and binds its wrapper as `session_lazilyInstantiated`, so `session` names
		// the value in the body, and the fill passes `Reader` that value, as 2.4.6 does.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modulesWhereRootReceivesWrapperOfValueNoMockBuilds, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Shelf)
		import Shelf
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        rowBuilder: (() -> any Row)? = nil,
		        session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session_lazilyInstantiated = LazilyInstantiated<Session> { session }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            func __safeDI_shelf() -> Shelf {
		                func __safeDI_rowBuilder_Feed_Page_Scope_row(_ scope: Feed.SafeDIMockScope_Row.Page_Scope.row_Values) -> any Row {
		                    func __safeDI_row() -> DefaultRow {
		                        let reader = Reader(session: session)
		                        return DefaultRow(reader: reader)
		                    }
		                    let row: any Row = __safeDI_row()
		                    return row
		                }
		                func __safeDI_rowBuilder_Shelf() -> Shelf.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                    .init(feedBuilder: { _ in __safeDI_rowBuilder_Feed() })
		                }
		                func __safeDI_rowBuilder_Feed() -> Feed.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                    .init(pagesBuilder: { _ in __safeDI_rowBuilder_Feed_Pages_Scope() })
		                }
		                func __safeDI_rowBuilder_Feed_Pages_Scope() -> Feed.SafeDIMockScope_Row.Pages_Scope.__safeDI_Builder<any Row> {
		                    .init(pageBuilder: { _ in __safeDI_rowBuilder_Feed_Page_Scope() })
		                }
		                func __safeDI_rowBuilder_Feed_Page_Scope() -> Feed.SafeDIMockScope_Row.Page_Scope.__safeDI_Builder<any Row> {
		                    .init(row: { scope in __safeDI_rowBuilder_Feed_Page_Scope_row(scope) })
		                }
		                _ = Shelf.__safeDI_Shelf_mock_3A4AAFEE6F0CAA1F.self // If this line does not compile, compile the code SafeDI generates for module Shelf into Shelf: under Bazel, add Shelf’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Shelf.__safeDI_mock(rowBuilder: rowBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_rowBuilder_Shelf(), session: session_lazilyInstantiated, safeDIOverrides: safeDIOverrides.shelf)
		            }
		            let shelf: Shelf = __safeDI_shelf()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session_lazilyInstantiated, shelf) } else { Screen(session: session_lazilyInstantiated, shelf: shelf) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return Root(screen: screen, session: session_lazilyInstantiated)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shelf: Shelf.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shelf: shelf
		            )
		        }

		        var shelf: Shelf.SafeDIOverrides { __safeDI_storage.shelf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shelf: Shelf.SafeDIOverrides
		            ) {
		                self.shelf = shelf
		            }

		            let shelf: Shelf.SafeDIOverrides
		        }
		    }

		    static func mock(
		        rowBuilder: (() -> any Row)? = nil,
		        session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let session_lazilyInstantiated = LazilyInstantiated<Session> { session }
		        func __safeDI_shelf() -> Shelf {
		            func __safeDI_rowBuilder_Feed_Page_Scope_row(_ scope: Feed.SafeDIMockScope_Row.Page_Scope.row_Values) -> any Row {
		                func __safeDI_row() -> DefaultRow {
		                    let reader = Reader(session: session)
		                    return DefaultRow(reader: reader)
		                }
		                let row: any Row = __safeDI_row()
		                return row
		            }
		            func __safeDI_rowBuilder_Shelf() -> Shelf.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                .init(feedBuilder: { _ in __safeDI_rowBuilder_Feed() })
		            }
		            func __safeDI_rowBuilder_Feed() -> Feed.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                .init(pagesBuilder: { _ in __safeDI_rowBuilder_Feed_Pages_Scope() })
		            }
		            func __safeDI_rowBuilder_Feed_Pages_Scope() -> Feed.SafeDIMockScope_Row.Pages_Scope.__safeDI_Builder<any Row> {
		                .init(pageBuilder: { _ in __safeDI_rowBuilder_Feed_Page_Scope() })
		            }
		            func __safeDI_rowBuilder_Feed_Page_Scope() -> Feed.SafeDIMockScope_Row.Page_Scope.__safeDI_Builder<any Row> {
		                .init(row: { scope in __safeDI_rowBuilder_Feed_Page_Scope_row(scope) })
		            }
		            _ = Shelf.__safeDI_Shelf_mock_3A4AAFEE6F0CAA1F.self // If this line does not compile, compile the code SafeDI generates for module Shelf into Shelf: under Bazel, add Shelf’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Shelf.__safeDI_mock(rowBuilder: rowBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_rowBuilder_Shelf(), session: session_lazilyInstantiated, safeDIOverrides: safeDIOverrides.shelf)
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        return Screen(session: session_lazilyInstantiated, shelf: shelf)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            shelf: Shelf.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shelf: shelf,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var shelf: Shelf.SafeDIOverrides { __safeDI_storage.shelf }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shelf: Shelf.SafeDIOverrides,
		                safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)?
		            ) {
		                self.shelf = shelf
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let shelf: Shelf.SafeDIOverrides
		            let safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)?
		        }
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsMockParameter_whenTypeAboveOptionalReceiveRequiresWrapperMockBindsApart() async throws {
		// As above, but `Root` instantiates `Middle`, which requires `session: LazilyInstantiated<Session>` and instantiates
		// `Screen`: `Middle` is passed `session_lazilyInstantiated` and binds nothing under the label, so `session` still
		// names the value `mock()` takes, and the fill passes `Reader` that value, as 2.4.6 does.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modulesWhereTypeBetweenRequiresWrapperMockBindsApart, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Shelf)
		import Shelf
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

		        private final class __safeDI_Storage {
		            init(
		                middle: Middle.SafeDIMockConfiguration
		            ) {
		                self.middle = middle
		            }

		            let middle: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        rowBuilder: (() -> any Row)? = nil,
		        session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session_lazilyInstantiated = LazilyInstantiated<Session> { session }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            func __safeDI_shelf() -> Shelf {
		                func __safeDI_rowBuilder_Feed_Page_Scope_row(_ scope: Feed.SafeDIMockScope_Row.Page_Scope.row_Values) -> any Row {
		                    func __safeDI_row() -> DefaultRow {
		                        let reader = Reader(session: session)
		                        return DefaultRow(reader: reader)
		                    }
		                    let row: any Row = __safeDI_row()
		                    return row
		                }
		                func __safeDI_rowBuilder_Shelf() -> Shelf.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                    .init(feedBuilder: { _ in __safeDI_rowBuilder_Feed() })
		                }
		                func __safeDI_rowBuilder_Feed() -> Feed.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                    .init(pagesBuilder: { _ in __safeDI_rowBuilder_Feed_Pages_Scope() })
		                }
		                func __safeDI_rowBuilder_Feed_Pages_Scope() -> Feed.SafeDIMockScope_Row.Pages_Scope.__safeDI_Builder<any Row> {
		                    .init(pageBuilder: { _ in __safeDI_rowBuilder_Feed_Page_Scope() })
		                }
		                func __safeDI_rowBuilder_Feed_Page_Scope() -> Feed.SafeDIMockScope_Row.Page_Scope.__safeDI_Builder<any Row> {
		                    .init(row: { scope in __safeDI_rowBuilder_Feed_Page_Scope_row(scope) })
		                }
		                _ = Shelf.__safeDI_Shelf_mock_3A4AAFEE6F0CAA1F.self // If this line does not compile, compile the code SafeDI generates for module Shelf into Shelf: under Bazel, add Shelf’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Shelf.__safeDI_mock(rowBuilder: rowBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_rowBuilder_Shelf(), session: session_lazilyInstantiated, safeDIOverrides: safeDIOverrides.shelf)
		            }
		            let shelf: Shelf = __safeDI_shelf()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session_lazilyInstantiated, shelf) } else { Screen(session: session_lazilyInstantiated, shelf: shelf) }
		        }
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen, session_lazilyInstantiated) } else { Middle(screen: screen, session: session_lazilyInstantiated) }
		        }
		        let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		        return Root(middle: middle, session: session_lazilyInstantiated)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shelf: Shelf.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shelf: shelf
		            )
		        }

		        var shelf: Shelf.SafeDIOverrides { __safeDI_storage.shelf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shelf: Shelf.SafeDIOverrides
		            ) {
		                self.shelf = shelf
		            }

		            let shelf: Shelf.SafeDIOverrides
		        }
		    }

		    static func mock(
		        rowBuilder: (() -> any Row)? = nil,
		        session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let session_lazilyInstantiated = LazilyInstantiated<Session> { session }
		        func __safeDI_shelf() -> Shelf {
		            func __safeDI_rowBuilder_Feed_Page_Scope_row(_ scope: Feed.SafeDIMockScope_Row.Page_Scope.row_Values) -> any Row {
		                func __safeDI_row() -> DefaultRow {
		                    let reader = Reader(session: session)
		                    return DefaultRow(reader: reader)
		                }
		                let row: any Row = __safeDI_row()
		                return row
		            }
		            func __safeDI_rowBuilder_Shelf() -> Shelf.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                .init(feedBuilder: { _ in __safeDI_rowBuilder_Feed() })
		            }
		            func __safeDI_rowBuilder_Feed() -> Feed.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                .init(pagesBuilder: { _ in __safeDI_rowBuilder_Feed_Pages_Scope() })
		            }
		            func __safeDI_rowBuilder_Feed_Pages_Scope() -> Feed.SafeDIMockScope_Row.Pages_Scope.__safeDI_Builder<any Row> {
		                .init(pageBuilder: { _ in __safeDI_rowBuilder_Feed_Page_Scope() })
		            }
		            func __safeDI_rowBuilder_Feed_Page_Scope() -> Feed.SafeDIMockScope_Row.Page_Scope.__safeDI_Builder<any Row> {
		                .init(row: { scope in __safeDI_rowBuilder_Feed_Page_Scope_row(scope) })
		            }
		            _ = Shelf.__safeDI_Shelf_mock_3A4AAFEE6F0CAA1F.self // If this line does not compile, compile the code SafeDI generates for module Shelf into Shelf: under Bazel, add Shelf’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Shelf.__safeDI_mock(rowBuilder: rowBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_rowBuilder_Shelf(), session: session_lazilyInstantiated, safeDIOverrides: safeDIOverrides.shelf)
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        return Screen(session: session_lazilyInstantiated, shelf: shelf)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            shelf: Shelf.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shelf: shelf,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var shelf: Shelf.SafeDIOverrides { __safeDI_storage.shelf }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shelf: Shelf.SafeDIOverrides,
		                safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)?
		            ) {
		                self.shelf = shelf
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let shelf: Shelf.SafeDIOverrides
		            let safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Middle {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Screen, LazilyInstantiated<Session>) -> Middle)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen, LazilyInstantiated<Session>) -> Middle)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIMockConfiguration,
		                safeDIBuilder: ((Screen, LazilyInstantiated<Session>) -> Middle)?
		            ) {
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: Screen.SafeDIMockConfiguration
		            let safeDIBuilder: ((Screen, LazilyInstantiated<Session>) -> Middle)?
		        }
		    }
		}
		#endif

		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsInstanceOfForwardedWrapper_whenTypeAboveOptionalReceiveForwardsIt() async throws {
		// `Root` instantiates `middleBuilder: Instantiator<Middle>`, which forwards `session: LazilyInstantiated<Session>`
		// and instantiates `Screen`: the forwarded wrapper is `Middle`’s builder function’s parameter, bound under the label,
		// so the fill passes `Reader` its instance, as 2.4.6 does.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modulesWhereTypeBetweenForwardsWrapper, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Shelf)
		import Shelf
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

		        private final class __safeDI_Storage {
		            init(
		                middleBuilder: Middle.SafeDIMockConfiguration
		            ) {
		                self.middleBuilder = middleBuilder
		            }

		            let middleBuilder: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        rowBuilder: (() -> any Row)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_screen(session: LazilyInstantiated<Session>, safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            func __safeDI_shelf() -> Shelf {
		                func __safeDI_rowBuilder_Feed_Page_Scope_row(_ scope: Feed.SafeDIMockScope_Row.Page_Scope.row_Values) -> any Row {
		                    func __safeDI_row() -> DefaultRow {
		                        let reader = Reader(session: session.instance)
		                        return DefaultRow(reader: reader)
		                    }
		                    let row: any Row = __safeDI_row()
		                    return row
		                }
		                func __safeDI_rowBuilder_Shelf() -> Shelf.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                    .init(feedBuilder: { _ in __safeDI_rowBuilder_Feed() })
		                }
		                func __safeDI_rowBuilder_Feed() -> Feed.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                    .init(pagesBuilder: { _ in __safeDI_rowBuilder_Feed_Pages_Scope() })
		                }
		                func __safeDI_rowBuilder_Feed_Pages_Scope() -> Feed.SafeDIMockScope_Row.Pages_Scope.__safeDI_Builder<any Row> {
		                    .init(pageBuilder: { _ in __safeDI_rowBuilder_Feed_Page_Scope() })
		                }
		                func __safeDI_rowBuilder_Feed_Page_Scope() -> Feed.SafeDIMockScope_Row.Page_Scope.__safeDI_Builder<any Row> {
		                    .init(row: { scope in __safeDI_rowBuilder_Feed_Page_Scope_row(scope) })
		                }
		                _ = Shelf.__safeDI_Shelf_mock_3A4AAFEE6F0CAA1F.self // If this line does not compile, compile the code SafeDI generates for module Shelf into Shelf: under Bazel, add Shelf’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Shelf.__safeDI_mock(rowBuilder: rowBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_rowBuilder_Shelf(), session: session, safeDIOverrides: safeDIOverrides.shelf)
		            }
		            let shelf: Shelf = __safeDI_shelf()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session, shelf) } else { Screen(session: session, shelf: shelf) }
		        }
		        func __safeDI_middleBuilder(session: LazilyInstantiated<Session>, safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let screen: Screen = __safeDI_screen(session: session, safeDIOverrides: safeDIOverrides.screen)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen, session) } else { Middle(screen: screen, session: session) }
		        }
		        let middleBuilder = Instantiator<Middle> {
		            __safeDI_middleBuilder(session: $0, safeDIOverrides: safeDIOverrides.middleBuilder)
		        }
		        return Root(middleBuilder: middleBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shelf: Shelf.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shelf: shelf
		            )
		        }

		        var shelf: Shelf.SafeDIOverrides { __safeDI_storage.shelf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shelf: Shelf.SafeDIOverrides
		            ) {
		                self.shelf = shelf
		            }

		            let shelf: Shelf.SafeDIOverrides
		        }
		    }

		    static func mock(
		        rowBuilder: (() -> any Row)? = nil,
		        session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let session_lazilyInstantiated = LazilyInstantiated<Session> { session }
		        func __safeDI_shelf() -> Shelf {
		            func __safeDI_rowBuilder_Feed_Page_Scope_row(_ scope: Feed.SafeDIMockScope_Row.Page_Scope.row_Values) -> any Row {
		                func __safeDI_row() -> DefaultRow {
		                    let reader = Reader(session: session)
		                    return DefaultRow(reader: reader)
		                }
		                let row: any Row = __safeDI_row()
		                return row
		            }
		            func __safeDI_rowBuilder_Shelf() -> Shelf.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                .init(feedBuilder: { _ in __safeDI_rowBuilder_Feed() })
		            }
		            func __safeDI_rowBuilder_Feed() -> Feed.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                .init(pagesBuilder: { _ in __safeDI_rowBuilder_Feed_Pages_Scope() })
		            }
		            func __safeDI_rowBuilder_Feed_Pages_Scope() -> Feed.SafeDIMockScope_Row.Pages_Scope.__safeDI_Builder<any Row> {
		                .init(pageBuilder: { _ in __safeDI_rowBuilder_Feed_Page_Scope() })
		            }
		            func __safeDI_rowBuilder_Feed_Page_Scope() -> Feed.SafeDIMockScope_Row.Page_Scope.__safeDI_Builder<any Row> {
		                .init(row: { scope in __safeDI_rowBuilder_Feed_Page_Scope_row(scope) })
		            }
		            _ = Shelf.__safeDI_Shelf_mock_3A4AAFEE6F0CAA1F.self // If this line does not compile, compile the code SafeDI generates for module Shelf into Shelf: under Bazel, add Shelf’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Shelf.__safeDI_mock(rowBuilder: rowBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_rowBuilder_Shelf(), session: session_lazilyInstantiated, safeDIOverrides: safeDIOverrides.shelf)
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        return Screen(session: session_lazilyInstantiated, shelf: shelf)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            shelf: Shelf.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shelf: shelf,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var shelf: Shelf.SafeDIOverrides { __safeDI_storage.shelf }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shelf: Shelf.SafeDIOverrides,
		                safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)?
		            ) {
		                self.shelf = shelf
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let shelf: Shelf.SafeDIOverrides
		            let safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Middle {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Screen, LazilyInstantiated<Session>) -> Middle)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen, LazilyInstantiated<Session>) -> Middle)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIMockConfiguration,
		                safeDIBuilder: ((Screen, LazilyInstantiated<Session>) -> Middle)?
		            ) {
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: Screen.SafeDIMockConfiguration
		            let safeDIBuilder: ((Screen, LazilyInstantiated<Session>) -> Middle)?
		        }
		    }
		}
		#endif

		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsMockParameter_whenTwoTypesReceiveWrapperOnlyIfAvailableMockBindsApart() async throws {
		// `Root` receives `session: LazilyInstantiated<Session>`, which no mock builds, and instantiates `Pane`, which receives
		// it only if available as an optional, as `Screen` beneath it does: neither binds anything under the label, so
		// `session` names the value `mock()` takes, and the fill passes `Reader` that value, as 2.4.6 does.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modulesWhereTwoTypesReceiveWrapperOnlyIfAvailableMockBindsApart, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Shelf)
		import Shelf
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            pane: Pane.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                pane: pane
		            )
		        }

		        var pane: Pane.SafeDIMockConfiguration { __safeDI_storage.pane }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                pane: Pane.SafeDIMockConfiguration
		            ) {
		                self.pane = pane
		            }

		            let pane: Pane.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        rowBuilder: (() -> any Row)? = nil,
		        session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session_lazilyInstantiated = LazilyInstantiated<Session> { session }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            func __safeDI_shelf() -> Shelf {
		                func __safeDI_rowBuilder_Feed_Page_Scope_row(_ scope: Feed.SafeDIMockScope_Row.Page_Scope.row_Values) -> any Row {
		                    func __safeDI_row() -> DefaultRow {
		                        let reader = Reader(session: session)
		                        return DefaultRow(reader: reader)
		                    }
		                    let row: any Row = __safeDI_row()
		                    return row
		                }
		                func __safeDI_rowBuilder_Shelf() -> Shelf.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                    .init(feedBuilder: { _ in __safeDI_rowBuilder_Feed() })
		                }
		                func __safeDI_rowBuilder_Feed() -> Feed.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                    .init(pagesBuilder: { _ in __safeDI_rowBuilder_Feed_Pages_Scope() })
		                }
		                func __safeDI_rowBuilder_Feed_Pages_Scope() -> Feed.SafeDIMockScope_Row.Pages_Scope.__safeDI_Builder<any Row> {
		                    .init(pageBuilder: { _ in __safeDI_rowBuilder_Feed_Page_Scope() })
		                }
		                func __safeDI_rowBuilder_Feed_Page_Scope() -> Feed.SafeDIMockScope_Row.Page_Scope.__safeDI_Builder<any Row> {
		                    .init(row: { scope in __safeDI_rowBuilder_Feed_Page_Scope_row(scope) })
		                }
		                _ = Shelf.__safeDI_Shelf_mock_3A4AAFEE6F0CAA1F.self // If this line does not compile, compile the code SafeDI generates for module Shelf into Shelf: under Bazel, add Shelf’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Shelf.__safeDI_mock(rowBuilder: rowBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_rowBuilder_Shelf(), session: session_lazilyInstantiated, safeDIOverrides: safeDIOverrides.shelf)
		            }
		            let shelf: Shelf = __safeDI_shelf()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session_lazilyInstantiated, shelf) } else { Screen(session: session_lazilyInstantiated, shelf: shelf) }
		        }
		        func __safeDI_pane(safeDIOverrides: Pane.SafeDIMockConfiguration) -> Pane {
		            let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen, session_lazilyInstantiated) } else { Pane(screen: screen, session: session_lazilyInstantiated) }
		        }
		        let pane: Pane = __safeDI_pane(safeDIOverrides: safeDIOverrides.pane)
		        return Root(pane: pane, session: session_lazilyInstantiated)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shelf: Shelf.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shelf: shelf
		            )
		        }

		        var shelf: Shelf.SafeDIOverrides { __safeDI_storage.shelf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shelf: Shelf.SafeDIOverrides
		            ) {
		                self.shelf = shelf
		            }

		            let shelf: Shelf.SafeDIOverrides
		        }
		    }

		    static func mock(
		        rowBuilder: (() -> any Row)? = nil,
		        session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let session_lazilyInstantiated = LazilyInstantiated<Session> { session }
		        func __safeDI_shelf() -> Shelf {
		            func __safeDI_rowBuilder_Feed_Page_Scope_row(_ scope: Feed.SafeDIMockScope_Row.Page_Scope.row_Values) -> any Row {
		                func __safeDI_row() -> DefaultRow {
		                    let reader = Reader(session: session)
		                    return DefaultRow(reader: reader)
		                }
		                let row: any Row = __safeDI_row()
		                return row
		            }
		            func __safeDI_rowBuilder_Shelf() -> Shelf.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                .init(feedBuilder: { _ in __safeDI_rowBuilder_Feed() })
		            }
		            func __safeDI_rowBuilder_Feed() -> Feed.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                .init(pagesBuilder: { _ in __safeDI_rowBuilder_Feed_Pages_Scope() })
		            }
		            func __safeDI_rowBuilder_Feed_Pages_Scope() -> Feed.SafeDIMockScope_Row.Pages_Scope.__safeDI_Builder<any Row> {
		                .init(pageBuilder: { _ in __safeDI_rowBuilder_Feed_Page_Scope() })
		            }
		            func __safeDI_rowBuilder_Feed_Page_Scope() -> Feed.SafeDIMockScope_Row.Page_Scope.__safeDI_Builder<any Row> {
		                .init(row: { scope in __safeDI_rowBuilder_Feed_Page_Scope_row(scope) })
		            }
		            _ = Shelf.__safeDI_Shelf_mock_3A4AAFEE6F0CAA1F.self // If this line does not compile, compile the code SafeDI generates for module Shelf into Shelf: under Bazel, add Shelf’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Shelf.__safeDI_mock(rowBuilder: rowBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_rowBuilder_Shelf(), session: session_lazilyInstantiated, safeDIOverrides: safeDIOverrides.shelf)
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        return Screen(session: session_lazilyInstantiated, shelf: shelf)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            shelf: Shelf.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shelf: shelf,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var shelf: Shelf.SafeDIOverrides { __safeDI_storage.shelf }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shelf: Shelf.SafeDIOverrides,
		                safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)?
		            ) {
		                self.shelf = shelf
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let shelf: Shelf.SafeDIOverrides
		            let safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Pane {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Screen, LazilyInstantiated<Session>?) -> Pane)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen, LazilyInstantiated<Session>?) -> Pane)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIMockConfiguration,
		                safeDIBuilder: ((Screen, LazilyInstantiated<Session>?) -> Pane)?
		            ) {
		                self.screen = screen
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: Screen.SafeDIMockConfiguration
		            let safeDIBuilder: ((Screen, LazilyInstantiated<Session>?) -> Pane)?
		        }
		    }
		}
		#endif

		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsMockParameter_whenCycleMemberBetweenTakesNoParameterOfLabelMockBindsApart() async throws {
		// As `generate_readsMockParameter_whenTypeAboveOptionalReceiveRequiresWrapperMockBindsApart`, but `Middle` builds
		// `Screen` through `Loop`, which a lazy cycle closes on (`Loop` builds `Next` through an instantiator, and `Next`
		// builds `Loop`). `Loop`’s function takes nothing of `session`, so `session` still names the value `mock()` takes,
		// and the fill passes `Reader` that value, as 2.4.6 does.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modulesWhereCycleMemberBetweenTakesNoParameterOfLabel, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Shelf)
		import Shelf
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

		        private final class __safeDI_Storage {
		            init(
		                middle: Middle.SafeDIMockConfiguration
		            ) {
		                self.middle = middle
		            }

		            let middle: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        rowBuilder: (() -> any Row)? = nil,
		        session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session_lazilyInstantiated = LazilyInstantiated<Session> { session }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_loop(__safeDI_entered: __safeDI_Entered<Loop.SafeDIMockConfiguration>) -> Loop {
		            let screen: Screen = __safeDI_screen(safeDIOverrides: __safeDI_entered.configuration.screen)
		            let nextBuilder = Instantiator<Next> { __safeDI_nextBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.nextBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen, nextBuilder) } else { Loop(screen: screen, nextBuilder: nextBuilder) }
		        }
		        func __safeDI_nextBuilder(__safeDI_entered: __safeDI_Entered<Next.SafeDIMockConfiguration>) -> Next {
		            let loop: Loop = __safeDI_loop(__safeDI_entered: __safeDI_entered.entering(0, Loop.SafeDIMockConfiguration()))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(loop) } else { Next(loop: loop) }
		        }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            func __safeDI_shelf() -> Shelf {
		                func __safeDI_rowBuilder_Feed_Page_Scope_row(_ scope: Feed.SafeDIMockScope_Row.Page_Scope.row_Values) -> any Row {
		                    func __safeDI_row() -> DefaultRow {
		                        let reader = Reader(session: session)
		                        return DefaultRow(reader: reader)
		                    }
		                    let row: any Row = __safeDI_row()
		                    return row
		                }
		                func __safeDI_rowBuilder_Shelf() -> Shelf.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                    .init(feedBuilder: { _ in __safeDI_rowBuilder_Feed() })
		                }
		                func __safeDI_rowBuilder_Feed() -> Feed.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                    .init(pagesBuilder: { _ in __safeDI_rowBuilder_Feed_Pages_Scope() })
		                }
		                func __safeDI_rowBuilder_Feed_Pages_Scope() -> Feed.SafeDIMockScope_Row.Pages_Scope.__safeDI_Builder<any Row> {
		                    .init(pageBuilder: { _ in __safeDI_rowBuilder_Feed_Page_Scope() })
		                }
		                func __safeDI_rowBuilder_Feed_Page_Scope() -> Feed.SafeDIMockScope_Row.Page_Scope.__safeDI_Builder<any Row> {
		                    .init(row: { scope in __safeDI_rowBuilder_Feed_Page_Scope_row(scope) })
		                }
		                _ = Shelf.__safeDI_Shelf_mock_3A4AAFEE6F0CAA1F.self // If this line does not compile, compile the code SafeDI generates for module Shelf into Shelf: under Bazel, add Shelf’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Shelf.__safeDI_mock(rowBuilder: rowBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_rowBuilder_Shelf(), session: session_lazilyInstantiated, safeDIOverrides: safeDIOverrides.shelf)
		            }
		            let shelf: Shelf = __safeDI_shelf()
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session_lazilyInstantiated, shelf) } else { Screen(session: session_lazilyInstantiated, shelf: shelf) }
		        }
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let loop: Loop = __safeDI_loop(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.loop))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(loop, session_lazilyInstantiated) } else { Middle(loop: loop, session: session_lazilyInstantiated) }
		        }
		        let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		        return Root(middle: middle, session: session_lazilyInstantiated)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shelf: Shelf.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shelf: shelf
		            )
		        }

		        var shelf: Shelf.SafeDIOverrides { __safeDI_storage.shelf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shelf: Shelf.SafeDIOverrides
		            ) {
		                self.shelf = shelf
		            }

		            let shelf: Shelf.SafeDIOverrides
		        }
		    }

		    static func mock(
		        rowBuilder: (() -> any Row)? = nil,
		        session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let session_lazilyInstantiated = LazilyInstantiated<Session> { session }
		        func __safeDI_shelf() -> Shelf {
		            func __safeDI_rowBuilder_Feed_Page_Scope_row(_ scope: Feed.SafeDIMockScope_Row.Page_Scope.row_Values) -> any Row {
		                func __safeDI_row() -> DefaultRow {
		                    let reader = Reader(session: session)
		                    return DefaultRow(reader: reader)
		                }
		                let row: any Row = __safeDI_row()
		                return row
		            }
		            func __safeDI_rowBuilder_Shelf() -> Shelf.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                .init(feedBuilder: { _ in __safeDI_rowBuilder_Feed() })
		            }
		            func __safeDI_rowBuilder_Feed() -> Feed.SafeDIMockScope_Row.__safeDI_Builder<any Row> {
		                .init(pagesBuilder: { _ in __safeDI_rowBuilder_Feed_Pages_Scope() })
		            }
		            func __safeDI_rowBuilder_Feed_Pages_Scope() -> Feed.SafeDIMockScope_Row.Pages_Scope.__safeDI_Builder<any Row> {
		                .init(pageBuilder: { _ in __safeDI_rowBuilder_Feed_Page_Scope() })
		            }
		            func __safeDI_rowBuilder_Feed_Page_Scope() -> Feed.SafeDIMockScope_Row.Page_Scope.__safeDI_Builder<any Row> {
		                .init(row: { scope in __safeDI_rowBuilder_Feed_Page_Scope_row(scope) })
		            }
		            _ = Shelf.__safeDI_Shelf_mock_3A4AAFEE6F0CAA1F.self // If this line does not compile, compile the code SafeDI generates for module Shelf into Shelf: under Bazel, add Shelf’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Shelf.__safeDI_mock(rowBuilder: rowBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_rowBuilder_Shelf(), session: session_lazilyInstantiated, safeDIOverrides: safeDIOverrides.shelf)
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        return Screen(session: session_lazilyInstantiated, shelf: shelf)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            shelf: Shelf.SafeDIOverrides = .init(),
		            _ safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shelf: shelf,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var shelf: Shelf.SafeDIOverrides { __safeDI_storage.shelf }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shelf: Shelf.SafeDIOverrides,
		                safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)?
		            ) {
		                self.shelf = shelf
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let shelf: Shelf.SafeDIOverrides
		            let safeDIBuilder: ((LazilyInstantiated<Session>?, Shelf) -> Screen)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Next {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            _ safeDIBuilder: ((Loop) -> Next)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Loop) -> Next)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                safeDIBuilder: ((Loop) -> Next)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: ((Loop) -> Next)?
		        }
		    }
		}

		extension Loop {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init(),
		            nextBuilder: Next.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Screen, Instantiator<Next>) -> Loop)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                nextBuilder: nextBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }
		        var nextBuilder: Next.SafeDIMockConfiguration { __safeDI_storage.nextBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen, Instantiator<Next>) -> Loop)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIMockConfiguration,
		                nextBuilder: Next.SafeDIMockConfiguration,
		                safeDIBuilder: ((Screen, Instantiator<Next>) -> Loop)?
		            ) {
		                self.screen = screen
		                self.nextBuilder = nextBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: Screen.SafeDIMockConfiguration
		            let nextBuilder: Next.SafeDIMockConfiguration
		            let safeDIBuilder: ((Screen, Instantiator<Next>) -> Loop)?
		        }
		    }
		}

		extension Middle {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            loop: Loop.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Loop, LazilyInstantiated<Session>) -> Middle)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                loop: loop,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var loop: Loop.SafeDIMockConfiguration { __safeDI_storage.loop }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Loop, LazilyInstantiated<Session>) -> Middle)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                loop: Loop.SafeDIMockConfiguration,
		                safeDIBuilder: ((Loop, LazilyInstantiated<Session>) -> Middle)?
		            ) {
		                self.loop = loop
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let loop: Loop.SafeDIMockConfiguration
		            let safeDIBuilder: ((Loop, LazilyInstantiated<Session>) -> Middle)?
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
		}
		#endif

		"""])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Core`, which declares `Session` and `Row`; `Feature`, which declares `Feed`, a public mock whose tree holds a place
	/// of `any Row`; `Shelf`, whose public mock builds `Feed` and receives `session` only if available as an optional
	/// wrapper; and `App`, which fills the place and declares the mocked types.
	private static let modules = fixtures(
		coreFile: """
		import SafeDI

		public protocol Row {}

		@Instantiable
		public final class Session: Instantiable {
		    public init() {}
		}
		""",
		rootFile: """
		import Core
		import SafeDI

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(screen: Screen, session: LazilyInstantiated<Session>) {
		        self.screen = screen
		        self.session = session
		    }

		    @Instantiated let screen: Screen
		    @Instantiated let session: LazilyInstantiated<Session>
		}
		""",
	)

	/// `Feed`, a public mock that receives `session` and holds a place of `any Row` beneath its pages.
	private static let feedReceivingSession = """
	import Core
	import SafeDI

	@Instantiable(generateMock: .public)
	public final class Feed: Instantiable {
	    init(session: Session, pagesBuilder: Instantiator<Pages>) {
	        self.session = session
	        self.pagesBuilder = pagesBuilder
	    }

	    @Received let session: Session
	    @Instantiated let pagesBuilder: Instantiator<Pages>
	}
	"""

	/// The modules above where `Session` forwards an `id`, so no mock builds it, `Feed` receives nothing of it, so the fill
	/// reads the caller's declaration, and `Root` receives the wrapper: `mock()` takes `session: Session` and binds the
	/// wrapper it makes of it apart, as `session_lazilyInstantiated`.
	private static let modulesWhereRootReceivesWrapperOfValueNoMockBuilds = fixtures(
		coreFile: """
		import SafeDI

		public protocol Row {}

		@Instantiable
		public final class Session: Instantiable {
		    public init(id: Int) {
		        self.id = id
		    }

		    @Forwarded let id: Int
		}
		""",
		feedFile: """
		import SafeDI

		@Instantiable(generateMock: .public)
		public final class Feed: Instantiable {
		    init(pagesBuilder: Instantiator<Pages>) {
		        self.pagesBuilder = pagesBuilder
		    }

		    @Instantiated let pagesBuilder: Instantiator<Pages>
		}
		""",
		rootFile: """
		import Core
		import SafeDI

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(screen: Screen, session: LazilyInstantiated<Session>) {
		        self.screen = screen
		        self.session = session
		    }

		    @Instantiated let screen: Screen
		    @Received let session: LazilyInstantiated<Session>
		}
		""",
	)

	/// The modules above where `Root` receives the wrapper of a value no mock builds, as
	/// `modulesWhereRootReceivesWrapperOfValueNoMockBuilds` describes, and instantiates `Middle`, which requires the wrapper
	/// and instantiates `Screen`.
	private static let modulesWhereTypeBetweenRequiresWrapperMockBindsApart = fixtures(
		coreFile: """
		import SafeDI

		public protocol Row {}

		@Instantiable
		public final class Session: Instantiable {
		    public init(id: Int) {
		        self.id = id
		    }

		    @Forwarded let id: Int
		}
		""",
		feedFile: """
		import SafeDI

		@Instantiable(generateMock: .public)
		public final class Feed: Instantiable {
		    init(pagesBuilder: Instantiator<Pages>) {
		        self.pagesBuilder = pagesBuilder
		    }

		    @Instantiated let pagesBuilder: Instantiator<Pages>
		}
		""",
		rootFile: """
		import Core
		import SafeDI

		@Instantiable
		public final class Middle: Instantiable {
		    public init(screen: Screen, session: LazilyInstantiated<Session>) {
		        self.screen = screen
		        self.session = session
		    }

		    @Instantiated let screen: Screen
		    @Received let session: LazilyInstantiated<Session>
		}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(middle: Middle, session: LazilyInstantiated<Session>) {
		        self.middle = middle
		        self.session = session
		    }

		    @Instantiated let middle: Middle
		    @Received let session: LazilyInstantiated<Session>
		}
		""",
	)

	/// The modules above where `Root` instantiates `middleBuilder: Instantiator<Middle>`, and `Middle` forwards the wrapper
	/// of a value no mock builds and instantiates `Screen`.
	private static let modulesWhereTypeBetweenForwardsWrapper = fixtures(
		coreFile: """
		import SafeDI

		public protocol Row {}

		@Instantiable
		public final class Session: Instantiable {
		    public init(id: Int) {
		        self.id = id
		    }

		    @Forwarded let id: Int
		}
		""",
		feedFile: """
		import SafeDI

		@Instantiable(generateMock: .public)
		public final class Feed: Instantiable {
		    init(pagesBuilder: Instantiator<Pages>) {
		        self.pagesBuilder = pagesBuilder
		    }

		    @Instantiated let pagesBuilder: Instantiator<Pages>
		}
		""",
		rootFile: """
		import Core
		import SafeDI

		@Instantiable
		public final class Middle: Instantiable {
		    public init(screen: Screen, session: LazilyInstantiated<Session>) {
		        self.screen = screen
		        self.session = session
		    }

		    @Instantiated let screen: Screen
		    @Forwarded let session: LazilyInstantiated<Session>
		}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(middleBuilder: Instantiator<Middle>) {
		        self.middleBuilder = middleBuilder
		    }

		    @Instantiated let middleBuilder: Instantiator<Middle>
		}
		""",
	)

	/// The modules above where `Root` receives the wrapper of a value no mock builds, as
	/// `modulesWhereRootReceivesWrapperOfValueNoMockBuilds` describes, and instantiates `Pane`, which receives the wrapper
	/// only if available as an optional too and instantiates `Screen`.
	private static let modulesWhereTwoTypesReceiveWrapperOnlyIfAvailableMockBindsApart = fixtures(
		coreFile: """
		import SafeDI

		public protocol Row {}

		@Instantiable
		public final class Session: Instantiable {
		    public init(id: Int) {
		        self.id = id
		    }

		    @Forwarded let id: Int
		}
		""",
		feedFile: """
		import SafeDI

		@Instantiable(generateMock: .public)
		public final class Feed: Instantiable {
		    init(pagesBuilder: Instantiator<Pages>) {
		        self.pagesBuilder = pagesBuilder
		    }

		    @Instantiated let pagesBuilder: Instantiator<Pages>
		}
		""",
		rootFile: """
		import Core
		import SafeDI

		@Instantiable
		public final class Pane: Instantiable {
		    public init(screen: Screen, session: LazilyInstantiated<Session>?) {
		        self.screen = screen
		        self.session = session
		    }

		    @Instantiated let screen: Screen
		    @Received(onlyIfAvailable: true) let session: LazilyInstantiated<Session>?
		}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(pane: Pane, session: LazilyInstantiated<Session>) {
		        self.pane = pane
		        self.session = session
		    }

		    @Instantiated let pane: Pane
		    @Received let session: LazilyInstantiated<Session>
		}
		""",
	)

	/// The modules above where `Middle` instantiates `Loop`, which instantiates `Screen` and `nextBuilder:
	/// Instantiator<Next>`, and `Next` instantiates `Loop`, closing a lazy cycle whose members declare nothing of `session`.
	private static let modulesWhereCycleMemberBetweenTakesNoParameterOfLabel = fixtures(
		coreFile: """
		import SafeDI

		public protocol Row {}

		@Instantiable
		public final class Session: Instantiable {
		    public init(id: Int) {
		        self.id = id
		    }

		    @Forwarded let id: Int
		}
		""",
		feedFile: """
		import SafeDI

		@Instantiable(generateMock: .public)
		public final class Feed: Instantiable {
		    init(pagesBuilder: Instantiator<Pages>) {
		        self.pagesBuilder = pagesBuilder
		    }

		    @Instantiated let pagesBuilder: Instantiator<Pages>
		}
		""",
		rootFile: """
		import Core
		import SafeDI

		@Instantiable
		public final class Loop: Instantiable {
		    public init(screen: Screen, nextBuilder: Instantiator<Next>) {
		        self.screen = screen
		        self.nextBuilder = nextBuilder
		    }

		    @Instantiated let screen: Screen
		    @Instantiated let nextBuilder: Instantiator<Next>
		}

		@Instantiable
		public final class Next: Instantiable {
		    public init(loop: Loop) {
		        self.loop = loop
		    }

		    @Instantiated let loop: Loop
		}

		@Instantiable
		public final class Middle: Instantiable {
		    public init(loop: Loop, session: LazilyInstantiated<Session>) {
		        self.loop = loop
		        self.session = session
		    }

		    @Instantiated let loop: Loop
		    @Received let session: LazilyInstantiated<Session>
		}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(middle: Middle, session: LazilyInstantiated<Session>) {
		        self.middle = middle
		        self.session = session
		    }

		    @Instantiated let middle: Middle
		    @Received let session: LazilyInstantiated<Session>
		}
		""",
	)

	/// `Core`, holding `coreFile`; `Feature`, holding `feedFile`, and `Shelf` and `App` as `modules` describes them, `App`
	/// with `rootFile`.
	private static func fixtures(coreFile: String, feedFile: String = feedReceivingSession, rootFile: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: [
				coreFile,
			]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"""
				import Core
				import SafeDI

				@Instantiable
				public final class Page: Instantiable {
				    public init(row: any Row) {
				        self.row = row
				    }

				    @Instantiated public let row: any Row
				}
				""",
				"""
				import SafeDI

				@Instantiable
				public final class Pages: Instantiable {
				    public init(pageBuilder: Instantiator<Page>) {
				        self.pageBuilder = pageBuilder
				    }

				    @Instantiated public let pageBuilder: Instantiator<Page>
				}
				""",
				feedFile,
			], dependencies: ["Core"]),
			ModuleFixture(name: "Shelf", packageName: "Shop", swiftFileContent: [
				"""
				import Core
				import Feature
				import SafeDI

				@Instantiable(generateMock: .public)
				public final class Shelf: Instantiable {
				    init(feedBuilder: Instantiator<Feed>, session: LazilyInstantiated<Session>?) {
				        self.feedBuilder = feedBuilder
				        self.session = session
				    }

				    @Instantiated let feedBuilder: Instantiator<Feed>
				    @Received(onlyIfAvailable: true) let session: LazilyInstantiated<Session>?
				}
				""",
			], dependencies: ["Core", "Feature"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				"""
				import Core
				import SafeDI

				@Instantiable
				public final class Reader: Instantiable {
				    public init(session: Session) {
				        self.session = session
				    }

				    @Received let session: Session
				}
				""",
				"""
				import Core
				import SafeDI

				@Instantiable(fulfillingAdditionalTypes: [Row.self])
				public final class DefaultRow: Instantiable, Row {
				    public init(reader: Reader) {
				        self.reader = reader
				    }

				    @Instantiated let reader: Reader
				}
				""",
				"""
				import Core
				import SafeDI
				import Shelf

				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(session: LazilyInstantiated<Session>?, shelf: Shelf) {
				        self.session = session
				        self.shelf = shelf
				    }

				    @Received(onlyIfAvailable: true) let session: LazilyInstantiated<Session>?
				    @Instantiated let shelf: Shelf
				}
				""",
				rootFile,
			], dependencies: ["Core", "Feature", "Shelf"]),
		]
	}
}
