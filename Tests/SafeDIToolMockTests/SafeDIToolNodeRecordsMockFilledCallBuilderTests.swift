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

/// A mock root whose `mock()` binds a builder of its calls of another module's public mock before its nodes, laid out from
/// node records: the builder `mock()` takes for a filled call's places bound apart from its label, an adapter of a builder
/// a call passes up, and the mocked type's own receive of a passed-up builder bound again under its label. Each cell pins
/// the whole mock, which is the walk's text, and that node records lay the root out, with no refusal site.
struct SafeDIToolNodeRecordsMockFilledCallBuilderTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests – a filled call's builder bound apart from its label

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutBuilderBoundApart_whenRootsChildTakesBuildersLabel() async throws {
		let (output, reports, sites) = try await mockOfRoot(modules: Self.screenAndApp(app: """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(screen: Screen, serviceBuilder: Helper) {
		        self.screen = screen
		        self.serviceBuilder = serviceBuilder
		    }

		    @Instantiated let screen: Screen
		    @Instantiated let serviceBuilder: Helper
		}

		@Instantiable
		public final class Helper: Instantiable {
		    public init() {}
		}

		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class DefaultService: Service, Instantiable {
		    public init() {}
		}
		"""))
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
		            screen: ((@escaping () -> Service) -> Screen)? = nil,
		            serviceBuilder: (() -> Helper)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                serviceBuilder: serviceBuilder
		            )
		        }

		        var screen: ((@escaping () -> Service) -> Screen)? { __safeDI_storage.screen }
		        var serviceBuilder: (() -> Helper)? { __safeDI_storage.serviceBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: ((@escaping () -> Service) -> Screen)?,
		                serviceBuilder: (() -> Helper)?
		            ) {
		                self.screen = screen
		                self.serviceBuilder = serviceBuilder
		            }

		            let screen: ((@escaping () -> Service) -> Screen)?
		            let serviceBuilder: (() -> Helper)?
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_serviceBuilder_ = serviceBuilder
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service() -> Service {
		                let service: Service = DefaultService()
		                return service
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in __safeDI_serviceBuilder_Screen_service() })
		            }
		            _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder({ if let __safeDI_serviceBuilder_ { __safeDI_serviceBuilder_() } else { __safeDI_serviceBuilder_Screen_service() } }) } else { Screen.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder_.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen()) }
		        }
		        let screen: Screen = __safeDI_screen()
		        let serviceBuilder = if let safeDIBuilder = safeDIOverrides.serviceBuilder { safeDIBuilder() } else { Helper() }
		        return Root(screen: screen, serviceBuilder: serviceBuilder)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(sites == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutBuilderBoundApart_whenTwinMakesTheCallInWorldsTheModuleShares() async throws {
		// `Twin` makes the same call, so the module judges the call's fills once and `Root`'s world is named from its top
		// graph; its tree is built, since its call fills a builder, and laid out from the world built whole.
		let (output, reports, sites) = try await mockOfRoot(modules: Self.screenAndApp(app: """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(screen: Screen, serviceBuilder: Helper) {
		        self.screen = screen
		        self.serviceBuilder = serviceBuilder
		    }

		    @Instantiated let screen: Screen
		    @Instantiated let serviceBuilder: Helper
		}

		@Instantiable(generateMock: true)
		public final class Twin: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated let screen: Screen
		}

		@Instantiable
		public final class Helper: Instantiable {
		    public init() {}
		}

		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class DefaultService: Service, Instantiable {
		    public init() {}
		}
		"""), sharesMockWorlds: true)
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
		            screen: ((@escaping () -> Service) -> Screen)? = nil,
		            serviceBuilder: (() -> Helper)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                serviceBuilder: serviceBuilder
		            )
		        }

		        var screen: ((@escaping () -> Service) -> Screen)? { __safeDI_storage.screen }
		        var serviceBuilder: (() -> Helper)? { __safeDI_storage.serviceBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: ((@escaping () -> Service) -> Screen)?,
		                serviceBuilder: (() -> Helper)?
		            ) {
		                self.screen = screen
		                self.serviceBuilder = serviceBuilder
		            }

		            let screen: ((@escaping () -> Service) -> Screen)?
		            let serviceBuilder: (() -> Helper)?
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_serviceBuilder_ = serviceBuilder
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service() -> Service {
		                let service: Service = DefaultService()
		                return service
		            }
		            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		                .init(service: { _ in __safeDI_serviceBuilder_Screen_service() })
		            }
		            _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder({ if let __safeDI_serviceBuilder_ { __safeDI_serviceBuilder_() } else { __safeDI_serviceBuilder_Screen_service() } }) } else { Screen.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder_.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen()) }
		        }
		        let screen: Screen = __safeDI_screen()
		        let serviceBuilder = if let safeDIBuilder = safeDIOverrides.serviceBuilder { safeDIBuilder() } else { Helper() }
		        return Root(screen: screen, serviceBuilder: serviceBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Twin {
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
		    ) -> Twin {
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
		        return Twin(screen: screen)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(sites == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutBuilderBoundApart_whenFillDeclaresBuildersLabel() async throws {
		let (output, reports, sites) = try await mockOfRoot(modules: Self.screenAndApp(app: """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated let screen: Screen
		}

		@Instantiable
		public final class Helper: Instantiable {
		    public init() {}
		}

		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class DefaultService: Service, Instantiable {
		    public init(serviceBuilder: Helper) {
		        self.serviceBuilder = serviceBuilder
		    }

		    @Instantiated let serviceBuilder: Helper
		}
		"""))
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
		        let __safeDI_serviceBuilder = serviceBuilder
		        func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service() -> Service {
		                func __safeDI_service() -> DefaultService {
		                    let serviceBuilder = Helper()
		                    return DefaultService(serviceBuilder: serviceBuilder)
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
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(sites == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutBuilderBoundApart_whenAliasTakesBuildersLabel() async throws {
		let (output, reports, sites) = try await mockOfRoot(modules: Self.screenAndApp(app: """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(screen: Screen, reader: Reader) {
		        self.screen = screen
		        self.reader = reader
		    }

		    @Instantiated let screen: Screen
		    @Instantiated let reader: Reader
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(serviceBuilder: Screen) {
		        self.serviceBuilder = serviceBuilder
		    }

		    @Received(fulfilledByDependencyNamed: "screen", ofType: Screen.self) let serviceBuilder: Screen
		}

		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class DefaultService: Service, Instantiable {
		    public init() {}
		}
		"""))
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
		            screen: ((@escaping () -> Service) -> Screen)? = nil,
		            reader: ((Screen) -> Reader)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                reader: reader
		            )
		        }

		        var screen: ((@escaping () -> Service) -> Screen)? { __safeDI_storage.screen }
		        var reader: ((Screen) -> Reader)? { __safeDI_storage.reader }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: ((@escaping () -> Service) -> Screen)?,
		                reader: ((Screen) -> Reader)?
		            ) {
		                self.screen = screen
		                self.reader = reader
		            }

		            let screen: ((@escaping () -> Service) -> Screen)?
		            let reader: ((Screen) -> Reader)?
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_serviceBuilder = serviceBuilder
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
		        func __safeDI_reader() -> Reader {
		            let serviceBuilder: Screen = screen // Declared as Reader.serviceBuilder
		            return if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(serviceBuilder) } else { Reader(serviceBuilder: serviceBuilder) }
		        }
		        let reader: Reader = __safeDI_reader()
		        return Root(screen: screen, reader: reader)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(sites == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutBuilderBoundApart_whenParameterTakesBuildersLabel() async throws {
		// `Root` receives `serviceBuilder`, which nothing in its tree builds, so `mock()` takes it as a parameter.
		let (output, reports, sites) = try await mockOfRoot(modules: Self.screenAndApp(app: """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(screen: Screen, serviceBuilder: Helper) {
		        self.screen = screen
		        self.serviceBuilder = serviceBuilder
		    }

		    @Instantiated let screen: Screen
		    @Received let serviceBuilder: Helper
		}

		public final class Helper {
		    public init() {}
		}

		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class DefaultService: Service, Instantiable {
		    public init() {}
		}
		"""))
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
		        serviceBuilder: Helper,
		        serviceBuilder_: (() -> Service)? = nil,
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
		            return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder({ if let serviceBuilder_ { serviceBuilder_() } else { __safeDI_serviceBuilder_Screen_service() } }) } else { Screen.__safeDI_mock(serviceBuilder: serviceBuilder_.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen()) }
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(screen: screen, serviceBuilder: serviceBuilder)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(sites == [])
	}

	// MARK: Tests – what `mock()` binds of a builder a call passes up

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutAdapterOfPassedUpBuilder_whenAnotherCallsPlaceOfHoleTypeIsPlain() async throws {
		// `First` holds `Gizmo` in an `Instantiator` and `Second` by value, so `Screen`'s mock takes one builder and binds
		// an adapter of it for `First`'s call.
		let (output, reports, sites) = try await mockOfRoot(modules: [
			ModuleFixture(name: "Core", packageName: "core", swiftFileContentByFilePath: [
				"Core.swift": """
				import SafeDI

				open class Gizmo: Instantiable {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public struct First: Instantiable {
				    init(gizmoBuilder: Instantiator<Gizmo>) {
				        self.gizmoBuilder = gizmoBuilder
				    }

				    @Instantiated let gizmoBuilder: Instantiator<Gizmo>
				}

				@Instantiable(generateMock: .public)
				public struct Second: Instantiable {
				    init(gizmo: Gizmo) {
				        self.gizmo = gizmo
				    }

				    @Instantiated let gizmo: Gizmo
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: [
				"Screen.swift": """
				import Core
				import SafeDI

				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(first: First, second: Second) {
				        self.first = first
				        self.second = second
				    }

				    @Instantiated let first: First
				    @Instantiated let second: Second
				}
				""",
			], dependencies: ["Core"]),
		], root: "Screen")
		#expect(output == generatedFileHeader + """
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
		            first: ((@escaping Instantiator<Gizmo>.Builder) -> First)? = nil,
		            second: ((@escaping () -> Gizmo) -> Second)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                first: first,
		                second: second
		            )
		        }

		        var first: ((@escaping Instantiator<Gizmo>.Builder) -> First)? { __safeDI_storage.first }
		        var second: ((@escaping () -> Gizmo) -> Second)? { __safeDI_storage.second }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                first: ((@escaping Instantiator<Gizmo>.Builder) -> First)?,
		                second: ((@escaping () -> Gizmo) -> Second)?
		            ) {
		                self.first = first
		                self.second = second
		            }

		            let first: ((@escaping Instantiator<Gizmo>.Builder) -> First)?
		            let second: ((@escaping () -> Gizmo) -> Second)?
		        }
		    }

		    static func mock(
		        gizmoBuilder: @escaping () -> Gizmo,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_gizmoBuilder = gizmoBuilder
		        let __safeDI_gizmoBuilder_: Instantiator<Gizmo>.Builder = { _ in __safeDI_gizmoBuilder() }
		        _ = First.__safeDI_First_mock_F35A1ABA2A8BD0CD.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_first() -> First {
		            let gizmoBuilder: Instantiator<Gizmo>.Builder = __safeDI_gizmoBuilder_
		            return if let safeDIBuilder = safeDIOverrides.first { safeDIBuilder(gizmoBuilder) } else { First.__safeDI_mock(gizmoBuilder: .init(__safeDI_noScope: gizmoBuilder)) }
		        }
		        let first: First = __safeDI_first()
		        _ = Second.__safeDI_Second_mock_4AA306DE1EA05F15.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_second() -> Second {
		            let gizmoBuilder: () -> Gizmo = __safeDI_gizmoBuilder
		            return if let safeDIBuilder = safeDIOverrides.second { safeDIBuilder(gizmoBuilder) } else { Second.__safeDI_mock(gizmoBuilder: .init(__safeDI_noScope: gizmoBuilder)) }
		        }
		        let second: Second = __safeDI_second()
		        return Screen(first: first, second: second)
		    }
		}
		#endif
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(sites == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutReceiveBoundAgain_whenRootReceivesBuilderItsSendableFunctionPassesUp() async throws {
		// `Root` receives `holeBuilder`, the builder `Panel`'s call inside `Screen`'s `SendableInstantiator` passes up, which
		// the mock binds again under its label from the `@Sendable` builder it takes.
		let (output, reports, sites) = try await mockOfRoot(modules: [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContentByFilePath: ["Panel.swift": """
			import SafeDI

			public final class Hole: Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable, @unchecked Sendable {
			    init(holeBuilder: Instantiator<Hole>) {
			        self.holeBuilder = holeBuilder
			    }

			    @Instantiated let holeBuilder: Instantiator<Hole>
			}
			"""]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContentByFilePath: ["Root.swift": """
			import Core
			import SafeDI

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(screenBuilder: SendableInstantiator<Screen>, holeBuilder: @escaping Instantiator<Hole>.Builder) {
			        self.screenBuilder = screenBuilder
			        self.holeBuilder = holeBuilder
			    }

			    @Instantiated let screenBuilder: SendableInstantiator<Screen>
			    @Received let holeBuilder: Instantiator<Hole>.Builder
			}

			@Instantiable
			public final class Screen: Instantiable, @unchecked Sendable {
			    public init(panel: Panel) {
			        self.panel = panel
			    }

			    @Instantiated let panel: Panel
			}
			"""], dependencies: ["Core"]),
		])
		#expect(output == generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screenBuilder: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder
		            )
		        }

		        var screenBuilder: Screen.SafeDIMockConfiguration { __safeDI_storage.screenBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                screenBuilder: Screen.SafeDIMockConfiguration
		            ) {
		                self.screenBuilder = screenBuilder
		            }

		            let screenBuilder: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        holeSendableBuilder: @escaping SendableInstantiator<Hole>.Builder,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let holeBuilder: Instantiator<Hole>.Builder = holeSendableBuilder
		        let __safeDI_screenBuilder__overrides = safeDIOverrides.screenBuilder
		        _ = Panel.__safeDI_Panel_mock_F0F10F2194E82F9F.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        @Sendable nonisolated func __safeDI_panel() -> Panel {
		            let holeBuilder: Instantiator<Hole>.Builder = holeSendableBuilder
		            return if let safeDIBuilder = __safeDI_screenBuilder__overrides.panel { safeDIBuilder(holeBuilder) } else { Panel.__safeDI_mock(holeBuilder: .init(__safeDI_noScope: holeBuilder)) }
		        }
		        @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		            let panel: Panel = __safeDI_panel()
		            return if let safeDIBuilder = __safeDI_screenBuilder__overrides.safeDIBuilder { safeDIBuilder(panel) } else { Screen(panel: panel) }
		        }
		        let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		        return Root(screenBuilder: screenBuilder, holeBuilder: holeBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            panel: (@Sendable (@escaping Instantiator<Hole>.Builder) -> Panel)? = nil,
		            _ safeDIBuilder: (@Sendable (Panel) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: (@Sendable (@escaping Instantiator<Hole>.Builder) -> Panel)? { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Panel) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                panel: (@Sendable (@escaping Instantiator<Hole>.Builder) -> Panel)?,
		                safeDIBuilder: (@Sendable (Panel) -> Screen)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: (@Sendable (@escaping Instantiator<Hole>.Builder) -> Panel)?
		            let safeDIBuilder: (@Sendable (Panel) -> Screen)?
		        }
		    }
		}
		#endif

		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(sites == [])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Module `Feed`, which declares `Service` and `Screen`, whose public mock takes a builder of `service`, and module `App`,
	/// whose file is `app` after the imports of `Feed` and SafeDI.
	private static func screenAndApp(app: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": """
			import SafeDI

			public protocol Service {}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(service: Service) {
			        self.service = service
			    }

			    @Instantiated let service: Service
			}
			"""]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
	}

	/// The mock file of the module that declares `root` (the last of `modules`), the reports of `root`'s mock, and every
	/// site that refuses a mock root's world, with mock roots laid out from node records and filled calls recorded, the
	/// module sharing its mock worlds where `sharesMockWorlds` holds.
	private mutating func mockOfRoot(modules: [ModuleFixture], root: String = "Root", sharesMockWorlds: Bool = false) async throws -> (output: String?, reports: [NodeRecordsReport], sites: [String]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		let (output, sites) = try await NodeRecordsObservation.$sharesMockWorlds.withValue(sharesMockWorlds) {
			try await NodeRecordsChecks.$pinnedSharesMockWorlds.withValue(sharesMockWorlds) {
				try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
					try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
						try await NodeRecordRefusalSiteChecks.layingOutMockRoots(recordsFilledCalls: true, filesToDelete: &filesToDelete) { filesToDelete in
							try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
						}
					}
				}
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.isMockRoot && report.root == root {
			reports.append(report)
		}
		let moduleName = try #require(modules.last?.name)
		return (output.modules[moduleName]?.generatedFiles.values.first, reports, sites)
	}
}
