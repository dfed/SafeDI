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

/// A place inside a public mock's fill: `Outer`'s public mock calls `Inner`'s and fills `Inner`'s hole with a type whose
/// tree holds a hole `Outer` cannot fill. `Outer`'s enum has one case per call and builder filled, `<call>_<builder>`,
/// holding `Outer`'s level, the scope value `Inner`'s mock handed the fill, and the enum of the type the fill builds,
/// nested by type, as a seam's place inside a fill is (`SafeDIToolSeamPlaceInsideFillTests`). A module that calls
/// `Outer`'s mock reads a value `Inner`'s levels hold through one reader per enum of `Inner`'s that leads to it, and fills
/// each route with the value nearest the place there, or with its own. Each test compiles every module and compares the values the mocks build with those of the same
/// graph's mock built inline, every public mock internal.
struct SafeDIToolPublicMockPlaceInsideFillTests: ~Copyable {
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
	mutating func generate_nestsPlaceInsideFillByType_whenPublicMockFillsCalledMocksHoleWithTypeHoldingHoleItCannotFill() async throws {
		// `Inner`'s mock builds `service` at its root and in the `Screen` its `screenBuilder` builds, which forwards `id`.
		// `Outer`'s mock fills both with `DefaultService`, whose `gadget` only `App` can build: one case of `Outer`'s root,
		// `inner_serviceBuilder`, holds `Outer`'s level, `Inner`'s scope, and `DefaultService_Scope`. `App`'s `LiveGadget`
		// reads `id` only if available, which only the `screenBuilder` route of `Inner`'s holds: the reader finds it there.
		// On `Inner`'s root route `App` fills the place too, handing `LiveGadget` the `nil` inline hands it.
		try await expectPlaceInsideFill(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"]),
			middle: [
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: []),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"]),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let tag: Tag", "@Received(onlyIfAvailable: true) public let id: Int?"]),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [Self.probe(".outer.inner.screenBuilder.instantiate(7)")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Outer {
			    nonisolated public enum SafeDIMockScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {
			            public let tag: Tag
			        }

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
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(inner_serviceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            tag: (() -> Tag)? = nil,
			            inner: Inner.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                tag: tag,
			                inner: inner
			            )
			        }

			        public var tag: (() -> Tag)? { __safeDI_storage.tag }
			        public var inner: Inner.SafeDIOverrides { __safeDI_storage.inner }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                tag: (() -> Tag)?,
			                inner: Inner.SafeDIOverrides
			            ) {
			                self.tag = tag
			                self.inner = inner
			            }

