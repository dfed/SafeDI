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

/// The order of a mock root's children where a public mock's call fills a hole with a tree that calls another public
/// mock, whose fill reads a value the mock root declares only if available: 2.4.5's tree builds the declaration before
/// every call whose fills read it at any depth, and passes `nil` only to a call the declaration waits on.
struct SafeDIToolPublicMockNestedFillOrderTests: ~Copyable {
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
	mutating func mock_buildsReadValueBeforeCallWhoseNestedFillReadsIt_whenFillOfPublicMockCallCallsAnotherPublicMock() async throws {
		// `Screen` builds `filter`, which receives `service`, and `otherService`. Each `Service` call fills its hole with
		// `DefaultUserService`, whose `Board` call fills its own with `DefaultWidget`, whose `Cache` call builds `TokenCache`,
		// which reads `filter` only if available. `filter` waits on `service`, whose `TokenCache` gets `nil`, and is built
		// before `otherService`, whose `TokenCache` gets it: the read two fills deep orders `otherService` after `filter`.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(
					name: "Core",
					packageName: "Shop",
					swiftFileContent: [
						"""
						public protocol FilterProtocol {}
						""",
						"""
						@Instantiable
						public struct TokenCache: Instantiable {
						    public init(filter: (any FilterProtocol)?) {
						        self.filter = filter
						    }

						    @Received(onlyIfAvailable: true) let filter: (any FilterProtocol)?
						}
						""",
						"""
						@Instantiable(generateMock: .public)
						public struct Cache: Instantiable {
						    package init(tokenCache: TokenCache) {
						        self.tokenCache = tokenCache
						    }

						    @Instantiated let tokenCache: TokenCache
						}
						""",
						"""
						public protocol UserService {}
						""",
						"""
						public struct AnyUserService: UserService {
						    public init(_ userService: any UserService) {
						        self.userService = userService
						    }

						    public let userService: any UserService
						}
						""",
						"""
						@Instantiable(generateMock: .public)
						public struct Service: Instantiable {
						    package init(userService: AnyUserService) {
						        self.userService = userService
						    }

						    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
						}
						""",
						"""
						public protocol Widget {}
						""",
						"""
						public struct AnyWidget: Widget {
						    public init(_ widget: any Widget) {
						        self.widget = widget
						    }

						    public let widget: any Widget
						}
						""",
						"""
						@Instantiable(generateMock: .public)
						public struct Board: Instantiable {
						    package init(widget: AnyWidget) {
						        self.widget = widget
						    }

						    @Instantiated(fulfilledByType: "DefaultWidget", erasedToConcreteExistential: true) let widget: AnyWidget
						}
						""",
					],
					activeCompilationConditions: ["DEBUG"],
				),
				ModuleFixture(
					name: "App",
					packageName: "Shop",
					swiftFileContent: [
						"""
						import Core

						@Instantiable(generateMock: .public)
						public final class Screen: Instantiable {
						    public init(service: Service, otherService: Service, filter: any FilterProtocol) {
						        self.service = service
						        self.otherService = otherService
						        self.filter = filter
						    }

						    @Instantiated let service: Service
						    @Instantiated let otherService: Service
						    @Instantiated let filter: any FilterProtocol
						}
						""",
						"""
						import Core

						@Instantiable(fulfillingAdditionalTypes: [FilterProtocol.self])
						public final class AppFilter: Instantiable, FilterProtocol {
						    public init(service: Service) {
						        self.service = service
						    }

						    @Received let service: Service
						}
						""",
						"""
						import Core

						@Instantiable
						public final class DefaultUserService: UserService, Instantiable {
						    public init(board: Board) {
						        self.board = board
						    }

						    @Instantiated let board: Board
						}
						""",
						"""
						import Core

						@Instantiable
						public final class DefaultWidget: Widget, Instantiable {
						    public init(cache: Cache) {
						        self.cache = cache
						    }

						    @Instantiated let cache: Cache
						}
						""",
					],
					dependencies: ["Core"],
					activeCompilationConditions: ["DEBUG"],
				),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles["App.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Core)
		import Core
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            service: ((@escaping () -> AnyUserService) -> Service)? = nil,
		            filter: ((Service) -> any FilterProtocol)? = nil,
		            otherService: ((@escaping () -> AnyUserService) -> Service)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service,
		                filter: filter,
		                otherService: otherService
		            )
		        }

		        public var service: ((@escaping () -> AnyUserService) -> Service)? { __safeDI_storage.service }
		        public var filter: ((Service) -> any FilterProtocol)? { __safeDI_storage.filter }
		        public var otherService: ((@escaping () -> AnyUserService) -> Service)? { __safeDI_storage.otherService }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                service: ((@escaping () -> AnyUserService) -> Service)?,
		                filter: ((Service) -> any FilterProtocol)?,
		                otherService: ((@escaping () -> AnyUserService) -> Service)?
		            ) {
		                self.service = service
		                self.filter = filter
		                self.otherService = otherService
		            }

		            let service: ((@escaping () -> AnyUserService) -> Service)?
		            let filter: ((Service) -> any FilterProtocol)?
		            let otherService: ((@escaping () -> AnyUserService) -> Service)?
		        }
		    }

		    public static func mock(
		        defaultUserService_AnyUserServiceBuilder: (() -> AnyUserService)? = nil,
		        defaultWidget_AnyWidgetBuilder: (() -> AnyWidget)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        Screen.__safeDI_mock(defaultUserService_AnyUserServiceBuilder: defaultUserService_AnyUserServiceBuilder, defaultWidget_AnyWidgetBuilder: defaultWidget_AnyWidgetBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        defaultUserService_AnyUserServiceBuilder __safeDI_defaultUserService_AnyUserServiceBuilder: (() -> AnyUserService)? = nil,
		        defaultWidget_AnyWidgetBuilder __safeDI_defaultWidget_AnyWidgetBuilder: (() -> AnyWidget)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_service() -> Service {
		            func __safeDI_defaultUserService_AnyUserServiceBuilder_Service_userService() -> AnyUserService {
		                func __safeDI_userService() -> DefaultUserService {
		                    func __safeDI_board() -> Board {
		                        func __safeDI_defaultWidget_AnyWidgetBuilder_Board_widget() -> AnyWidget {
		                            func __safeDI_widget() -> DefaultWidget {
		                                func __safeDI_cache() -> Cache {
		                                    let tokenCache = TokenCache(filter: nil)
		                                    return Cache(tokenCache: tokenCache)
		                                }
		                                let cache: Cache = __safeDI_cache()
		                                return DefaultWidget(cache: cache)
		                            }
		                            let widget = AnyWidget(__safeDI_widget())
		                            return widget
		                        }
		                        func __safeDI_defaultWidget_AnyWidgetBuilder_Board() -> Board.SafeDIMockScope_DefaultWidget_AnyWidget.__safeDI_Builder<AnyWidget> {
		                            .init(widget: { _ in __safeDI_defaultWidget_AnyWidgetBuilder_Board_widget() })
		                        }
		                        _ = Board.__safeDI_Board_mock_406AA2D47CBB4A54.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Board.__safeDI_mock(defaultWidget_AnyWidgetBuilder: __safeDI_defaultWidget_AnyWidgetBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_defaultWidget_AnyWidgetBuilder_Board())
		                    }
		                    let board: Board = __safeDI_board()
		                    return DefaultUserService(board: board)
		                }
		                let userService = AnyUserService(__safeDI_userService())
		                return userService
		            }
		            func __safeDI_defaultUserService_AnyUserServiceBuilder_Service() -> Service.SafeDIMockScope_DefaultUserService_AnyUserService.__safeDI_Builder<AnyUserService> {
		                .init(userService: { _ in __safeDI_defaultUserService_AnyUserServiceBuilder_Service_userService() })
		            }
		            _ = Service.__safeDI_Service_mock_182DBC7FE6501724.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder({ if let __safeDI_defaultUserService_AnyUserServiceBuilder { __safeDI_defaultUserService_AnyUserServiceBuilder() } else { __safeDI_defaultUserService_AnyUserServiceBuilder_Service_userService() } }) } else { Service.__safeDI_mock(defaultUserService_AnyUserServiceBuilder: __safeDI_defaultUserService_AnyUserServiceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_defaultUserService_AnyUserServiceBuilder_Service()) }
		        }
		        let service: Service = __safeDI_service()
		        let filter: any FilterProtocol = if let safeDIBuilder = safeDIOverrides.filter { safeDIBuilder(service) } else { AppFilter(service: service) }
		        func __safeDI_otherService() -> Service {
		            func __safeDI_defaultUserService_AnyUserServiceBuilder_Service_userService() -> AnyUserService {
		                func __safeDI_userService() -> DefaultUserService {
		                    func __safeDI_board() -> Board {
		                        func __safeDI_defaultWidget_AnyWidgetBuilder_Board_widget() -> AnyWidget {
		                            func __safeDI_widget() -> DefaultWidget {
		                                func __safeDI_cache() -> Cache {
		                                    let tokenCache = TokenCache(filter: filter)
		                                    return Cache(tokenCache: tokenCache)
		                                }
		                                let cache: Cache = __safeDI_cache()
		                                return DefaultWidget(cache: cache)
		                            }
		                            let widget = AnyWidget(__safeDI_widget())
		                            return widget
		                        }
		                        func __safeDI_defaultWidget_AnyWidgetBuilder_Board() -> Board.SafeDIMockScope_DefaultWidget_AnyWidget.__safeDI_Builder<AnyWidget> {
		                            .init(widget: { _ in __safeDI_defaultWidget_AnyWidgetBuilder_Board_widget() })
		                        }
		                        _ = Board.__safeDI_Board_mock_406AA2D47CBB4A54.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Board.__safeDI_mock(defaultWidget_AnyWidgetBuilder: __safeDI_defaultWidget_AnyWidgetBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_defaultWidget_AnyWidgetBuilder_Board())
		                    }
		                    let board: Board = __safeDI_board()
		                    return DefaultUserService(board: board)
		                }
		                let userService = AnyUserService(__safeDI_userService())
		                return userService
		            }
		            func __safeDI_defaultUserService_AnyUserServiceBuilder_Service() -> Service.SafeDIMockScope_DefaultUserService_AnyUserService.__safeDI_Builder<AnyUserService> {
		                .init(userService: { _ in __safeDI_defaultUserService_AnyUserServiceBuilder_Service_userService() })
		            }
		            _ = Service.__safeDI_Service_mock_182DBC7FE6501724.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = safeDIOverrides.otherService { safeDIBuilder({ if let __safeDI_defaultUserService_AnyUserServiceBuilder { __safeDI_defaultUserService_AnyUserServiceBuilder() } else { __safeDI_defaultUserService_AnyUserServiceBuilder_Service_userService() } }) } else { Service.__safeDI_mock(defaultUserService_AnyUserServiceBuilder: __safeDI_defaultUserService_AnyUserServiceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_defaultUserService_AnyUserServiceBuilder_Service()) }
		        }
		        let otherService: Service = __safeDI_otherService()
		        return Screen(service: service, otherService: otherService, filter: filter)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_mock_A5AAA9228625E0EC {}
		}
		#endif
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
