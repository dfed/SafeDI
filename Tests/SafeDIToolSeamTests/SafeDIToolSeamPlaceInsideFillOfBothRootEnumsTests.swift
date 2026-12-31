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

/// A place of an inner seam built both inside and outside a `@Sendable` function, filled with a type whose tree builds a
/// place the caller can’t fill, or passes one up. The outer seam’s enum has a case for each builder that reaches the inner
/// place, so each way hands on its own values. `App` fills the place with `LiveGadget`, which receives `Screen`’s `id` only if
/// available: it has the value inside the function and `nil` outside it.
struct SafeDIToolSeamPlaceInsideFillOfBothRootEnumsTests: ~Copyable {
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
	mutating func generate_fillsPlaceOfEachWay_whenInnerSeamBuildsItsTypeInsideAndOutsideSendableFunction() async throws {
		// `Inner` calls `Panel` inside a `@Sendable` function and outside one.
		try await expectBothWaysFilled(
			Self.modules(middle: [
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				Self.outer,
			]),
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {}

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct gadget_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let gadget: (gadget_Values) -> __safeDI_Built

			                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
			                    self.gadget = gadget
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Gadget {
			        nonisolated public struct inner_serviceSendableBuilder_Values: Sendable { public init() {} }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let inner_serviceSendableBuilder: @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceSendableBuilder: @escaping @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceSendableBuilder = inner_serviceSendableBuilder
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>, __safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(panel: __safeDI_panel(up: up.panel))
			        }
			        @inline(never) func __safeDI_panel(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<any Service> {
			            .init(screenBuilder: { __safeDI_screenBuilder(up: up.screenBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(panel: { values_id in __safeDI_panel_(up: up.panel(values_id)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_panel_(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service_(up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_97C48F998EACE06E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up), __safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up_above))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()), up_above: __safeDI_gadgetSendableBuilder.inner_serviceSendableBuilder(SafeDISendableScope_Gadget.inner_serviceSendableBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_D08FBE90F284BFA9 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			    .init(panel: __safeDI_level_Inner_CD25C9E0542C74AA(__safeDI_placeBuilder: { __safeDI_placeBuilder() }))
			}

			nonisolated func __safeDI_level_Inner_CD25C9E0542C74AA<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_B5DE6097F33ED541<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			    .init(screenBuilder: { __safeDI_level_Inner_10C866D383716ABD(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }) })
			}

			nonisolated func __safeDI_level_Inner_10C866D383716ABD<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(panel: { values_id in __safeDI_level_Inner_1AF53D66BF97AE2B(__safeDI_placeBuilder: { __safeDI_placeBuilder(values_id) }) })
			}

			nonisolated func __safeDI_level_Inner_1AF53D66BF97AE2B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) })
			        }
			        func __safeDI_inner_serviceBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: nil) })
			        }
			        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Middle_Outer.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceSendableBuilder: { _ in __safeDI_level_Inner_B5DE6097F33ED541(__safeDI_placeBuilder: { id in __safeDI_inner_serviceSendableBuilder(id: id) }) })
			        }
			        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_D08FBE90F284BFA9.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder(), __safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfEachWay_whenInnerSeamDeclaresBuilderWithSendableFunctionFirst() async throws {
		// `Inner` calls `Panel` inside a `@Sendable` function and outside one, and declares the builder with the function first.
		try await expectBothWaysFilled(
			Self.modules(reversesInner: true, middle: [
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				Self.outer,
			]),
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {}

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct gadget_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let gadget: (gadget_Values) -> __safeDI_Built

			                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
			                    self.gadget = gadget
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Gadget {
			        nonisolated public struct inner_serviceSendableBuilder_Values: Sendable { public init() {} }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let inner_serviceSendableBuilder: @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceSendableBuilder: @escaping @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceSendableBuilder = inner_serviceSendableBuilder
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>, __safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(panel: { values_screenBuilder in __safeDI_panel(up: up.panel(values_screenBuilder)) })
			        }
			        @inline(never) func __safeDI_panel(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<any Service> {
			            .init(screenBuilder: { __safeDI_screenBuilder(up: up.screenBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(panel: { values_id in __safeDI_panel_(up: up.panel(values_id)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_panel_(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service_(up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_915CC98939F8D168.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up), __safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up_above))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()), up_above: __safeDI_gadgetSendableBuilder.inner_serviceSendableBuilder(SafeDISendableScope_Gadget.inner_serviceSendableBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_923D1E1441E19537 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			    .init(panel: { values_screenBuilder in __safeDI_level_Inner_CD25C9E0542C74AA(__safeDI_placeBuilder: { __safeDI_placeBuilder() }) })
			}

			nonisolated func __safeDI_level_Inner_CD25C9E0542C74AA<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_B5DE6097F33ED541<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			    .init(screenBuilder: { __safeDI_level_Inner_10C866D383716ABD(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }) })
			}

			nonisolated func __safeDI_level_Inner_10C866D383716ABD<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(panel: { values_id in __safeDI_level_Inner_1AF53D66BF97AE2B(__safeDI_placeBuilder: { __safeDI_placeBuilder(values_id) }) })
			}

			nonisolated func __safeDI_level_Inner_1AF53D66BF97AE2B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) })
			        }
			        func __safeDI_inner_serviceBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: nil) })
			        }
			        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Middle_Outer.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceSendableBuilder: { _ in __safeDI_level_Inner_B5DE6097F33ED541(__safeDI_placeBuilder: { id in __safeDI_inner_serviceSendableBuilder(id: id) }) })
			        }
			        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_923D1E1441E19537.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder(), __safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceBeneathFillRoot_whenBothRootEnumsReachItsCase() async throws {
		// `DefaultService`, which fills `Panel`’s `service`, builds no place itself: its `helper` does.
		try await expectBothWaysFilled(
			Self.modules(middle: [
				seamFixtureType(named: "Helper", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let helper: Helper"], conformances: ", Sendable"),
				Self.outer,
			]),
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {}

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct helper_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let helper: (helper_Values) -> SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(helper: @escaping (helper_Values) -> SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.helper = helper
			                }
			            }
			        }

			        nonisolated public enum Helper_Scope {
			            nonisolated public struct gadget_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let gadget: (gadget_Values) -> __safeDI_Built

			                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
			                    self.gadget = gadget
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Gadget {
			        nonisolated public struct inner_serviceSendableBuilder_Values: Sendable { public init() {} }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let inner_serviceSendableBuilder: @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceSendableBuilder: @escaping @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceSendableBuilder = inner_serviceSendableBuilder
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>, __safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(panel: __safeDI_panel(up: up.panel))
			        }
			        @inline(never) func __safeDI_panel(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let helper: Helper = __safeDI_helper(up: up.helper(SafeDIScope_Gadget.DefaultService_Scope.helper_Values()))
			            return DefaultService(helper: helper)
			        }
			        @inline(never) func __safeDI_helper(up: SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<any Gadget>) -> Helper {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.Helper_Scope.gadget_Values())
			            return Helper(gadget: gadget)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<any Service> {
			            .init(screenBuilder: { __safeDI_screenBuilder(up: up.screenBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(panel: { values_id in __safeDI_panel_(up: up.panel(values_id)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_panel_(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service_(up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let helper: Helper = __safeDI_helper_(up: up.helper(SafeDIScope_Gadget.DefaultService_Scope.helper_Values()))
			            return DefaultService(helper: helper)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_helper_(up: SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<any Gadget>) -> Helper {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.Helper_Scope.gadget_Values())
			            return Helper(gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_97C48F998EACE06E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up), __safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up_above))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()), up_above: __safeDI_gadgetSendableBuilder.inner_serviceSendableBuilder(SafeDISendableScope_Gadget.inner_serviceSendableBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_D19CD318DC0C0471 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			    .init(panel: __safeDI_level_Inner_CD25C9E0542C74AA(__safeDI_placeBuilder: { __safeDI_placeBuilder() }))
			}

			nonisolated func __safeDI_level_Inner_CD25C9E0542C74AA<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_B5DE6097F33ED541<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			    .init(screenBuilder: { __safeDI_level_Inner_10C866D383716ABD(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }) })
			}

			nonisolated func __safeDI_level_Inner_10C866D383716ABD<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(panel: { values_id in __safeDI_level_Inner_1AF53D66BF97AE2B(__safeDI_placeBuilder: { __safeDI_placeBuilder(values_id) }) })
			}

			nonisolated func __safeDI_level_Inner_1AF53D66BF97AE2B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) })
			        }
			        func __safeDI_inner_serviceBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(helper: { _ in __safeDI_helper() })
			        }
			        func __safeDI_helper() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: nil) })
			        }
			        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Middle_Outer.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceSendableBuilder: { _ in __safeDI_level_Inner_B5DE6097F33ED541(__safeDI_placeBuilder: { id in __safeDI_inner_serviceSendableBuilder(id: id) }) })
			        }
			        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(helper: { _ in __safeDI_helper_(id: id) })
			        }
			        @Sendable nonisolated func __safeDI_helper_(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_D19CD318DC0C0471.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder(), __safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfEachFill_whenTwoCasesOfBothRootEnumsAreFilled() async throws {
		// `Panel`’s `service` and `tool` are each filled with a type whose tree builds a place `Middle` can’t fill.
		try await expectBothWaysFilled(
			Self.modules(panelDeclarations: ["@Instantiated public let service: any Service", "@Instantiated public let tool: any Tool"], feature: ["public protocol Tool: Sendable {}"], middle: [
				seamFixtureType(named: "Helper", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				seamFixtureType(named: "Tinker", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let helper: Helper"], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultTool", fulfilling: "Tool", declarations: ["@Instantiated public let tinker: Tinker"], conformances: ", Sendable"),
				Self.outer,
			]),
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {}

			        nonisolated public struct inner_toolBuilder_Values {}

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct helper_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let helper: (helper_Values) -> SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(helper: @escaping (helper_Values) -> SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.helper = helper
			                }
			            }
			        }

			        nonisolated public enum DefaultTool_Scope {
			            nonisolated public struct tinker_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let tinker: (tinker_Values) -> SafeDIScope_Gadget.Tinker_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(tinker: @escaping (tinker_Values) -> SafeDIScope_Gadget.Tinker_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.tinker = tinker
			                }
			            }
			        }

			        nonisolated public enum Helper_Scope {
			            nonisolated public struct gadget_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let gadget: (gadget_Values) -> __safeDI_Built

			                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
			                    self.gadget = gadget
			                }
			            }
			        }

			        nonisolated public enum Tinker_Scope {
			            nonisolated public struct gadget_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let gadget: (gadget_Values) -> __safeDI_Built

			                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
			                    self.gadget = gadget
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>
			            public let inner_toolBuilder: (inner_toolBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ToolCarrier<SafeDIScope_Gadget.DefaultTool_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>, inner_toolBuilder: @escaping (inner_toolBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ToolCarrier<SafeDIScope_Gadget.DefaultTool_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			                self.inner_toolBuilder = inner_toolBuilder
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Gadget {
			        nonisolated public struct inner_serviceSendableBuilder_Values: Sendable { public init() {} }

			        nonisolated public struct inner_toolSendableBuilder_Values: Sendable { public init() {} }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let inner_serviceSendableBuilder: @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>
			            public let inner_toolSendableBuilder: @Sendable (inner_toolSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ToolSendableCarrier<SafeDIScope_Gadget.DefaultTool_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceSendableBuilder: @escaping @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>, inner_toolSendableBuilder: @escaping @Sendable (inner_toolSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ToolSendableCarrier<SafeDIScope_Gadget.DefaultTool_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceSendableBuilder = inner_serviceSendableBuilder
			                self.inner_toolSendableBuilder = inner_toolSendableBuilder
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>, __safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(panel: __safeDI_panel(up: up.panel))
			        }
			        @inline(never) func __safeDI_panel(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let helper: Helper = __safeDI_helper(up: up.helper(SafeDIScope_Gadget.DefaultService_Scope.helper_Values()))
			            return DefaultService(helper: helper)
			        }
			        @inline(never) func __safeDI_helper(up: SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<any Gadget>) -> Helper {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.Helper_Scope.gadget_Values())
			            return Helper(gadget: gadget)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<any Service> {
			            .init(screenBuilder: { __safeDI_screenBuilder(up: up.screenBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(panel: { values_id in __safeDI_panel_(up: up.panel(values_id)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_panel_(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service_(up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let helper: Helper = __safeDI_helper_(up: up.helper(SafeDIScope_Gadget.DefaultService_Scope.helper_Values()))
			            return DefaultService(helper: helper)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_helper_(up: SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<any Gadget>) -> Helper {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.Helper_Scope.gadget_Values())
			            return Helper(gadget: gadget)
			        }
			        @inline(never) func __safeDI_toolBuilder(up: __safeDI_Feature_Inner.__safeDI_ToolCarrier<SafeDIScope_Gadget.DefaultTool_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ToolCarrier<any Tool> {
			            .init(panel: __safeDI_panel_3(up: up.panel))
			        }
			        @inline(never) func __safeDI_panel_3(up: __safeDI_Feature_Inner.__safeDI_ToolCarrier_Panel<SafeDIScope_Gadget.DefaultTool_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ToolCarrier_Panel<any Tool> {
			            .init(tool: { values_service in __safeDI_tool(up: up.tool(values_service)) })
			        }
			        @inline(never) func __safeDI_tool(up: SafeDIScope_Gadget.DefaultTool_Scope.__safeDI_Builder<any Gadget>) -> DefaultTool {
			            let tinker: Tinker = __safeDI_tinker(up: up.tinker(SafeDIScope_Gadget.DefaultTool_Scope.tinker_Values()))
			            return DefaultTool(tinker: tinker)
			        }
			        @inline(never) func __safeDI_tinker(up: SafeDIScope_Gadget.Tinker_Scope.__safeDI_Builder<any Gadget>) -> Tinker {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.Tinker_Scope.gadget_Values())
			            return Tinker(gadget: gadget)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_toolSendableBuilder(up: __safeDI_Feature_Inner.__safeDI_ToolSendableCarrier<SafeDIScope_Gadget.DefaultTool_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ToolSendableCarrier<any Tool> {
			            .init(screenBuilder: { __safeDI_screenBuilder_(up: up.screenBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder_(up: __safeDI_Feature_Inner.__safeDI_ToolCarrier_Screen<SafeDIScope_Gadget.DefaultTool_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ToolCarrier_Screen<any Tool> {
			            .init(panel: { values_id in __safeDI_panel_4(up: up.panel(values_id)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_panel_4(up: __safeDI_Feature_Inner.__safeDI_ToolCarrier_Panel<SafeDIScope_Gadget.DefaultTool_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ToolCarrier_Panel<any Tool> {
			            .init(tool: { values_service in __safeDI_tool_(up: up.tool(values_service)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_tool_(up: SafeDIScope_Gadget.DefaultTool_Scope.__safeDI_Builder<any Gadget>) -> DefaultTool {
			            let tinker: Tinker = __safeDI_tinker_(up: up.tinker(SafeDIScope_Gadget.DefaultTool_Scope.tinker_Values()))
			            return DefaultTool(tinker: tinker)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_tinker_(up: SafeDIScope_Gadget.Tinker_Scope.__safeDI_Builder<any Gadget>) -> Tinker {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.Tinker_Scope.gadget_Values())
			            return Tinker(gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above2: __safeDI_Feature_Inner.__safeDI_ToolCarrier<SafeDIScope_Gadget.DefaultTool_Scope.__safeDI_Builder<any Gadget>>, up_above3: __safeDI_Feature_Inner.__safeDI_ToolSendableCarrier<SafeDIScope_Gadget.DefaultTool_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_B4A1C246B02C5690.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up), __safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up_above), __safeDI_toolBuilder: __safeDI_toolBuilder(up: up_above2), __safeDI_toolSendableBuilder: __safeDI_toolSendableBuilder(up: up_above3))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()), up_above: __safeDI_gadgetSendableBuilder.inner_serviceSendableBuilder(SafeDISendableScope_Gadget.inner_serviceSendableBuilder_Values()), up_above2: __safeDI_gadgetBuilder.inner_toolBuilder(SafeDIScope_Gadget.inner_toolBuilder_Values()), up_above3: __safeDI_gadgetSendableBuilder.inner_toolSendableBuilder(SafeDISendableScope_Gadget.inner_toolSendableBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_576846CD5D874A6A {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			    .init(panel: __safeDI_level_Inner_CD25C9E0542C74AA(__safeDI_placeBuilder: { __safeDI_placeBuilder() }))
			}

			nonisolated func __safeDI_level_Inner_CD25C9E0542C74AA<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_B9C91D95F9EB8FFB<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ToolCarrier<__safeDI_Built> {
			    .init(panel: __safeDI_level_Inner_C2DF39171C2D1B00(__safeDI_placeBuilder: { __safeDI_placeBuilder() }))
			}

			nonisolated func __safeDI_level_Inner_C2DF39171C2D1B00<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ToolCarrier_Panel<__safeDI_Built> {
			    .init(tool: { values_service in __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_B5DE6097F33ED541<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			    .init(screenBuilder: { __safeDI_level_Inner_10C866D383716ABD(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }) })
			}

			nonisolated func __safeDI_level_Inner_10C866D383716ABD<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(panel: { values_id in __safeDI_level_Inner_1AF53D66BF97AE2B(__safeDI_placeBuilder: { __safeDI_placeBuilder(values_id) }) })
			}

			nonisolated func __safeDI_level_Inner_1AF53D66BF97AE2B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_46AB864D9CCA7A97<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ToolSendableCarrier<__safeDI_Built> {
			    .init(screenBuilder: { __safeDI_level_Inner_3DEAA159B30ECCBB(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }) })
			}

			nonisolated func __safeDI_level_Inner_3DEAA159B30ECCBB<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ToolCarrier_Screen<__safeDI_Built> {
			    .init(panel: { values_id in __safeDI_level_Inner_5C799B40A9EAA5A9(__safeDI_placeBuilder: { __safeDI_placeBuilder(values_id) }) })
			}

			nonisolated func __safeDI_level_Inner_5C799B40A9EAA5A9<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ToolCarrier_Panel<__safeDI_Built> {
			    .init(tool: { values_service in __safeDI_placeBuilder() })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) }, inner_toolBuilder: { _ in __safeDI_level_Inner_B9C91D95F9EB8FFB(__safeDI_placeBuilder: { __safeDI_inner_toolBuilder() }) })
			        }
			        func __safeDI_inner_serviceBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(helper: { _ in __safeDI_helper() })
			        }
			        func __safeDI_helper() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: nil) })
			        }
			        func __safeDI_inner_toolBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultTool_Scope.__safeDI_Builder<any Gadget> {
			            .init(tinker: { _ in __safeDI_tinker() })
			        }
			        func __safeDI_tinker() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.Tinker_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: nil) })
			        }
			        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Middle_Outer.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceSendableBuilder: { _ in __safeDI_level_Inner_B5DE6097F33ED541(__safeDI_placeBuilder: { id in __safeDI_inner_serviceSendableBuilder(id: id) }) }, inner_toolSendableBuilder: { _ in __safeDI_level_Inner_46AB864D9CCA7A97(__safeDI_placeBuilder: { id in __safeDI_inner_toolSendableBuilder(id: id) }) })
			        }
			        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(helper: { _ in __safeDI_helper_(id: id) })
			        }
			        @Sendable nonisolated func __safeDI_helper_(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id) })
			        }
			        @Sendable nonisolated func __safeDI_inner_toolSendableBuilder(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultTool_Scope.__safeDI_Builder<any Gadget> {
			            .init(tinker: { _ in __safeDI_tinker_(id: id) })
			        }
			        @Sendable nonisolated func __safeDI_tinker_(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.Tinker_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_576846CD5D874A6A.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder(), __safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_nestsOnlyFillThatBuildsPlace_whenOtherFillOfBothRootEnumsBuildsNone() async throws {
		// `DefaultService`’s tree builds `Helper`’s `gadget`. `DefaultTool`’s builds `Gizmo`, which renames `thing`, and no place, so
		// only `service` has cases.
		try await expectBothWaysFilled(
			Self.modules(panelDeclarations: ["@Instantiated public let service: any Service", "@Instantiated public let tool: any Tool"], feature: ["public protocol Tool: Sendable {}"], middle: [
				seamFixtureType(named: "Helper", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				seamFixtureType(named: "Thing", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Gizmo", declarations: ["@Received(fulfilledByDependencyNamed: \"thing\", ofType: Thing.self) public let renamedThing: Thing"], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let helper: Helper"], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultTool", fulfilling: "Tool", declarations: ["@Instantiated public let thing: Thing", "@Instantiated public let gizmo: Gizmo"], conformances: ", Sendable"),
				Self.outer,
			]),
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {}

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct helper_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let helper: (helper_Values) -> SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(helper: @escaping (helper_Values) -> SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.helper = helper
			                }
			            }
			        }

			        nonisolated public enum Helper_Scope {
			            nonisolated public struct gadget_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let gadget: (gadget_Values) -> __safeDI_Built

			                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
			                    self.gadget = gadget
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Gadget {
			        nonisolated public struct inner_serviceSendableBuilder_Values: Sendable { public init() {} }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let inner_serviceSendableBuilder: @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceSendableBuilder: @escaping @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceSendableBuilder = inner_serviceSendableBuilder
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>, __safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(panel: __safeDI_panel(up: up.panel))
			        }
			        @inline(never) func __safeDI_panel(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let helper: Helper = __safeDI_helper(up: up.helper(SafeDIScope_Gadget.DefaultService_Scope.helper_Values()))
			            return DefaultService(helper: helper)
			        }
			        @inline(never) func __safeDI_helper(up: SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<any Gadget>) -> Helper {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.Helper_Scope.gadget_Values())
			            return Helper(gadget: gadget)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<any Service> {
			            .init(screenBuilder: { __safeDI_screenBuilder(up: up.screenBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(panel: { values_id in __safeDI_panel_(up: up.panel(values_id)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_panel_(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service_(up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let helper: Helper = __safeDI_helper_(up: up.helper(SafeDIScope_Gadget.DefaultService_Scope.helper_Values()))
			            return DefaultService(helper: helper)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_helper_(up: SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<any Gadget>) -> Helper {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.Helper_Scope.gadget_Values())
			            return Helper(gadget: gadget)
			        }
			        @inline(never) func __safeDI_toolBuilder() -> __safeDI_Feature_Inner.__safeDI_ToolCarrier<any Tool> {
			            .init(panel: __safeDI_panel_3())
			        }
			        @inline(never) func __safeDI_panel_3() -> __safeDI_Feature_Inner.__safeDI_ToolCarrier_Panel<any Tool> {
			            .init(tool: { values_service in __safeDI_tool() })
			        }
			        @inline(never) func __safeDI_tool() -> DefaultTool {
			            let thing = Thing()
			            let gizmo: Gizmo = __safeDI_gizmo(thing: thing)
			            return DefaultTool(thing: thing, gizmo: gizmo)
			        }
			        @inline(never) func __safeDI_gizmo(thing: Thing) -> Gizmo {
			            let renamedThing: Thing = thing // Declared as Gizmo.renamedThing
			            return Gizmo(renamedThing: renamedThing)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_toolSendableBuilder() -> __safeDI_Feature_Inner.__safeDI_ToolSendableCarrier<any Tool> {
			            .init(screenBuilder: { __safeDI_screenBuilder_() })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder_() -> __safeDI_Feature_Inner.__safeDI_ToolCarrier_Screen<any Tool> {
			            .init(panel: { values_id in __safeDI_panel_4() })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_panel_4() -> __safeDI_Feature_Inner.__safeDI_ToolCarrier_Panel<any Tool> {
			            .init(tool: { values_service in __safeDI_tool_() })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_tool_() -> DefaultTool {
			            let thing = Thing()
			            let gizmo: Gizmo = __safeDI_gizmo_(thing: thing)
			            return DefaultTool(thing: thing, gizmo: gizmo)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_gizmo_(thing: Thing) -> Gizmo {
			            let renamedThing: Thing = thing // Declared as Gizmo.renamedThing
			            return Gizmo(renamedThing: renamedThing)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_B4A1C246B02C5690.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up), __safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up_above), __safeDI_toolBuilder: __safeDI_toolBuilder(), __safeDI_toolSendableBuilder: __safeDI_toolSendableBuilder())
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()), up_above: __safeDI_gadgetSendableBuilder.inner_serviceSendableBuilder(SafeDISendableScope_Gadget.inner_serviceSendableBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_D19CD318DC0C0471 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			    .init(panel: __safeDI_level_Inner_CD25C9E0542C74AA(__safeDI_placeBuilder: { __safeDI_placeBuilder() }))
			}

			nonisolated func __safeDI_level_Inner_CD25C9E0542C74AA<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_B5DE6097F33ED541<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			    .init(screenBuilder: { __safeDI_level_Inner_10C866D383716ABD(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }) })
			}

			nonisolated func __safeDI_level_Inner_10C866D383716ABD<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(panel: { values_id in __safeDI_level_Inner_1AF53D66BF97AE2B(__safeDI_placeBuilder: { __safeDI_placeBuilder(values_id) }) })
			}

			nonisolated func __safeDI_level_Inner_1AF53D66BF97AE2B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) })
			        }
			        func __safeDI_inner_serviceBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(helper: { _ in __safeDI_helper() })
			        }
			        func __safeDI_helper() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: nil) })
			        }
			        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Middle_Outer.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceSendableBuilder: { _ in __safeDI_level_Inner_B5DE6097F33ED541(__safeDI_placeBuilder: { id in __safeDI_inner_serviceSendableBuilder(id: id) }) })
			        }
			        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(helper: { _ in __safeDI_helper_(id: id) })
			        }
			        @Sendable nonisolated func __safeDI_helper_(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.Helper_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_D19CD318DC0C0471.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder(), __safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPassedUpPlace_whenFillOfBothRootEnumsCallsSeam() async throws {
		// `DefaultService` calls `Deep`, a seam whose `gadget` `Middle` can’t fill, so the call passes it up. `Deep`
		// receives the `id` that `LiveGadget` reads.
		try await expectBothWaysFilled(
			Self.modules(feature: [seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Received(onlyIfAvailable: true) public let id: Int?", "@Instantiated public let gadget: any Gadget"], conformances: ", Sendable")],
			             middle: [
			             	Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep"], conformances: ", Sendable"),
			             	Self.outer,
			             ]),
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {
			            public var id: Int? { __safeDI_id.instance }
			            public let __safeDI_id: SendableLazilyInstantiated<Int?>

			            init(id: SendableLazilyInstantiated<Int?>) {
			                __safeDI_id = id
			            }
			        }

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct deep_Values: Sendable {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let deep: (deep_Values) -> __safeDI_Feature_Deep.__safeDI_GadgetCarrier<__safeDI_Built>

			                public init(deep: @escaping (deep_Values) -> __safeDI_Feature_Deep.__safeDI_GadgetCarrier<__safeDI_Built>) {
			                    self.deep = deep
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Gadget {
			        nonisolated public struct inner_serviceSendableBuilder_Values: Sendable { public init() {} }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let inner_serviceSendableBuilder: @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceSendableBuilder: @escaping @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceSendableBuilder = inner_serviceSendableBuilder
			            }
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_id: @autoclosure @escaping @Sendable () -> Int?, __safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>, __safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget>) {
			        let id = SendableLazilyInstantiated<Int?>(__safeDI_id)
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(panel: __safeDI_panel(up: up.panel))
			        }
			        @inline(never) func __safeDI_panel(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let deep: Deep = __safeDI_deep(up: up.deep(SafeDIScope_Gadget.DefaultService_Scope.deep_Values()))
			            return DefaultService(deep: deep)
			        }
			        @inline(never) func __safeDI_deep(up: __safeDI_Feature_Deep.__safeDI_GadgetCarrier<any Gadget>) -> Deep {
			            _ = Deep.__safeDI_Deep_544D376110840D15.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Deep(__safeDI_id: id.instance, __safeDI_gadgetBuilder: up)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<any Service> {
			            .init(screenBuilder: { __safeDI_screenBuilder(up: up.screenBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(panel: { values_id in __safeDI_panel_(id: values_id, up: up.panel(values_id)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_panel_(id: Int?, up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service_(id: id, up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(id: Int?, up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let deep: Deep = __safeDI_deep_(id: id, up: up.deep(SafeDIScope_Gadget.DefaultService_Scope.deep_Values()))
			            return DefaultService(deep: deep)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_deep_(id: Int?, up: __safeDI_Feature_Deep.__safeDI_GadgetCarrier<any Gadget>) -> Deep {
			            _ = Deep.__safeDI_Deep_544D376110840D15.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Deep(__safeDI_id: id, __safeDI_gadgetBuilder: up)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_97C48F998EACE06E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up), __safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up_above))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values(id: id)), up_above: __safeDI_gadgetSendableBuilder.inner_serviceSendableBuilder(SafeDISendableScope_Gadget.inner_serviceSendableBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_57D0DF5B2CCDA994 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			    .init(panel: __safeDI_level_Inner_CD25C9E0542C74AA(__safeDI_placeBuilder: { __safeDI_placeBuilder() }))
			}

			nonisolated func __safeDI_level_Inner_CD25C9E0542C74AA<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_B5DE6097F33ED541<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			    .init(screenBuilder: { __safeDI_level_Inner_10C866D383716ABD(__safeDI_placeBuilder: { __safeDI_placeBuilder() }) })
			}

			nonisolated func __safeDI_level_Inner_10C866D383716ABD<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(panel: { values_id in __safeDI_level_Inner_1AF53D66BF97AE2B(__safeDI_placeBuilder: { __safeDI_placeBuilder() }) })
			}

			nonisolated func __safeDI_level_Inner_1AF53D66BF97AE2B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { values in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) })
			        }
			        func __safeDI_inner_serviceBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(deep: { _ in __safeDI_deep() })
			        }
			        func __safeDI_deep() -> __safeDI_Feature_Deep.__safeDI_GadgetCarrier<any Gadget> {
			            .init(gadget: { values_id in LiveGadget(id: values_id) })
			        }
			        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Middle_Outer.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceSendableBuilder: { _ in __safeDI_level_Inner_B5DE6097F33ED541(__safeDI_placeBuilder: { __safeDI_inner_serviceSendableBuilder() }) })
			        }
			        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(deep: { _ in __safeDI_deep_() })
			        }
			        @Sendable nonisolated func __safeDI_deep_() -> __safeDI_Feature_Deep.__safeDI_GadgetCarrier<any Gadget> {
			            .init(gadget: { values_id in LiveGadget(id: values_id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_57D0DF5B2CCDA994.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_id: nil, __safeDI_gadgetBuilder: __safeDI_gadgetBuilder(), __safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceInsideNestedFill_whenFillOfBothRootEnumsCallsSeam() async throws {
		// `DefaultService` calls `Deep`, a seam whose `widget` `Middle` fills with `DefaultWidget`, whose `gadget` only `App` can fill.
		try await expectBothWaysFilled(
			Self.modules(feature: [
				"public protocol Widget: Sendable {}",
				seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let widget: any Widget"], conformances: ", Sendable"),
			],
			middle: [
				Self.fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep"], conformances: ", Sendable"),
				Self.outer,
			]),
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {}

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct deep_widgetBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let deep_widgetBuilder: (deep_widgetBuilder_Values) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<__safeDI_Built>>

			                public init(deep_widgetBuilder: @escaping (deep_widgetBuilder_Values) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                    self.deep_widgetBuilder = deep_widgetBuilder
			                }
			            }
			        }

			        nonisolated public enum DefaultWidget_Scope {
			            nonisolated public struct gadget_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let gadget: (gadget_Values) -> __safeDI_Built

			                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
			                    self.gadget = gadget
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Gadget {
			        nonisolated public struct inner_serviceSendableBuilder_Values: Sendable { public init() {} }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let inner_serviceSendableBuilder: @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceSendableBuilder: @escaping @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceSendableBuilder = inner_serviceSendableBuilder
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>, __safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(panel: __safeDI_panel(up: up.panel))
			        }
			        @inline(never) func __safeDI_panel(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let deep: Deep = __safeDI_deep(up: up.deep_widgetBuilder(SafeDIScope_Gadget.DefaultService_Scope.deep_widgetBuilder_Values()))
			            return DefaultService(deep: deep)
			        }
			        @inline(never) func __safeDI_deep(up: __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>>) -> Deep {
			            _ = Deep.__safeDI_Deep_561EF2887620A979.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Deep(__safeDI_widgetBuilder: __safeDI_widgetBuilder(up: up))
			        }
			        @inline(never) func __safeDI_widgetBuilder(up: __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<any Widget> {
			            .init(widget: { __safeDI_widget(up: up.widget()) })
			        }
			        @inline(never) func __safeDI_widget(up: SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>) -> DefaultWidget {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultWidget_Scope.gadget_Values())
			            return DefaultWidget(gadget: gadget)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<any Service> {
			            .init(screenBuilder: { __safeDI_screenBuilder(up: up.screenBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(panel: { values_id in __safeDI_panel_(up: up.panel(values_id)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_panel_(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service_(up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let deep: Deep = __safeDI_deep_(up: up.deep_widgetBuilder(SafeDIScope_Gadget.DefaultService_Scope.deep_widgetBuilder_Values()))
			            return DefaultService(deep: deep)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_deep_(up: __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>>) -> Deep {
			            _ = Deep.__safeDI_Deep_561EF2887620A979.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Deep(__safeDI_widgetBuilder: __safeDI_widgetBuilder_(up: up))
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_widgetBuilder_(up: __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<any Widget> {
			            .init(widget: { __safeDI_widget_(up: up.widget()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_widget_(up: SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>) -> DefaultWidget {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultWidget_Scope.gadget_Values())
			            return DefaultWidget(gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_97C48F998EACE06E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up), __safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up_above))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()), up_above: __safeDI_gadgetSendableBuilder.inner_serviceSendableBuilder(SafeDISendableScope_Gadget.inner_serviceSendableBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_D143521A7F88CC06 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			    .init(panel: __safeDI_level_Inner_CD25C9E0542C74AA(__safeDI_placeBuilder: { __safeDI_placeBuilder() }))
			}

			nonisolated func __safeDI_level_Inner_CD25C9E0542C74AA<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Deep_17302AD727CF2CF3<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<__safeDI_Built> {
			    .init(widget: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_B5DE6097F33ED541<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			    .init(screenBuilder: { __safeDI_level_Inner_10C866D383716ABD(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }) })
			}

			nonisolated func __safeDI_level_Inner_10C866D383716ABD<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(panel: { values_id in __safeDI_level_Inner_1AF53D66BF97AE2B(__safeDI_placeBuilder: { __safeDI_placeBuilder(values_id) }) })
			}

			nonisolated func __safeDI_level_Inner_1AF53D66BF97AE2B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Deep_3C011109595177C4<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<__safeDI_Built> {
			    .init(widget: { __safeDI_placeBuilder() })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) })
			        }
			        func __safeDI_inner_serviceBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(deep_widgetBuilder: { _ in __safeDI_level_Deep_17302AD727CF2CF3(__safeDI_placeBuilder: { __safeDI_deep_widgetBuilder() }) })
			        }
			        func __safeDI_deep_widgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: nil) })
			        }
			        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Middle_Outer.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceSendableBuilder: { _ in __safeDI_level_Inner_B5DE6097F33ED541(__safeDI_placeBuilder: { id in __safeDI_inner_serviceSendableBuilder(id: id) }) })
			        }
			        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(deep_widgetBuilder: { _ in __safeDI_level_Deep_3C011109595177C4(__safeDI_placeBuilder: { __safeDI_deep_widgetBuilder_(id: id) }) })
			        }
			        @Sendable nonisolated func __safeDI_deep_widgetBuilder_(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_D143521A7F88CC06.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder(), __safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceTwoFillsDeep_whenBothRootEnumsReachOutermostCase() async throws {
		// `DefaultService` calls `Deep`, whose `widget` `Middle` fills with `DefaultWidget`, which calls `Deeper`, whose `thing` `Middle`
		// fills with `DefaultThing`, whose `gadget` only `App` can fill.
		try await expectBothWaysFilled(
			Self.modules(feature: [
				"public protocol Widget: Sendable {}\npublic protocol Thing: Sendable {}",
				seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let widget: any Widget"], conformances: ", Sendable"),
				seamFixtureType(named: "Deeper", isSeam: true, declarations: ["@Instantiated public let thing: any Thing"], conformances: ", Sendable"),
			],
			middle: [
				Self.fulfillingType(named: "DefaultThing", fulfilling: "Thing", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: ["@Instantiated public let deeper: Deeper"], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep"], conformances: ", Sendable"),
				Self.outer,
			]),
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {}

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct deep_widgetBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let deep_widgetBuilder: (deep_widgetBuilder_Values) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<__safeDI_Built>>

			                public init(deep_widgetBuilder: @escaping (deep_widgetBuilder_Values) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                    self.deep_widgetBuilder = deep_widgetBuilder
			                }
			            }
			        }

			        nonisolated public enum DefaultWidget_Scope {
			            nonisolated public struct deeper_thingBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let deeper_thingBuilder: (deeper_thingBuilder_Values) -> __safeDI_Feature_Deeper.__safeDI_ThingCarrier<SafeDIScope_Gadget.DefaultThing_Scope.__safeDI_Builder<__safeDI_Built>>

			                public init(deeper_thingBuilder: @escaping (deeper_thingBuilder_Values) -> __safeDI_Feature_Deeper.__safeDI_ThingCarrier<SafeDIScope_Gadget.DefaultThing_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                    self.deeper_thingBuilder = deeper_thingBuilder
			                }
			            }
			        }

			        nonisolated public enum DefaultThing_Scope {
			            nonisolated public struct gadget_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let gadget: (gadget_Values) -> __safeDI_Built

			                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
			                    self.gadget = gadget
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Gadget {
			        nonisolated public struct inner_serviceSendableBuilder_Values: Sendable { public init() {} }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let inner_serviceSendableBuilder: @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceSendableBuilder: @escaping @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceSendableBuilder = inner_serviceSendableBuilder
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>, __safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(panel: __safeDI_panel(up: up.panel))
			        }
			        @inline(never) func __safeDI_panel(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let deep: Deep = __safeDI_deep(up: up.deep_widgetBuilder(SafeDIScope_Gadget.DefaultService_Scope.deep_widgetBuilder_Values()))
			            return DefaultService(deep: deep)
			        }
			        @inline(never) func __safeDI_deep(up: __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>>) -> Deep {
			            _ = Deep.__safeDI_Deep_561EF2887620A979.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Deep(__safeDI_widgetBuilder: __safeDI_widgetBuilder(up: up))
			        }
			        @inline(never) func __safeDI_widgetBuilder(up: __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<any Widget> {
			            .init(widget: { __safeDI_widget(up: up.widget()) })
			        }
			        @inline(never) func __safeDI_widget(up: SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>) -> DefaultWidget {
			            let deeper: Deeper = __safeDI_deeper(up: up.deeper_thingBuilder(SafeDIScope_Gadget.DefaultWidget_Scope.deeper_thingBuilder_Values()))
			            return DefaultWidget(deeper: deeper)
			        }
			        @inline(never) func __safeDI_deeper(up: __safeDI_Feature_Deeper.__safeDI_ThingCarrier<SafeDIScope_Gadget.DefaultThing_Scope.__safeDI_Builder<any Gadget>>) -> Deeper {
			            _ = Deeper.__safeDI_Deeper_4ED380DBC49FD0F2.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Deeper(__safeDI_thingBuilder: __safeDI_thingBuilder(up: up))
			        }
			        @inline(never) func __safeDI_thingBuilder(up: __safeDI_Feature_Deeper.__safeDI_ThingCarrier<SafeDIScope_Gadget.DefaultThing_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Deeper.__safeDI_ThingCarrier<any Thing> {
			            .init(thing: { __safeDI_thing(up: up.thing()) })
			        }
			        @inline(never) func __safeDI_thing(up: SafeDIScope_Gadget.DefaultThing_Scope.__safeDI_Builder<any Gadget>) -> DefaultThing {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultThing_Scope.gadget_Values())
			            return DefaultThing(gadget: gadget)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<any Service> {
			            .init(screenBuilder: { __safeDI_screenBuilder(up: up.screenBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(panel: { values_id in __safeDI_panel_(up: up.panel(values_id)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_panel_(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service_(up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let deep: Deep = __safeDI_deep_(up: up.deep_widgetBuilder(SafeDIScope_Gadget.DefaultService_Scope.deep_widgetBuilder_Values()))
			            return DefaultService(deep: deep)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_deep_(up: __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>>) -> Deep {
			            _ = Deep.__safeDI_Deep_561EF2887620A979.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Deep(__safeDI_widgetBuilder: __safeDI_widgetBuilder_(up: up))
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_widgetBuilder_(up: __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<any Widget> {
			            .init(widget: { __safeDI_widget_(up: up.widget()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_widget_(up: SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>) -> DefaultWidget {
			            let deeper: Deeper = __safeDI_deeper_(up: up.deeper_thingBuilder(SafeDIScope_Gadget.DefaultWidget_Scope.deeper_thingBuilder_Values()))
			            return DefaultWidget(deeper: deeper)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_deeper_(up: __safeDI_Feature_Deeper.__safeDI_ThingCarrier<SafeDIScope_Gadget.DefaultThing_Scope.__safeDI_Builder<any Gadget>>) -> Deeper {
			            _ = Deeper.__safeDI_Deeper_4ED380DBC49FD0F2.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Deeper(__safeDI_thingBuilder: __safeDI_thingBuilder_(up: up))
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_thingBuilder_(up: __safeDI_Feature_Deeper.__safeDI_ThingCarrier<SafeDIScope_Gadget.DefaultThing_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Deeper.__safeDI_ThingCarrier<any Thing> {
			            .init(thing: { __safeDI_thing_(up: up.thing()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_thing_(up: SafeDIScope_Gadget.DefaultThing_Scope.__safeDI_Builder<any Gadget>) -> DefaultThing {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultThing_Scope.gadget_Values())
			            return DefaultThing(gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_97C48F998EACE06E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up), __safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up_above))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()), up_above: __safeDI_gadgetSendableBuilder.inner_serviceSendableBuilder(SafeDISendableScope_Gadget.inner_serviceSendableBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_0A80218E74BBF3CF {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			    .init(panel: __safeDI_level_Inner_CD25C9E0542C74AA(__safeDI_placeBuilder: { __safeDI_placeBuilder() }))
			}

			nonisolated func __safeDI_level_Inner_CD25C9E0542C74AA<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Deep_17302AD727CF2CF3<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<__safeDI_Built> {
			    .init(widget: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Deeper_E224DE10942EFEF0<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Deeper.__safeDI_ThingCarrier<__safeDI_Built> {
			    .init(thing: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_B5DE6097F33ED541<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			    .init(screenBuilder: { __safeDI_level_Inner_10C866D383716ABD(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }) })
			}

			nonisolated func __safeDI_level_Inner_10C866D383716ABD<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(panel: { values_id in __safeDI_level_Inner_1AF53D66BF97AE2B(__safeDI_placeBuilder: { __safeDI_placeBuilder(values_id) }) })
			}

			nonisolated func __safeDI_level_Inner_1AF53D66BF97AE2B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Deep_3C011109595177C4<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<__safeDI_Built> {
			    .init(widget: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Deeper_09E4FED25F1CE7F9<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Deeper.__safeDI_ThingCarrier<__safeDI_Built> {
			    .init(thing: { __safeDI_placeBuilder() })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) })
			        }
			        func __safeDI_inner_serviceBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(deep_widgetBuilder: { _ in __safeDI_level_Deep_17302AD727CF2CF3(__safeDI_placeBuilder: { __safeDI_deep_widgetBuilder() }) })
			        }
			        func __safeDI_deep_widgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget> {
			            .init(deeper_thingBuilder: { _ in __safeDI_level_Deeper_E224DE10942EFEF0(__safeDI_placeBuilder: { __safeDI_deeper_thingBuilder() }) })
			        }
			        func __safeDI_deeper_thingBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultThing_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: nil) })
			        }
			        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Middle_Outer.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceSendableBuilder: { _ in __safeDI_level_Inner_B5DE6097F33ED541(__safeDI_placeBuilder: { id in __safeDI_inner_serviceSendableBuilder(id: id) }) })
			        }
			        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(deep_widgetBuilder: { _ in __safeDI_level_Deep_3C011109595177C4(__safeDI_placeBuilder: { __safeDI_deep_widgetBuilder_(id: id) }) })
			        }
			        @Sendable nonisolated func __safeDI_deep_widgetBuilder_(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget> {
			            .init(deeper_thingBuilder: { _ in __safeDI_level_Deeper_09E4FED25F1CE7F9(__safeDI_placeBuilder: { __safeDI_deeper_thingBuilder_(id: id) }) })
			        }
			        @Sendable nonisolated func __safeDI_deeper_thingBuilder_(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultThing_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_0A80218E74BBF3CF.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder(), __safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfFillRootAndOfNestedFill_whenBothRootEnumsReachTheirCase() async throws {
		// `DefaultService` builds a place of its own, `ownGadget`, and calls `Deep`, whose `widget` `Middle` fills with
		// `DefaultWidget`, which builds another.
		try await expectBothWaysFilled(
			Self.modules(feature: [
				"public protocol Widget: Sendable {}",
				seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let widget: any Widget"], conformances: ", Sendable"),
			],
			middle: [
				Self.fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep", "@Instantiated public let ownGadget: any Gadget"], conformances: ", Sendable"),
				Self.outer,
			]),
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {}

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct deep_widgetBuilder_Values {}

			            nonisolated public struct ownGadget_Values {
			                public let deep: Deep
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let deep_widgetBuilder: (deep_widgetBuilder_Values) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<__safeDI_Built>>
			                public let ownGadget: (ownGadget_Values) -> __safeDI_Built

			                public init(deep_widgetBuilder: @escaping (deep_widgetBuilder_Values) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<__safeDI_Built>>, ownGadget: @escaping (ownGadget_Values) -> __safeDI_Built) {
			                    self.deep_widgetBuilder = deep_widgetBuilder
			                    self.ownGadget = ownGadget
			                }
			            }
			        }

			        nonisolated public enum DefaultWidget_Scope {
			            nonisolated public struct gadget_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let gadget: (gadget_Values) -> __safeDI_Built

			                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
			                    self.gadget = gadget
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Gadget {
			        nonisolated public struct inner_serviceSendableBuilder_Values: Sendable { public init() {} }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let inner_serviceSendableBuilder: @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceSendableBuilder: @escaping @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceSendableBuilder = inner_serviceSendableBuilder
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>, __safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(panel: __safeDI_panel(up: up.panel))
			        }
			        @inline(never) func __safeDI_panel(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let deep: Deep = __safeDI_deep(up: up.deep_widgetBuilder(SafeDIScope_Gadget.DefaultService_Scope.deep_widgetBuilder_Values()))
			            let ownGadget: any Gadget = up.ownGadget(SafeDIScope_Gadget.DefaultService_Scope.ownGadget_Values(deep: deep))
			            return DefaultService(deep: deep, ownGadget: ownGadget)
			        }
			        @inline(never) func __safeDI_deep(up: __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>>) -> Deep {
			            _ = Deep.__safeDI_Deep_561EF2887620A979.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Deep(__safeDI_widgetBuilder: __safeDI_widgetBuilder(up: up))
			        }
			        @inline(never) func __safeDI_widgetBuilder(up: __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<any Widget> {
			            .init(widget: { __safeDI_widget(up: up.widget()) })
			        }
			        @inline(never) func __safeDI_widget(up: SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>) -> DefaultWidget {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultWidget_Scope.gadget_Values())
			            return DefaultWidget(gadget: gadget)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<any Service> {
			            .init(screenBuilder: { __safeDI_screenBuilder(up: up.screenBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(panel: { values_id in __safeDI_panel_(up: up.panel(values_id)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_panel_(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service_(up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let deep: Deep = __safeDI_deep_(up: up.deep_widgetBuilder(SafeDIScope_Gadget.DefaultService_Scope.deep_widgetBuilder_Values()))
			            let ownGadget: any Gadget = up.ownGadget(SafeDIScope_Gadget.DefaultService_Scope.ownGadget_Values(deep: deep))
			            return DefaultService(deep: deep, ownGadget: ownGadget)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_deep_(up: __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>>) -> Deep {
			            _ = Deep.__safeDI_Deep_561EF2887620A979.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Deep(__safeDI_widgetBuilder: __safeDI_widgetBuilder_(up: up))
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_widgetBuilder_(up: __safeDI_Feature_Deep.__safeDI_WidgetCarrier<SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<any Widget> {
			            .init(widget: { __safeDI_widget_(up: up.widget()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_widget_(up: SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget>) -> DefaultWidget {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultWidget_Scope.gadget_Values())
			            return DefaultWidget(gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_97C48F998EACE06E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up), __safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up_above))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()), up_above: __safeDI_gadgetSendableBuilder.inner_serviceSendableBuilder(SafeDISendableScope_Gadget.inner_serviceSendableBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_7227DDEC85B76374 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			    .init(panel: __safeDI_level_Inner_CD25C9E0542C74AA(__safeDI_placeBuilder: { __safeDI_placeBuilder() }))
			}

			nonisolated func __safeDI_level_Inner_CD25C9E0542C74AA<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Deep_17302AD727CF2CF3<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<__safeDI_Built> {
			    .init(widget: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_B5DE6097F33ED541<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			    .init(screenBuilder: { __safeDI_level_Inner_10C866D383716ABD(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }) })
			}

			nonisolated func __safeDI_level_Inner_10C866D383716ABD<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(panel: { values_id in __safeDI_level_Inner_1AF53D66BF97AE2B(__safeDI_placeBuilder: { __safeDI_placeBuilder(values_id) }) })
			}

			nonisolated func __safeDI_level_Inner_1AF53D66BF97AE2B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Deep_3C011109595177C4<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<__safeDI_Built> {
			    .init(widget: { __safeDI_placeBuilder() })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) })
			        }
			        func __safeDI_inner_serviceBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(deep_widgetBuilder: { _ in __safeDI_level_Deep_17302AD727CF2CF3(__safeDI_placeBuilder: { __safeDI_deep_widgetBuilder() }) }, ownGadget: { values in LiveGadget(id: nil) })
			        }
			        func __safeDI_deep_widgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: nil) })
			        }
			        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Middle_Outer.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceSendableBuilder: { _ in __safeDI_level_Inner_B5DE6097F33ED541(__safeDI_placeBuilder: { id in __safeDI_inner_serviceSendableBuilder(id: id) }) })
			        }
			        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(deep_widgetBuilder: { _ in __safeDI_level_Deep_3C011109595177C4(__safeDI_placeBuilder: { __safeDI_deep_widgetBuilder_(id: id) }) }, ownGadget: { values in LiveGadget(id: id) })
			        }
			        @Sendable nonisolated func __safeDI_deep_widgetBuilder_(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultWidget_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_7227DDEC85B76374.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder(), __safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlacePassedUpTwoSeamsDeep_whenBothRootEnumsReachFill() async throws {
		// `DefaultService` calls `Deep`, whose `widget` `Feature` fills with `SeamWidget`, a seam whose `gadget` only `App` can fill:
		// `Deep` passes it up, and so does the call.
		try await expectBothWaysFilled(
			Self.modules(feature: [
				"public protocol Widget: Sendable {}",
				seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Received(onlyIfAvailable: true) public let id: Int?", "@Instantiated public let widget: any Widget"], conformances: ", Sendable"),
				seamFixtureType(named: "SeamWidget", isSeam: true, declarations: ["@Received(onlyIfAvailable: true) public let id: Int?", "@Instantiated public let gadget: any Gadget"], conformances: ", Widget, Sendable")
					.replacingOccurrences(of: "@Instantiable(generateDependencyTree: true)\n", with: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Widget.self])\n"),
			],
			middle: [
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep"], conformances: ", Sendable"),
				Self.outer,
			]),
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {
			            public var id: Int? { __safeDI_id.instance }
			            public let __safeDI_id: SendableLazilyInstantiated<Int?>

			            init(id: SendableLazilyInstantiated<Int?>) {
			                __safeDI_id = id
			            }
			        }

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct deep_Values: Sendable {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let deep: (deep_Values) -> __safeDI_Feature_Deep.__safeDI_GadgetCarrier<__safeDI_Built>

			                public init(deep: @escaping (deep_Values) -> __safeDI_Feature_Deep.__safeDI_GadgetCarrier<__safeDI_Built>) {
			                    self.deep = deep
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Gadget {
			        nonisolated public struct inner_serviceSendableBuilder_Values: Sendable { public init() {} }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let inner_serviceSendableBuilder: @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceSendableBuilder: @escaping @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceSendableBuilder = inner_serviceSendableBuilder
			            }
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_id: @autoclosure @escaping @Sendable () -> Int?, __safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>, __safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget>) {
			        let id = SendableLazilyInstantiated<Int?>(__safeDI_id)
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(panel: __safeDI_panel(up: up.panel))
			        }
			        @inline(never) func __safeDI_panel(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let deep: Deep = __safeDI_deep(up: up.deep(SafeDIScope_Gadget.DefaultService_Scope.deep_Values()))
			            return DefaultService(deep: deep)
			        }
			        @inline(never) func __safeDI_deep(up: __safeDI_Feature_Deep.__safeDI_GadgetCarrier<any Gadget>) -> Deep {
			            _ = Deep.__safeDI_Deep_DA89FE26BCB2C666.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Deep(__safeDI_id: id.instance, __safeDI_gadgetBuilder: up)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<any Service> {
			            .init(screenBuilder: { __safeDI_screenBuilder(up: up.screenBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(panel: { values_id in __safeDI_panel_(id: values_id, up: up.panel(values_id)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_panel_(id: Int?, up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service_(id: id, up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(id: Int?, up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let deep: Deep = __safeDI_deep_(id: id, up: up.deep(SafeDIScope_Gadget.DefaultService_Scope.deep_Values()))
			            return DefaultService(deep: deep)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_deep_(id: Int?, up: __safeDI_Feature_Deep.__safeDI_GadgetCarrier<any Gadget>) -> Deep {
			            _ = Deep.__safeDI_Deep_DA89FE26BCB2C666.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Deep(__safeDI_id: id, __safeDI_gadgetBuilder: up)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_97C48F998EACE06E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up), __safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up_above))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values(id: id)), up_above: __safeDI_gadgetSendableBuilder.inner_serviceSendableBuilder(SafeDISendableScope_Gadget.inner_serviceSendableBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_286B741FCF50AA81 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			    .init(panel: __safeDI_level_Inner_CD25C9E0542C74AA(__safeDI_placeBuilder: { __safeDI_placeBuilder() }))
			}

			nonisolated func __safeDI_level_Inner_CD25C9E0542C74AA<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_B5DE6097F33ED541<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			    .init(screenBuilder: { __safeDI_level_Inner_10C866D383716ABD(__safeDI_placeBuilder: { __safeDI_placeBuilder() }) })
			}

			nonisolated func __safeDI_level_Inner_10C866D383716ABD<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(panel: { values_id in __safeDI_level_Inner_1AF53D66BF97AE2B(__safeDI_placeBuilder: { __safeDI_placeBuilder() }) })
			}

			nonisolated func __safeDI_level_Inner_1AF53D66BF97AE2B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { values in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) })
			        }
			        func __safeDI_inner_serviceBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(deep: { _ in __safeDI_deep() })
			        }
			        func __safeDI_deep() -> __safeDI_Feature_Deep.__safeDI_GadgetCarrier<any Gadget> {
			            .init(widget: __safeDI_widget())
			        }
			        func __safeDI_widget() -> __safeDI_Feature_SeamWidget.__safeDI_GadgetCarrier<any Gadget> {
			            .init(gadget: { values_id in LiveGadget(id: values_id) })
			        }
			        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Middle_Outer.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceSendableBuilder: { _ in __safeDI_level_Inner_B5DE6097F33ED541(__safeDI_placeBuilder: { __safeDI_inner_serviceSendableBuilder() }) })
			        }
			        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(deep: { _ in __safeDI_deep_() })
			        }
			        @Sendable nonisolated func __safeDI_deep_() -> __safeDI_Feature_Deep.__safeDI_GadgetCarrier<any Gadget> {
			            .init(widget: __safeDI_widget_())
			        }
			        @Sendable nonisolated func __safeDI_widget_() -> __safeDI_Feature_SeamWidget.__safeDI_GadgetCarrier<any Gadget> {
			            .init(gadget: { values_id in LiveGadget(id: values_id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_286B741FCF50AA81.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_id: nil, __safeDI_gadgetBuilder: __safeDI_gadgetBuilder(), __safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlacePassedUpByFillRoot_whenFillOfBothRootEnumsIsSeam() async throws {
		// `Middle` fills `Panel`’s `service` with `SeamService`, a seam of its own whose `gadget` only `App` can fill.
		try await expectBothWaysFilled(
			Self.modules(middle: [
				Self.seamWithPlace(named: "SeamService", fulfilling: "Service"),
				Self.outer,
			]),
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {
			            public var id: Int? { __safeDI_id.instance }
			            public let __safeDI_id: SendableLazilyInstantiated<Int?>

			            init(id: SendableLazilyInstantiated<Int?>) {
			                __safeDI_id = id
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Middle_SeamService.__safeDI_GadgetCarrier<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Middle_SeamService.__safeDI_GadgetCarrier<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Gadget {
			        nonisolated public struct inner_serviceSendableBuilder_Values: Sendable { public init() {} }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let inner_serviceSendableBuilder: @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Middle_SeamService.__safeDI_GadgetCarrier<__safeDI_Built>>

			            public init(inner_serviceSendableBuilder: @escaping @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Middle_SeamService.__safeDI_GadgetCarrier<__safeDI_Built>>) {
			                self.inner_serviceSendableBuilder = inner_serviceSendableBuilder
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_id: @autoclosure @escaping @Sendable () -> Int?, __safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>, __safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget>) {
			        let id = SendableLazilyInstantiated<Int?>(__safeDI_id)
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Middle_SeamService.__safeDI_GadgetCarrier<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(panel: __safeDI_panel(up: up.panel))
			        }
			        @inline(never) func __safeDI_panel(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Middle_SeamService.__safeDI_GadgetCarrier<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: __safeDI_Middle_SeamService.__safeDI_GadgetCarrier<any Gadget>) -> SeamService {
			            _ = SeamService.__safeDI_SeamService_390DD5AD0337D3BE.self
			            return SeamService(__safeDI_id: id.instance, __safeDI_gadgetBuilder: up)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Middle_SeamService.__safeDI_GadgetCarrier<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<any Service> {
			            .init(screenBuilder: { __safeDI_screenBuilder(up: up.screenBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Middle_SeamService.__safeDI_GadgetCarrier<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(panel: { values_id in __safeDI_panel_(id: values_id, up: up.panel(values_id)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_panel_(id: Int?, up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Middle_SeamService.__safeDI_GadgetCarrier<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service_(id: id, up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(id: Int?, up: __safeDI_Middle_SeamService.__safeDI_GadgetCarrier<any Gadget>) -> SeamService {
			            _ = SeamService.__safeDI_SeamService_390DD5AD0337D3BE.self
			            return SeamService(__safeDI_id: id, __safeDI_gadgetBuilder: up)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Middle_SeamService.__safeDI_GadgetCarrier<any Gadget>>, up_above: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Middle_SeamService.__safeDI_GadgetCarrier<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_97C48F998EACE06E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up), __safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up_above))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values(id: id)), up_above: __safeDI_gadgetSendableBuilder.inner_serviceSendableBuilder(SafeDISendableScope_Gadget.inner_serviceSendableBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_CA85DB127991121F {}
			}

			extension SeamService {
			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_GadgetCarrier<__safeDI_Built> {
			        public let gadget: (Int?) -> __safeDI_Built

			        public init(gadget: @escaping (Int?) -> __safeDI_Built) {
			            self.gadget = gadget
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_id id: Int?, __safeDI_gadgetBuilder: __safeDI_GadgetCarrier<any Gadget>) {
			        let gadget: any Gadget = __safeDI_gadgetBuilder.gadget(id)
			        self.init(id: id, gadget: gadget)
			    }
			}

			public typealias __safeDI_Middle_SeamService = SeamService

			extension SeamService {
			    public enum __safeDI_SeamService_390DD5AD0337D3BE {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			    .init(panel: __safeDI_level_Inner_CD25C9E0542C74AA(__safeDI_placeBuilder: { __safeDI_placeBuilder() }))
			}

			nonisolated func __safeDI_level_Inner_CD25C9E0542C74AA<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_B5DE6097F33ED541<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			    .init(screenBuilder: { __safeDI_level_Inner_10C866D383716ABD(__safeDI_placeBuilder: { __safeDI_placeBuilder() }) })
			}

			nonisolated func __safeDI_level_Inner_10C866D383716ABD<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(panel: { values_id in __safeDI_level_Inner_1AF53D66BF97AE2B(__safeDI_placeBuilder: { __safeDI_placeBuilder() }) })
			}

			nonisolated func __safeDI_level_Inner_1AF53D66BF97AE2B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { values in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) })
			        }
			        func __safeDI_inner_serviceBuilder() -> __safeDI_Middle_SeamService.__safeDI_GadgetCarrier<any Gadget> {
			            .init(gadget: { values_id in LiveGadget(id: values_id) })
			        }
			        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Middle_Outer.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceSendableBuilder: { _ in __safeDI_level_Inner_B5DE6097F33ED541(__safeDI_placeBuilder: { __safeDI_inner_serviceSendableBuilder() }) })
			        }
			        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder() -> __safeDI_Middle_SeamService.__safeDI_GadgetCarrier<any Gadget> {
			            .init(gadget: { values_id in LiveGadget(id: values_id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_CA85DB127991121F.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_id: nil, __safeDI_gadgetBuilder: __safeDI_gadgetBuilder(), __safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlacePassedUpByNestedFillRoot_whenNestedFillOfBothRootEnumsIsSeam() async throws {
		// `DefaultService` calls `Deep`, whose `widget` `Middle` fills with `SeamWidget`, a seam of its own whose `gadget` only `App`
		// can fill.
		try await expectBothWaysFilled(
			Self.modules(feature: [
				"public protocol Widget: Sendable {}",
				seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Received(onlyIfAvailable: true) public let id: Int?", "@Instantiated public let widget: any Widget"], conformances: ", Sendable"),
			],
			middle: [
				Self.seamWithPlace(named: "SeamWidget", fulfilling: "Widget"),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep"], conformances: ", Sendable"),
				Self.outer,
			]),
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {
			            public var id: Int? { __safeDI_id.instance }
			            public let __safeDI_id: SendableLazilyInstantiated<Int?>

			            init(id: SendableLazilyInstantiated<Int?>) {
			                __safeDI_id = id
			            }
			        }

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct deep_widgetBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let deep_widgetBuilder: (deep_widgetBuilder_Values) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<__safeDI_Middle_SeamWidget.__safeDI_GadgetCarrier<__safeDI_Built>>

			                public init(deep_widgetBuilder: @escaping (deep_widgetBuilder_Values) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<__safeDI_Middle_SeamWidget.__safeDI_GadgetCarrier<__safeDI_Built>>) {
			                    self.deep_widgetBuilder = deep_widgetBuilder
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Gadget {
			        nonisolated public struct inner_serviceSendableBuilder_Values: Sendable { public init() {} }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let inner_serviceSendableBuilder: @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceSendableBuilder: @escaping @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceSendableBuilder = inner_serviceSendableBuilder
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_id: @autoclosure @escaping @Sendable () -> Int?, __safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>, __safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget>) {
			        let id = SendableLazilyInstantiated<Int?>(__safeDI_id)
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(panel: __safeDI_panel(up: up.panel))
			        }
			        @inline(never) func __safeDI_panel(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let deep: Deep = __safeDI_deep(up: up.deep_widgetBuilder(SafeDIScope_Gadget.DefaultService_Scope.deep_widgetBuilder_Values()))
			            return DefaultService(deep: deep)
			        }
			        @inline(never) func __safeDI_deep(up: __safeDI_Feature_Deep.__safeDI_WidgetCarrier<__safeDI_Middle_SeamWidget.__safeDI_GadgetCarrier<any Gadget>>) -> Deep {
			            _ = Deep.__safeDI_Deep_68DDFF2B730157C5.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Deep(__safeDI_id: id.instance, __safeDI_widgetBuilder: __safeDI_widgetBuilder(up: up))
			        }
			        @inline(never) func __safeDI_widgetBuilder(up: __safeDI_Feature_Deep.__safeDI_WidgetCarrier<__safeDI_Middle_SeamWidget.__safeDI_GadgetCarrier<any Gadget>>) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<any Widget> {
			            .init(widget: { values_id in __safeDI_widget(id: values_id, up: up.widget(values_id)) })
			        }
			        @inline(never) func __safeDI_widget(id: Int?, up: __safeDI_Middle_SeamWidget.__safeDI_GadgetCarrier<any Gadget>) -> SeamWidget {
			            _ = SeamWidget.__safeDI_SeamWidget_7D8573126393596D.self
			            return SeamWidget(__safeDI_id: id, __safeDI_gadgetBuilder: up)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<any Service> {
			            .init(screenBuilder: { __safeDI_screenBuilder(up: up.screenBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(panel: { values_id in __safeDI_panel_(id: values_id, up: up.panel(values_id)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_panel_(id: Int?, up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service_(id: id, up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(id: Int?, up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let deep: Deep = __safeDI_deep_(id: id, up: up.deep_widgetBuilder(SafeDIScope_Gadget.DefaultService_Scope.deep_widgetBuilder_Values()))
			            return DefaultService(deep: deep)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_deep_(id: Int?, up: __safeDI_Feature_Deep.__safeDI_WidgetCarrier<__safeDI_Middle_SeamWidget.__safeDI_GadgetCarrier<any Gadget>>) -> Deep {
			            _ = Deep.__safeDI_Deep_68DDFF2B730157C5.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Deep(__safeDI_id: id, __safeDI_widgetBuilder: __safeDI_widgetBuilder_(up: up))
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_widgetBuilder_(up: __safeDI_Feature_Deep.__safeDI_WidgetCarrier<__safeDI_Middle_SeamWidget.__safeDI_GadgetCarrier<any Gadget>>) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<any Widget> {
			            .init(widget: { values_id in __safeDI_widget_(id: values_id, up: up.widget(values_id)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_widget_(id: Int?, up: __safeDI_Middle_SeamWidget.__safeDI_GadgetCarrier<any Gadget>) -> SeamWidget {
			            _ = SeamWidget.__safeDI_SeamWidget_7D8573126393596D.self
			            return SeamWidget(__safeDI_id: id, __safeDI_gadgetBuilder: up)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_97C48F998EACE06E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up), __safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up_above))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values(id: id)), up_above: __safeDI_gadgetSendableBuilder.inner_serviceSendableBuilder(SafeDISendableScope_Gadget.inner_serviceSendableBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_415BE5028C89BDF5 {}
			}

			extension SeamWidget {
			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_GadgetCarrier<__safeDI_Built> {
			        public let gadget: (Int?) -> __safeDI_Built

			        public init(gadget: @escaping (Int?) -> __safeDI_Built) {
			            self.gadget = gadget
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_id id: Int?, __safeDI_gadgetBuilder: __safeDI_GadgetCarrier<any Gadget>) {
			        let gadget: any Gadget = __safeDI_gadgetBuilder.gadget(id)
			        self.init(id: id, gadget: gadget)
			    }
			}

			public typealias __safeDI_Middle_SeamWidget = SeamWidget

			extension SeamWidget {
			    public enum __safeDI_SeamWidget_7D8573126393596D {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			    .init(panel: __safeDI_level_Inner_CD25C9E0542C74AA(__safeDI_placeBuilder: { __safeDI_placeBuilder() }))
			}

			nonisolated func __safeDI_level_Inner_CD25C9E0542C74AA<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Deep_17302AD727CF2CF3<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<__safeDI_Built> {
			    .init(widget: { values_id in __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_B5DE6097F33ED541<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			    .init(screenBuilder: { __safeDI_level_Inner_10C866D383716ABD(__safeDI_placeBuilder: { __safeDI_placeBuilder() }) })
			}

			nonisolated func __safeDI_level_Inner_10C866D383716ABD<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(panel: { values_id in __safeDI_level_Inner_1AF53D66BF97AE2B(__safeDI_placeBuilder: { __safeDI_placeBuilder() }) })
			}

			nonisolated func __safeDI_level_Inner_1AF53D66BF97AE2B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Deep_3C011109595177C4<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Deep.__safeDI_WidgetCarrier<__safeDI_Built> {
			    .init(widget: { values_id in __safeDI_placeBuilder() })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { values in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) })
			        }
			        func __safeDI_inner_serviceBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(deep_widgetBuilder: { _ in __safeDI_level_Deep_17302AD727CF2CF3(__safeDI_placeBuilder: { __safeDI_deep_widgetBuilder() }) })
			        }
			        func __safeDI_deep_widgetBuilder() -> __safeDI_Middle_SeamWidget.__safeDI_GadgetCarrier<any Gadget> {
			            .init(gadget: { values_id in LiveGadget(id: values_id) })
			        }
			        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Middle_Outer.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceSendableBuilder: { _ in __safeDI_level_Inner_B5DE6097F33ED541(__safeDI_placeBuilder: { __safeDI_inner_serviceSendableBuilder() }) })
			        }
			        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(deep_widgetBuilder: { _ in __safeDI_level_Deep_3C011109595177C4(__safeDI_placeBuilder: { __safeDI_deep_widgetBuilder_() }) })
			        }
			        @Sendable nonisolated func __safeDI_deep_widgetBuilder_() -> __safeDI_Middle_SeamWidget.__safeDI_GadgetCarrier<any Gadget> {
			            .init(gadget: { values_id in LiveGadget(id: values_id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_415BE5028C89BDF5.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_id: nil, __safeDI_gadgetBuilder: __safeDI_gadgetBuilder(), __safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}
			""",
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnreachableValue_whenSeamThatFillOfBothRootEnumsCallsDoesNotReceiveIt(reversesInner: Bool) async {
		// `Deep` passes its `gadget` up without receiving `id`, so nothing could tell `Screen`’s way from the one that has no `id`.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGadget.swift"]):10:5: error: `LiveGadget` receives `id: Int?`, which `Screen` builds above `Outer`’s call of `Deep`, but `Outer` passes the builder for `Deep`’s `gadget: any Gadget` (`gadget` of `gadgetBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received(onlyIfAvailable: true) let id: Int?` on `Deep`, so SafeDI hands it to the builder, or move `LiveGadget` to module `Middle` or a module that `Middle` lists among its SafeDI dependencies, so `Outer` fills the builder itself.
			\(fixtures["Feature"]!["Screen.swift"]):8:5: note: `Screen` declares `id: Int` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					reversesInner: reversesInner,
					feature: [seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable")],
					middle: [
						Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep"], conformances: ", Sendable"),
						Self.outer,
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Growth

	/// `Middle` fills each `Inner`’s place with a type that calls the next `Inner`, and each builds its place both inside and outside a
	/// `@Sendable` function. The ways to the last place double with each, and what `generate` walks must not.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksScopesInProportionToNestedFills_whenEachIsReachedBothWays() async throws {
		var steps = [Int]()
		for count in [4, 8, 12] {
			let work = GenerationWorkTotals()
			let feature = (0..<count).flatMap { index in
				[
					"public protocol Service\(index): Sendable {}",
					seamFixtureType(named: "Panel\(index)", declarations: ["@Instantiated public let service: any Service\(index)"], conformances: ", Sendable"),
					seamFixtureType(named: "Screen\(index)", declarations: ["@Instantiated public let panel: Panel\(index)"], conformances: ", Sendable"),
					seamFixtureType(named: "Inner\(index)", isSeam: true, declarations: ["@Instantiated public let panel: Panel\(index)", "@Instantiated public let screenBuilder: SendableInstantiator<Screen\(index)>"], conformances: ", Sendable"),
				]
			}
			let middle = (0..<count).map { index in
				Self.fulfillingType(named: "DefaultService\(index)", fulfilling: "Service\(index)", declarations: [index + 1 < count ? "@Instantiated public let inner: Inner\(index + 1)" : "@Instantiated public let gadget: any Gadget"], conformances: ", Sendable")
			}
			let modules = Self.modules(feature: feature, middle: middle + [
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner0"], conformances: ", Sendable"),
			])
			try await GenerationWork.$observer.withValue(work.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .walkingTreeForBuilders ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [438, 838, 1_238])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `modules` to generate `expectedMiddle` and `expectedApp`, and to give the values of the same tree built inline.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectBothWaysFilled(
		_ modules: [ModuleFixture],
		expectedMiddle: String,
		expectedApp: String,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		#expect(output.modules["Middle"]?.generatedFiles["Middle.swift"] == generatedFileHeader + expectedMiddle, sourceLocation: sourceLocation)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + expectedApp, sourceLocation: sourceLocation)
		guard compileVerificationIsEnabled else { return }
		let inlineModules = modules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: inlineFixture($0.swiftFileContent.map { $0.replacingOccurrences(of: "generateDependencyTree: true, ", with: "") }), dependencies: $0.dependencies) }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate(7)")],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	/// `Outer`, a seam of `Middle` that calls `Inner`.
	private static let outer = seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"], conformances: ", Sendable")

	private static func fulfillingType(named name: String, fulfilling fulfilledType: String, declarations: [String], conformances: String = "") -> String {
		seamFixtureType(named: name, declarations: declarations, conformances: ", \(fulfilledType)\(conformances)")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilledType).self])\n")
	}

	/// A seam named `name` that fulfills `fulfilledType` and instantiates `gadget: any Gadget`, which only `App` can fill,
	/// and receives the `id` that `LiveGadget` reads.
	private static func seamWithPlace(named name: String, fulfilling fulfilledType: String) -> String {
		seamFixtureType(named: name, isSeam: true, declarations: ["@Received(onlyIfAvailable: true) public let id: Int?", "@Instantiated public let gadget: any Gadget"], conformances: ", \(fulfilledType), Sendable")
			.replacingOccurrences(of: "@Instantiable(generateDependencyTree: true)\n", with: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [\(fulfilledType).self])\n")
	}

	/// `Feature`, which declares `Inner`, a seam that builds `Panel`, whose `service` is a hole (or those `panelDeclarations`
	/// declare), at its root and inside the
	/// `@Sendable` function of its `screenBuilder`, so both of `Inner`'s root enums reach `Panel_Scope.service`, and
	/// `feature`; `Middle`, which declares `middle`; and `App`, which fills `Gadget` and declares the root. `Inner` declares
	/// its `screenBuilder` first where `reversesInner`.
	private static func modules(reversesInner: Bool = false, panelDeclarations: [String] = ["@Instantiated public let service: any Service"], feature: [String] = [], middle: [String]) -> [ModuleFixture] {
		let innerDeclarations = ["@Instantiated public let panel: Panel", "@Instantiated public let screenBuilder: SendableInstantiator<Screen>"]
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Service: Sendable {}\npublic protocol Gadget: Sendable {}",
				seamFixtureType(named: "Panel", declarations: panelDeclarations, conformances: ", Sendable"),
				seamFixtureType(named: "Screen", declarations: ["@Forwarded public let id: Int", "@Instantiated public let panel: Panel"], conformances: ", Sendable"),
				seamFixtureType(named: "Inner", isSeam: true, declarations: reversesInner ? innerDeclarations.reversed() : innerDeclarations, conformances: ", Sendable"),
			] + feature),
			ModuleFixture(name: "Middle", packageName: "Other", swiftFileContent: middle.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received(onlyIfAvailable: true) public let id: Int?"], conformances: ", Sendable"),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"], conformances: ", Sendable"),
			].map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
	}
}