			            let tag: (() -> Tag)?
			            let inner: Inner.SafeDIOverrides
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        gadgetBuilder: @escaping () -> any Gadget,
			        serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        Outer.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        gadgetBuilder __safeDI_gadgetBuilder: Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>,
			        serviceBuilder __safeDI_serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        let tag = if let safeDIBuilder = safeDIOverrides.tag { safeDIBuilder() } else { Tag() }
			        func __safeDI_serviceBuilder_(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
			            .init(screenBuilder: { values in __safeDI_screenBuilder(up: up.screenBuilder(values)) }, service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_screenBuilder(up: Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<any Service> {
			            .init(service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_service(up: SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIMockScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        func __safeDI_inner(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, safeDIOverrides: Inner.SafeDIOverrides) -> Inner {
			            _ = Inner.__safeDI_Inner_mock_3EBB13A82C3BF964.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_(up: up), safeDIOverrides: safeDIOverrides)
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIMockScope_Gadget.inner_serviceBuilder_Values(tag: tag)), safeDIOverrides: safeDIOverrides.inner)
			        return Outer(tag: tag, inner: inner)
			    }
			}

			extension Outer {
			    public enum __safeDI_Outer_mock_F03D5E67D31FE4BD {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            outer: Outer.SafeDIOverrides = .init(),
			            id: Int? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                outer: outer
			            )
			            self.id = id
			        }

			        var outer: Outer.SafeDIOverrides { __safeDI_storage.outer }
			        let id: Int?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                outer: Outer.SafeDIOverrides
			            ) {
			                self.outer = outer
			            }

			            let outer: Outer.SafeDIOverrides
			        }
			    }

			    static func mock(
			        gadgetBuilder: (() -> any Gadget)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let id: Int? = safeDIOverrides.id
			        func __safeDI_gadgetBuilder() -> Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { values in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { [values_tag = values.tag] id_handed in __safeDI_inner_serviceBuilder_(tag: values_tag, id: id_handed) }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built> {
			            .init(screenBuilder: { _ in __safeDI_screenBuilder(__safeDI_placeBuilder: __safeDI_placeBuilder) }, service: { values in __safeDI_placeBuilder(id) })
			        }
			        func __safeDI_screenBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(service: { values in __safeDI_placeBuilder(values.id) })
			        }
			        func __safeDI_inner_serviceBuilder_(tag: Tag, id: Int?) -> Outer.SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(tag: tag, id: id) })
			        }
			        func __safeDI_outer(safeDIOverrides: Outer.SafeDIOverrides) -> Outer {
			            _ = Outer.__safeDI_Outer_mock_F03D5E67D31FE4BD.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer.__safeDI_mock(gadgetBuilder: gadgetBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        let outer: Outer = __safeDI_outer(safeDIOverrides: safeDIOverrides.outer)
			        return Root(outer: outer)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsOuterLevelWhereNoInnerLevelHoldsValue_whenOneRouteOfCalledMockHoldsValuePublicMocksFillReads() async throws {
		// `Screen` forwards `session`, and `Outer` builds its own before `inner`: on the `screenBuilder` route `LiveGadget`
		// reads `Screen`'s, nearer, through the reader of `Inner`'s levels, and on the other `Outer`'s, which `Outer`'s level
		// carries. Every route binds `session`, so `App` fills both and passes nothing up.
		try await expectPlaceInsideFill(
			feature: [seamFixtureType(named: "Session", isFinalClass: true, declarations: [])] + Self.inner(screen: ["@Forwarded public let session: Session"]),
			middle: [
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"]),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let session: Session", "@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let session: Session"]),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [DifferentialValueProbe("Root.mock()"), DifferentialValueProbe("Root.mock().outer.inner.screenBuilder.instantiate(Session())")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Outer {
			    nonisolated public enum SafeDIMockScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {
			            public let session: Session
			        }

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
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(inner_serviceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            session: (() -> Session)? = nil,
			            inner: Inner.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                session: session,
			                inner: inner
			            )
			        }

			        public var session: (() -> Session)? { __safeDI_storage.session }
			        public var inner: Inner.SafeDIOverrides { __safeDI_storage.inner }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                session: (() -> Session)?,
			                inner: Inner.SafeDIOverrides
			            ) {
			                self.session = session
			                self.inner = inner
			            }

			            let session: (() -> Session)?
			            let inner: Inner.SafeDIOverrides
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        gadgetBuilder: @escaping () -> any Gadget,
			        serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        Outer.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        gadgetBuilder __safeDI_gadgetBuilder: Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>,
			        serviceBuilder __safeDI_serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
			        func __safeDI_serviceBuilder_(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
			            .init(screenBuilder: { values in __safeDI_screenBuilder(up: up.screenBuilder(values)) }, service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_screenBuilder(up: Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<any Service> {
			            .init(service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_service(up: SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIMockScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        func __safeDI_inner(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, safeDIOverrides: Inner.SafeDIOverrides) -> Inner {
			            _ = Inner.__safeDI_Inner_mock_5720E82B2981644A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_(up: up), safeDIOverrides: safeDIOverrides)
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIMockScope_Gadget.inner_serviceBuilder_Values(session: session)), safeDIOverrides: safeDIOverrides.inner)
			        return Outer(session: session, inner: inner)
			    }
			}

			extension Outer {
			    public enum __safeDI_Outer_mock_9F2E8E3550C871A9 {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            outer: Outer.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                outer: outer
			            )
			        }

			        var outer: Outer.SafeDIOverrides { __safeDI_storage.outer }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                outer: Outer.SafeDIOverrides
			            ) {
			                self.outer = outer
			            }

			            let outer: Outer.SafeDIOverrides
			        }
			    }

			    static func mock(
			        gadgetBuilder: (() -> any Gadget)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_gadgetBuilder() -> Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { values in __safeDI_inner_serviceBuilder(session: values.session, __safeDI_placeBuilder: { session in __safeDI_inner_serviceBuilder_(session: session) }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(session: Session, __safeDI_placeBuilder: @escaping (Session) -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built> {
			            .init(screenBuilder: { _ in __safeDI_screenBuilder(__safeDI_placeBuilder: __safeDI_placeBuilder) }, service: { values in __safeDI_placeBuilder(session) })
			        }
			        func __safeDI_screenBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Session) -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(service: { values in __safeDI_placeBuilder(values.session) })
			        }
			        func __safeDI_inner_serviceBuilder_(session: Session) -> Outer.SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(session: session) })
			        }
			        func __safeDI_outer(safeDIOverrides: Outer.SafeDIOverrides) -> Outer {
			            _ = Outer.__safeDI_Outer_mock_9F2E8E3550C871A9.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer.__safeDI_mock(gadgetBuilder: gadgetBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        let outer: Outer = __safeDI_outer(safeDIOverrides: safeDIOverrides.outer)
			        return Root(outer: outer)
			    }
			}
			#endif
			""",
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRouteItsNearestId_whenFillRequiresValueOneRouteOfCalledMockHolds(recordsFilledCalls _: Bool) async throws {
		// As above, but `LiveGadget` requires `id`, which only the `screenBuilder` route of `Inner`'s holds: one case of
		// `Outer`'s stands for both places. `App` fills it on the route whose reader finds `id` with that `id`, and on
		// `Inner`'s root route with the `id` its mock takes, as inline does.
		// Node records of filled calls, on, lay the call out beside the walk and must write its bytes: the case's caller reads,
		// answered on the root route by the `id` `mock()` takes.
		try await expectPlaceInsideFill(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"]),
			middle: [
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"]),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let id: Int"]),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [Self.probe(".outer.inner.screenBuilder.instantiate(7)", arguments: "id: 0")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Outer {
			    nonisolated public enum SafeDIMockScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {}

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
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(inner_serviceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            inner: Inner.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                inner: inner
			            )
			        }

			        public var inner: Inner.SafeDIOverrides { __safeDI_storage.inner }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                inner: Inner.SafeDIOverrides
			            ) {
			                self.inner = inner
			            }

			            let inner: Inner.SafeDIOverrides
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        gadgetBuilder: @escaping () -> any Gadget,
			        serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        Outer.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        gadgetBuilder __safeDI_gadgetBuilder: Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>,
			        serviceBuilder __safeDI_serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        func __safeDI_serviceBuilder_(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
			            .init(screenBuilder: { values in __safeDI_screenBuilder(up: up.screenBuilder(values)) }, service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_screenBuilder(up: Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<any Service> {
			            .init(service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_service(up: SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIMockScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        func __safeDI_inner(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, safeDIOverrides: Inner.SafeDIOverrides) -> Inner {
			            _ = Inner.__safeDI_Inner_mock_3EBB13A82C3BF964.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_(up: up), safeDIOverrides: safeDIOverrides)
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIMockScope_Gadget.inner_serviceBuilder_Values()), safeDIOverrides: safeDIOverrides.inner)
			        return Outer(inner: inner)
			    }
			}

			extension Outer {
			    public enum __safeDI_Outer_mock_FABA353FEF05F67C {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            outer: Outer.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                outer: outer
			            )
			        }

			        var outer: Outer.SafeDIOverrides { __safeDI_storage.outer }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                outer: Outer.SafeDIOverrides
			            ) {
			                self.outer = outer
			            }

			            let outer: Outer.SafeDIOverrides
			        }
			    }

			    static func mock(
			        gadgetBuilder: (() -> any Gadget)? = nil,
			        id: Int,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_gadgetBuilder() -> Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { id_handed in __safeDI_inner_serviceBuilder_(id: id_handed) }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int) -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built> {
			            .init(screenBuilder: { _ in __safeDI_screenBuilder(__safeDI_placeBuilder: __safeDI_placeBuilder) }, service: { values in __safeDI_placeBuilder(id) })
			        }
			        func __safeDI_screenBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int) -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(service: { values in __safeDI_placeBuilder(values.id) })
			        }
			        func __safeDI_inner_serviceBuilder_(id: Int) -> Outer.SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id) })
			        }
			        func __safeDI_outer(safeDIOverrides: Outer.SafeDIOverrides) -> Outer {
			            _ = Outer.__safeDI_Outer_mock_FABA353FEF05F67C.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer.__safeDI_mock(gadgetBuilder: gadgetBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        let outer: Outer = __safeDI_outer(safeDIOverrides: safeDIOverrides.outer)
			        return Root(outer: outer)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsTwinsHiddenReceiveError_whenCalledMocksLevelHoldsFillsLabelInAnotherForm() async {
		// `Outer` builds `id: Code` before `inner`, and `Inner`'s `Screen` forwards `id: String`. `LiveGadget` reads
		// `id: Code`, which on the `screenBuilder` route `Screen`'s `id` hides, as Swift's lookup hides it. The twin reports
		// the receive hidden, so the calling mock reports the same.
		let diagnostics = { (fixtures: [String: FixturePaths]) in
			"""
			\(fixtures["App"]!["LiveGadget.swift"]):10:5: error: @Received property `id: Code` is hidden in chain: Root -> Outer -> Inner -> Instantiator<Screen> -> any Service -> LiveGadget. `Screen` declares `id: String` with the same label, so the types below `Screen` receive `id: String` instead. Give `id: String` on `Screen` a different label to fix.
			\(fixtures["Feature"]!["Screen.swift"]):8:5: note: `id: String` is declared here
			"""
		}
		await expectTwinsError(
			feature: Self.inner(screen: ["@Forwarded public let id: String"]),
			middle: [
				seamFixtureType(named: "Code", isFinalClass: true, declarations: []),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"]),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let id: Code", "@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let id: Code"]),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			diagnostics: diagnostics,
		)
	}

	/// `Lobby`’s public mock builds `Room`, whose `Rack` holds a place that `Cover` fills with a type that builds `Room` again.
	/// `Room` also holds a place no module fills, so `Cover`’s public mock takes a builder, which cannot be read while a
	/// fill builds again what the called mock is building. The error is about the fill.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillError_whenPublicMocksFillBuildsAgainTypeBesideAnUnfilledPlace() async {
		let modules = [
			ModuleFixture(name: "Library", packageName: "app", swiftFileContentByFilePath: ["Library.swift": """
			import SafeDI

			public protocol Page {}
			public protocol Shelf {}
			public protocol Binding {}
			public final class AnyShelf: Shelf {
			    public init(_ value: any Shelf) {
			        self.value = value
			    }
			    public let value: any Shelf
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Shelf).self], generateMock: true)
			public final class Rack: Instantiable, Shelf {
			    public init(pageBuilder: ErasedInstantiator<(), any Page>) {
			        self.pageBuilder = pageBuilder
			    }
			    @Instantiated(fulfilledByType: "Cover") let pageBuilder: ErasedInstantiator<(), any Page>
			}

			@Instantiable(generateDependencyTree: true, generateMock: .internal)
			public final class Room: Instantiable {
			    public init(binderBuilder: ErasedInstantiator<(), any Binding>, near: AnyShelf, far: LazilyInstantiated<AnyShelf>) {
			        self.binderBuilder = binderBuilder
			        self.near = near
			        self.far = far
			    }
			    @Instantiated(fulfilledByType: "Binder") let binderBuilder: ErasedInstantiator<(), any Binding>
			    @Instantiated(fulfilledByType: "Rack", erasedToConcreteExistential: true) let near: AnyShelf
			    @Instantiated(fulfilledByType: "Rack", erasedToConcreteExistential: true) let far: LazilyInstantiated<AnyShelf>
			}

			@Instantiable
			public final class Lamp: Instantiable {
			    package init() {}
			}
			"""]),
			ModuleFixture(name: "Hall", packageName: "app", swiftFileContentByFilePath: ["Hall.swift": """
			import Library
			import SafeDI

			@Instantiable(generateMock: .public)
			public final class Lobby: Instantiable {
			    public init(roomBuilder: Instantiator<Room>, lobbyBuilder: SendableInstantiator<Lobby>, lamp: Lamp) {
			        self.roomBuilder = roomBuilder
			        self.lobbyBuilder = lobbyBuilder
			        self.lamp = lamp
			    }
			    @Instantiated let roomBuilder: Instantiator<Room>
			    @Received let lobbyBuilder: SendableInstantiator<Lobby>
			    @Instantiated let lamp: Lamp
			}
			"""], dependencies: ["Library"]),
			ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: ["App.swift": """
			import Hall
			import Library
			import SafeDI

			@Instantiable
			public final class Desk: Instantiable, Sendable {
			    public init(rackBuilder: SendableInstantiator<Rack>, roomBuilder: SendableInstantiator<Room>, lobbyBuilder: SendableInstantiator<Lobby>) {
			        self.rackBuilder = rackBuilder
			        self.roomBuilder = roomBuilder
			        self.lobbyBuilder = lobbyBuilder
			    }
			    @Instantiated let rackBuilder: SendableInstantiator<Rack>
			    @Instantiated let roomBuilder: SendableInstantiator<Room>
			    @Received let lobbyBuilder: SendableInstantiator<Lobby>
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Cover: Instantiable, Page {
			    public init(deskBuilder: Instantiator<Desk>, lobbyBuilder: SendableInstantiator<Lobby>) {
			        self.deskBuilder = deskBuilder
			        self.lobbyBuilder = lobbyBuilder
			    }
			    @Instantiated let deskBuilder: Instantiator<Desk>
			    @Instantiated let lobbyBuilder: SendableInstantiator<Lobby>
			}
			"""], dependencies: ["Hall", "Library"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):24:5: error: SafeDI cannot fill the builder for `Rack`’s `pageBuilder: ErasedInstantiator<(), any Page>` (`pageBuilder` of `cover_PageSendableBuilder`) in `Lobby`’s dependency tree: `Cover`, which fills it, instantiates `lobbyBuilder: SendableInstantiator<Lobby>`, which `Lobby`’s tree is building where it builds `pageBuilder` (Lobby -> lobbyBuilder -> Lobby -> roomBuilder -> Room -> near -> Rack -> pageBuilder -> Cover -> lobbyBuilder, and other ways to the same place). Code generated outside module `Hall` cannot refer to the function `Lobby`’s initializer builds `Lobby` with, and building it again would hand it other values than `Lobby`’s tree holds. Move `Cover` and the types it instantiates to module `Hall` or a module that `Hall` lists among its SafeDI dependencies.
			\(fixtures["Hall"]!["Hall.swift"]):12:5: note: `Lobby`’s mock builds `lobbyBuilder: SendableInstantiator<Lobby>`, which `Lobby` receives here.
			\(fixtures["Library"]!["Library.swift"]):29:5: error: SafeDI cannot fill the builder for `Rack`’s `pageBuilder: ErasedInstantiator<(), any Page>` (`pageBuilder` of `cover_PageBuilder`) in `Lobby`’s dependency tree: `Room`, beneath `Cover`, which fills it, instantiates `near: AnyShelf`, which `Lobby`’s tree is building where it builds `pageBuilder` (Lobby -> roomBuilder -> Room -> near -> Rack -> pageBuilder -> Cover -> deskBuilder -> Desk -> roomBuilder -> Room -> near, and other ways to the same place). Code generated outside module `Hall` cannot refer to the function `Lobby`’s initializer builds `AnyShelf` with, and building it again would hand it other values than `Lobby`’s tree holds. Instantiate `Lobby` where `Room` builds `AnyShelf` (`@Instantiated let lobbyBuilder: Instantiator<Lobby>`), so the cycle re-enters through the initializer SafeDI generates for `Lobby`; move `Cover` and the types it instantiates to module `Hall` or a module that `Hall` lists among its SafeDI dependencies; or give `near` on `Room` another label, so the cycle closes at `pageBuilder` itself.
			\(fixtures["Library"]!["Library.swift"]):29:5: note: `Room` instantiates `near: AnyShelf` here.
			\(fixtures["Library"]!["Library.swift"]):30:5: error: SafeDI cannot fill the builder for `Rack`’s `pageBuilder: ErasedInstantiator<(), any Page>` (`pageBuilder` of `cover_PageBuilder`) in `Lobby`’s dependency tree: `Room`, beneath `Cover`, which fills it, instantiates `far: LazilyInstantiated<AnyShelf>`, which `Lobby`’s tree is building where it builds `pageBuilder` (Lobby -> roomBuilder -> Room -> far -> Rack -> pageBuilder -> Cover -> deskBuilder -> Desk -> roomBuilder -> Room -> far, and other ways to the same place). Code generated outside module `Hall` cannot refer to the function `Lobby`’s initializer builds `AnyShelf` with, and building it again would hand it other values than `Lobby`’s tree holds. Instantiate `Lobby` where `Room` builds `AnyShelf` (`@Instantiated let lobbyBuilder: Instantiator<Lobby>`), so the cycle re-enters through the initializer SafeDI generates for `Lobby`; move `Cover` and the types it instantiates to module `Hall` or a module that `Hall` lists among its SafeDI dependencies; or give `far` on `Room` another label, so the cycle closes at `pageBuilder` itself.
			\(fixtures["Library"]!["Library.swift"]):30:5: note: `Room` instantiates `far: LazilyInstantiated<AnyShelf>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Vault`’s public mock builds `keeper` right beneath its `Mixer` first, and again in the `Vault` its own loop through `Badge`
	/// and `Shelf` builds. Only that longer way holds the `Shelf` that `Keeper`, which fills the place, builds again.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillError_whenPublicMocksFillBuildsAgainTypeOnLongerWayToPlace() async {
		let modules = [
			ModuleFixture(name: "Library", packageName: "libraries", swiftFileContentByFilePath: ["Library.swift": """
			import SafeDI

			public protocol Keeping {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public struct Vault: Instantiable {
			    package init(mixerBuilder: Instantiator<Mixer>, badge: Badge) {
			        self.mixerBuilder = mixerBuilder
			        self.badge = badge
			    }
			    @Instantiated let mixerBuilder: Instantiator<Mixer>
			    @Instantiated let badge: Badge
			}

			@Instantiable
			package struct Mixer: Instantiable {
			    package init(keeper: any Keeping) {
			        self.keeper = keeper
			    }
			    @Instantiated(fulfilledByType: "Keeper") let keeper: any Keeping
			}

			@Instantiable
			public struct Badge: Instantiable {
			    public init(shelfBuilder: Instantiator<Shelf>) {
			        self.shelfBuilder = shelfBuilder
			    }
			    @Instantiated let shelfBuilder: Instantiator<Shelf>
			}

			@Instantiable
			public struct Shelf: Instantiable {
			    public init(vaultBuilder: Instantiator<Vault>) {
			        self.vaultBuilder = vaultBuilder
			    }
			    @Instantiated let vaultBuilder: Instantiator<Vault>
			}
			"""]),
			ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: ["App.swift": """
			import Library
			import SafeDI

			@Instantiable
			public struct Keeper: Keeping, Instantiable {
			    public init(crest: Badge) {
			        self.crest = crest
			    }
			    @Instantiated let crest: Badge
			}

			@Instantiable(generateMock: true)
			public struct Screen: Instantiable {
			    public init(vault: Vault) {
			        self.vault = vault
			    }
			    @Instantiated let vault: Vault
			}
			"""], dependencies: ["Library"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Library"]!["Library.swift"]):28:5: error: SafeDI cannot fill the builder for `Mixer`’s `keeper: any Keeping` (`keeper` of `keeper_KeepingBuilder`) in `Vault`’s dependency tree: `Badge`, beneath `Keeper`, which fills it, instantiates `shelfBuilder: Instantiator<Shelf>`, which `Vault`’s tree is building where it builds `keeper` (Vault -> badge -> Badge -> shelfBuilder -> Shelf -> vaultBuilder -> Vault -> mixerBuilder -> Mixer -> keeper -> Keeper -> crest -> Badge -> shelfBuilder, and other ways to the same place). Code generated outside module `Library` cannot refer to the function `Vault`’s initializer builds `Shelf` with, and building it again would hand it other values than `Vault`’s tree holds. Instantiate `Vault` where `Badge` builds `Shelf` (`@Instantiated let vaultBuilder: Instantiator<Vault>`), so the cycle re-enters through the initializer SafeDI generates for `Vault`, or move `Keeper` and the types it instantiates to module `Library` or a module that `Library` lists among its SafeDI dependencies.
			\(fixtures["Library"]!["Library.swift"]):28:5: note: `Badge` instantiates `shelfBuilder: Instantiator<Shelf>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	mutating func generate_throwsFillError_whenPublicMocksFillBuildsAgainWhatMockBuildsForReceiver() async {
		// `Vault` instantiates `Mixer`, whose `keeper` the app fills, and no `Shelf`: its mock builds the `shelfBuilder` that
		// `Guide` receives, which leads to the place by `Vault` again. `Guide` itself leads to no place.
		let modules = [
			ModuleFixture(name: "Library", packageName: "libraries", swiftFileContentByFilePath: ["Library.swift": """
			import SafeDI

			public protocol Keeping {}

			@Instantiable(generateMock: .public)
			public final class Vault: Instantiable {
			    package init(mixerBuilder: Instantiator<Mixer>, guideBuilder: Instantiator<Guide>) {
			        self.mixerBuilder = mixerBuilder
			        self.guideBuilder = guideBuilder
			    }
			    @Instantiated let mixerBuilder: Instantiator<Mixer>
			    @Received let guideBuilder: Instantiator<Guide>
			}

			@Instantiable
			public final class Mixer: Instantiable {
			    public init(keeper: any Keeping) {
			        self.keeper = keeper
			    }
			    @Instantiated(fulfilledByType: "Keeper") let keeper: any Keeping
			}

			@Instantiable
			public final class Guide: Instantiable {
			    public init(shelfBuilder: Instantiator<Shelf>) {
			        self.shelfBuilder = shelfBuilder
			    }
			    @Received let shelfBuilder: Instantiator<Shelf>
			}

			@Instantiable
			public final class Shelf: Instantiable {
			    public init(vaultBuilder: Instantiator<Vault>) {
			        self.vaultBuilder = vaultBuilder
			    }
			    @Instantiated let vaultBuilder: Instantiator<Vault>
			}
			"""]),
			ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: ["App.swift": """
			import Library
			import SafeDI

			@Instantiable
			public final class Keeper: Keeping, Instantiable {
			    public init(shelfBuilder: Instantiator<Shelf>) {
			        self.shelfBuilder = shelfBuilder
			    }
			    @Instantiated let shelfBuilder: Instantiator<Shelf>
			}

			@Instantiable(generateMock: true)
			public struct Screen: Instantiable {
			    public init(vault: Vault) {
			        self.vault = vault
			    }
			    @Instantiated let vault: Vault
			}
			"""], dependencies: ["Library"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):9:5: error: SafeDI cannot fill the builder for `Mixer`’s `keeper: any Keeping` (`keeper` of `keeper_KeepingBuilder`) in `Vault`’s dependency tree: `Keeper`, which fills it, instantiates `shelfBuilder: Instantiator<Shelf>`, which `Vault`’s tree is building where it builds `keeper` (Vault -> shelfBuilder -> Shelf -> vaultBuilder -> Vault -> mixerBuilder -> Mixer -> keeper -> Keeper -> shelfBuilder, and other ways to the same place). Code generated outside module `Library` cannot refer to the function `Vault`’s initializer builds `Shelf` with, and building it again would hand it other values than `Vault`’s tree holds. Instantiate `Vault` where `Keeper` builds `Shelf` (`@Instantiated let vaultBuilder: Instantiator<Vault>`), so the cycle re-enters through the initializer SafeDI generates for `Vault`, or move `Keeper` to module `Library` or a module that `Library` lists among its SafeDI dependencies.
			\(fixtures["Library"]!["Library.swift"]):28:5: note: `Vault`’s mock builds `shelfBuilder: Instantiator<Shelf>`, which `Guide` receives here.
			\(fixtures["Library"]!["Library.swift"]):5:1: error: `Vault` receives `guideBuilder: Instantiator<Guide>?`, which `Vault`’s dependency tree builds after `mixerBuilder`, since `Guide` requires `shelfBuilder`, which carries another builder, so SafeDI does not hand it to the builder for `Mixer`’s `keeper: any Keeping` (`keeper` of `keeper_KeepingBuilder`). Declare `guideBuilder` before `mixerBuilder` in `Vault`, or move `Keeper` and the types it instantiates to module `Library` or a module that `Library` lists among its SafeDI dependencies.
			\(fixtures["Library"]!["Library.swift"]):12:5: note: `Vault` declares `guideBuilder: Instantiator<Guide>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	mutating func generate_throwsFillError_whenPublicMockHoldsReceiversLabelAsAnotherType() async {
		// `Vault` holds `shelfBuilder` as a builder of `Pot`; the `shelfBuilder` that `Guide` receives builds a `Shelf`, which
		// leads to the place.
		let modules = [
			ModuleFixture(name: "Library", packageName: "libraries", swiftFileContentByFilePath: ["Library.swift": """
			import SafeDI

			public protocol Keeping {}

			@Instantiable(generateMock: .public)
			public final class Vault: Instantiable {
			    package init(shelf: Shelf, shelfBuilder: Instantiator<Pot>, guideBuilder: Instantiator<Guide>) {
			        self.shelf = shelf
			        self.shelfBuilder = shelfBuilder
			        self.guideBuilder = guideBuilder
			    }
			    @Instantiated let shelf: Shelf
			    @Instantiated let shelfBuilder: Instantiator<Pot>
			    @Received let guideBuilder: Instantiator<Guide>
			}

			@Instantiable
			public final class Pot: Instantiable {
			    public init() {}
			}

			@Instantiable
			public final class Guide: Instantiable {
			    public init(shelfBuilder: Instantiator<Shelf>) {
			        self.shelfBuilder = shelfBuilder
			    }
			    @Received let shelfBuilder: Instantiator<Shelf>
			}

			@Instantiable
			public final class Shelf: Instantiable {
			    public init(keeper: any Keeping) {
			        self.keeper = keeper
			    }
			    @Instantiated(fulfilledByType: "Keeper") let keeper: any Keeping
			}
			"""]),
			ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: ["App.swift": """
			import Library
			import SafeDI

			@Instantiable
			public final class Keeper: Keeping, Instantiable {
			    public init(shelfBuilder: Instantiator<Shelf>) {
			        self.shelfBuilder = shelfBuilder
			    }
			    @Instantiated let shelfBuilder: Instantiator<Shelf>
			}

			@Instantiable(generateMock: true)
			public struct Screen: Instantiable {
			    public init(vault: Vault) {
			        self.vault = vault
			    }
			    @Instantiated let vault: Vault
			}
			"""], dependencies: ["Library"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):9:5: error: SafeDI cannot fill the builder for `Shelf`’s `keeper: any Keeping` (`keeper` of `keeper_KeepingBuilder`) in `Vault`’s dependency tree: `Keeper`, which fills it, instantiates `shelfBuilder: Instantiator<Shelf>`, which `Vault`’s tree is building where it builds `keeper` (Vault -> shelfBuilder -> Shelf -> keeper -> Keeper -> shelfBuilder, and other ways to the same place). Code generated outside module `Library` cannot refer to the function `Vault`’s initializer builds `Shelf` with, and building it again would hand it other values than `Vault`’s tree holds. Instantiate `Vault` where `Keeper` builds `Shelf` (`@Instantiated let vaultBuilder: Instantiator<Vault>`), so the cycle re-enters through the initializer SafeDI generates for `Vault`; move `Keeper` to module `Library` or a module that `Library` lists among its SafeDI dependencies; or give `shelfBuilder` on `Keeper` another label, so the cycle closes at `keeper` itself.
			\(fixtures["Library"]!["Library.swift"]):27:5: note: `Vault`’s mock builds `shelfBuilder: Instantiator<Shelf>`, which `Guide` receives here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Feed`’s mock builds `Feed` again beneath the call, and so does what fills `spare`, where only `Home`’s lazy wrapper of
	/// the `Log` that `LiveApi` reads is at hand. `Home`’s mock takes both builders, whichever way the module learns of
	/// `Feed`’s mock: its stored plan lists `api` by the shortest way alone.
	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_requiresBuildersOfCalledMock_whenItBuildsItselfAgainAndOnlyOneFillReadsLazyValue(integration: MultiModuleIntegration) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: [
					"""
					public protocol Api: AnyObject {}
					public protocol Spare: AnyObject {}
					@Instantiable
					public final class Archive: Instantiable {
					    public init(feedBuilder: Instantiator<Feed>) { self.feedBuilder = feedBuilder }
					    @Instantiated public let feedBuilder: Instantiator<Feed>
					}
					@Instantiable(generateMock: .public)
					public final class Feed: Instantiable {
					    init(api: any Api, spare: any Spare, archive: Archive) { self.api = api; self.spare = spare; self.archive = archive }
					    @Instantiated public let api: any Api
					    @Instantiated public let spare: any Spare
					    @Instantiated public let archive: Archive
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
					"""
					import Kit
					@Instantiable
					public final class Log: Instantiable { public init() {} }
					@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
					public final class LiveApi: Api, Instantiable {
					    public init(log: Log) { self.log = log }
					    @Received public let log: Log
					}
					@Instantiable(fulfillingAdditionalTypes: [(any Spare).self])
					public final class LiveSpare: Spare, Instantiable {
					    public init(innerBuilder: Instantiator<Feed>) { self.innerBuilder = innerBuilder }
					    @Instantiated public let innerBuilder: Instantiator<Feed>
					}
					""",
					"""
					import Kit
					@Instantiable(generateMock: true)
					public final class Home: Instantiable {
					    public init(log: LazilyInstantiated<Log>, feed: Feed) { self.log = log; self.feed = feed }
					    @Instantiated let log: LazilyInstantiated<Log>
					    @Instantiated let feed: Feed
					}
					""",
				], dependencies: ["Kit"]),
			],
			integration: integration,
			filesToDelete: &filesToDelete,
		)

		let fileName = switch integration {
		case .moduleInfo:
			"App.swift"
		case .swiftPackagePlugin:
			"Home+SafeDIMock.swift"
		}
		let generatedFile = try #require(output.modules["App"]?.generatedFiles[fileName])
		#expect(generatedFile == generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif

		#if DEBUG
		extension Home {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            log: (() -> Log)? = nil,
		            feed: Feed.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                log: log,
		                feed: feed
		            )
		        }

		        var log: (() -> Log)? { __safeDI_storage.log }
		        var feed: Feed.SafeDIOverrides { __safeDI_storage.feed }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                log: (() -> Log)?,
		                feed: Feed.SafeDIOverrides
		            ) {
		                self.log = log
		                self.feed = feed
		            }

		            let log: (() -> Log)?
		            let feed: Feed.SafeDIOverrides
		        }
		    }

		    static func mock(
		        apiBuilder: @escaping () -> any Api,
		        spareBuilder: @escaping () -> any Spare,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Home {
		        let __safeDI_apiBuilder = apiBuilder
		        let __safeDI_spareBuilder = spareBuilder
		        func __safeDI_log(safeDIBuilder: (() -> Log)?) -> Log {
		            if let safeDIBuilder { safeDIBuilder() } else { Log() }
		        }
		        let log = LazilyInstantiated<Log> {
		            __safeDI_log(safeDIBuilder: safeDIOverrides.log)
		        }
		        func __safeDI_feed(safeDIOverrides: Feed.SafeDIOverrides) -> Feed {
		            _ = Feed.__safeDI_Feed_mock_BDF6B466085E250F.self\(integration.seamCallComment(type: "Feed", declaringModule: "Kit"))
		            return Feed.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: __safeDI_apiBuilder), spareBuilder: .init(__safeDI_noScope: __safeDI_spareBuilder), safeDIOverrides: safeDIOverrides)
		        }
		        let feed: Feed = __safeDI_feed(safeDIOverrides: safeDIOverrides.feed)
		        return Home(log: log, feed: feed)
		    }
		}
		#endif
		""")
	}

	@Test(arguments: [(labelOfFirst: "alphaBuilder", labelOfSecond: "zetaBuilder"), (labelOfFirst: "zetaBuilder", labelOfSecond: "alphaBuilder")])
	mutating func generate_namesWayThroughWhatMixerReceivesFirst_whenMockBuildsTwoForItThatLeadToThePlaceEquallyShort(labelOfFirst: String, labelOfSecond: String) async {
		// `Vault`’s mock builds `One` and `Two` for `Mixer`, each of which leads to the place by one `Shelf`. Which of them the
		// error names follows the order `Mixer` declares them in, never their labels.
		let modules = [
			ModuleFixture(name: "Library", packageName: "libraries", swiftFileContentByFilePath: ["Library.swift": """
			import SafeDI

			public protocol Keeping {}

			@Instantiable(generateMock: .public)
			public final class Vault: Instantiable {
			    package init(mixer: Mixer) {
			        self.mixer = mixer
			    }
			    @Instantiated let mixer: Mixer
			}

			@Instantiable
			public final class Mixer: Instantiable {
			    public init(\(labelOfFirst): Instantiator<One>, \(labelOfSecond): Instantiator<Two>) {
			        self.\(labelOfFirst) = \(labelOfFirst)
			        self.\(labelOfSecond) = \(labelOfSecond)
			    }
			    @Received let \(labelOfFirst): Instantiator<One>
			    @Received let \(labelOfSecond): Instantiator<Two>
			}

			@Instantiable
			public final class One: Instantiable {
			    public init(shelfBuilder: Instantiator<Shelf>) {
			        self.shelfBuilder = shelfBuilder
			    }
			    @Instantiated let shelfBuilder: Instantiator<Shelf>
			}

			@Instantiable
			public final class Two: Instantiable {
			    public init(shelfBuilder: Instantiator<Shelf>) {
			        self.shelfBuilder = shelfBuilder
			    }
			    @Instantiated let shelfBuilder: Instantiator<Shelf>
			}

			@Instantiable
			public final class Shelf: Instantiable {
			    public init(keeper: any Keeping) {
			        self.keeper = keeper
			    }
			    @Instantiated(fulfilledByType: "Keeper") let keeper: any Keeping
			}
			"""]),
			ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: ["App.swift": """
			import Library
			import SafeDI

			@Instantiable
			public final class Keeper: Keeping, Instantiable {
			    public init(shelfBuilder: Instantiator<Shelf>) {
			        self.shelfBuilder = shelfBuilder
			    }
			    @Instantiated let shelfBuilder: Instantiator<Shelf>
			}

			@Instantiable(generateMock: true)
			public struct Screen: Instantiable {
			    public init(vault: Vault) {
			        self.vault = vault
			    }
			    @Instantiated let vault: Vault
			}
			"""], dependencies: ["Library"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):9:5: error: SafeDI cannot fill the builder for `Shelf`’s `keeper: any Keeping` (`keeper` of `keeper_KeepingBuilder`) in `Vault`’s dependency tree: `Keeper`, which fills it, instantiates `shelfBuilder: Instantiator<Shelf>`, which `Vault`’s tree is building where it builds `keeper` (Vault -> \(labelOfFirst) -> One -> shelfBuilder -> Shelf -> keeper -> Keeper -> shelfBuilder, and other ways to the same place). Code generated outside module `Library` cannot refer to the function `Vault`’s initializer builds `Shelf` with, and building it again would hand it other values than `Vault`’s tree holds. Instantiate `Vault` where `Keeper` builds `Shelf` (`@Instantiated let vaultBuilder: Instantiator<Vault>`), so the cycle re-enters through the initializer SafeDI generates for `Vault`; move `Keeper` to module `Library` or a module that `Library` lists among its SafeDI dependencies; or give `shelfBuilder` on `Keeper` another label, so the cycle closes at `keeper` itself.
			\(fixtures["Library"]!["Library.swift"]):28:5: note: `One` instantiates `shelfBuilder: Instantiator<Shelf>` here.
			\(fixtures["Library"]!["Library.swift"]):36:5: note: `Two` instantiates `shelfBuilder: Instantiator<Shelf>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Each `Archive` builds the called type again, so the called mock’s file holds a level more for it. The levels are read once
	/// for the module, however many of its mocks make the call.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLevelsOfCalledMockOnceForModule_whenManyMocksCallTypeThatIsBuiltAgain() async throws {
		var stepsFound = [Int]()
		for (archives, homes) in [(4, 1), (8, 1), (16, 1), (4, 8)] {
			let modules = Self.modules(
				feature: [
					"public protocol Api {}",
					"public protocol Spare {}",
					Self.publicMockType(named: "Feed", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let spare: any Spare"] + (0..<archives).map { "@Instantiated public let archive\($0): Archive\($0)" }),
				] + (0..<archives).map { seamFixtureType(named: "Archive\($0)", isFinalClass: true, declarations: ["@Instantiated public let feedBuilder: Instantiator<Feed>"]) },
				middle: ["public enum Unused {}"],
				app: [
					seamFixtureType(named: "Log", isFinalClass: true, declarations: []),
					Self.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received public let log: Log"]),
					Self.fulfillingType(named: "LiveSpare", fulfilling: "Spare", declarations: ["@Instantiated public let innerBuilder: Instantiator<Feed>"]),
				] + (0..<homes).map { """
				@Instantiable(generateMock: true)
				public final class Home\($0): Instantiable {
				    public init(log: LazilyInstantiated<Log>, feed: Feed) { self.log = log; self.feed = feed }
				    @Instantiated let log: LazilyInstantiated<Log>
				    @Instantiated let feed: Feed
				}
				""" },
			)
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			stepsFound.append(work.recorded.filter { $0.step == .findingFulfillersOfPlaces }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(stepsFound[1] > stepsFound[0])
		#expect(stepsFound[2] - stepsFound[1] == 2 * (stepsFound[1] - stepsFound[0]))
		#expect(stepsFound[3] == stepsFound[0])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsWhatMockBuildsForReceiversInProportionToThem_whenEachReceivesTheNext() async {
		// `Vault`'s mock builds each `Guide` for the one before it, and the `Shelf` that leads to the place for the last.
		var stepsFound = [Int]()
		for count in [4, 8, 12] {
			let guides = (0..<count).map { index in
				seamFixtureType(named: "Guide\(index)", isFinalClass: true, declarations: [index + 1 < count ? "@Received public let guide\(index + 1)Builder: Instantiator<Guide\(index + 1)>" : "@Received public let shelfBuilder: Instantiator<Shelf>"])
			}
			let modules = Self.modules(
				feature: [
					"public protocol Keeping {}",
					Self.publicMockType(named: "Vault", declarations: ["@Instantiated public let mixerBuilder: Instantiator<Mixer>", "@Received public let guide0Builder: Instantiator<Guide0>"]),
					seamFixtureType(named: "Mixer", isFinalClass: true, declarations: ["@Instantiated public let keeper: any Keeping"]),
					seamFixtureType(named: "Shelf", isFinalClass: true, declarations: ["@Instantiated public let vaultBuilder: Instantiator<Vault>"]),
				] + guides,
				middle: ["public enum Unused {}"],
				app: [
					Self.fulfillingType(named: "Keeper", fulfilling: "Keeping", declarations: ["@Instantiated public let shelfBuilder: Instantiator<Shelf>"]),
					Self.mockedRoot(declarations: ["@Instantiated public let vault: Vault"]),
				],
			)
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			await assertThrowsError(containing: "error: SafeDI cannot fill the builder for `Mixer`’s `keeper: any Keeping` (`keeper` of `keepingBuilder`) in `Vault`’s dependency tree: `Keeper`, which fills it, instantiates `shelfBuilder: Instantiator<Shelf>`") {
				try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
				}
			}
			stepsFound.append(work.recorded.filter { $0.step == .findingPlaceWays }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(stepsFound == [51, 63, 75])
	}

	/// Each `Panel` receives the `Shelf` that its mock then builds, which leads to the place and to a chain of types. No fill
	/// closes a cycle, so nothing walks the mocks' trees: walked for each mock, the count grew with the mocks times the types.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksNoTreeOfCalledMock_whenNoFillClosesCycle() async throws {
		var stepsFound = [Int]()
		for count in [2, 4, 8] {
			let panels = (0..<count).map { Self.publicMockType(named: "Panel\($0)", declarations: ["@Received public let shelfBuilder: Instantiator<Shelf>"]) }
			let links = (0..<count).map { index in
				seamFixtureType(named: "Link\(index)", isFinalClass: true, declarations: index + 1 < count ? ["@Instantiated public let link\(index + 1): Link\(index + 1)"] : [])
			}
			let modules = Self.modules(
				feature: [
					"public protocol Keeping {}",
					seamFixtureType(named: "Shelf", isFinalClass: true, declarations: ["@Instantiated public let keeper: any Keeping", "@Instantiated public let link0: Link0"]),
				] + panels + links,
				middle: ["public enum Unused {}"],
				app: [
					Self.fulfillingType(named: "Keeper", fulfilling: "Keeping", declarations: ["@Instantiated public let pen: Pen"]),
					seamFixtureType(named: "Pen", isFinalClass: true, declarations: []),
					Self.mockedRoot(declarations: (0..<count).map { "@Instantiated public let panel\($0): Panel\($0)" }),
				],
			)
			try await stepsFound.append(placeWaysFound(in: modules, throwsError: false))
		}
		// What `Keeper` instantiates, read to find that it closes no cycle.
		#expect(stepsFound == [1, 1, 1])
	}

	/// Each `Panel` receives the `Pen` that its mock then builds, which leads to a chain of types with a place at its end.
	/// `Keeper`, which fills the place of `Shelf`, opens every `Panel` again, which closes a cycle through each, so the tree of
	/// each mock is walked, with the types that all of them share. The count grows with the mocks times the types, two steps
	/// for each pair, and with the square of the mocks, since each walk reads what `Keeper` opens. `growth-debt.md` lists it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksTypesThatCalledMocksShareForEachMock_whenFillClosesCycle() async throws {
		var stepsFound = [[Int]]()
		for (mocks, types) in [(4, 4), (8, 4), (4, 8), (8, 8), (16, 16)] {
			let panels = (0..<mocks).map { Self.publicMockType(named: "Panel\($0)", declarations: ["@Instantiated public let shelfBuilder: Instantiator<Shelf>", "@Received public let pen: Pen"]) }
			let links = (0..<types).map { index in
				seamFixtureType(named: "Link\(index)", isFinalClass: true, declarations: [index + 1 < types ? "@Instantiated public let link\(index + 1): Link\(index + 1)" : "@Instantiated public let lid: any Lid"])
			}
			let modules = Self.modules(
				feature: [
					"public protocol Keeping {}",
					"public protocol Lid {}",
					seamFixtureType(named: "Shelf", isFinalClass: true, declarations: ["@Instantiated public let keeper: any Keeping"]),
					seamFixtureType(named: "Pen", isFinalClass: true, declarations: ["@Instantiated public let link0: Link0"]),
				] + panels + links,
				middle: ["public enum Unused {}"],
				app: [
					Self.fulfillingType(named: "Cork", fulfilling: "Lid", declarations: []),
					Self.fulfillingType(named: "Keeper", fulfilling: "Keeping", declarations: ["@Instantiated public let pen: Pen"] + (0..<mocks).map { "@Instantiated public let panel\($0)Builder: Instantiator<Panel\($0)>" }),
					Self.mockedRoot(declarations: (0..<mocks).map { "@Instantiated public let panel\($0): Panel\($0)" }),
				],
			)
			try await stepsFound.append([mocks, types, placeWaysFound(in: modules, throwsError: false)])
		}
		#expect(stepsFound == [[4, 4, 131], [8, 4, 351], [4, 8, 167], [8, 8, 419], [16, 16, 1_475]])
	}

	/// Each `Root` reports the cycle that `Keeper` closes in the tree of `Vault`, whose way is searched for once.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_searchesForWayOnce_whenSeveralMocksReportTheSameCycle() async throws {
		var stepsFound = [Int]()
		for count in [2, 4, 8] {
			let modules = Self.modules(
				feature: [
					"public protocol Keeping {}",
					Self.publicMockType(named: "Vault", declarations: ["@Instantiated public let shelfBuilder: Instantiator<Shelf>"]),
					seamFixtureType(named: "Shelf", isFinalClass: true, declarations: ["@Instantiated public let keeper: any Keeping"]),
				],
				middle: ["public enum Unused {}"],
				app: [
					Self.fulfillingType(named: "Keeper", fulfilling: "Keeping", declarations: ["@Instantiated public let shelfBuilder: Instantiator<Shelf>"]),
				] + (0..<count).map { Self.mockedRoot(declarations: ["@Instantiated public let vault: Vault"]).replacingOccurrences(of: "struct Root", with: "struct Root\($0)") },
			)
			try await stepsFound.append(placeWaysFound(in: modules, throwsError: true))
		}
		#expect(stepsFound == [27, 27, 27])
	}

	/// `Keeper` instantiates every type of the ring that `Vault`’s mock builds, whose last type owns the place. An error
	/// closes on each, and names the shortest way for no more than `SeamPlaceWays.mostSearchedClosedWays` of them.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_searchesForWaysInProportionToLoop_whenFillBuildsEveryTypeOfCalledMocksLoopAgain() async throws {
		var stepsFound = [Int]()
		for count in [20, 40, 80] {
			let builders = (0..<count).map { "@Instantiated public let ring\($0)Builder: Instantiator<Ring\($0)>" }
			let modules = Self.modules(
				feature: [
					"public protocol Keeping {}",
					Self.publicMockType(named: "Vault", declarations: [builders[0]]),
				] + (0..<count).map { index in
					seamFixtureType(named: "Ring\(index)", isFinalClass: true, declarations: [builders[(index + 1) % count]] + (index + 1 == count ? ["@Instantiated public let keeper: any Keeping"] : []))
				},
				middle: ["public enum Unused {}"],
				app: [
					Self.fulfillingType(named: "Keeper", fulfilling: "Keeping", declarations: builders),
					Self.mockedRoot(declarations: ["@Instantiated public let vault: Vault"]),
				],
			)
			try await stepsFound.append(placeWaysFound(in: modules, throwsError: true))
		}
		#expect(stepsFound == [2_322, 5_022, 10_422])
	}

	/// Each `Vault` calls the mock of the one before it and passes the place of the first up, whose fill closes a cycle
	/// through the first `Vault`’s own initializer, which is accepted.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_searchesForWaysInProportionToMocks_whenEachPassesThePlaceOfTheOneBeforeItUp() async throws {
		var stepsFound = [Int]()
		for count in [2, 4, 8] {
			let names = (0..<count).map { "Feature\($0)" }
			func imports(_ count: Int) -> String {
				names.prefix(count).map { "import \($0)\n" }.joined()
			}
			let features = names.enumerated().map { index, name in
				ModuleFixture(
					name: name,
					packageName: "Package\(index)",
					swiftFileContent: index == 0
						? [
							"public protocol Keeping {}",
							seamFixtureType(named: "Shelf", isFinalClass: true, declarations: ["@Instantiated public let keeper: any Keeping"]),
							Self.publicMockType(named: "Vault0", declarations: ["@Instantiated public let shelfBuilder: Instantiator<Shelf>"]),
						]
						: [imports(index) + Self.publicMockType(named: "Vault\(index)", declarations: ["@Instantiated public let vault\(index - 1)Builder: Instantiator<Vault\(index - 1)>"])],
					dependencies: Array(names.prefix(index)),
				)
			}
			let app = ModuleFixture(
				name: "App",
				packageName: "Other",
				swiftFileContent: [
					imports(count) + Self.fulfillingType(named: "Keeper", fulfilling: "Keeping", declarations: ["@Instantiated public let vault0Builder: Instantiator<Vault0>"]),
					imports(count) + Self.mockedRoot(declarations: (0..<count).map { "@Instantiated public let vault\($0): Vault\($0)" }),
				],
				dependencies: names,
			)
			try await stepsFound.append(placeWaysFound(in: features + [app], throwsError: false))
		}
		#expect(stepsFound == [7, 7, 7])
	}

	/// `Desk`’s hand-written mock takes none of its lamps, and building one shows that the lamp before it is received, so the
	/// mocks' scopes are built once more for each. `Keeper` closes a cycle through `Vault`’s own initializer, which is accepted.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksAtOtherWaysOnce_whenScopesAreBuiltSeveralTimes() async throws {
		var stepsFound = [Int]()
		for count in [2, 4, 8] {
			let lamps = (0..<count).map { index in
				seamFixtureType(named: "Lamp\(index)", isFinalClass: true, declarations: index > 0 ? ["@Received public let lamp\(index - 1): Lamp\(index - 1)"] : [])
			}
			// macro-check: rejected on purpose, since only a mock that takes too little has the scopes built several times
			let desk = """
			@Instantiable
			public final class Desk: Instantiable {
			    public init(drawer: Drawer\((0..<count).map { ", lamp\($0): Lamp\($0)" }.joined())) {
			        self.drawer = drawer
			\((0..<count).map { "        self.lamp\($0) = lamp\($0)" }.joined(separator: "\n"))
			    }
			    @Instantiated public let drawer: Drawer
			\((0..<count).map { "    @Instantiated public let lamp\($0): Lamp\($0)" }.joined(separator: "\n"))

			    public static func mock(drawer: Drawer) -> Desk {
			        fatalError("\(count) lamps")
			    }
			}
			"""
			let modules = Self.modules(
				feature: [
					"public protocol Keeping {}",
					Self.publicMockType(named: "Vault", declarations: ["@Instantiated public let shelfBuilder: Instantiator<Shelf>"]),
					seamFixtureType(named: "Shelf", isFinalClass: true, declarations: ["@Instantiated public let keeper: any Keeping"]),
				],
				middle: ["public enum Unused {}"],
				app: lamps + [
					desk,
					seamFixtureType(named: "Drawer", isFinalClass: true, declarations: ["@Received public let lamp\(count - 1): Lamp\(count - 1)"]),
					Self.fulfillingType(named: "Keeper", fulfilling: "Keeping", declarations: ["@Instantiated public let vaultBuilder: Instantiator<Vault>"]),
					Self.mockedRoot(declarations: ["@Instantiated public let vault: Vault", "@Instantiated public let desk: Desk"]),
				],
			)
			try await stepsFound.append(placeWaysFound(in: modules, throwsError: false))
		}
		#expect(stepsFound == [7, 7, 7])
	}

	/// `Feature` builds `lender` in `Vault`’s mock with its own `FakeLender`. In the tree `App` generates `lender` is `Lender`,
	/// beneath which `Keeper` builds a `Vault`, so the fill of `keeper` looked as if it built again what stands above its place,
	/// and `App` was refused.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenWayBackToItLeadsThroughTypeThatCalledMockBuildsAsFake() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(
				feature: [
					"public protocol Keeping {}\npublic protocol Lending {}",
					Self.publicMockType(named: "Vault", declarations: ["@Instantiated public let lender: any Lending", "@Instantiated public let keeper: any Keeping"]),
					"""
					#if DEBUG
					@Instantiable(fulfillingAdditionalTypes: [Lending.self], mockOnly: true)
					public final class FakeLender: Lending {
					    public init() {}

					    public static func mock() -> FakeLender {
					        FakeLender()
					    }
					}
					#endif
					""",
				],
				middle: ["public enum Unused {}"],
				app: [
					Self.fulfillingType(named: "Lender", fulfilling: "Lending", declarations: ["@Instantiated public let keeperBuilder: Instantiator<Keeper>"]),
					Self.fulfillingType(named: "Keeper", fulfilling: "Keeping", declarations: ["@Instantiated public let vaultBuilder: Instantiator<Vault>"]),
					Self.mockedRoot(declarations: ["@Instantiated public let vault: Vault"]),
				],
			),
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(Middle)
		import Middle
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            vault: Vault.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                vault: vault
		            )
		        }

		        var vault: Vault.SafeDIOverrides { __safeDI_storage.vault }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                vault: Vault.SafeDIOverrides
		            ) {
		                self.vault = vault
		            }

		            let vault: Vault.SafeDIOverrides
		        }
		    }

		    static func mock(
		        keepingBuilder: (() -> any Keeping)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_keepingBuilder() -> Vault.SafeDIMockScope_Keeping.__safeDI_Builder<any Keeping> {
		            .init(keeper: { values in __safeDI_keeper() })
		        }
		        func __safeDI_keeper() -> Keeper {
		            let vaultBuilder = Instantiator<Vault>(__safeDI_vaultBuilder)
		            return Keeper(vaultBuilder: vaultBuilder)
		        }
		        func __safeDI_vaultBuilder() -> Vault {
		            _ = Vault.__safeDI_Vault_mock_F0C61C20AF3DA414.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Vault.__safeDI_mock(keepingBuilder: keepingBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_keepingBuilder())
		        }
		        func __safeDI_vault(safeDIOverrides: Vault.SafeDIOverrides) -> Vault {
		            _ = Vault.__safeDI_Vault_mock_F0C61C20AF3DA414.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Vault.__safeDI_mock(keepingBuilder: keepingBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_keepingBuilder(), safeDIOverrides: safeDIOverrides)
		        }
		        let vault: Vault = __safeDI_vault(safeDIOverrides: safeDIOverrides.vault)
		        return Root(vault: vault)
		    }
		}
		#endif
		"""])
	}

	/// `Outer`’s mock takes `editorBuilder` as an optional parameter, and the loop beneath rebinds that parameter for `Editor`,
	/// whose place `keeper` hands it on. `Keeper` requires it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillError_whenFillRequiresValueThatPublicMocksLoopRebindsFromItsOptionalParameter() async {
		let modules = Self.modules(
			feature: [
				"public protocol Keeping {}",
				Self.publicMockType(named: "Page", declarations: ["@Received public let editorBuilder: Instantiator<Editor>"]),
				seamFixtureType(named: "Editor", isFinalClass: true, declarations: ["@Instantiated public let pageBuilder: Instantiator<Page>", "@Instantiated public let keeper: any Keeping"]),
			],
			middle: [Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let pageBuilder: Instantiator<Page>"])],
			app: [
				Self.fulfillingType(named: "Keeper", fulfilling: "Keeping", declarations: ["@Received public let editorBuilder: Instantiator<Editor>"]),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
		)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Keeper.swift"]):10:5: error: `Keeper` receives `editorBuilder: Instantiator<Editor>`, which SafeDI hands the builder for `Editor`’s `keeper: any Keeping` (`keeper` of `keepingBuilder`) only as `editorBuilder: Instantiator<Editor>?`, since `Outer`’s tree receives it only if available. Declare `@Received let editorBuilder: Instantiator<Editor>` on `Outer`, or receive it on `Keeper` with `@Received(onlyIfAvailable: true) let editorBuilder: Instantiator<Editor>?`.
			note: `Outer` receives `editorBuilder: Instantiator<Editor>?` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same graph with a `Keeper` that receives `editorBuilder` only if available: the place hands it on as one optional.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillOneOptional_whenPublicMocksLoopRebindsItsOptionalParameter() async throws {
		try await expectPlaceInsideFill(
			feature: [
				"public protocol Keeping {}",
				Self.publicMockType(named: "Page", declarations: ["@Received public let editorBuilder: Instantiator<Editor>"]),
				seamFixtureType(named: "Editor", isFinalClass: true, declarations: ["@Instantiated public let pageBuilder: Instantiator<Page>", "@Instantiated public let keeper: any Keeping"]),
			],
			middle: [Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let pageBuilder: Instantiator<Page>"])],
			app: [
				Self.fulfillingType(named: "Keeper", fulfilling: "Keeping", declarations: ["@Received(onlyIfAvailable: true) public let editorBuilder: Instantiator<Editor>?"]),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [
				Self.probe(".outer.pageBuilder.instantiate().editorBuilder.instantiate().keeper"),
				DifferentialValueProbe(
					name: "Keeper receives editorBuilder",
					expression: "(Root.mock().outer.pageBuilder.instantiate().editorBuilder.instantiate().keeper as! Keeper).editorBuilder != nil",
				),
			],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Outer {
			    nonisolated public enum SafeDIMockScope_Keeping {
			        nonisolated public struct pageBuilder_Values: Sendable {}

			        nonisolated public struct editorBuilder_Values {}

			        nonisolated public enum Editor_Scope {
			            nonisolated public struct pageBuilder_Values: Sendable {}

			            nonisolated public struct keeper_Values {
			                public let editorBuilder: Instantiator<Editor>?
			                public let pageBuilder: Instantiator<Page>
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let pageBuilder: (pageBuilder_Values) -> Page.SafeDIMockScope_Keeping.__safeDI_Builder<__safeDI_Built>
			                public let keeper: (keeper_Values) -> __safeDI_Built

			                public init(pageBuilder: @escaping (pageBuilder_Values) -> Page.SafeDIMockScope_Keeping.__safeDI_Builder<__safeDI_Built>, keeper: @escaping (keeper_Values) -> __safeDI_Built) {
			                    self.pageBuilder = pageBuilder
			                    self.keeper = keeper
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(pageBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) }, keeper: { _ in __safeDI_builder() })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let pageBuilder: (pageBuilder_Values) -> Page.SafeDIMockScope_Keeping.__safeDI_Builder<__safeDI_Built>
			            public let editorBuilder: (editorBuilder_Values) -> SafeDIMockScope_Keeping.Editor_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(pageBuilder: @escaping (pageBuilder_Values) -> Page.SafeDIMockScope_Keeping.__safeDI_Builder<__safeDI_Built>, editorBuilder: @escaping (editorBuilder_Values) -> SafeDIMockScope_Keeping.Editor_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.pageBuilder = pageBuilder
			                self.editorBuilder = editorBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(pageBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) }, editorBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            editorBuilder: __safeDI_Middle_Editor_MockConfiguration = .init(),
			            pageBuilder: Page.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                editorBuilder: editorBuilder,
			                pageBuilder: pageBuilder
			            )
			        }

			        public var editorBuilder: __safeDI_Middle_Editor_MockConfiguration { __safeDI_storage.editorBuilder }
			        public var pageBuilder: Page.SafeDIOverrides { __safeDI_storage.pageBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                editorBuilder: __safeDI_Middle_Editor_MockConfiguration,
			                pageBuilder: Page.SafeDIOverrides
			            ) {
			                self.editorBuilder = editorBuilder
			                self.pageBuilder = pageBuilder
			            }

			            let editorBuilder: __safeDI_Middle_Editor_MockConfiguration
			            let pageBuilder: Page.SafeDIOverrides
			        }
			    }

			    public static func mock(
			        keepingBuilder: @escaping () -> any Keeping,
			        editorBuilder: Instantiator<Editor>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        Outer.__safeDI_mock(keepingBuilder: .init(__safeDI_noScope: keepingBuilder), editorBuilder: editorBuilder, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        keepingBuilder __safeDI_keepingBuilder: Outer.SafeDIMockScope_Keeping.__safeDI_Builder<any Keeping>,
			        editorBuilder: Instantiator<Editor>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        func __safeDI_pageBuilder(editorBuilder: Instantiator<Editor>?, up: Page.SafeDIMockScope_Keeping.__safeDI_Builder<any Keeping>, safeDIOverrides: Page.SafeDIOverrides) -> Page {
			            _ = Page.__safeDI_Page_mock_A4D1AC3015D06468.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Page.__safeDI_mock(keepingBuilder: up, editorBuilder: editorBuilder, safeDIOverrides: safeDIOverrides)
			        }
			        func __safeDI_editorBuilder(editorBuilder: Instantiator<Editor>?, up: SafeDIMockScope_Keeping.Editor_Scope.__safeDI_Builder<any Keeping>, safeDIOverrides: __safeDI_Middle_Editor_MockConfiguration) -> Editor {
			            let up_pageBuilder = up.pageBuilder(SafeDIMockScope_Keeping.Editor_Scope.pageBuilder_Values())
			            let pageBuilder = Instantiator<Page> {
			                __safeDI_pageBuilder(editorBuilder: editorBuilder, up: up_pageBuilder, safeDIOverrides: safeDIOverrides.pageBuilder)
			            }
			            let keeper: any Keeping = up.keeper(SafeDIMockScope_Keeping.Editor_Scope.keeper_Values(editorBuilder: editorBuilder, pageBuilder: pageBuilder))
			            return Editor.__safeDI_init(pageBuilder: pageBuilder, keeper: keeper, safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        let __safeDI_keepingBuilder_editorBuilder = __safeDI_keepingBuilder.editorBuilder(SafeDIMockScope_Keeping.editorBuilder_Values())
			        func __safeDI_make_editorBuilder() -> Instantiator<Editor> {
			            if let editorBuilder { editorBuilder } else { Instantiator<Editor> {
			                __safeDI_editorBuilder(editorBuilder: __safeDI_make_editorBuilder(), up: __safeDI_keepingBuilder_editorBuilder, safeDIOverrides: safeDIOverrides.editorBuilder)
			            } }
			        }
			        let editorBuilder = __safeDI_make_editorBuilder()
			        let __safeDI_keepingBuilder_pageBuilder = __safeDI_keepingBuilder.pageBuilder(SafeDIMockScope_Keeping.pageBuilder_Values())
			        let pageBuilder = Instantiator<Page> {
			            __safeDI_pageBuilder(editorBuilder: editorBuilder, up: __safeDI_keepingBuilder_pageBuilder, safeDIOverrides: safeDIOverrides.pageBuilder)
			        }
			        return Outer(pageBuilder: pageBuilder)
			    }
			}

			extension Outer {
			    public enum __safeDI_Outer_mock_F365412E46AC7166 {}
			}
			#endif

			#if DEBUG
			/// Configuration for how `Editor` is constructed within the public mock trees of module `Middle`.
			nonisolated public struct __safeDI_Middle_Editor_MockConfiguration {
			    public init(
			        pageBuilder: Page.SafeDIOverrides = .init(),
			        _ safeDIBuilder: ((Instantiator<Page>, any Keeping) -> Editor)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            pageBuilder: pageBuilder,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var pageBuilder: Page.SafeDIOverrides { __safeDI_storage.pageBuilder }
			    /// Overrides how `Editor` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Instantiator<Page>, any Keeping) -> Editor)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            pageBuilder: Page.SafeDIOverrides,
			            safeDIBuilder: ((Instantiator<Page>, any Keeping) -> Editor)?
			        ) {
			            self.pageBuilder = pageBuilder
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let pageBuilder: Page.SafeDIOverrides
			        let safeDIBuilder: ((Instantiator<Page>, any Keeping) -> Editor)?
			    }
			}

			extension Editor {
			    static func __safeDI_init(pageBuilder: Instantiator<Page>, keeper: any Keeping, safeDIBuilder: ((Instantiator<Page>, any Keeping) -> Editor)?) -> Editor {
			        if let safeDIBuilder { safeDIBuilder(pageBuilder, keeper) } else { Editor(pageBuilder: pageBuilder, keeper: keeper) }
			    }
			}
			#endif

			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            editorBuilder: Editor.SafeDIMockConfiguration = .init(),
			            outer: Outer.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                editorBuilder: editorBuilder,
			                outer: outer
			            )
			        }

			        var editorBuilder: Editor.SafeDIMockConfiguration { __safeDI_storage.editorBuilder }
			        var outer: Outer.SafeDIOverrides { __safeDI_storage.outer }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                editorBuilder: Editor.SafeDIMockConfiguration,
			                outer: Outer.SafeDIOverrides
			            ) {
			                self.editorBuilder = editorBuilder
			                self.outer = outer
			            }

			            let editorBuilder: Editor.SafeDIMockConfiguration
			            let outer: Outer.SafeDIOverrides
			        }
			    }

			    static func mock(
			        keepingBuilder: (() -> any Keeping)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_pageBuilder(editorBuilder: Instantiator<Editor>?, safeDIOverrides: Page.SafeDIOverrides) -> Page {
			            _ = Page.__safeDI_Page_mock_A4D1AC3015D06468.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Page.__safeDI_mock(keepingBuilder: keepingBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_keepingBuilder(), editorBuilder: editorBuilder, safeDIOverrides: safeDIOverrides)
			        }
			        func __safeDI_keepingBuilder() -> Page.SafeDIMockScope_Keeping.__safeDI_Builder<any Keeping> {
			            .init(editorBuilder: { _ in __safeDI_editorBuilder_() })
			        }
			        func __safeDI_editorBuilder_() -> Page.SafeDIMockScope_Keeping.Editor_Scope.__safeDI_Builder<any Keeping> {
			            .init(keeper: { values in Keeper(editorBuilder: values.editorBuilder) })
			        }
			        func __safeDI_editorBuilder(editorBuilder: Instantiator<Editor>?, safeDIOverrides: Editor.SafeDIMockConfiguration) -> Editor {
			            let pageBuilder = Instantiator<Page> {
			                __safeDI_pageBuilder(editorBuilder: editorBuilder, safeDIOverrides: safeDIOverrides.pageBuilder)
			            }
			            let keeper: any Keeping = if let safeDIBuilder = safeDIOverrides.keeper { safeDIBuilder(editorBuilder) } else { Keeper(editorBuilder: editorBuilder) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(pageBuilder, keeper) } else { Editor(pageBuilder: pageBuilder, keeper: keeper) }
			        }
			        func __safeDI_make_editorBuilder() -> Instantiator<Editor>? {
			            Instantiator<Editor> {
			                __safeDI_editorBuilder(editorBuilder: __safeDI_make_editorBuilder(), safeDIOverrides: safeDIOverrides.editorBuilder)
			            }
			        }
			        let editorBuilder = __safeDI_make_editorBuilder()
			        func __safeDI_keepingBuilder_() -> Outer.SafeDIMockScope_Keeping.__safeDI_Builder<any Keeping> {
			            .init(pageBuilder: { _ in __safeDI_keepingBuilder() }, editorBuilder: { _ in __safeDI_editorBuilder_3() })
			        }
			        func __safeDI_editorBuilder_3() -> Outer.SafeDIMockScope_Keeping.Editor_Scope.__safeDI_Builder<any Keeping> {
			            .init(pageBuilder: { _ in __safeDI_keepingBuilder() }, keeper: { values in Keeper(editorBuilder: values.editorBuilder) })
			        }
			        func __safeDI_outer(safeDIOverrides: Outer.SafeDIOverrides) -> Outer {
			            _ = Outer.__safeDI_Outer_mock_F365412E46AC7166.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer.__safeDI_mock(keepingBuilder: keepingBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_keepingBuilder_(), editorBuilder: editorBuilder, safeDIOverrides: safeDIOverrides)
			        }
			        let outer: Outer = __safeDI_outer(safeDIOverrides: safeDIOverrides.outer)
			        return Root(outer: outer)
			    }
			}
			#endif

			#if DEBUG
			extension Editor {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            pageBuilder: Page.SafeDIOverrides = .init(),
			            keeper: ((Instantiator<Editor>?) -> any Keeping)? = nil,
			            _ safeDIBuilder: ((Instantiator<Page>, any Keeping) -> Editor)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                pageBuilder: pageBuilder,
			                keeper: keeper,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var pageBuilder: Page.SafeDIOverrides { __safeDI_storage.pageBuilder }
			        var keeper: ((Instantiator<Editor>?) -> any Keeping)? { __safeDI_storage.keeper }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Instantiator<Page>, any Keeping) -> Editor)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                pageBuilder: Page.SafeDIOverrides,
			                keeper: ((Instantiator<Editor>?) -> any Keeping)?,
			                safeDIBuilder: ((Instantiator<Page>, any Keeping) -> Editor)?
			            ) {
			                self.pageBuilder = pageBuilder
			                self.keeper = keeper
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let pageBuilder: Page.SafeDIOverrides
			            let keeper: ((Instantiator<Editor>?) -> any Keeping)?
			            let safeDIBuilder: ((Instantiator<Page>, any Keeping) -> Editor)?
			        }
			    }
			}
			#endif

			""",
		)
	}

	/// `Vault`’s public mock takes a plain and a `@Sendable` builder for `keeper`, which both lead to the place by its shortest
	/// way. `Keeper`, which fills it for both, builds the `Vault` that only a longer way holds again.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillError_whenBothBuildersOfPublicMockLeadToPlaceWhoseFillBuildsAgainTypeOnLongerWay() async {
		let modules = [
			ModuleFixture(name: "Library", packageName: "libraries", swiftFileContentByFilePath: ["Library.swift": """
			import SafeDI

			public protocol Keeping {}

			@Instantiable(generateMock: .public)
			public final class Vault: Instantiable {
			    package init(mixerBuilder: SendableInstantiator<Mixer>, shelfBuilder: Instantiator<Shelf>) {
			        self.mixerBuilder = mixerBuilder
			        self.shelfBuilder = shelfBuilder
			    }
			    @Instantiated let mixerBuilder: SendableInstantiator<Mixer>
			    @Instantiated let shelfBuilder: Instantiator<Shelf>
			}

			@Instantiable
			public final class Mixer: Instantiable {
			    public init(vaultBuilder: Instantiator<Vault>, keeper: any Keeping) {
			        self.vaultBuilder = vaultBuilder
			        self.keeper = keeper
			    }
			    @Instantiated let vaultBuilder: Instantiator<Vault>
			    @Instantiated(fulfilledByType: "Keeper") let keeper: any Keeping
			}

			@Instantiable
			public final class Shelf: Instantiable {
			    public init(mixer: Mixer) {
			        self.mixer = mixer
			    }
			    @Instantiated let mixer: Mixer
			}
			"""]),
			ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: ["App.swift": """
			import Library
			import SafeDI

			@Instantiable
			public final class Keeper: Keeping, Instantiable {
			    public init(vaultBuilder: Instantiator<Vault>) {
			        self.vaultBuilder = vaultBuilder
			    }
			    @Instantiated let vaultBuilder: Instantiator<Vault>
			}

			@Instantiable(generateMock: true)
			public struct Screen: Instantiable {
			    public init(vault: Vault) {
			        self.vault = vault
			    }
			    @Instantiated let vault: Vault
			}
			"""], dependencies: ["Library"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):9:5: error: SafeDI cannot fill the builder for `Mixer`’s `keeper: any Keeping` (`keeper` of `keeper_KeepingSendableBuilder`) in `Vault`’s dependency tree: `Keeper`, which fills it, instantiates `vaultBuilder: Instantiator<Vault>`, which `Vault`’s tree is building where it builds `keeper` (Vault -> mixerBuilder -> Mixer -> vaultBuilder -> Vault -> shelfBuilder -> Shelf -> mixer -> Mixer -> keeper -> Keeper -> vaultBuilder, and other ways to the same place). Code generated outside module `Library` cannot refer to the function `Vault`’s initializer builds `Vault` with, and building it again would hand it other values than `Vault`’s tree holds. Move `Keeper` to module `Library` or a module that `Library` lists among its SafeDI dependencies.
			\(fixtures["Library"]!["Library.swift"]):21:5: note: `Mixer` instantiates `vaultBuilder: Instantiator<Vault>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRouteItsNearestToken_whenOneCaseOfCalledMockStandsForTwoPlacesOneRouteOfWhichHoldsValue() async throws {
		// `Inner` builds `Model`, whose `service` is a hole, in `Page`, which binds `token` before it, and at its root: one case
		// of `Inner`'s, `Model_Scope.service`, stands for both places, and `Outer` fills it with one fill, so one place of
		// `Outer`'s, `gadget`, is reached on both routes. `LiveGadget` requires `token`, which only the `page` route holds:
		// `App` fills the place on that route with `Page`'s `token`, and on the other with the `token` its mock builds, as
		// inline does.
		try await expectPlaceInsideFill(
			feature: [
				"public protocol Service {}\npublic protocol Gadget {}",
				seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Model", declarations: ["@Instantiated public let service: any Service"]),
				seamFixtureType(named: "Page", declarations: ["@Instantiated public let token: Token", "@Instantiated public let model: Model"]),
				Self.publicMockType(named: "Inner", declarations: ["@Instantiated public let page: Page", "@Instantiated public let model: Model"]),
			],
			middle: [
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"]),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let token: Token"]),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [Self.probe(".outer.inner.page")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Outer {
			    nonisolated public enum SafeDIMockScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {}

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
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(inner_serviceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            inner: Inner.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                inner: inner
			            )
			        }

			        public var inner: Inner.SafeDIOverrides { __safeDI_storage.inner }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                inner: Inner.SafeDIOverrides
			            ) {
			                self.inner = inner
			            }

			            let inner: Inner.SafeDIOverrides
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        gadgetBuilder: @escaping () -> any Gadget,
			        serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        Outer.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        gadgetBuilder __safeDI_gadgetBuilder: Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>,
			        serviceBuilder __safeDI_serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        func __safeDI_serviceBuilder_(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
			            .init(page: { values in __safeDI_page(up: up.page(values)) }, model: { values in __safeDI_model(up: up.model(values)) })
			        }
			        func __safeDI_page(up: Inner.SafeDIMockScope_Service.Page_Scope.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.Page_Scope.__safeDI_Builder<any Service> {
			            .init(model: { values in __safeDI_model(up: up.model(values)) })
			        }
			        func __safeDI_model(up: Inner.SafeDIMockScope_Service.Model_Scope.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.Model_Scope.__safeDI_Builder<any Service> {
			            .init(service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_service(up: SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIMockScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        func __safeDI_inner(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, safeDIOverrides: Inner.SafeDIOverrides) -> Inner {
			            _ = Inner.__safeDI_Inner_mock_C638028EA3E6E9BE.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_(up: up), safeDIOverrides: safeDIOverrides)
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIMockScope_Gadget.inner_serviceBuilder_Values()), safeDIOverrides: safeDIOverrides.inner)
			        return Outer(inner: inner)
			    }
			}

			extension Outer {
			    public enum __safeDI_Outer_mock_E771911F8857F5CA {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            token: (() -> Token)? = nil,
			            outer: Outer.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                token: token,
			                outer: outer
			            )
			        }

			        var token: (() -> Token)? { __safeDI_storage.token }
			        var outer: Outer.SafeDIOverrides { __safeDI_storage.outer }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                token: (() -> Token)?,
			                outer: Outer.SafeDIOverrides
			            ) {
			                self.token = token
			                self.outer = outer
			            }

			            let token: (() -> Token)?
			            let outer: Outer.SafeDIOverrides
			        }
			    }

			    static func mock(
			        gadgetBuilder: (() -> any Gadget)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
			        func __safeDI_gadgetBuilder() -> Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { token_handed in __safeDI_inner_serviceBuilder_(token: token_handed) }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Token) -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built> {
			            .init(page: { _ in __safeDI_page(__safeDI_placeBuilder: __safeDI_placeBuilder) }, model: { values in __safeDI_model(__safeDI_placeBuilder: { __safeDI_placeBuilder(token) }) })
			        }
			        func __safeDI_page<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Token) -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.Page_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(model: { values in __safeDI_model(__safeDI_placeBuilder: { [values_token = values.token] in __safeDI_placeBuilder(values_token) }) })
			        }
			        func __safeDI_model<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.Model_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(service: { _ in __safeDI_placeBuilder() })
			        }
			        func __safeDI_inner_serviceBuilder_(token: Token) -> Outer.SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(token: token) })
			        }
			        func __safeDI_outer(safeDIOverrides: Outer.SafeDIOverrides) -> Outer {
			            _ = Outer.__safeDI_Outer_mock_E771911F8857F5CA.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer.__safeDI_mock(gadgetBuilder: gadgetBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        let outer: Outer = __safeDI_outer(safeDIOverrides: safeDIOverrides.outer)
			        return Root(outer: outer)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsTwinsError_whenFillInsideSendableFunctionReadsValueCalledMockBindsOutsideIt() async {
		// `Inner` builds `service`, a hole, at its root and in the `Screen` its `SendableInstantiator` builds, and `Outer`
		// fills both with `DefaultService`, whose `gadget` only `App` can build. `LiveGadget` requires `tag`, which `Outer`
		// binds outside the `@Sendable` function, so the values struct `Outer`'s `@Sendable` builder hands `App` lacks it.
		// The twin reports that, so the calling mock reports the same.
		let diagnostics = { (fixtures: [String: FixturePaths]) in
			"""
			\(fixtures["App"]!["LiveGadget.swift"]):10:5: error: `LiveGadget` receives `tag: Tag`, which `Outer` declares outside the `@Sendable` function that builds `service: any Service`, and SafeDI hands the builder for `DefaultService`’s `gadget: any Gadget` (`gadget` of `gadgetSendableBuilder`) only what that function binds. Instantiate `tag` outside `Outer` and declare `@Received let tag: Tag` on `Outer`, so the builder’s caller reads its own, or move `LiveGadget` to module `Middle` or a module that `Middle` lists among its SafeDI dependencies.
			\(fixtures["Middle"]!["Outer.swift"]):10:5: note: `Outer` declares `tag: Tag` here.
			"""
		}
		await expectTwinsError(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"], innerScreenBuilder: "SendableInstantiator<Screen>", conformances: ", Sendable"),
			middle: [
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let inner: Inner"], conformances: ", Sendable"),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let tag: Tag"], conformances: ", Sendable"),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			diagnostics: diagnostics,
		)
	}

	/// `View` reads the lamp that `Root` builds and `Porch`, between it and `House`’s mock, only receives: the fill takes it from
	/// `Porch`. So the error that `Shed`’s rope brings says nothing of the lamp, and without the shed there is none.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsOnlyTheRopeCalledMockBinds_whenFillBesideItReadsLampThatTypeAroundTheOtherCallReceives(porchForwardsLamp: Bool) async throws {
		let feature = [
			"public protocol Viewing: Sendable {}",
			seamFixtureType(named: "Lamp", isFinalClass: true, declarations: [], conformances: ", Sendable"),
			Self.publicMockType(named: "House", declarations: [
				"@Received public let lamp: Lamp",
				"@Instantiated(fulfilledByType: \"View\") public let viewBuilder: SendableErasedInstantiator<(), any Viewing>",
			]),
		]
		let middle = [
			"public protocol Hanging: Sendable {}",
			seamFixtureType(named: "Rope", isFinalClass: true, declarations: [], conformances: ", Sendable"),
			Self.publicMockType(named: "Shed", declarations: [
				"@Instantiated public let rope: Rope",
				"@Instantiated(fulfilledByType: \"Hook\") public let hookBuilder: SendableErasedInstantiator<(), any Hanging>",
			]),
		]
		func app(buildsShed: Bool) -> [String] {
			[
				Self.fulfillingType(named: "View", fulfilling: "Viewing", declarations: ["@Received public let lamp: Lamp"], conformances: ", Sendable"),
				Self.fulfillingType(named: "Hook", fulfilling: "Hanging", declarations: ["@Received public let rope: Rope"], conformances: ", Sendable"),
				seamFixtureType(named: "Porch", declarations: ["@\(porchForwardsLamp ? "Forwarded" : "Received") public let lamp: Lamp", "@Instantiated public let house: House"]),
				Self.mockedRoot(declarations: [
					"@Instantiated public let lamp: Lamp",
					"@Instantiated public let porch: \(porchForwardsLamp ? "Instantiator<Porch>" : "Porch")",
				] + (buildsShed ? ["@Instantiated public let shed: Shed"] : [])),
			]
		}
		await expectTwinsError(feature: feature, middle: middle, app: app(buildsShed: true)) { fixtures in
			"""
			\(fixtures["App"]!["Hook.swift"]):10:5: error: `Hook` receives `rope: Rope`, which `Shed` declares outside the `@Sendable` function that builds `hookBuilder: SendableErasedInstantiator<(), any Hanging>`, and SafeDI hands the builder for `Shed`’s `hookBuilder: SendableErasedInstantiator<(), any Hanging>` (`hookBuilder` of `hook_HangingSendableBuilder`) only what that function binds. Instantiate `rope` outside `Shed` and declare `@Received let rope: Rope` on `Shed`, so the builder’s caller reads its own, or move `Hook` to module `Middle` or a module that `Middle` lists among its SafeDI dependencies.
			\(fixtures["Middle"]!["Shed.swift"]):10:5: note: `Shed` declares `rope: Rope` here.
			"""
		}
		_ = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(feature: feature, middle: middle, app: app(buildsShed: false)), integration: .moduleInfo, filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesDeclarationOfHiddenValue_whenPluginReadsPlansOfCalledMockFromSource() async {
		// Under the SwiftPM plugin the run of `App` computes the plan of `Outer`’s mock, and reads it as `Middle`’s file would
		// hold it, which says less of where a value is declared than the error does.
		let modules = Self.modules(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"], innerScreenBuilder: "SendableInstantiator<Screen>", conformances: ", Sendable"),
			middle: [
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let inner: Inner"], conformances: ", Sendable"),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let tag: Tag"], conformances: ", Sendable"),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
		)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(NormalizedFilePath(fixtures["App"]!.compilerPath(of: "LiveGadget.swift")).path):10:5: error: `LiveGadget` receives `tag: Tag`, which `Outer` declares outside the `@Sendable` function that builds `service: any Service`, and SafeDI hands the builder for `DefaultService`’s `gadget: any Gadget` (`gadget` of `gadgetSendableBuilder`) only what that function binds. Instantiate `tag` outside `Outer` and declare `@Received let tag: Tag` on `Outer`, so the builder’s caller reads its own, or move `LiveGadget` to module `Middle` or a module that `Middle` lists among its SafeDI dependencies.
			\(NormalizedFilePath(fixtures["Middle"]!.compilerPath(of: "Outer.swift")).path):10:5: note: `Outer` declares `tag: Tag` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// As above, with several mocks in `App` that each call every `Outer`: each mock reports the errors of its own calls, and
	/// which mocks have an error is asked of all of them at once, which stops at the first. So the errors merged grow with
	/// what the mocks report, and not with that times the mocks.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_judgesFillsInProportionToTheMocks_whenEveryMockReportsTheSameErrors() async {
		var fillTreesRead = [Int]()
		for mocks in [2, 4, 8] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let outers = ["Outer0", "Outer1", "Outer2", "Outer3"]
			let outerMocks = outers.map { outer in
				Self.publicMockType(named: outer, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let inner: Inner"], conformances: ", Sendable")
			}
			let roots = (0..<mocks).map { mock in
				Self.mockedRoot(declarations: outers.map { outer in "@Instantiated public let \(outer.lowercased()): \(outer)" }).replacingOccurrences(of: "struct Root", with: "struct Root\(mock)")
			}
			let modules = Self.modules(
				feature: Self.inner(screen: ["@Forwarded public let id: Int"], innerScreenBuilder: "SendableInstantiator<Screen>", conformances: ", Sendable"),
				middle: [
					seamFixtureType(named: "Tag", isFinalClass: true, declarations: [], conformances: ", Sendable"),
					Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				] + outerMocks,
				app: [Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let tag: Tag"], conformances: ", Sendable")] + roots,
			)
			await assertThrowsError(containing: "error: `LiveGadget` receives `tag: Tag`, which `Outer0` declares outside the `@Sendable` function that builds `service: any Service`") {
				try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
				}
			}
			fillTreesRead.append(work.recorded.filter { $0.step == .readingFillTrees }.reduce(0) { $0 + $1.elementCount })
		}
		// 56 of each count are the one judgement of `Middle`’s own four mocks.
		#expect(fillTreesRead == [587, 791, 1_199])
	}

	/// As above, where `LiveGadget` receives nothing, so that no mock reports an error: a run that succeeds is followed by none
	/// that computes the plans again, whether it read them from the called modules’ files or computed them from source.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_judgesFillsOncePerWayOfReadingPlans_whenNoMockReportsAnError() async throws {
		var fillTreesRead = [Int]()
		for mocks in [2, 4, 8] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let outers = ["Outer0", "Outer1", "Outer2", "Outer3"]
			let outerMocks = outers.map { outer in
				Self.publicMockType(named: outer, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let inner: Inner"], conformances: ", Sendable")
			}
			let roots = (0..<mocks).map { mock in
				Self.mockedRoot(declarations: outers.map { outer in "@Instantiated public let \(outer.lowercased()): \(outer)" }).replacingOccurrences(of: "struct Root", with: "struct Root\(mock)")
			}
			let modules = Self.modules(
				feature: Self.inner(screen: ["@Forwarded public let id: Int"], innerScreenBuilder: "SendableInstantiator<Screen>", conformances: ", Sendable"),
				middle: [
					seamFixtureType(named: "Tag", isFinalClass: true, declarations: [], conformances: ", Sendable"),
					Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				] + outerMocks,
				app: [Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: [], conformances: ", Sendable")] + roots,
			)
			try await GenerationWork.$observer.withValue(work.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			fillTreesRead.append(work.recorded.filter { $0.step == .readingFillTrees }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(fillTreesRead == [162, 186, 234])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsTwinsErrorAtTheOnePlaceThatLacksValue_whenTypeInsideSendableFunctionBindsValueBeforeAnotherPlace() async {
		// As above, but `DefaultService` also builds `Helper`, which binds `tag` before its own `gadget`, so the `@Sendable`
		// routes carry `tag` to `Helper`'s place and lack it only at `DefaultService`'s. The twin reports that one place, so
		// the calling mock reports the same.
		let diagnostics = { (fixtures: [String: FixturePaths]) in
			"""
			\(fixtures["App"]!["LiveGadget.swift"]):10:5: error: `LiveGadget` receives `tag: Tag`, which `Outer` declares outside the `@Sendable` function that builds `service: any Service`, and SafeDI hands the builder for `DefaultService`’s `gadget: any Gadget` (`gadget` of `gadgetSendableBuilder`) only what that function binds. Instantiate `tag` outside `Outer` and declare `@Received let tag: Tag` on `Outer`, so the builder’s caller reads its own, or move `LiveGadget` to module `Middle` or a module that `Middle` lists among its SafeDI dependencies.
			\(fixtures["Middle"]!["Outer.swift"]):10:5: note: `Outer` declares `tag: Tag` here.
			"""
		}
		await expectTwinsError(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"], innerScreenBuilder: "SendableInstantiator<Screen>", conformances: ", Sendable"),
			middle: [
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Helper", declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget", "@Instantiated public let helper: Helper"], conformances: ", Sendable"),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let inner: Inner"], conformances: ", Sendable"),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let tag: Tag"], conformances: ", Sendable"),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			diagnostics: diagnostics,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsTwinsErrorOfferingOnlyToFulfillThePlace_whenFillInsideSendableFunctionReadsValueNoTypeAboveCalledMockCanBuild() async {
		// As `…whenFillInsideSendableFunctionReadsValueCalledMockBindsOutsideIt`, but `Tag` receives the `key` `Outer`
		// instantiates, so no type above `Outer` can build it, and the `@Sendable` function is `Outer`'s fill of `Inner`'s
		// `service`, whose fulfiller `DefaultService` no forwarded value reaches: `Inner`, in `Feature`, declares `service`.
		let diagnostics = { (fixtures: [String: FixturePaths]) in
			"""
			\(fixtures["App"]!["LiveGadget.swift"]):10:5: error: `LiveGadget` receives `tag: Tag`, which `Outer` declares outside the `@Sendable` function that builds `service: any Service`, and SafeDI hands the builder for `DefaultService`’s `gadget: any Gadget` (`gadget` of `gadgetSendableBuilder`) only what that function binds. Move `LiveGadget` to module `Middle` or a module that `Middle` lists among its SafeDI dependencies.
			\(fixtures["Middle"]!["Outer.swift"]):12:5: note: `Outer` declares `tag: Tag` here.
			"""
		}
		await expectTwinsError(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"], innerScreenBuilder: "SendableInstantiator<Screen>", conformances: ", Sendable"),
			middle: [
				seamFixtureType(named: "Key", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: ["@Received public let key: Key"], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let key: Key", "@Instantiated public let tag: Tag", "@Instantiated public let inner: Inner"], conformances: ", Sendable"),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let tag: Tag"], conformances: ", Sendable"),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			diagnostics: diagnostics,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsTwinsErrorOfferingOnlyToFulfillThePlace_whenFillInsideSendableFunctionReadsValueTypeInCalledMocksTreeForwards() async {
		// As above, but `Holder`, which `Outer` instantiates, forwards `tag`: forwarding it on into `DefaultService` would
		// change the type of `Inner`'s `service`, which `Feature` declares.
		let diagnostics = { (fixtures: [String: FixturePaths]) in
			"""
			\(fixtures["App"]!["LiveGadget.swift"]):10:5: error: `LiveGadget` receives `tag: Tag`, which `Holder` forwards outside the `@Sendable` function that builds `service: any Service`, and SafeDI hands the builder for `DefaultService`’s `gadget: any Gadget` (`gadget` of `gadgetSendableBuilder`) only what that function binds. Move `LiveGadget` to module `Middle` or a module that `Middle` lists among its SafeDI dependencies.
			\(fixtures["Middle"]!["Holder.swift"]):10:5: note: `Holder` declares `tag: Tag` here.
			"""
		}
		await expectTwinsError(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"], innerScreenBuilder: "SendableInstantiator<Screen>", conformances: ", Sendable"),
			middle: [
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				seamFixtureType(named: "Holder", declarations: ["@Forwarded public let tag: Tag", "@Instantiated public let inner: Inner"], conformances: ", Sendable"),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let holderBuilder: Instantiator<Holder>"], conformances: ", Sendable"),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let tag: Tag"], conformances: ", Sendable"),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			diagnostics: diagnostics,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsTwinsErrorForTheWayThatLosesValue_whenFillReadsValueThatOneOfItsTwoWaysHands() async {
		// `DefaultService` is built in `Screen`, whose own `session` a value of its level could hand on, and by `Inner`'s
		// `serviceBuilder`, whose `@Sendable` function takes no `session` from `Inner`. `Root`'s `session` is never the answer.
		let diagnostics = { (fixtures: [String: FixturePaths]) in
			"""
			\(fixtures["App"]!["LiveGadget.swift"]):10:5: error: `LiveGadget` receives `session: Session`, which `Inner` declares outside the `@Sendable` function that builds `serviceBuilder: SendableInstantiator<any Service>`, and SafeDI hands the builder for `DefaultService`’s `gadget: any Gadget` (`gadget` of `gadgetSendableBuilder`) only what that function binds. Move `LiveGadget` to module `Middle` or a module that `Middle` lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Inner.swift"]):11:5: note: `Inner` declares `session: Session` here.
			"""
		}
		await expectTwinsError(
			feature: [
				"public protocol Service: Sendable {}\npublic protocol Gadget: Sendable {}",
				seamFixtureType(named: "Session", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Screen", declarations: ["@Instantiated public let service: any Service", "@Instantiated public let session: Session"], conformances: ", Sendable"),
				Self.publicMockType(named: "Inner", declarations: ["@Instantiated public let screenBuilder: SendableInstantiator<Screen>", "@Instantiated public let serviceBuilder: SendableInstantiator<any Service>", "@Instantiated public let session: Session"], conformances: ", Sendable"),
			],
			middle: [
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let inner: Inner"], conformances: ", Sendable"),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let session: Session"], conformances: ", Sendable"),
				Self.mockedRoot(declarations: ["@Instantiated public let session: Session", "@Instantiated public let outer: Outer"]),
			],
			diagnostics: diagnostics,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_nestsEachTypeInsideFillByType_whenPublicMocksPlaceIsTwoTypesDeepInsideFill() async throws {
		// `DefaultService` builds `Widget`, which binds `tool` before its `gadget`: `DefaultService_Scope` holds
		// `Widget_Scope`, whose level carries `tool`.
		try await expectPlaceInsideFill(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"]),
			middle: [
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Tool", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Widget", declarations: ["@Instantiated public let tool: Tool", "@Instantiated public let gadget: any Gadget"]),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let widget: Widget"]),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let tag: Tag", "@Received public let tool: Tool", "@Received(onlyIfAvailable: true) public let id: Int?"]),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [Self.probe(".outer.inner.screenBuilder.instantiate(3)")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Outer {
			    nonisolated public enum SafeDIMockScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {
			            public let tag: Tag
			        }

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct widget_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let widget: (widget_Values) -> SafeDIMockScope_Gadget.Widget_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(widget: @escaping (widget_Values) -> SafeDIMockScope_Gadget.Widget_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.widget = widget
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(widget: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        nonisolated public enum Widget_Scope {
			            nonisolated public struct gadget_Values {
			                public let tool: Tool
			            }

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
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(inner_serviceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            tag: (() -> Tag)? = nil,
			            inner: Inner.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                tag: tag,
			                inner: inner
			            )
			        }

			        public var tag: (() -> Tag)? { __safeDI_storage.tag }
			        public var inner: Inner.SafeDIOverrides { __safeDI_storage.inner }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                tag: (() -> Tag)?,
			                inner: Inner.SafeDIOverrides
			            ) {
			                self.tag = tag
			                self.inner = inner
			            }

			            let tag: (() -> Tag)?
			            let inner: Inner.SafeDIOverrides
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        gadgetBuilder: @escaping () -> any Gadget,
			        serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        Outer.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        gadgetBuilder __safeDI_gadgetBuilder: Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>,
			        serviceBuilder __safeDI_serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        let tag = if let safeDIBuilder = safeDIOverrides.tag { safeDIBuilder() } else { Tag() }
			        func __safeDI_serviceBuilder_(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
			            .init(screenBuilder: { values in __safeDI_screenBuilder(up: up.screenBuilder(values)) }, service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_screenBuilder(up: Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<any Service> {
			            .init(service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_service(up: SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let widget: Widget = __safeDI_widget(up: up.widget(SafeDIMockScope_Gadget.DefaultService_Scope.widget_Values()))
			            return DefaultService(widget: widget)
			        }
			        func __safeDI_widget(up: SafeDIMockScope_Gadget.Widget_Scope.__safeDI_Builder<any Gadget>) -> Widget {
			            let tool = Tool()
			            let gadget: any Gadget = up.gadget(SafeDIMockScope_Gadget.Widget_Scope.gadget_Values(tool: tool))
			            return Widget(tool: tool, gadget: gadget)
			        }
			        func __safeDI_inner(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, safeDIOverrides: Inner.SafeDIOverrides) -> Inner {
			            _ = Inner.__safeDI_Inner_mock_3EBB13A82C3BF964.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_(up: up), safeDIOverrides: safeDIOverrides)
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIMockScope_Gadget.inner_serviceBuilder_Values(tag: tag)), safeDIOverrides: safeDIOverrides.inner)
			        return Outer(tag: tag, inner: inner)
			    }
			}

			extension Outer {
			    public enum __safeDI_Outer_mock_60934CFC05A81983 {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            outer: Outer.SafeDIOverrides = .init(),
			            id: Int? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                outer: outer
			            )
			            self.id = id
			        }

			        var outer: Outer.SafeDIOverrides { __safeDI_storage.outer }
			        let id: Int?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                outer: Outer.SafeDIOverrides
			            ) {
			                self.outer = outer
			            }

			            let outer: Outer.SafeDIOverrides
			        }
			    }

			    static func mock(
			        gadgetBuilder: (() -> any Gadget)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let id: Int? = safeDIOverrides.id
			        func __safeDI_gadgetBuilder() -> Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { values in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { [values_tag = values.tag] id_handed in __safeDI_inner_serviceBuilder_(tag: values_tag, id: id_handed) }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built> {
			            .init(screenBuilder: { _ in __safeDI_screenBuilder(__safeDI_placeBuilder: __safeDI_placeBuilder) }, service: { values in __safeDI_placeBuilder(id) })
			        }
			        func __safeDI_screenBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(service: { values in __safeDI_placeBuilder(values.id) })
			        }
			        func __safeDI_inner_serviceBuilder_(tag: Tag, id: Int?) -> Outer.SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(widget: { _ in __safeDI_widget(tag: tag, id: id) })
			        }
			        func __safeDI_widget(tag: Tag, id: Int?) -> Outer.SafeDIMockScope_Gadget.Widget_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { values in LiveGadget(tag: tag, tool: values.tool, id: id) })
			        }
			        func __safeDI_outer(safeDIOverrides: Outer.SafeDIOverrides) -> Outer {
			            _ = Outer.__safeDI_Outer_mock_60934CFC05A81983.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer.__safeDI_mock(gadgetBuilder: gadgetBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        let outer: Outer = __safeDI_outer(safeDIOverrides: safeDIOverrides.outer)
			        return Root(outer: outer)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsCallsCaseInFulfillersEnum_whenPublicMocksPlaceIsInsideFillOfCallInsideFill() async throws {
		// `DefaultService`, which fills `Inner`'s hole, calls `Holder`'s public mock, whose hole `Outer` fills with
		// `DefaultPart`, whose `gadget` only `App` can build: `DefaultService_Scope` has the case `holder_partBuilder`, which
		// holds `Holder`'s scope and `DefaultPart_Scope`. `LiveGadget` reads `label` through the reader of `Holder`'s levels
		// and `id` through the reader of `Inner`'s.
		try await expectPlaceInsideFill(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"]) + [
				"public protocol Part {}",
				seamFixtureType(named: "Label", isFinalClass: true, declarations: []),
				Self.publicMockType(named: "Holder", declarations: ["@Instantiated public let label: Label", "@Instantiated public let part: any Part"]),
			],
			middle: [
				Self.fulfillingType(named: "DefaultPart", fulfilling: "Part", declarations: ["@Instantiated public let gadget: any Gadget"]),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let holder: Holder"]),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let label: Label", "@Received(onlyIfAvailable: true) public let id: Int?"]),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [Self.probe(".outer.inner.screenBuilder.instantiate(5)")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Outer {
			    nonisolated public enum SafeDIMockScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {}

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct holder_partBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let holder_partBuilder: (holder_partBuilder_Values) -> Holder.SafeDIMockScope_Part.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultPart_Scope.__safeDI_Builder<__safeDI_Built>>

			                public init(holder_partBuilder: @escaping (holder_partBuilder_Values) -> Holder.SafeDIMockScope_Part.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultPart_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                    self.holder_partBuilder = holder_partBuilder
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(holder_partBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
			                }
			            }
			        }

			        nonisolated public enum DefaultPart_Scope {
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
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(inner_serviceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            inner: Inner.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                inner: inner
			            )
			        }

			        public var inner: Inner.SafeDIOverrides { __safeDI_storage.inner }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                inner: Inner.SafeDIOverrides
			            ) {
			                self.inner = inner
			            }

			            let inner: Inner.SafeDIOverrides
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        gadgetBuilder: @escaping () -> any Gadget,
			        partBuilder: (() -> any Part)? = nil,
			        serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        Outer.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), partBuilder: partBuilder, serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        gadgetBuilder __safeDI_gadgetBuilder: Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>,
			        partBuilder __safeDI_partBuilder: (() -> any Part)? = nil,
			        serviceBuilder __safeDI_serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        func __safeDI_serviceBuilder_(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
			            .init(screenBuilder: { values in __safeDI_screenBuilder(up: up.screenBuilder(values)) }, service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_screenBuilder(up: Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<any Service> {
			            .init(service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_service(up: SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let holder: Holder = __safeDI_holder(up: up.holder_partBuilder(SafeDIMockScope_Gadget.DefaultService_Scope.holder_partBuilder_Values()))
			            return DefaultService(holder: holder)
			        }
			        func __safeDI_holder(up: Holder.SafeDIMockScope_Part.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultPart_Scope.__safeDI_Builder<any Gadget>>) -> Holder {
			            _ = Holder.__safeDI_Holder_mock_E1872F5FF1B01F6A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Holder.__safeDI_mock(partBuilder: __safeDI_partBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_partBuilder_(up: up))
			        }
			        func __safeDI_partBuilder_(up: Holder.SafeDIMockScope_Part.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultPart_Scope.__safeDI_Builder<any Gadget>>) -> Holder.SafeDIMockScope_Part.__safeDI_Builder<any Part> {
			            .init(part: { values in __safeDI_part(up: up.part(values)) })
			        }
			        func __safeDI_part(up: SafeDIMockScope_Gadget.DefaultPart_Scope.__safeDI_Builder<any Gadget>) -> DefaultPart {
			            let gadget: any Gadget = up.gadget(SafeDIMockScope_Gadget.DefaultPart_Scope.gadget_Values())
			            return DefaultPart(gadget: gadget)
			        }
			        func __safeDI_inner(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, safeDIOverrides: Inner.SafeDIOverrides) -> Inner {
			            _ = Inner.__safeDI_Inner_mock_3EBB13A82C3BF964.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_(up: up), safeDIOverrides: safeDIOverrides)
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIMockScope_Gadget.inner_serviceBuilder_Values()), safeDIOverrides: safeDIOverrides.inner)
			        return Outer(inner: inner)
			    }
			}

			extension Outer {
			    public enum __safeDI_Outer_mock_75BE25B88A8CF0FC {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            outer: Outer.SafeDIOverrides = .init(),
			            id: Int? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                outer: outer
			            )
			            self.id = id
			        }

			        var outer: Outer.SafeDIOverrides { __safeDI_storage.outer }
			        let id: Int?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                outer: Outer.SafeDIOverrides
			            ) {
			                self.outer = outer
			            }

			            let outer: Outer.SafeDIOverrides
			        }
			    }

			    static func mock(
			        gadgetBuilder: (() -> any Gadget)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let id: Int? = safeDIOverrides.id
			        func __safeDI_gadgetBuilder() -> Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { id_handed in __safeDI_inner_serviceBuilder_(id: id_handed) }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built> {
			            .init(screenBuilder: { _ in __safeDI_screenBuilder(__safeDI_placeBuilder: __safeDI_placeBuilder) }, service: { values in __safeDI_placeBuilder(id) })
			        }
			        func __safeDI_screenBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(service: { values in __safeDI_placeBuilder(values.id) })
			        }
			        func __safeDI_inner_serviceBuilder_(id: Int?) -> Outer.SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(holder_partBuilder: { _ in __safeDI_holder_partBuilder(__safeDI_placeBuilder: { label in __safeDI_holder_partBuilder_(label: label, id: id) }) })
			        }
			        func __safeDI_holder_partBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Label) -> __safeDI_Built) -> Holder.SafeDIMockScope_Part.__safeDI_Builder<__safeDI_Built> {
			            .init(part: { values in __safeDI_placeBuilder(values.label) })
			        }
			        func __safeDI_holder_partBuilder_(label: Label, id: Int?) -> Outer.SafeDIMockScope_Gadget.DefaultPart_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(label: label, id: id) })
			        }
			        func __safeDI_outer(safeDIOverrides: Outer.SafeDIOverrides) -> Outer {
			            _ = Outer.__safeDI_Outer_mock_75BE25B88A8CF0FC.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer.__safeDI_mock(gadgetBuilder: gadgetBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        let outer: Outer = __safeDI_outer(safeDIOverrides: safeDIOverrides.outer)
			        return Root(outer: outer)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsCalledMocksSendableScopeInCase_whenPublicMocksFillOfPlaceInsideSendableFunctionHoldsPlace() async throws {
		// `Inner` builds `Screen` in a `SendableInstantiator`, so its `service` there is built by `Inner`'s `@Sendable`
		// builder and `Outer`'s fill of it is `@Sendable`: the `gadget` inside it is a case that holds `Inner`'s `@Sendable`
		// scope and `DefaultService_Scope`. `LiveGadget` reads `id` through the readers of `Inner`'s `@Sendable` enum and of
		// the plain enum it holds, which find it on every `@Sendable` route, so `App` fills the place there. No plain route
		// holds `id`, so `App` hands `LiveGadget` the `nil` inline hands it there.
		try await expectPlaceInsideFill(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"], innerScreenBuilder: "SendableInstantiator<Screen>", conformances: ", Sendable"),
			middle: [
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let inner: Inner"], conformances: ", Sendable"),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received(onlyIfAvailable: true) public let id: Int?"], conformances: ", Sendable"),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [Self.probe(".outer.inner.screenBuilder.instantiate(7)")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Outer {
			    nonisolated public enum SafeDIMockScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {}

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
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(inner_serviceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableMockScope_Gadget {
			        nonisolated public struct inner_serviceSendableBuilder_Values: Sendable { public init() {} }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let inner_serviceSendableBuilder: @Sendable (inner_serviceSendableBuilder_Values) -> Inner.SafeDISendableMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceSendableBuilder: @escaping @Sendable (inner_serviceSendableBuilder_Values) -> Inner.SafeDISendableMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceSendableBuilder = inner_serviceSendableBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
			                self.init(inner_serviceSendableBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            inner: Inner.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                inner: inner
			            )
			        }

			        public var inner: Inner.SafeDIOverrides { __safeDI_storage.inner }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                inner: Inner.SafeDIOverrides
			            ) {
			                self.inner = inner
			            }

			            let inner: Inner.SafeDIOverrides
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        gadgetBuilder: @escaping () -> any Gadget,
			        gadgetSendableBuilder: @escaping @Sendable () -> any Gadget,
			        serviceBuilder: (() -> any Service)? = nil,
			        serviceSendableBuilder: (@Sendable () -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        Outer.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), gadgetSendableBuilder: .init(__safeDI_noScope: gadgetSendableBuilder), serviceBuilder: serviceBuilder, serviceSendableBuilder: serviceSendableBuilder, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        gadgetBuilder __safeDI_gadgetBuilder: Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>,
			        gadgetSendableBuilder __safeDI_gadgetSendableBuilder: Outer.SafeDISendableMockScope_Gadget.__safeDI_Builder<any Gadget>,
			        serviceBuilder __safeDI_serviceBuilder: (() -> any Service)? = nil,
			        serviceSendableBuilder __safeDI_serviceSendableBuilder: (@Sendable () -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        func __safeDI_serviceBuilder_(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
			            .init(service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_service(up: SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIMockScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        @Sendable nonisolated func __safeDI_serviceSendableBuilder_(up: Inner.SafeDISendableMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDISendableMockScope_Service.__safeDI_Builder<any Service> {
			            .init(screenBuilder: { values in __safeDI_screenBuilder(up: up.screenBuilder(values)) })
			        }
			        @Sendable nonisolated func __safeDI_screenBuilder(up: Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<any Service> {
			            .init(service: { values in __safeDI_service_(up: up.service(values)) })
			        }
			        @Sendable nonisolated func __safeDI_service_(up: SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIMockScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        func __safeDI_inner(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: Inner.SafeDISendableMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, safeDIOverrides: Inner.SafeDIOverrides) -> Inner {
			            _ = Inner.__safeDI_Inner_mock_64ACDFE38FB4BDEE.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_(up: up), serviceSendableBuilder: __safeDI_serviceSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceSendableBuilder_(up: up_above), safeDIOverrides: safeDIOverrides)
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIMockScope_Gadget.inner_serviceBuilder_Values()), up_above: __safeDI_gadgetSendableBuilder.inner_serviceSendableBuilder(SafeDISendableMockScope_Gadget.inner_serviceSendableBuilder_Values()), safeDIOverrides: safeDIOverrides.inner)
			        return Outer(inner: inner)
			    }
			}

			extension Outer {
			    public enum __safeDI_Outer_mock_AC56029D31CC0BA4 {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            outer: Outer.SafeDIOverrides = .init(),
			            id: Int? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                outer: outer
			            )
			            self.id = id
			        }

			        var outer: Outer.SafeDIOverrides { __safeDI_storage.outer }
			        let id: Int?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                outer: Outer.SafeDIOverrides
			            ) {
			                self.outer = outer
			            }

			            let outer: Outer.SafeDIOverrides
			        }
			    }

			    static func mock(
			        gadgetBuilder: (() -> any Gadget)? = nil,
			        gadgetSendableBuilder: (@Sendable () -> any Gadget)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let id: Int? = safeDIOverrides.id
			        func __safeDI_gadgetBuilder() -> Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder_() }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built> {
			            .init(service: { values in __safeDI_placeBuilder() })
			        }
			        func __safeDI_inner_serviceBuilder_() -> Outer.SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id) })
			        }
			        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> Outer.SafeDISendableMockScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceSendableBuilder: { _ in __safeDI_inner_serviceSendableBuilder(__safeDI_placeBuilder: { id in __safeDI_inner_serviceSendableBuilder_(id: id) }) })
			        }
			        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable (Int?) -> __safeDI_Built) -> Inner.SafeDISendableMockScope_Service.__safeDI_Builder<__safeDI_Built> {
			            .init(screenBuilder: { _ in __safeDI_screenBuilder(__safeDI_placeBuilder: __safeDI_placeBuilder) })
			        }
			        @Sendable nonisolated func __safeDI_screenBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(service: { values in __safeDI_placeBuilder(values.id) })
			        }
			        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder_(id: Int?) -> Outer.SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id) })
			        }
			        func __safeDI_outer(safeDIOverrides: Outer.SafeDIOverrides) -> Outer {
			            _ = Outer.__safeDI_Outer_mock_AC56029D31CC0BA4.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer.__safeDI_mock(gadgetBuilder: gadgetBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetBuilder(), gadgetSendableBuilder: gadgetSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetSendableBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        let outer: Outer = __safeDI_outer(safeDIOverrides: safeDIOverrides.outer)
			        return Root(outer: outer)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceTheValueTheFunctionWasPassed_whenPublicMocksPlaceInsideFillIsBeneathCycleThatTakesCycleParameter() async throws {
		// The graph fuzzer's seed 605 inside a public mock's fill. `DefaultService` builds `T` and `C`, each of which builds
		// the other; `T`'s `reader` receives `mark`, so the function that builds `DefaultService`'s `T` takes it, while the
		// `T` that its `C` builds reads `C`'s. `T_Scope`'s level carries `mark` bound from the parameter where the function
		// takes it, and from `C`'s where it does not. `Inner` binds `mark` before `service`, so the fill reads only what
		// `Inner`'s case carries, and `Outer`'s mock fills it.
		try await expectPlaceInsideFill(
			feature: [
				"public protocol Service {}\npublic protocol Api {}",
				seamFixtureType(named: "Mark", declarations: []),
				Self.publicMockType(named: "Inner", declarations: ["@Instantiated public let mark: Mark", "@Instantiated public let service: any Service"]),
			],
			middle: [
				seamFixtureType(named: "MarkReader", declarations: ["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
				seamFixtureType(named: "T", declarations: ["@Instantiated public let reader: MarkReader", "@Instantiated public let cBuilder: Instantiator<C>", "@Instantiated public let api: any Api"]),
				seamFixtureType(named: "C", declarations: ["@Instantiated public let mark: Mark", "@Instantiated public let tBuilder: Instantiator<T>"]),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let tBuilder: Instantiator<T>", "@Instantiated public let cBuilder: Instantiator<C>"]),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [DifferentialValueProbe(
				name: "T's api at each build",
				expression: """
				{ () -> [String] in
				    let service = Root.mock().outer.inner.service as! DefaultService
				    let t = service.tBuilder.instantiate()
				    return [t.api, t.cBuilder.instantiate().tBuilder.instantiate().api, service.cBuilder.instantiate().tBuilder.instantiate().api].map { "\\($0)" }
				}()
				""",
			)],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Outer {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct inner_serviceBuilder_Values {}

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct tBuilder_Values {}

			            nonisolated public struct cBuilder_Values {
			                public let tBuilder: Instantiator<T>
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let tBuilder: (tBuilder_Values) -> SafeDIMockScope_Api.T_Scope.__safeDI_Builder<__safeDI_Built>
			                public let cBuilder: (cBuilder_Values) -> SafeDIMockScope_Api.C_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(tBuilder: @escaping (tBuilder_Values) -> SafeDIMockScope_Api.T_Scope.__safeDI_Builder<__safeDI_Built>, cBuilder: @escaping (cBuilder_Values) -> SafeDIMockScope_Api.C_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.tBuilder = tBuilder
			                    self.cBuilder = cBuilder
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(tBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) }, cBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        nonisolated public enum T_Scope {
			            nonisolated public struct cBuilder_Values {
			                public let mark: Mark?
			                public let reader: MarkReader
			            }

			            nonisolated public struct api_Values {
			                public let mark: Mark?
			                public let reader: MarkReader
			                public let cBuilder: Instantiator<C>
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let cBuilder: (cBuilder_Values) -> SafeDIMockScope_Api.C_Scope.__safeDI_Builder<__safeDI_Built>
			                public let api: (api_Values) -> __safeDI_Built

			                public init(cBuilder: @escaping (cBuilder_Values) -> SafeDIMockScope_Api.C_Scope.__safeDI_Builder<__safeDI_Built>, api: @escaping (api_Values) -> __safeDI_Built) {
			                    self.cBuilder = cBuilder
			                    self.api = api
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(cBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) }, api: { _ in __safeDI_builder() })
			                }
			            }
			        }

			        nonisolated public enum C_Scope {
			            nonisolated public struct tBuilder_Values {
			                public let mark: Mark
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let tBuilder: (tBuilder_Values) -> SafeDIMockScope_Api.T_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(tBuilder: @escaping (tBuilder_Values) -> SafeDIMockScope_Api.T_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.tBuilder = tBuilder
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(tBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Api.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Api.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(inner_serviceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            inner: Inner.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                inner: inner
			            )
			        }

			        public var inner: Inner.SafeDIOverrides { __safeDI_storage.inner }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                inner: Inner.SafeDIOverrides
			            ) {
			                self.inner = inner
			            }

			            let inner: Inner.SafeDIOverrides
			        }
			    }

			    // SafeDI counts `Api` as `public`: no module it reads declares it narrower. If `Api` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        apiBuilder: @escaping () -> any Api,
			        serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        Outer.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        apiBuilder __safeDI_apiBuilder: Outer.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        serviceBuilder __safeDI_serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        func __safeDI_serviceBuilder_(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Api.DefaultService_Scope.__safeDI_Builder<any Api>>) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
			            .init(service: { values in __safeDI_service(mark: values.mark, up: up.service(values)) })
			        }
			        func __safeDI_service(mark: Mark?, up: SafeDIMockScope_Api.DefaultService_Scope.__safeDI_Builder<any Api>) -> DefaultService {
			            let up_tBuilder = up.tBuilder(SafeDIMockScope_Api.DefaultService_Scope.tBuilder_Values())
			            let tBuilder = Instantiator<T> {
			                __safeDI_tBuilder(mark: mark, up: up_tBuilder)
			            }
			            let up_cBuilder = up.cBuilder(SafeDIMockScope_Api.DefaultService_Scope.cBuilder_Values(tBuilder: tBuilder))
			            let cBuilder = Instantiator<C> {
			                __safeDI_cBuilder(up: up_cBuilder)
			            }
			            return DefaultService(tBuilder: tBuilder, cBuilder: cBuilder)
			        }
			        func __safeDI_tBuilder(mark: Mark?, up: SafeDIMockScope_Api.T_Scope.__safeDI_Builder<any Api>) -> T {
			            let reader = MarkReader(mark: mark)
			            let up_cBuilder = up.cBuilder(SafeDIMockScope_Api.T_Scope.cBuilder_Values(mark: mark, reader: reader))
			            let cBuilder = Instantiator<C> {
			                __safeDI_cBuilder(up: up_cBuilder)
			            }
			            let api: any Api = up.api(SafeDIMockScope_Api.T_Scope.api_Values(mark: mark, reader: reader, cBuilder: cBuilder))
			            return T(reader: reader, cBuilder: cBuilder, api: api)
			        }
			        func __safeDI_cBuilder(up: SafeDIMockScope_Api.C_Scope.__safeDI_Builder<any Api>) -> C {
			            let mark = Mark()
			            let up_tBuilder = up.tBuilder(SafeDIMockScope_Api.C_Scope.tBuilder_Values(mark: mark))
			            let tBuilder = Instantiator<T> {
			                __safeDI_tBuilder(mark: mark, up: up_tBuilder)
			            }
			            return C(mark: mark, tBuilder: tBuilder)
			        }
			        func __safeDI_inner(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Api.DefaultService_Scope.__safeDI_Builder<any Api>>, safeDIOverrides: Inner.SafeDIOverrides) -> Inner {
			            _ = Inner.__safeDI_Inner_mock_42B604434A0DC066.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_(up: up), safeDIOverrides: safeDIOverrides)
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_apiBuilder.inner_serviceBuilder(SafeDIMockScope_Api.inner_serviceBuilder_Values()), safeDIOverrides: safeDIOverrides.inner)
			        return Outer(inner: inner)
			    }
			}

			extension Outer {
			    public enum __safeDI_Outer_mock_DD8199E401A94D69 {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            outer: Outer.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                outer: outer
			            )
			        }

			        var outer: Outer.SafeDIOverrides { __safeDI_storage.outer }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                outer: Outer.SafeDIOverrides
			            ) {
			                self.outer = outer
			            }

			            let outer: Outer.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_apiBuilder() -> Outer.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			            .init(inner_serviceBuilder: { _ in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder_() }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built> {
			            .init(service: { values in __safeDI_placeBuilder() })
			        }
			        func __safeDI_inner_serviceBuilder_() -> Outer.SafeDIMockScope_Api.DefaultService_Scope.__safeDI_Builder<any Api> {
			            .init(tBuilder: { _ in __safeDI_tBuilder() }, cBuilder: { values in __safeDI_cBuilder() })
			        }
			        func __safeDI_tBuilder() -> Outer.SafeDIMockScope_Api.T_Scope.__safeDI_Builder<any Api> {
			            .init(cBuilder: { values in __safeDI_cBuilder() }, api: { values in LiveApi(mark: values.mark) })
			        }
			        func __safeDI_cBuilder() -> Outer.SafeDIMockScope_Api.C_Scope.__safeDI_Builder<any Api> {
			            .init(tBuilder: { values in __safeDI_tBuilder() })
			        }
			        func __safeDI_outer(safeDIOverrides: Outer.SafeDIOverrides) -> Outer {
			            _ = Outer.__safeDI_Outer_mock_DD8199E401A94D69.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        let outer: Outer = __safeDI_outer(safeDIOverrides: safeDIOverrides.outer)
			        return Root(outer: outer)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillValueTheMockBindsAgainAboveCall_whenPublicMocksPlaceInsideFillReadsReceiveBoundAgainInAnotherForm() async throws {
		// `Outer` receives `user: User` and `b`, whose `B` receives `user: Draft`, which `Outer`'s mock binds again from
		// `user_Draft` before `B` calls `Inner`'s mock. `LiveGadget`, filling the `gadget` inside `Outer`'s fill of `Inner`'s
		// hole, reads `user: Draft`, which `B`'s level carries in the call's case, as inline hands it the value `B` received.
		// `B`'s initializer is `package`, so `App` passes `b: nil` and `Outer`'s mock builds it.
		try await expectPlaceInsideFill(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"]),
			middle: [
				seamFixtureType(named: "User", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Draft", isFinalClass: true, declarations: []),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"]),
				seamFixtureType(named: "B", declarations: ["@Received public let user: Draft", "@Instantiated public let inner: Inner"])
					.replacingOccurrences(of: "    public init(", with: "    package init("),
				Self.publicMockType(named: "Outer", declarations: ["@Received public let user: User", "@Received public let b: B"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let user: Draft"]),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [DifferentialValueProbe("Root.mock().outer.b"), DifferentialValueProbe("Root.mock().outer.b.inner.screenBuilder.instantiate(7)")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Outer {
			    nonisolated public enum SafeDIMockScope_Gadget {
			        nonisolated public struct b_Values {}

			        nonisolated public enum B_Scope {
			            nonisolated public struct inner_serviceBuilder_Values {
			                public let user: Draft
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			                public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                    self.inner_serviceBuilder = inner_serviceBuilder
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(inner_serviceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
			                }
			            }
			        }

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
			            public let b: (b_Values) -> SafeDIMockScope_Gadget.B_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(b: @escaping (b_Values) -> SafeDIMockScope_Gadget.B_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.b = b
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(b: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            user_User: (() -> User)? = nil,
			            user_Draft: (() -> Draft)? = nil,
			            b: __safeDI_Middle_B_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                user_User: user_User,
			                user_Draft: user_Draft,
			                b: b
			            )
			        }

			        public var user_User: (() -> User)? { __safeDI_storage.user_User }
			        public var user_Draft: (() -> Draft)? { __safeDI_storage.user_Draft }
			        public var b: __safeDI_Middle_B_MockConfiguration { __safeDI_storage.b }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                user_User: (() -> User)?,
			                user_Draft: (() -> Draft)?,
			                b: __safeDI_Middle_B_MockConfiguration
			            ) {
			                self.user_User = user_User
			                self.user_Draft = user_Draft
			                self.b = b
			            }

			            let user_User: (() -> User)?
			            let user_Draft: (() -> Draft)?
			            let b: __safeDI_Middle_B_MockConfiguration
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        gadgetBuilder: @escaping () -> any Gadget,
			        serviceBuilder: (() -> any Service)? = nil,
			        b: B? = nil,
			        user_Draft: Draft? = nil,
			        user_User: User? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        Outer.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), serviceBuilder: serviceBuilder, b: b, user_Draft: user_Draft, user_User: user_User, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        gadgetBuilder __safeDI_gadgetBuilder: Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>,
			        serviceBuilder __safeDI_serviceBuilder: (() -> any Service)? = nil,
			        b: B? = nil,
			        user_Draft: Draft? = nil,
			        user_User: User? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        let user_User = if let user_User { user_User } else { if let safeDIBuilder = safeDIOverrides.user_User { safeDIBuilder() } else { User() } }
			        let user_Draft = if let user_Draft { user_Draft } else { if let safeDIBuilder = safeDIOverrides.user_Draft { safeDIBuilder() } else { Draft() } }
			        func __safeDI_inner(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, safeDIOverrides: Inner.SafeDIOverrides) -> Inner {
			            _ = Inner.__safeDI_Inner_mock_3EBB13A82C3BF964.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_(up: up), safeDIOverrides: safeDIOverrides)
			        }
			        func __safeDI_serviceBuilder_(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
			            .init(screenBuilder: { values in __safeDI_screenBuilder(up: up.screenBuilder(values)) }, service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_screenBuilder(up: Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<any Service> {
			            .init(service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_service(up: SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIMockScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        func __safeDI_b(up: SafeDIMockScope_Gadget.B_Scope.__safeDI_Builder<any Gadget>, safeDIOverrides: __safeDI_Middle_B_MockConfiguration) -> B {
			            let inner: Inner = __safeDI_inner(up: up.inner_serviceBuilder(SafeDIMockScope_Gadget.B_Scope.inner_serviceBuilder_Values(user: user_Draft)), safeDIOverrides: safeDIOverrides.inner)
			            return B.__safeDI_init(user: user_Draft, inner: inner, safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        let b: B = if let b { b } else { __safeDI_b(up: __safeDI_gadgetBuilder.b(SafeDIMockScope_Gadget.b_Values()), safeDIOverrides: safeDIOverrides.b) }
			        return Outer(user: user_User, b: b)
			    }
			}

			extension Outer {
			    public enum __safeDI_Outer_mock_E5D2D7DC816652D9 {}
			}
			#endif

			#if DEBUG
			/// Configuration for how `B` is constructed within the public mock trees of module `Middle`.
			nonisolated public struct __safeDI_Middle_B_MockConfiguration {
			    public init(
			        inner: Inner.SafeDIOverrides = .init(),
			        _ safeDIBuilder: ((Draft, Inner) -> B)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            inner: inner,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var inner: Inner.SafeDIOverrides { __safeDI_storage.inner }
			    /// Overrides how `B` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Draft, Inner) -> B)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            inner: Inner.SafeDIOverrides,
			            safeDIBuilder: ((Draft, Inner) -> B)?
			        ) {
			            self.inner = inner
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let inner: Inner.SafeDIOverrides
			        let safeDIBuilder: ((Draft, Inner) -> B)?
			    }
			}

			extension B {
			    static func __safeDI_init(user: Draft, inner: Inner, safeDIBuilder: ((Draft, Inner) -> B)?) -> B {
			        if let safeDIBuilder { safeDIBuilder(user, inner) } else { B(user: user, inner: inner) }
			    }
			}
			#endif

			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            user: (() -> Draft)? = nil,
			            outer: Outer.SafeDIOverrides = .init(),
			            b: B? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                user: user,
			                outer: outer
			            )
			            self.b = b
			        }

			        var user: (() -> Draft)? { __safeDI_storage.user }
			        var outer: Outer.SafeDIOverrides { __safeDI_storage.outer }
			        let b: B?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                user: (() -> Draft)?,
			                outer: Outer.SafeDIOverrides
			            ) {
			                self.user = user
			                self.outer = outer
			            }

			            let user: (() -> Draft)?
			            let outer: Outer.SafeDIOverrides
			        }
			    }

			    static func mock(
			        gadgetBuilder: (() -> any Gadget)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let b: B? = safeDIOverrides.b
			        let user: Draft? = if let safeDIBuilder = safeDIOverrides.user { safeDIBuilder() } else { Draft() }
			        func __safeDI_gadgetBuilder() -> Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(b: { _ in __safeDI_b() })
			        }
			        func __safeDI_b() -> Outer.SafeDIMockScope_Gadget.B_Scope.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { values in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { [values_user = values.user] in __safeDI_inner_serviceBuilder_(user: values_user) }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built> {
			            .init(screenBuilder: { _ in __safeDI_screenBuilder(__safeDI_placeBuilder: __safeDI_placeBuilder) }, service: { values in __safeDI_placeBuilder() })
			        }
			        func __safeDI_screenBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(service: { values in __safeDI_placeBuilder() })
			        }
			        func __safeDI_inner_serviceBuilder_(user: Draft) -> Outer.SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(user: user) })
			        }
			        func __safeDI_outer(safeDIOverrides: Outer.SafeDIOverrides) -> Outer {
			            _ = Outer.__safeDI_Outer_mock_E5D2D7DC816652D9.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer.__safeDI_mock(gadgetBuilder: gadgetBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetBuilder(), b: b, user_Draft: user, safeDIOverrides: safeDIOverrides)
			        }
			        let outer: Outer = __safeDI_outer(safeDIOverrides: safeDIOverrides.outer)
			        return Root(outer: outer)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillReceiversOwnBinding_whenPublicMockRootNamesApartLabelThatPlaceInsideFillReads() async throws {
		// `Outer`'s `A` receives `user: User` and its `B` receives `user: Draft`, both types SafeDI can instantiate, so
		// `Outer`'s mock names both apart and its root declares neither. `B` binds `user: Draft` again before it calls
		// `Inner`'s mock, and `LiveGadget`, filling the `gadget` inside `Outer`'s fill of `Inner`'s hole, reads it from `B`'s
		// level in the call's case.
		try await expectPlaceInsideFill(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"]),
			middle: [
				seamFixtureType(named: "User", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Draft", isFinalClass: true, declarations: []),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"]),
				seamFixtureType(named: "A", declarations: ["@Received public let user: User"]),
				seamFixtureType(named: "B", declarations: ["@Received public let user: Draft", "@Instantiated public let inner: Inner"]),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let a: A", "@Received public let b: B"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let user: Draft"]),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [DifferentialValueProbe("Root.mock().outer.b"), DifferentialValueProbe("Root.mock().outer.b.inner.screenBuilder.instantiate(7)")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Outer {
			    nonisolated public enum SafeDIMockScope_Gadget {
			        nonisolated public struct b_Values {
			            public let a: A
			        }

			        nonisolated public enum B_Scope {
			            nonisolated public struct inner_serviceBuilder_Values {
			                public let user: Draft
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			                public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                    self.inner_serviceBuilder = inner_serviceBuilder
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(inner_serviceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
			                }
			            }
			        }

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
			            public let b: (b_Values) -> SafeDIMockScope_Gadget.B_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(b: @escaping (b_Values) -> SafeDIMockScope_Gadget.B_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.b = b
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(b: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            user_User: (() -> User)? = nil,
			            a: ((User) -> A)? = nil,
			            user_Draft: (() -> Draft)? = nil,
			            b: __safeDI_Middle_B_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                user_User: user_User,
			                a: a,
			                user_Draft: user_Draft,
			                b: b
			            )
			        }

			        public var user_User: (() -> User)? { __safeDI_storage.user_User }
			        public var a: ((User) -> A)? { __safeDI_storage.a }
			        public var user_Draft: (() -> Draft)? { __safeDI_storage.user_Draft }
			        public var b: __safeDI_Middle_B_MockConfiguration { __safeDI_storage.b }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                user_User: (() -> User)?,
			                a: ((User) -> A)?,
			                user_Draft: (() -> Draft)?,
			                b: __safeDI_Middle_B_MockConfiguration
			            ) {
			                self.user_User = user_User
			                self.a = a
			                self.user_Draft = user_Draft
			                self.b = b
			            }

			            let user_User: (() -> User)?
			            let a: ((User) -> A)?
			            let user_Draft: (() -> Draft)?
			            let b: __safeDI_Middle_B_MockConfiguration
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        gadgetBuilder: @escaping () -> any Gadget,
			        serviceBuilder: (() -> any Service)? = nil,
			        b: B? = nil,
			        user_Draft: Draft? = nil,
			        user_User: User? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        Outer.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), serviceBuilder: serviceBuilder, b: b, user_Draft: user_Draft, user_User: user_User, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        gadgetBuilder __safeDI_gadgetBuilder: Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>,
			        serviceBuilder __safeDI_serviceBuilder: (() -> any Service)? = nil,
			        b: B? = nil,
			        user_Draft: Draft? = nil,
			        user_User: User? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        let user_User = if let user_User { user_User } else { if let safeDIBuilder = safeDIOverrides.user_User { safeDIBuilder() } else { User() } }
			        let a = if let safeDIBuilder = safeDIOverrides.a { safeDIBuilder(user_User) } else { A(user: user_User) }
			        let user_Draft = if let user_Draft { user_Draft } else { if let safeDIBuilder = safeDIOverrides.user_Draft { safeDIBuilder() } else { Draft() } }
			        func __safeDI_inner(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, safeDIOverrides: Inner.SafeDIOverrides) -> Inner {
			            _ = Inner.__safeDI_Inner_mock_3EBB13A82C3BF964.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_(up: up), safeDIOverrides: safeDIOverrides)
			        }
			        func __safeDI_serviceBuilder_(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
			            .init(screenBuilder: { values in __safeDI_screenBuilder(up: up.screenBuilder(values)) }, service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_screenBuilder(up: Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<any Service> {
			            .init(service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_service(up: SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIMockScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        func __safeDI_b(up: SafeDIMockScope_Gadget.B_Scope.__safeDI_Builder<any Gadget>, safeDIOverrides: __safeDI_Middle_B_MockConfiguration) -> B {
			            let inner: Inner = __safeDI_inner(up: up.inner_serviceBuilder(SafeDIMockScope_Gadget.B_Scope.inner_serviceBuilder_Values(user: user_Draft)), safeDIOverrides: safeDIOverrides.inner)
			            return B.__safeDI_init(user: user_Draft, inner: inner, safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        let b: B = if let b { b } else { __safeDI_b(up: __safeDI_gadgetBuilder.b(SafeDIMockScope_Gadget.b_Values(a: a)), safeDIOverrides: safeDIOverrides.b) }
			        return Outer(a: a, b: b)
			    }
			}

			extension Outer {
			    public enum __safeDI_Outer_mock_30B6E56F2CF46DA0 {}
			}
			#endif

			#if DEBUG
			/// Configuration for how `B` is constructed within the public mock trees of module `Middle`.
			nonisolated public struct __safeDI_Middle_B_MockConfiguration {
			    public init(
			        inner: Inner.SafeDIOverrides = .init(),
			        _ safeDIBuilder: ((Draft, Inner) -> B)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            inner: inner,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var inner: Inner.SafeDIOverrides { __safeDI_storage.inner }
			    /// Overrides how `B` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Draft, Inner) -> B)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            inner: Inner.SafeDIOverrides,
			            safeDIBuilder: ((Draft, Inner) -> B)?
			        ) {
			            self.inner = inner
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let inner: Inner.SafeDIOverrides
			        let safeDIBuilder: ((Draft, Inner) -> B)?
			    }
			}

			extension B {
			    static func __safeDI_init(user: Draft, inner: Inner, safeDIBuilder: ((Draft, Inner) -> B)?) -> B {
			        if let safeDIBuilder { safeDIBuilder(user, inner) } else { B(user: user, inner: inner) }
			    }
			}
			#endif

			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            user: (() -> Draft)? = nil,
			            b: B.SafeDIMockConfiguration = .init(),
			            outer: Outer.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                user: user,
			                b: b,
			                outer: outer
			            )
			        }

			        var user: (() -> Draft)? { __safeDI_storage.user }
			        var b: B.SafeDIMockConfiguration { __safeDI_storage.b }
			        var outer: Outer.SafeDIOverrides { __safeDI_storage.outer }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                user: (() -> Draft)?,
			                b: B.SafeDIMockConfiguration,
			                outer: Outer.SafeDIOverrides
			            ) {
			                self.user = user
			                self.b = b
			                self.outer = outer
			            }

			            let user: (() -> Draft)?
			            let b: B.SafeDIMockConfiguration
			            let outer: Outer.SafeDIOverrides
			        }
			    }

			    static func mock(
			        gadgetBuilder: (() -> any Gadget)? = nil,
			        serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let user = if let safeDIBuilder = safeDIOverrides.user { safeDIBuilder() } else { Draft() }
			        func __safeDI_inner(safeDIOverrides: Inner.SafeDIOverrides) -> Inner {
			            _ = Inner.__safeDI_Inner_mock_3EBB13A82C3BF964.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        func __safeDI_serviceBuilder() -> Inner.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
			            .init(screenBuilder: { _ in __safeDI_screenBuilder() }, service: { values in __safeDI_service() })
			        }
			        func __safeDI_screenBuilder() -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<any Service> {
			            .init(service: { values in __safeDI_service() })
			        }
			        func __safeDI_service() -> DefaultService {
			            let gadget: any Gadget = LiveGadget(user: user)
			            return DefaultService(gadget: gadget)
			        }
			        func __safeDI_b(safeDIOverrides: B.SafeDIMockConfiguration) -> B {
			            let inner: Inner = __safeDI_inner(safeDIOverrides: safeDIOverrides.inner)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(user, inner) } else { B(user: user, inner: inner) }
			        }
			        let b: B? = __safeDI_b(safeDIOverrides: safeDIOverrides.b)
			        func __safeDI_gadgetBuilder() -> Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(b: { values in __safeDI_b_() })
			        }
			        func __safeDI_b_() -> Outer.SafeDIMockScope_Gadget.B_Scope.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { values in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { [values_user = values.user] in __safeDI_inner_serviceBuilder_(user: values_user) }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built> {
			            .init(screenBuilder: { _ in __safeDI_screenBuilder_(__safeDI_placeBuilder: __safeDI_placeBuilder) }, service: { values in __safeDI_placeBuilder() })
			        }
			        func __safeDI_screenBuilder_<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.Screen_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(service: { values in __safeDI_placeBuilder() })
			        }
			        func __safeDI_inner_serviceBuilder_(user: Draft) -> Outer.SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(user: user) })
			        }
			        func __safeDI_outer(safeDIOverrides: Outer.SafeDIOverrides) -> Outer {
			            _ = Outer.__safeDI_Outer_mock_30B6E56F2CF46DA0.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer.__safeDI_mock(gadgetBuilder: gadgetBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetBuilder(), b: b, user_Draft: user, safeDIOverrides: safeDIOverrides)
			        }
			        let outer: Outer = __safeDI_outer(safeDIOverrides: safeDIOverrides.outer)
			        return Root(outer: outer)
			    }
			}
			#endif

			#if DEBUG
			extension B {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            inner: Inner.SafeDIOverrides = .init(),
			            _ safeDIBuilder: ((Draft, Inner) -> B)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                inner: inner,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var inner: Inner.SafeDIOverrides { __safeDI_storage.inner }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Draft, Inner) -> B)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                inner: Inner.SafeDIOverrides,
			                safeDIBuilder: ((Draft, Inner) -> B)?
			            ) {
			                self.inner = inner
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let inner: Inner.SafeDIOverrides
			            let safeDIBuilder: ((Draft, Inner) -> B)?
			        }
			    }
			}
			#endif

			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsTheRootEnumInTheCallsCaseForTheBuilderItFills_whenPublicMockFillsCalledMocksHoleWithTheMockedType() async throws {
		// `Outer` fulfills `Service`, so its mock fills `Inner`'s `service` with `Outer` itself, built again inside the fill
		// through `innerBuilder`, and the `gadget` of that `Outer` is a place only `App` can build.
		try await expectPlaceInsideFill(
			feature: [
				"public protocol Service {}\npublic protocol Gadget {}",
				Self.publicMockType(named: "Inner", declarations: ["@Instantiated public let service: any Service"]),
			],
			middle: [
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let gadget: any Gadget", "@Instantiated public let innerBuilder: Instantiator<Inner>"], conformances: ", Service")
					.replacingOccurrences(of: "@Instantiable(generateMock: .public)\n", with: "@Instantiable(fulfillingAdditionalTypes: [Service.self], generateMock: .public)\n"),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: []),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [Self.probe(".outer.innerBuilder.instantiate().service")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Outer {
			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    nonisolated public enum SafeDIMockScope_Gadget {
			        nonisolated public struct gadget_Values {}

			        nonisolated public struct innerBuilder_serviceBuilder_Values {
			            public let gadget: any Gadget
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let gadget: (gadget_Values) -> __safeDI_Built
			            public let innerBuilder_serviceBuilder: (innerBuilder_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.__safeDI_Builder<__safeDI_Built>>

			            public init(gadget: @escaping (gadget_Values) -> __safeDI_Built, innerBuilder_serviceBuilder: @escaping (innerBuilder_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.__safeDI_Builder<__safeDI_Built>>) {
			                self.gadget = gadget
			                self.innerBuilder_serviceBuilder = innerBuilder_serviceBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(gadget: { _ in __safeDI_builder() }, innerBuilder_serviceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init() {}
			    }

			    public static func mock(
			        gadgetBuilder: @escaping () -> any Gadget,
			        serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        Outer.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        gadgetBuilder __safeDI_gadgetBuilder: Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>,
			        serviceBuilder __safeDI_serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        let gadget: any Gadget = __safeDI_gadgetBuilder.gadget(SafeDIMockScope_Gadget.gadget_Values())
			        func __safeDI_serviceBuilder_(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
			            .init(service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_service(up: SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>) -> Outer {
			            let gadget: any Gadget = up.gadget(SafeDIMockScope_Gadget.gadget_Values())
			            let up_innerBuilder_serviceBuilder = up.innerBuilder_serviceBuilder(SafeDIMockScope_Gadget.innerBuilder_serviceBuilder_Values(gadget: gadget))
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder_(up: up_innerBuilder_serviceBuilder)
			            }
			            return Outer(gadget: gadget, innerBuilder: innerBuilder)
			        }
			        func __safeDI_innerBuilder_(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_mock_E789692848368FB8.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_(up: up))
			        }
			        func __safeDI_innerBuilder(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_mock_E789692848368FB8.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_(up: up))
			        }
			        let __safeDI_gadgetBuilder_innerBuilder_serviceBuilder = __safeDI_gadgetBuilder.innerBuilder_serviceBuilder(SafeDIMockScope_Gadget.innerBuilder_serviceBuilder_Values(gadget: gadget))
			        let innerBuilder = Instantiator<Inner> {
			            __safeDI_innerBuilder(up: __safeDI_gadgetBuilder_innerBuilder_serviceBuilder)
			        }
			        return Outer(gadget: gadget, innerBuilder: innerBuilder)
			    }
			}

			extension Outer {
			    public enum __safeDI_Outer_mock_4A20581637A1935B {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            outer: Outer.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                outer: outer
			            )
			        }

			        var outer: Outer.SafeDIOverrides { __safeDI_storage.outer }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                outer: Outer.SafeDIOverrides
			            ) {
			                self.outer = outer
			            }

			            let outer: Outer.SafeDIOverrides
			        }
			    }

			    static func mock(
			        gadgetBuilder: (() -> any Gadget)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_gadgetBuilder() -> Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget() }, innerBuilder_serviceBuilder: { values in __safeDI_innerBuilder_serviceBuilder(__safeDI_placeBuilder: { __safeDI_gadgetBuilder() }) })
			        }
			        func __safeDI_innerBuilder_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built> {
			            .init(service: { _ in __safeDI_placeBuilder() })
			        }
			        func __safeDI_outer(safeDIOverrides: Outer.SafeDIOverrides) -> Outer {
			            _ = Outer.__safeDI_Outer_mock_4A20581637A1935B.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer.__safeDI_mock(gadgetBuilder: gadgetBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        let outer: Outer = __safeDI_outer(safeDIOverrides: safeDIOverrides.outer)
			        return Root(outer: outer)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsEachLoopMembersPayloadInALetOfItsOwn_whenPublicMocksFillHoldsLoopOfBuildersAroundPlaces() async throws {
		// `Outer`'s mock fills `Inner`'s `service` with `DefaultService`, which instantiates the builders of `LoopA` and
		// `LoopB`, each of which receives the other's and holds `gadget`, a place only `App` can build: a loop of builders
		// inside a public mock's fill, whose members' payloads the mock binds in a `let` each, as every public mock's loop does
		// (`SafeDIToolSeamLoopLevelsTests` holds a seam's in one box).
		try await expectPlaceInsideFill(
			feature: [
				"public protocol Service {}\npublic protocol Gadget {}",
				Self.publicMockType(named: "Inner", declarations: ["@Instantiated public let service: any Service"]),
			],
			middle: [
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: []),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let aBuilder: Instantiator<LoopA>", "@Instantiated public let bBuilder: Instantiator<LoopB>"]),
				seamFixtureType(named: "LoopA", declarations: ["@Instantiated public let gadget: any Gadget", "@Received public let bBuilder: Instantiator<LoopB>"]),
				seamFixtureType(named: "LoopB", declarations: ["@Instantiated public let gadget: any Gadget", "@Received public let aBuilder: Instantiator<LoopA>"]),
				Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: []),
				Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [Self.probe(".outer.inner.service")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Outer {
			    nonisolated public enum SafeDIMockScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {
			            public let tag: Tag
			        }

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct aBuilder_Values {}

			            nonisolated public struct bBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let aBuilder: (aBuilder_Values) -> SafeDIMockScope_Gadget.LoopA_Scope.__safeDI_Builder<__safeDI_Built>
			                public let bBuilder: (bBuilder_Values) -> SafeDIMockScope_Gadget.LoopB_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(aBuilder: @escaping (aBuilder_Values) -> SafeDIMockScope_Gadget.LoopA_Scope.__safeDI_Builder<__safeDI_Built>, bBuilder: @escaping (bBuilder_Values) -> SafeDIMockScope_Gadget.LoopB_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.aBuilder = aBuilder
			                    self.bBuilder = bBuilder
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(aBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) }, bBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        nonisolated public enum LoopA_Scope {
			            nonisolated public struct gadget_Values {
			                public let bBuilder: Instantiator<LoopB>
			            }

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

			        nonisolated public enum LoopB_Scope {
			            nonisolated public struct gadget_Values {
			                public let aBuilder: Instantiator<LoopA>
			            }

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
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(inner_serviceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            tag: (() -> Tag)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                tag: tag
			            )
			        }

			        public var tag: (() -> Tag)? { __safeDI_storage.tag }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                tag: (() -> Tag)?
			            ) {
			                self.tag = tag
			            }

			            let tag: (() -> Tag)?
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        gadgetBuilder: @escaping () -> any Gadget,
			        serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        Outer.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        gadgetBuilder __safeDI_gadgetBuilder: Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>,
			        serviceBuilder __safeDI_serviceBuilder: (() -> any Service)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        let tag = if let safeDIBuilder = safeDIOverrides.tag { safeDIBuilder() } else { Tag() }
			        func __safeDI_serviceBuilder_(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
			            .init(service: { values in __safeDI_service(up: up.service(values)) })
			        }
			        func __safeDI_service(up: SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let up_aBuilder = up.aBuilder(SafeDIMockScope_Gadget.DefaultService_Scope.aBuilder_Values())
			            let up_bBuilder = up.bBuilder(SafeDIMockScope_Gadget.DefaultService_Scope.bBuilder_Values())
			            func __safeDI_make_aBuilder() -> Instantiator<LoopA> {
			                Instantiator<LoopA> {
			                    __safeDI_aBuilder(bBuilder: __safeDI_make_bBuilder(), up: up_aBuilder)
			                }
			            }
			            func __safeDI_make_bBuilder() -> Instantiator<LoopB> {
			                Instantiator<LoopB> {
			                    __safeDI_bBuilder(aBuilder: __safeDI_make_aBuilder(), up: up_bBuilder)
			                }
			            }
			            let aBuilder = __safeDI_make_aBuilder()
			            let bBuilder = __safeDI_make_bBuilder()
			            return DefaultService(aBuilder: aBuilder, bBuilder: bBuilder)
			        }
			        func __safeDI_aBuilder(bBuilder: Instantiator<LoopB>, up: SafeDIMockScope_Gadget.LoopA_Scope.__safeDI_Builder<any Gadget>) -> LoopA {
			            let gadget: any Gadget = up.gadget(SafeDIMockScope_Gadget.LoopA_Scope.gadget_Values(bBuilder: bBuilder))
			            return LoopA(gadget: gadget, bBuilder: bBuilder)
			        }
			        func __safeDI_bBuilder(aBuilder: Instantiator<LoopA>, up: SafeDIMockScope_Gadget.LoopB_Scope.__safeDI_Builder<any Gadget>) -> LoopB {
			            let gadget: any Gadget = up.gadget(SafeDIMockScope_Gadget.LoopB_Scope.gadget_Values(aBuilder: aBuilder))
			            return LoopB(gadget: gadget, aBuilder: aBuilder)
			        }
			        func __safeDI_inner(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_mock_E789692848368FB8.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_(up: up))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIMockScope_Gadget.inner_serviceBuilder_Values(tag: tag)))
			        return Outer(tag: tag, inner: inner)
			    }
			}

			extension Outer {
			    public enum __safeDI_Outer_mock_587D6E6C48329083 {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            outer: Outer.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                outer: outer
			            )
			        }

			        var outer: Outer.SafeDIOverrides { __safeDI_storage.outer }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                outer: Outer.SafeDIOverrides
			            ) {
			                self.outer = outer
			            }

			            let outer: Outer.SafeDIOverrides
			        }
			    }

			    static func mock(
			        gadgetBuilder: (() -> any Gadget)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_gadgetBuilder() -> Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { values in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder_() }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built> {
			            .init(service: { _ in __safeDI_placeBuilder() })
			        }
			        func __safeDI_inner_serviceBuilder_() -> Outer.SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(aBuilder: { _ in __safeDI_aBuilder() }, bBuilder: { _ in __safeDI_bBuilder() })
			        }
			        func __safeDI_aBuilder() -> Outer.SafeDIMockScope_Gadget.LoopA_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { values in LiveGadget() })
			        }
			        func __safeDI_bBuilder() -> Outer.SafeDIMockScope_Gadget.LoopB_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { values in LiveGadget() })
			        }
			        func __safeDI_outer(safeDIOverrides: Outer.SafeDIOverrides) -> Outer {
			            _ = Outer.__safeDI_Outer_mock_587D6E6C48329083.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer.__safeDI_mock(gadgetBuilder: gadgetBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        let outer: Outer = __safeDI_outer(safeDIOverrides: safeDIOverrides.outer)
			        return Root(outer: outer)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesPlainBuilder_whenPublicMocksFillBuildsPlacesTypeAgainInsideSendableFunction() async throws {
		// `Harbor` builds `Reader`, whose builders lead through the library `Loader` to `Queue`'s public mock, and `Harbor`
		// fills `Queue`'s place: the loop runs through the fill, inside the `@Sendable` function that builds `Queue`. The
		// library builds `Editor` under two names, one of which `Editor` receives, so its loop closes in two ways. The
		// fill builds a `Harbor` and a `Reader` of its own, so `Reader`'s function around it stays plain, and so does the
		// builder of the place in it. `Pebble` is internal, so `App` calls `Queue`'s mock rather than building it.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Drawing", packageName: "Shop", swiftFileContent: ["""
				import SafeDI

				public protocol Beacon {}
				public protocol Detecting: Sendable {}

				@Instantiable(generateDependencyTree: true)
				public final class Loader: Instantiable, Sendable {
				    public init(firstBuilder: SendableInstantiator<Editor>, secondBuilder: SendableInstantiator<Editor>, queueBuilder: SendableInstantiator<Queue>) { self.firstBuilder = firstBuilder; self.secondBuilder = secondBuilder; self.queueBuilder = queueBuilder }
				    @Instantiated let firstBuilder: SendableInstantiator<Editor>
				    @Instantiated let secondBuilder: SendableInstantiator<Editor>
				    @Instantiated let queueBuilder: SendableInstantiator<Queue>
				}

				@Instantiable
				public final class Editor: Instantiable {
				    public init(firstBuilder: SendableInstantiator<Editor>, queueBuilder: SendableInstantiator<Queue>, againBuilder: SendableInstantiator<Loader>) { self.firstBuilder = firstBuilder; self.queueBuilder = queueBuilder; self.againBuilder = againBuilder }
				    @Received let firstBuilder: SendableInstantiator<Editor>
				    @Received let queueBuilder: SendableInstantiator<Queue>
				    @Instantiated let againBuilder: SendableInstantiator<Loader>
				}

				@Instantiable(generateMock: .public)
				public final class Queue: Instantiable {
				    init(harbor: any Beacon) { self.harbor = harbor }
				    @Instantiated let harbor: any Beacon
				}
				"""]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: ["""
				import Drawing
				import SafeDI

				@Instantiable
				public final class Reader: Instantiable {
				    public init(loaderBuilder: SendableInstantiator<Loader>, detecting: (any Detecting)?) { self.loaderBuilder = loaderBuilder; self.detecting = detecting }
				    @Instantiated let loaderBuilder: SendableInstantiator<Loader>
				    @Instantiated(onlyIfAvailable: true) let detecting: (any Detecting)?
				}

				@Instantiable(fulfillingAdditionalTypes: [Beacon.self], generateMock: .public)
				public final class Harbor: Beacon, Instantiable {
				    public init(readerBuilder: Instantiator<Reader>) { self.readerBuilder = readerBuilder }
				    @Instantiated let readerBuilder: Instantiator<Reader>
				}

				@Instantiable
				final class Pebble: Instantiable {
				    init() {}
				}
				"""], dependencies: ["Drawing"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Drawing)
		import Drawing
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Harbor {
		    nonisolated public enum SafeDIMockScope_DetectingOptional {
		        nonisolated public struct readerBuilder_Values {}

		        nonisolated public enum Reader_Scope {
		            nonisolated public struct detecting_Values {
		                public let loaderBuilder: SendableInstantiator<Loader>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let detecting: (detecting_Values) -> __safeDI_Built

		                public init(detecting: @escaping (detecting_Values) -> __safeDI_Built) {
		                    self.detecting = detecting
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(detecting: { _ in __safeDI_builder() })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let readerBuilder: (readerBuilder_Values) -> SafeDIMockScope_DetectingOptional.Reader_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(readerBuilder: @escaping (readerBuilder_Values) -> SafeDIMockScope_DetectingOptional.Reader_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.readerBuilder = readerBuilder
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                self.init(readerBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            readerBuilder: __safeDI_App_Reader_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                readerBuilder: readerBuilder
		            )
		        }

		        public var readerBuilder: __safeDI_App_Reader_MockConfiguration { __safeDI_storage.readerBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                readerBuilder: __safeDI_App_Reader_MockConfiguration
		            ) {
		                self.readerBuilder = readerBuilder
		            }

		            let readerBuilder: __safeDI_App_Reader_MockConfiguration
		        }
		    }

		    // SafeDI counts `Detecting` as `public`: no module it reads declares it narrower. If `Detecting` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    public static func mock(
		        detectingOptionalBuilder: @escaping () -> (any Detecting)? = { nil },
		        beaconSendableBuilder: (@Sendable () -> any Beacon)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Harbor {
		        Harbor.__safeDI_mock(detectingOptionalBuilder: .init(__safeDI_noScope: detectingOptionalBuilder), beaconSendableBuilder: beaconSendableBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        detectingOptionalBuilder __safeDI_detectingOptionalBuilder: Harbor.SafeDIMockScope_DetectingOptional.__safeDI_Builder<(any Detecting)?> = .init(__safeDI_noScope: { nil }),
		        beaconSendableBuilder __safeDI_beaconSendableBuilder: (@Sendable () -> any Beacon)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Harbor {
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        @Sendable nonisolated func __safeDI_loaderBuilder(__safeDI_entered: __safeDI_SendableEntered<__safeDI_App_Loader_MockConfiguration>) -> Loader {
		            let __safeDI_queueBuilder__overrides = __safeDI_entered.configuration.queueBuilder
		            let queueBuilder = SendableInstantiator<Queue> {
		                __safeDI_queueBuilder(safeDIBuilder: __safeDI_queueBuilder__overrides)
		            }
		            @Sendable nonisolated func __safeDI_make_firstBuilder() -> SendableInstantiator<Editor> {
		                SendableInstantiator<Editor> {
		                    __safeDI_firstBuilder_(firstBuilder: __safeDI_make_firstBuilder(), queueBuilder: queueBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_Editor_MockConfiguration(), nearestOfType: true))
		                }
		            }
		            let firstBuilder = __safeDI_make_firstBuilder()
		            let secondBuilder = SendableInstantiator<Editor> {
		                __safeDI_firstBuilder_(firstBuilder: firstBuilder, queueBuilder: queueBuilder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_App_Editor_MockConfiguration(), nearestOfType: true))
		            }
		            return Loader.__safeDI_init(firstBuilder: firstBuilder, secondBuilder: secondBuilder, queueBuilder: queueBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_firstBuilder_(firstBuilder: SendableInstantiator<Editor>, queueBuilder: SendableInstantiator<Queue>, __safeDI_entered: __safeDI_SendableEntered<__safeDI_App_Editor_MockConfiguration>) -> Editor {
		            let __safeDI_againBuilder__overrides = __safeDI_entered.configuration.againBuilder
		            let againBuilder = SendableInstantiator<Loader> {
		                __safeDI_loaderBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_againBuilder__overrides, nearestOfType: true))
		            }
		            return Editor.__safeDI_init(firstBuilder: firstBuilder, queueBuilder: queueBuilder, againBuilder: againBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_queueBuilder(safeDIBuilder: ((@escaping () -> any Beacon) -> Queue)?) -> Queue {
		            _ = Queue.__safeDI_Queue_mock_6077DDC0DA29785F.self // If this line does not compile, compile the code SafeDI generates for module Drawing into Drawing: under Bazel, add Drawing’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder({ if let __safeDI_beaconSendableBuilder { __safeDI_beaconSendableBuilder() } else { __safeDI_harbor() } }) } else { Queue.__safeDI_mock(beaconBuilder: __safeDI_beaconSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_beaconBuilder()) }
		        }
		        @Sendable nonisolated func __safeDI_beaconBuilder() -> Queue.SafeDIMockScope_Beacon.__safeDI_Builder<any Beacon> {
		            .init(harbor: { _ in __safeDI_harbor() })
		        }
		        @Sendable nonisolated func __safeDI_harbor() -> Harbor {
		            let readerBuilder = Instantiator<Reader>(__safeDI_readerBuilder_)
		            return Harbor(readerBuilder: readerBuilder)
		        }
		        @Sendable nonisolated func __safeDI_readerBuilder_() -> Reader {
		            let loaderBuilder = SendableInstantiator<Loader>(__safeDI_loaderBuilder_)
		            let detecting: (any Detecting)? = nil
		            return Reader(loaderBuilder: loaderBuilder, detecting: detecting)
		        }
		        @Sendable nonisolated func __safeDI_loaderBuilder_() -> Loader {
		            let queueBuilder = SendableInstantiator<Queue>(__safeDI_queueBuilder_)
		            @Sendable nonisolated func __safeDI_make_firstBuilder_() -> SendableInstantiator<Editor> {
		                SendableInstantiator<Editor> {
		                    __safeDI_firstBuilder(firstBuilder: __safeDI_make_firstBuilder_(), queueBuilder: queueBuilder)
		                }
		            }
		            let firstBuilder = __safeDI_make_firstBuilder_()
		            let secondBuilder = SendableInstantiator<Editor> {
		                __safeDI_firstBuilder(firstBuilder: firstBuilder, queueBuilder: queueBuilder)
		            }
		            return Loader(firstBuilder: firstBuilder, secondBuilder: secondBuilder, queueBuilder: queueBuilder)
		        }
		        @Sendable nonisolated func __safeDI_queueBuilder_() -> Queue {
		            _ = Queue.__safeDI_Queue_mock_6077DDC0DA29785F.self // If this line does not compile, compile the code SafeDI generates for module Drawing into Drawing: under Bazel, add Drawing’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Queue.__safeDI_mock(beaconBuilder: __safeDI_beaconSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_beaconBuilder())
		        }
		        @Sendable nonisolated func __safeDI_firstBuilder(firstBuilder: SendableInstantiator<Editor>, queueBuilder: SendableInstantiator<Queue>) -> Editor {
		            let againBuilder = SendableInstantiator<Loader>(__safeDI_loaderBuilder_)
		            return Editor(firstBuilder: firstBuilder, queueBuilder: queueBuilder, againBuilder: againBuilder)
		        }
		        func __safeDI_readerBuilder(up: SafeDIMockScope_DetectingOptional.Reader_Scope.__safeDI_Builder<(any Detecting)?>, safeDIOverrides: __safeDI_App_Reader_MockConfiguration) -> Reader {
		            let __safeDI_loaderBuilder__overrides = safeDIOverrides.loaderBuilder
		            let loaderBuilder = SendableInstantiator<Loader> {
		                __safeDI_loaderBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(__safeDI_loaderBuilder__overrides))
		            }
		            let detecting: (any Detecting)? = up.detecting(SafeDIMockScope_DetectingOptional.Reader_Scope.detecting_Values(loaderBuilder: loaderBuilder))
		            return Reader.__safeDI_init(loaderBuilder: loaderBuilder, detecting: detecting, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let readerBuilder = Instantiator<Reader> {
		            __safeDI_readerBuilder(up: __safeDI_detectingOptionalBuilder.readerBuilder(SafeDIMockScope_DetectingOptional.readerBuilder_Values()), safeDIOverrides: safeDIOverrides.readerBuilder)
		        }
		        return Harbor(readerBuilder: readerBuilder)
		    }
		}

		extension Harbor {
		    public enum __safeDI_Harbor_mock_4EC0CE0B4977C462 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Loader` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Loader_MockConfiguration: Sendable {
		    public init(
		        queueBuilder: (@Sendable (@escaping () -> any Beacon) -> Queue)? = nil,
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Editor>, SendableInstantiator<Editor>, SendableInstantiator<Queue>) -> Loader)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            queueBuilder: queueBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var queueBuilder: (@Sendable (@escaping () -> any Beacon) -> Queue)? { __safeDI_storage.queueBuilder }
		    /// Overrides how `Loader` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Editor>, SendableInstantiator<Editor>, SendableInstantiator<Queue>) -> Loader)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            queueBuilder: (@Sendable (@escaping () -> any Beacon) -> Queue)?,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Editor>, SendableInstantiator<Editor>, SendableInstantiator<Queue>) -> Loader)?
		        ) {
		            self.queueBuilder = queueBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let queueBuilder: (@Sendable (@escaping () -> any Beacon) -> Queue)?
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Editor>, SendableInstantiator<Editor>, SendableInstantiator<Queue>) -> Loader)?
		    }
		}

		extension Loader {
		    static func __safeDI_init(firstBuilder: SendableInstantiator<Editor>, secondBuilder: SendableInstantiator<Editor>, queueBuilder: SendableInstantiator<Queue>, safeDIBuilder: (@Sendable (SendableInstantiator<Editor>, SendableInstantiator<Editor>, SendableInstantiator<Queue>) -> Loader)?) -> Loader {
		        if let safeDIBuilder { safeDIBuilder(firstBuilder, secondBuilder, queueBuilder) } else { Loader(firstBuilder: firstBuilder, secondBuilder: secondBuilder, queueBuilder: queueBuilder) }
		    }
		}

		/// Configuration for how `Reader` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Reader_MockConfiguration {
		    public init(
		        loaderBuilder: __safeDI_App_Loader_MockConfiguration = .init(),
		        _ safeDIBuilder: ((SendableInstantiator<Loader>, (any Detecting)?) -> Reader)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            loaderBuilder: loaderBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var loaderBuilder: __safeDI_App_Loader_MockConfiguration { __safeDI_storage.loaderBuilder }
		    /// Overrides how `Reader` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((SendableInstantiator<Loader>, (any Detecting)?) -> Reader)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            loaderBuilder: __safeDI_App_Loader_MockConfiguration,
		            safeDIBuilder: ((SendableInstantiator<Loader>, (any Detecting)?) -> Reader)?
		        ) {
		            self.loaderBuilder = loaderBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let loaderBuilder: __safeDI_App_Loader_MockConfiguration
		        let safeDIBuilder: ((SendableInstantiator<Loader>, (any Detecting)?) -> Reader)?
		    }
		}

		extension Reader {
		    static func __safeDI_init(loaderBuilder: SendableInstantiator<Loader>, detecting: (any Detecting)?, safeDIBuilder: ((SendableInstantiator<Loader>, (any Detecting)?) -> Reader)?) -> Reader {
		        if let safeDIBuilder { safeDIBuilder(loaderBuilder, detecting) } else { Reader(loaderBuilder: loaderBuilder, detecting: detecting) }
		    }
		}

		/// Configuration for how `Editor` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Editor_MockConfiguration: Sendable {
		    public init(
		        againBuilder: __safeDI_App_Loader_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Editor>, SendableInstantiator<Queue>, SendableInstantiator<Loader>) -> Editor)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            againBuilder: againBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var againBuilder: __safeDI_App_Loader_MockConfiguration { __safeDI_storage.againBuilder }
		    /// Overrides how `Editor` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Editor>, SendableInstantiator<Queue>, SendableInstantiator<Loader>) -> Editor)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            againBuilder: __safeDI_App_Loader_MockConfiguration,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Editor>, SendableInstantiator<Queue>, SendableInstantiator<Loader>) -> Editor)?
		        ) {
		            self.againBuilder = againBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let againBuilder: __safeDI_App_Loader_MockConfiguration
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Editor>, SendableInstantiator<Queue>, SendableInstantiator<Loader>) -> Editor)?
		    }
		}

		extension Editor {
		    static func __safeDI_init(firstBuilder: SendableInstantiator<Editor>, queueBuilder: SendableInstantiator<Queue>, againBuilder: SendableInstantiator<Loader>, safeDIBuilder: (@Sendable (SendableInstantiator<Editor>, SendableInstantiator<Queue>, SendableInstantiator<Loader>) -> Editor)?) -> Editor {
		        if let safeDIBuilder { safeDIBuilder(firstBuilder, queueBuilder, againBuilder) } else { Editor(firstBuilder: firstBuilder, queueBuilder: queueBuilder, againBuilder: againBuilder) }
		    }
		}

		nonisolated struct __safeDI_SendableConfigured<Configuration: Sendable>: Sendable {
		    let configuration: Configuration
		}
		nonisolated final class __safeDI_SendablePlace: Sendable {
		    let slot: Int
		    let isNearestOfType: Bool
		    let configured: any Sendable
		    let above: __safeDI_SendablePlace?
		    init(slot: Int, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_SendablePlace?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		    }
		}
		nonisolated struct __safeDI_SendableEntered<Configuration: Sendable>: Sendable {
		    let configuration: Configuration
		    var top: __safeDI_SendablePlace?
		    func place(of slot: Int) -> __safeDI_SendablePlace? {
		        var next = top
		        while let place = next, place.slot != slot {
		            next = place.above
		        }
		        return next
		    }
		    func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		        var next = top
		        while let place = next {
		            if place.isNearestOfType, let found = place.configured as? __safeDI_SendableConfigured<Handed> {
		                return found.configuration
		            }
		            next = place.above
		        }
		        return nil
		    }
		    func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_SendableEntered<Handed> {
		        if let place = place(of: slot), let found = place.configured as? __safeDI_SendableConfigured<Handed> {
		            return __safeDI_SendableEntered<Handed>(configuration: found.configuration, top: place)
		        }
		        if nearestOfType, let configuration = nearest(Handed.self) {
		            return __safeDI_SendableEntered<Handed>(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: configuration), above: top))
		        }
		        let configuration = handed()
		        return __safeDI_SendableEntered<Handed>(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_SendableConfigured(configuration: configuration), above: top))
		    }
		    func enteringNearest<Handed: Sendable>(_ handed: @autoclosure () -> Handed) -> __safeDI_SendableEntered<Handed> {
		        let configuration = handed()
		        return __safeDI_SendableEntered<Handed>(configuration: configuration, top: __safeDI_SendablePlace(slot: -1, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: configuration), above: top))
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenFillOfPlaceInCalledMockCallsAnotherPublicMockWithThatFill() async throws {
		// `Outer` and `Inner` are of one module, and only their public mocks can build them elsewhere. `Outer`'s passes up the
		// place `Inner` leaves open. `App` fills it with a type beneath which `Inner` is built again, so that call takes the
		// fill it stands in: each function it names has to be declared where the call can read it.
		let feature = [
			"public protocol Service {}",
			Self.publicMockType(named: "Inner", declarations: ["@Instantiated public let service: any Service"]),
			Self.publicMockType(named: "Outer", declarations: ["@Instantiated public let inner: Inner"]),
		]
		let app = [
			Self.fulfillingType(named: "LiveService", fulfilling: "Service", declarations: ["@Instantiated public let screen: Screen"]),
			seamFixtureType(named: "Screen", declarations: ["@Instantiated public let innerBuilder: Instantiator<Inner>"]),
			Self.mockedRoot(declarations: ["@Instantiated public let outer: Outer"]),
		]
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            outer: Outer.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                outer: outer
		            )
		        }

		        var outer: Outer.SafeDIOverrides { __safeDI_storage.outer }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                outer: Outer.SafeDIOverrides
		            ) {
		                self.outer = outer
		            }

		            let outer: Outer.SafeDIOverrides
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> any Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_serviceBuilder() -> Outer.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
		            .init(inner: { _ in __safeDI_inner() })
		        }
		        func __safeDI_inner() -> Outer.SafeDIMockScope_Service.Inner_Scope.__safeDI_Builder<any Service> {
		            .init(service: { _ in __safeDI_service() })
		        }
		        func __safeDI_service() -> LiveService {
		            let screen: Screen = __safeDI_screen()
		            return LiveService(screen: screen)
		        }
		        func __safeDI_screen() -> Screen {
		            let innerBuilder = Instantiator<Inner>(__safeDI_innerBuilder)
		            return Screen(innerBuilder: innerBuilder)
		        }
		        func __safeDI_innerBuilder() -> Inner {
		            _ = Inner.__safeDI_Inner_mock_E789692848368FB8.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Inner.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_())
		        }
		        func __safeDI_serviceBuilder_() -> Inner.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
		            .init(service: { _ in __safeDI_service() })
		        }
		        func __safeDI_outer(safeDIOverrides: Outer.SafeDIOverrides) -> Outer {
		            _ = Outer.__safeDI_Outer_mock_639BDD4E0E655AD6.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Outer.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder(), safeDIOverrides: safeDIOverrides)
		        }
		        let outer: Outer = __safeDI_outer(safeDIOverrides: safeDIOverrides.outer)
		        return Root(outer: outer)
		    }
		}
		#endif
		"""])
		guard compileVerificationIsEnabled else { return }
		let inlineModules = [ModuleFixture(
			name: "Feature",
			packageName: "Shop",
			swiftFileContent: (feature + app).map { $0.replacingOccurrences(of: "generateMock: .public", with: "generateMock: true") },
		)]
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: [Self.probe(".outer")],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A probe of `path` from `Root`'s mock called with `arguments`, as the same graph's mock built inline is called.
	private static func probe(_ path: String, arguments: String = "") -> DifferentialValueProbe {
		DifferentialValueProbe(name: "Root.mock()\(path)", expression: "Root.mock(\(arguments))\(path)")
	}

	/// `Inner`, a public mock that builds `service`, a hole, at its root and in the `Screen` its `screenBuilder` builds,
	/// which also declares `screen`; and the protocols `Service` and `Gadget`.
	private static func inner(screen: [String], innerScreenBuilder: String = "Instantiator<Screen>", conformances: String = "") -> [String] {
		[
			"public protocol Service\(conformances.isEmpty ? "" : ": Sendable") {}\npublic protocol Gadget\(conformances.isEmpty ? "" : ": Sendable") {}",
			seamFixtureType(named: "Screen", declarations: screen + ["@Instantiated public let service: any Service"], conformances: conformances),
			publicMockType(named: "Inner", declarations: ["@Instantiated public let screenBuilder: \(innerScreenBuilder)", "@Instantiated public let service: any Service"], conformances: conformances),
		]
	}

	/// A public struct named `name` that generates a public mock, whose initializer is `package`: no module of another
	/// package can build it inline, so each calls its mock.
	private static func publicMockType(named name: String, declarations: [String], conformances: String = "") -> String {
		seamFixtureType(named: name, declarations: declarations, conformances: conformances)
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
			.replacingOccurrences(of: "    public init(", with: "    package init(")
	}

	/// The properties that the walks of the called mocks' ways read in a run of `modules`, which fails where `throwsError`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func placeWaysFound(in modules: [ModuleFixture], throwsError: Bool, sourceLocation: SourceLocation = #_sourceLocation) async throws -> Int {
		let work = GenerationWorkCount(of: [.findingPlaceWays])
		var files = [URL]()
		defer { filesToDelete += files }
		do {
			try await GenerationWork.$observer.withValue(work.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			#expect(!throwsError, sourceLocation: sourceLocation)
		} catch let error as SafeDIToolMultiModuleTestError {
			#expect(throwsError, "\(error)", sourceLocation: sourceLocation)
		}
		return work.elementCount
	}

	/// `Root`, which generates an internal mock, with `declarations`.
	private static func mockedRoot(declarations: [String]) -> String {
		seamFixtureType(named: "Root", declarations: declarations)
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")
	}

	private static func fulfillingType(named name: String, fulfilling fulfilledType: String, declarations: [String], conformances: String = "") -> String {
		seamFixtureType(named: name, declarations: declarations, conformances: ", \(fulfilledType)\(conformances)")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilledType).self])\n")
	}

	/// `Feature`, which declares `Inner`; `Middle`, another package, which declares `Outer` and what fills `Inner`'s holes;
	/// and `App`, a third package, which fills `Outer`'s places inside those fills.
	private static func modules(feature: [String], middle: [String], app: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "Middle", packageName: "Mid", swiftFileContent: middle.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
	}

	/// Expects `Middle`'s and `App`'s generated files to be exactly `expectedMiddle` and `expectedApp`, each after the file
	/// header, every module to compile, and `App`'s mock to build, for each of `probes`, the values the same graph's mock
	/// builds inline: every declaration in one module, every public mock internal. No probe compares values where inline
	/// rejects the graph.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectPlaceInsideFill(
		feature: [String],
		middle: [String],
		app: [String],
		probes: [DifferentialValueProbe],
		expectedMiddle: String,
		expectedApp: String,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let modules = Self.modules(feature: feature, middle: middle, app: app)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		for (module, expected) in [("Middle", expectedMiddle), ("App", expectedApp)] {
			let generated = output.modules[module]?.generatedFiles["\(module).swift"]
			#expect(generated == generatedFileHeader + expected, sourceLocation: sourceLocation)
			if let generated, generated != generatedFileHeader + expected {
				Issue.record(Comment(rawValue: "=== \(module).swift\n" + generated.dropFirst(generatedFileHeader.count)), sourceLocation: sourceLocation)
			}
		}
		guard compileVerificationIsEnabled, !probes.isEmpty else { return }
		let inlineModules = [ModuleFixture(
			name: "Feature",
			packageName: "Shop",
			swiftFileContent: (feature + middle + app).map { $0.replacingOccurrences(of: "generateMock: .public", with: "generateMock: true") },
		)]
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	/// Expects `App`'s calling mock and its production twin to report `diagnostics`. The twin is the same declarations with
	/// `Root` declared a seam and every public mock a seam too.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectTwinsError(
		feature: [String],
		middle: [String],
		app: [String],
		diagnostics: (_ fixtures: [String: FixturePaths]) -> String,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: diagnostics, sourceLocation: sourceLocation) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.modules(feature: feature, middle: middle, app: app), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		}
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: diagnostics, sourceLocation: sourceLocation) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(feature: feature.map(callingMockProductionTwin(of:)), middle: middle.map(callingMockProductionTwin(of:)), app: app.map(callingMockProductionTwin(of:))),
				integration: .moduleInfo,
				compileVerification: .skipped,
				filesToDelete: &filesToDelete,
				sourceLocation: sourceLocation,
			)
		}
	}
}
