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

/// A place inside a fill: `Outer` fills `Inner`'s hole with a type whose tree holds a hole `Outer` cannot fill. `Outer`'s
/// enum has one case per call and builder filled, `<call>_<builder>`, holding `Outer`'s level, the scope value `Inner`
/// handed the fill, and the enum of the type the fill builds, nested by type; a fill `App` generates for the place reads a
/// value `Inner`'s levels hold through one reader per enum of `Inner`'s that leads to it, and the value `Outer`'s levels,
/// or its own scope, hold where a route of `Inner`'s holds none. Each test compiles every module and compares the values
/// the seams build with those of the same graph built inline.
struct SafeDIToolSeamPlaceInsideFillTests: ~Copyable {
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
	mutating func generate_nestsPlaceInsideFillByType_whenOuterFillsInnersHoleWithTypeHoldingHoleItCannotFill() async throws {
		// The design's example. `Inner` builds `service` at its root and in the `Screen` its `screenBuilder` builds, which
		// forwards `id`. `Outer` fills both with `DefaultService`, whose `gadget` only `App` can build: one case of
		// `Outer`'s root, `inner_serviceBuilder`, holds `Outer`'s level, `Inner`'s scope, and `DefaultService_Scope`. `App`'s
		// `LiveGadget` reads `id`, which only the `screenBuilder` route of `Inner`'s holds: the reader finds it there, and the
		// root dispatcher passes `nil`, as inline, on the other.
		try await expectPlaceInsideFill(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"]),
			middle: [
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: []),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"]),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let tag: Tag", "@Received(onlyIfAvailable: true) public let id: Int?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate(7)")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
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

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>) {
			        let tag = Tag()
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(screenBuilder: __safeDI_screenBuilder(up: up.screenBuilder), service: { values_screenBuilder in __safeDI_service(up: up.service(values_screenBuilder)) })
			        }
			        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(service: { values_id in __safeDI_service(up: up.service(values_id)) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_C5CF4A1EC903198D.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values(tag: tag)))
			        self.init(tag: tag, inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_3FF816B8F02AA356 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			import class Middle.Tag
			#endif

			nonisolated func __safeDI_level_Inner_854002DF73AFAA3C<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(service: { values_id in __safeDI_placeBuilder(values_id) })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { values in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { [values_tag = values.tag] id in __safeDI_inner_serviceBuilder_(tag: values_tag, id: id) }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			            .init(screenBuilder: __safeDI_level_Inner_854002DF73AFAA3C(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }), service: { values_screenBuilder in __safeDI_placeBuilder(nil) })
			        }
			        func __safeDI_inner_serviceBuilder_(tag: Tag, id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(tag: tag, id: id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_3FF816B8F02AA356.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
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
	mutating func generate_entersOneFillAtOneLevelFromEachCall_whenOuterCallsInnerByValueAndThroughInstantiator() async throws {
		// `Outer` calls `Inner` twice, as `inner` and through `innerBuilder`, and fills `Inner`'s `service` with
		// `DefaultService` on both calls, whose `gadget` only `App` can build. The facts reach that fill once, from the first
		// call: the second call enters it at the same level, so the place's routes through either call are assembled.
		try await expectPlaceInsideFill(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"]),
			middle: [
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: []),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"]),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let innerBuilder: Instantiator<Inner>", "@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let tag: Tag", "@Received(onlyIfAvailable: true) public let id: Int?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate(7)"), DifferentialValueProbe("Root().outer.innerBuilder.instantiate().screenBuilder.instantiate(8)")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct innerBuilder_serviceBuilder_Values {
			            public let tag: Tag
			        }

			        nonisolated public struct inner_serviceBuilder_Values {
			            public let tag: Tag
			            public let innerBuilder: Instantiator<Inner>
			        }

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
			            public let innerBuilder_serviceBuilder: (innerBuilder_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(innerBuilder_serviceBuilder: @escaping (innerBuilder_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>, inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.innerBuilder_serviceBuilder = innerBuilder_serviceBuilder
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>) {
			        let tag = Tag()
			        @inline(never) func __safeDI_innerBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_C5CF4A1EC903198D.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(screenBuilder: __safeDI_screenBuilder(up: up.screenBuilder), service: { values_screenBuilder in __safeDI_service(up: up.service(values_screenBuilder)) })
			        }
			        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(service: { values_id in __safeDI_service(up: up.service(values_id)) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        let __safeDI_gadgetBuilder_innerBuilder_serviceBuilder = __safeDI_gadgetBuilder.innerBuilder_serviceBuilder(SafeDIScope_Gadget.innerBuilder_serviceBuilder_Values(tag: tag))
			        let innerBuilder = Instantiator<Inner> {
			            __safeDI_innerBuilder(up: __safeDI_gadgetBuilder_innerBuilder_serviceBuilder)
			        }
			        let inner: Inner = __safeDI_innerBuilder(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values(tag: tag, innerBuilder: innerBuilder)))
			        self.init(tag: tag, innerBuilder: innerBuilder, inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_F98CA42522AAEF43 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			import class Middle.Tag
			#endif

			nonisolated func __safeDI_level_Inner_854002DF73AFAA3C<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(service: { values_id in __safeDI_placeBuilder(values_id) })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(innerBuilder_serviceBuilder: { values in __safeDI_innerBuilder_serviceBuilder(__safeDI_placeBuilder: { [values_tag = values.tag] id in __safeDI_innerBuilder_serviceBuilder_(tag: values_tag, id: id) }) }, inner_serviceBuilder: { values in __safeDI_innerBuilder_serviceBuilder(__safeDI_placeBuilder: { [values_tag = values.tag] id in __safeDI_innerBuilder_serviceBuilder_(tag: values_tag, id: id) }) })
			        }
			        func __safeDI_innerBuilder_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			            .init(screenBuilder: __safeDI_level_Inner_854002DF73AFAA3C(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }), service: { values_screenBuilder in __safeDI_placeBuilder(nil) })
			        }
			        func __safeDI_innerBuilder_serviceBuilder_(tag: Tag, id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(tag: tag, id: id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_F98CA42522AAEF43.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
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
	mutating func generate_spellsEveryBuilderAndStructOverTheMostExplicitSpelling_whenPlacesInsideFillSpellTheirTypeWithAndWithoutAny() async throws {
		// `DefaultService` holds six places of `Gadget`: the last it declares spells `any Gadget`, the others `Gadget`. Every
		// builder, struct and level function is over `any Gadget`, the most explicit spelling, whatever the places are named:
		// each rotation of the six labels over the six declarations generates the same code once each label is read back as
		// the position of its declaration, and the guard, which hashes the labels, as one name.
		var generatedByRotation = [String]()
		for rotation in Self.sixLabels.indices {
			let labels = Array(Self.sixLabels[rotation...] + Self.sixLabels[..<rotation])
			let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(feature: Self.inner(screen: ["@Forwarded public let id: Int"]), middle: Self.middleSpellingGadgetSixWays(labels: labels), app: Self.appFillingGadget), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			var generated = ["Middle", "App"].map { output.modules[$0]?.generatedFiles["\($0).swift"] ?? "" }.joined(separator: "\n")
			for (position, label) in labels.enumerated() {
				generated = generated.replacingOccurrences(of: label, with: "place\(position)")
			}
			generatedByRotation.append(generated.replacingOccurrences(of: "__safeDI_Outer_[0-9A-F]{16}", with: "__safeDI_Outer_guard", options: .regularExpression))
		}
		#expect(Set(generatedByRotation).count == 1)
		try await expectPlaceInsideFill(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"]),
			middle: Self.middleSpellingGadgetSixWays(labels: Self.sixLabels),
			app: Self.appFillingGadget,
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate(7)")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {}

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct uniform_Values {}

			            nonisolated public struct victor_Values {
			                public let uniform: Gadget
			            }

			            nonisolated public struct whiskey_Values {
			                public let uniform: Gadget
			                public let victor: Gadget
			            }

			            nonisolated public struct xray_Values {
			                public let uniform: Gadget
			                public let victor: Gadget
			                public let whiskey: Gadget
			            }

			            nonisolated public struct yankee_Values {
			                public let uniform: Gadget
			                public let victor: Gadget
			                public let whiskey: Gadget
			                public let xray: Gadget
			            }

			            nonisolated public struct zulu_Values {
			                public let uniform: Gadget
			                public let victor: Gadget
			                public let whiskey: Gadget
			                public let xray: Gadget
			                public let yankee: Gadget
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let uniform: (uniform_Values) -> __safeDI_Built
			                public let victor: (victor_Values) -> __safeDI_Built
			                public let whiskey: (whiskey_Values) -> __safeDI_Built
			                public let xray: (xray_Values) -> __safeDI_Built
			                public let yankee: (yankee_Values) -> __safeDI_Built
			                public let zulu: (zulu_Values) -> __safeDI_Built

			                public init(uniform: @escaping (uniform_Values) -> __safeDI_Built, victor: @escaping (victor_Values) -> __safeDI_Built, whiskey: @escaping (whiskey_Values) -> __safeDI_Built, xray: @escaping (xray_Values) -> __safeDI_Built, yankee: @escaping (yankee_Values) -> __safeDI_Built, zulu: @escaping (zulu_Values) -> __safeDI_Built) {
			                    self.uniform = uniform
			                    self.victor = victor
			                    self.whiskey = whiskey
			                    self.xray = xray
			                    self.yankee = yankee
			                    self.zulu = zulu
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

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(screenBuilder: __safeDI_screenBuilder(up: up.screenBuilder), service: { values_screenBuilder in __safeDI_service(up: up.service(values_screenBuilder)) })
			        }
			        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(service: { values_id in __safeDI_service(up: up.service(values_id)) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let uniform: Gadget = up.uniform(SafeDIScope_Gadget.DefaultService_Scope.uniform_Values())
			            let victor: Gadget = up.victor(SafeDIScope_Gadget.DefaultService_Scope.victor_Values(uniform: uniform))
			            let whiskey: Gadget = up.whiskey(SafeDIScope_Gadget.DefaultService_Scope.whiskey_Values(uniform: uniform, victor: victor))
			            let xray: Gadget = up.xray(SafeDIScope_Gadget.DefaultService_Scope.xray_Values(uniform: uniform, victor: victor, whiskey: whiskey))
			            let yankee: Gadget = up.yankee(SafeDIScope_Gadget.DefaultService_Scope.yankee_Values(uniform: uniform, victor: victor, whiskey: whiskey, xray: xray))
			            let zulu: any Gadget = up.zulu(SafeDIScope_Gadget.DefaultService_Scope.zulu_Values(uniform: uniform, victor: victor, whiskey: whiskey, xray: xray, yankee: yankee))
			            return DefaultService(uniform: uniform, victor: victor, whiskey: whiskey, xray: xray, yankee: yankee, zulu: zulu)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_C5CF4A1EC903198D.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_CED265E91827AB4A {}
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
			    .init(screenBuilder: __safeDI_level_Inner_854002DF73AFAA3C(__safeDI_placeBuilder: { __safeDI_placeBuilder() }), service: { values_screenBuilder in __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_854002DF73AFAA3C<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(service: { values_id in __safeDI_placeBuilder() })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) })
			        }
			        func __safeDI_inner_serviceBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(uniform: { _ in LiveGadget() }, victor: { values in LiveGadget() }, whiskey: { values in LiveGadget() }, xray: { values in LiveGadget() }, yankee: { values in LiveGadget() }, zulu: { values in LiveGadget() })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_CED265E91827AB4A.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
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
	mutating func generate_nestsEachTypeInsideFillByType_whenPlaceIsTwoTypesDeepInsideFill() async throws {
		// `DefaultService` builds `tool`, then `widget`, whose `Widget` builds `gadget`: `DefaultService_Scope`'s case
		// `widget` carries `tool` and holds `Widget_Scope`. `LiveGadget` reads `tool` from that level, `tag` from `Outer`'s,
		// and `id` through the reader of `Inner`'s.
		try await expectPlaceInsideFill(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"]),
			middle: [
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Tool", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Widget", declarations: ["@Instantiated public let gadget: any Gadget"]),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let tool: Tool", "@Instantiated public let widget: Widget"]),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let tag: Tag", "@Received public let tool: Tool", "@Received(onlyIfAvailable: true) public let id: Int?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate(3)")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {
			            public let tag: Tag
			        }

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct widget_Values {
			                public let tool: Tool
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let widget: (widget_Values) -> SafeDIScope_Gadget.Widget_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(widget: @escaping (widget_Values) -> SafeDIScope_Gadget.Widget_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.widget = widget
			                }
			            }
			        }

			        nonisolated public enum Widget_Scope {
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

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>) {
			        let tag = Tag()
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(screenBuilder: __safeDI_screenBuilder(up: up.screenBuilder), service: { values_screenBuilder in __safeDI_service(up: up.service(values_screenBuilder)) })
			        }
			        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(service: { values_id in __safeDI_service(up: up.service(values_id)) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let tool = Tool()
			            let widget: Widget = __safeDI_widget(up: up.widget(SafeDIScope_Gadget.DefaultService_Scope.widget_Values(tool: tool)))
			            return DefaultService(tool: tool, widget: widget)
			        }
			        @inline(never) func __safeDI_widget(up: SafeDIScope_Gadget.Widget_Scope.__safeDI_Builder<any Gadget>) -> Widget {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.Widget_Scope.gadget_Values())
			            return Widget(gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_C5CF4A1EC903198D.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values(tag: tag)))
			        self.init(tag: tag, inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_908A2AF9AE3F249D {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			import class Middle.Tag
			import class Middle.Tool
			#endif

			nonisolated func __safeDI_level_Inner_854002DF73AFAA3C<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(service: { values_id in __safeDI_placeBuilder(values_id) })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { values in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { [values_tag = values.tag] id in __safeDI_inner_serviceBuilder_(tag: values_tag, id: id) }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			            .init(screenBuilder: __safeDI_level_Inner_854002DF73AFAA3C(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }), service: { values_screenBuilder in __safeDI_placeBuilder(nil) })
			        }
			        func __safeDI_inner_serviceBuilder_(tag: Tag, id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(widget: { values in __safeDI_widget(tag: tag, tool: values.tool, id: id) })
			        }
			        func __safeDI_widget(tag: Tag, tool: Tool, id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.Widget_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(tag: tag, tool: tool, id: id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_908A2AF9AE3F249D.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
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
	mutating func generate_holdsCallsCaseInFulfillersEnum_whenPlaceIsInsideFillOfCallInsideFill() async throws {
		// `DefaultService`, which fills `Inner`'s hole, calls `Part`'s seam `Holder`, whose hole `Outer` fills with
		// `DefaultPart`, whose `gadget` only `App` can build: `DefaultService_Scope` has the case `holder_partBuilder`, which
		// holds `Holder`'s scope and `DefaultPart_Scope`. `LiveGadget` reads `label` through the reader of `Holder`'s levels
		// and `id` through the reader of `Inner`'s.
		try await expectPlaceInsideFill(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"]) + [
				"public protocol Part {}",
				seamFixtureType(named: "Label", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Holder", isSeam: true, declarations: ["@Instantiated public let label: Label", "@Instantiated public let part: any Part"]),
			],
			middle: [
				Self.fulfillingType(named: "DefaultPart", fulfilling: "Part", declarations: ["@Instantiated public let gadget: any Gadget"]),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let holder: Holder"]),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let label: Label", "@Received(onlyIfAvailable: true) public let id: Int?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate(5)")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {}

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct holder_partBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let holder_partBuilder: (holder_partBuilder_Values) -> __safeDI_Feature_Holder.__safeDI_PartCarrier<SafeDIScope_Gadget.DefaultPart_Scope.__safeDI_Builder<__safeDI_Built>>

			                public init(holder_partBuilder: @escaping (holder_partBuilder_Values) -> __safeDI_Feature_Holder.__safeDI_PartCarrier<SafeDIScope_Gadget.DefaultPart_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                    self.holder_partBuilder = holder_partBuilder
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

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(screenBuilder: __safeDI_screenBuilder(up: up.screenBuilder), service: { values_screenBuilder in __safeDI_service(up: up.service(values_screenBuilder)) })
			        }
			        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(service: { values_id in __safeDI_service(up: up.service(values_id)) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let holder: Holder = __safeDI_holder(up: up.holder_partBuilder(SafeDIScope_Gadget.DefaultService_Scope.holder_partBuilder_Values()))
			            return DefaultService(holder: holder)
			        }
			        @inline(never) func __safeDI_holder(up: __safeDI_Feature_Holder.__safeDI_PartCarrier<SafeDIScope_Gadget.DefaultPart_Scope.__safeDI_Builder<any Gadget>>) -> Holder {
			            _ = Holder.__safeDI_Holder_3693FA84BE06C19C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Holder(__safeDI_partBuilder: __safeDI_partBuilder(up: up))
			        }
			        @inline(never) func __safeDI_partBuilder(up: __safeDI_Feature_Holder.__safeDI_PartCarrier<SafeDIScope_Gadget.DefaultPart_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Holder.__safeDI_PartCarrier<any Part> {
			            .init(part: { values_label in __safeDI_part(up: up.part(values_label)) })
			        }
			        @inline(never) func __safeDI_part(up: SafeDIScope_Gadget.DefaultPart_Scope.__safeDI_Builder<any Gadget>) -> DefaultPart {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultPart_Scope.gadget_Values())
			            return DefaultPart(gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_C5CF4A1EC903198D.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_9E647B962487672B {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			import class Feature.Label
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_854002DF73AFAA3C<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(service: { values_id in __safeDI_placeBuilder(values_id) })
			}

			nonisolated func __safeDI_level_Holder_62BF2984379ADD15<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Label) -> __safeDI_Built) -> __safeDI_Feature_Holder.__safeDI_PartCarrier<__safeDI_Built> {
			    .init(part: { values_label in __safeDI_placeBuilder(values_label) })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { id in __safeDI_inner_serviceBuilder_(id: id) }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			            .init(screenBuilder: __safeDI_level_Inner_854002DF73AFAA3C(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }), service: { values_screenBuilder in __safeDI_placeBuilder(nil) })
			        }
			        func __safeDI_inner_serviceBuilder_(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(holder_partBuilder: { _ in __safeDI_level_Holder_62BF2984379ADD15(__safeDI_placeBuilder: { label in __safeDI_holder_partBuilder(label: label, id: id) }) })
			        }
			        func __safeDI_holder_partBuilder(label: Label, id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultPart_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(label: label, id: id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_9E647B962487672B.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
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
	mutating func generate_readsOuterLevelWhereNoInnerLevelHoldsValue_whenOneRouteOfInnersHoldsIt() async throws {
		// `Screen` forwards `session`, and `Outer` builds its own before `inner`: on the `screenBuilder` route `LiveGadget`
		// reads `Screen`'s, nearer, and on the other `Outer`'s, which `Outer`'s level carries.
		try await expectPlaceInsideFill(
			feature: [seamFixtureType(named: "Session", isFinalClass: true, declarations: [])] + Self.inner(screen: ["@Forwarded public let session: Session"]),
			middle: [
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"]),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let session: Session", "@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let session: Session"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate(Session())")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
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

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>) {
			        let session = Session()
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(screenBuilder: __safeDI_screenBuilder(up: up.screenBuilder), service: { values_screenBuilder in __safeDI_service(up: up.service(values_screenBuilder)) })
			        }
			        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(service: { values_session in __safeDI_service(up: up.service(values_session)) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_BFB299D0D3FCD981.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values(session: session)))
			        self.init(session: session, inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_08BE4F8528B74558 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			import class Feature.Session
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_854002DF73AFAA3C<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Session) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(service: { values_session in __safeDI_placeBuilder(values_session) })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { values in __safeDI_inner_serviceBuilder(session: values.session, __safeDI_placeBuilder: { session in __safeDI_inner_serviceBuilder_(session: session) }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(session: Session, __safeDI_placeBuilder: @escaping (Session) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			            .init(screenBuilder: __safeDI_level_Inner_854002DF73AFAA3C(__safeDI_placeBuilder: { session_handed in __safeDI_placeBuilder(session_handed) }), service: { values_screenBuilder in __safeDI_placeBuilder(session) })
			        }
			        func __safeDI_inner_serviceBuilder_(session: Session) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(session: session) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_08BE4F8528B74558.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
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
	mutating func generate_readsCallersDeclarationWhereNoLevelHoldsValue_whenOneRouteOfInnersHoldsIt() async throws {
		// As above, but `Outer` builds no `session`: on the `service` route no level holds it, so the root dispatcher passes
		// `Root`'s, as inline.
		try await expectPlaceInsideFill(
			feature: [seamFixtureType(named: "Session", isFinalClass: true, declarations: [])] + Self.inner(screen: ["@Forwarded public let session: Session"]),
			middle: [
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"]),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let session: Session"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let session: Session", "@Instantiated public let outer: Outer"]),
			],
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate(Session())")],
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

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(screenBuilder: __safeDI_screenBuilder(up: up.screenBuilder), service: { values_screenBuilder in __safeDI_service(up: up.service(values_screenBuilder)) })
			        }
			        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(service: { values_session in __safeDI_service(up: up.service(values_session)) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_BFB299D0D3FCD981.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_E3A1642416DBF4A5 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			import class Feature.Session
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_854002DF73AFAA3C<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Session) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(service: { values_session in __safeDI_placeBuilder(values_session) })
			}

			extension Root {
			    public init() {
			        let session = Session()
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { session_handed in __safeDI_inner_serviceBuilder_(session: session_handed) }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Session) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			            .init(screenBuilder: __safeDI_level_Inner_854002DF73AFAA3C(__safeDI_placeBuilder: { session_handed in __safeDI_placeBuilder(session_handed) }), service: { values_screenBuilder in __safeDI_placeBuilder(session) })
			        }
			        func __safeDI_inner_serviceBuilder_(session: Session) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(session: session) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_E3A1642416DBF4A5.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(session: session, outer: outer)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsInnersSendableScopeInSendableCase_whenFillOfPlaceInsideSendableFunctionHoldsPlace() async throws {
		// `Inner` builds `Screen` in a `SendableInstantiator`, so its `service` there is built by `Inner`'s `@Sendable`
		// builder and `Outer`'s fill of it is `@Sendable`: the `gadget` inside it is a case of `Outer`'s `@Sendable` enum,
		// `inner_serviceSendableBuilder`, which holds `Inner`'s `@Sendable` scope and `DefaultService_Scope`, and carries
		// no value `Outer` binds outside the fill. `LiveGadget` reads `id` through the readers of `Inner`'s `@Sendable` enum
		// and of the plain enum it holds.
		try await expectPlaceInsideFill(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"], innerScreenBuilder: "SendableInstantiator<Screen>", conformances: ", Sendable"),
			middle: [
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"], conformances: ", Sendable"),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received(onlyIfAvailable: true) public let id: Int?"], conformances: ", Sendable"),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate(7)")],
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
			            .init(service: { values_screenBuilder in __safeDI_service(up: up.service(values_screenBuilder)) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<any Service> {
			            .init(screenBuilder: { __safeDI_screenBuilder(up: up.screenBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(service: { values_id in __safeDI_service_(up: up.service(values_id)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_5772275E3504664C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up), __safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up_above))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()), up_above: __safeDI_gadgetSendableBuilder.inner_serviceSendableBuilder(SafeDISendableScope_Gadget.inner_serviceSendableBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_C67A5A3C8B8E00F3 {}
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
			    .init(service: { values_screenBuilder in __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_B5DE6097F33ED541<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			    .init(screenBuilder: { __safeDI_level_Inner_10C866D383716ABD(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }) })
			}

			nonisolated func __safeDI_level_Inner_10C866D383716ABD<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(service: { values_id in __safeDI_placeBuilder(values_id) })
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
			            _ = Outer.__safeDI_Outer_C67A5A3C8B8E00F3.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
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
	mutating func generate_handsPlaceTheValueTheFunctionWasPassed_whenPlaceInsideFillIsBeneathCycleThatTakesCycleParameter() async throws {
		// The graph fuzzer's seed 605 inside a fill, by the ruling that a place built inside a function that takes cycle
		// parameters carries that function's values, never the caller's. `DefaultService` builds `T` and `C`, each of which
		// builds the other; `T`'s `reader` receives `mark`, so the function that builds `DefaultService`'s `T` takes it,
		// while the `T` that its `C` builds reads `C`'s. `T_Scope`'s level carries `mark` bound from the parameter where the
		// function takes it, and from `C`'s where it does not.
		try await expectPlaceInsideFill(
			feature: [
				"public protocol Service {}\npublic protocol Api {}",
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let service: any Service"]),
			],
			middle: [
				seamFixtureType(named: "Mark", declarations: []),
				seamFixtureType(named: "MarkReader", declarations: ["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
				seamFixtureType(named: "T", declarations: ["@Instantiated public let reader: MarkReader", "@Instantiated public let cBuilder: Instantiator<C>", "@Instantiated public let api: any Api"]),
				seamFixtureType(named: "C", declarations: ["@Instantiated public let mark: Mark", "@Instantiated public let tBuilder: Instantiator<T>"]),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let tBuilder: Instantiator<T>", "@Instantiated public let cBuilder: Instantiator<C>"]),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [DifferentialValueProbe(
				name: "T's api at each build",
				expression: """
				{ () -> [String] in
				    let service = Root().outer.inner.service as! DefaultService
				    let t = service.tBuilder.instantiate()
				    return [t.api, t.cBuilder.instantiate().tBuilder.instantiate().api, service.cBuilder.instantiate().tBuilder.instantiate().api].map { "\\($0)" }
				}()
				""",
			)],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Api {
			        nonisolated public struct inner_serviceBuilder_Values {
			            public var mark: Mark? { __safeDI_mark.instance }
			            public let __safeDI_mark: LazilyInstantiated<Mark?>

			            init(mark: LazilyInstantiated<Mark?>) {
			                __safeDI_mark = mark
			            }
			        }

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct tBuilder_Values {}

			            nonisolated public struct cBuilder_Values {
			                public let tBuilder: Instantiator<T>
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let tBuilder: (tBuilder_Values) -> SafeDIScope_Api.T_Scope.__safeDI_Builder<__safeDI_Built>
			                public let cBuilder: (cBuilder_Values) -> SafeDIScope_Api.C_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(tBuilder: @escaping (tBuilder_Values) -> SafeDIScope_Api.T_Scope.__safeDI_Builder<__safeDI_Built>, cBuilder: @escaping (cBuilder_Values) -> SafeDIScope_Api.C_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.tBuilder = tBuilder
			                    self.cBuilder = cBuilder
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
			                public let cBuilder: (cBuilder_Values) -> SafeDIScope_Api.C_Scope.__safeDI_Builder<__safeDI_Built>
			                public let api: (api_Values) -> __safeDI_Built

			                public init(cBuilder: @escaping (cBuilder_Values) -> SafeDIScope_Api.C_Scope.__safeDI_Builder<__safeDI_Built>, api: @escaping (api_Values) -> __safeDI_Built) {
			                    self.cBuilder = cBuilder
			                    self.api = api
			                }
			            }
			        }

			        nonisolated public enum C_Scope {
			            nonisolated public struct tBuilder_Values {
			                public let mark: Mark
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let tBuilder: (tBuilder_Values) -> SafeDIScope_Api.T_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(tBuilder: @escaping (tBuilder_Values) -> SafeDIScope_Api.T_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.tBuilder = tBuilder
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Api.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Api.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }
			        }
			    }

			    // SafeDI counts `Api` as `public`: no module it reads declares it narrower. If `Api` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_mark __safeDI_mark_: @autoclosure @escaping () -> Mark?, __safeDI_apiBuilder: SafeDIScope_Api.__safeDI_Builder<any Api>) {
			        let mark = LazilyInstantiated<Mark?>(__safeDI_mark_)
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Api.DefaultService_Scope.__safeDI_Builder<any Api>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Api.DefaultService_Scope.__safeDI_Builder<any Api>) -> DefaultService {
			            let up_tBuilder = up.tBuilder(SafeDIScope_Api.DefaultService_Scope.tBuilder_Values())
			            let tBuilder = Instantiator<T> {
			                __safeDI_tBuilder(mark: { mark }, up: up_tBuilder)
			            }
			            let up_cBuilder = up.cBuilder(SafeDIScope_Api.DefaultService_Scope.cBuilder_Values(tBuilder: tBuilder))
			            let cBuilder = Instantiator<C> {
			                __safeDI_cBuilder(up: up_cBuilder)
			            }
			            return DefaultService(tBuilder: tBuilder, cBuilder: cBuilder)
			        }
			        @inline(never) func __safeDI_tBuilder(mark: @escaping () -> LazilyInstantiated<Mark?>, up: SafeDIScope_Api.T_Scope.__safeDI_Builder<any Api>) -> T {
			            let reader = MarkReader(mark: mark().instance)
			            let up_cBuilder = up.cBuilder(SafeDIScope_Api.T_Scope.cBuilder_Values(mark: mark().instance, reader: reader))
			            let cBuilder = Instantiator<C> {
			                __safeDI_cBuilder(up: up_cBuilder)
			            }
			            let api: any Api = up.api(SafeDIScope_Api.T_Scope.api_Values(mark: mark().instance, reader: reader, cBuilder: cBuilder))
			            return T(reader: reader, cBuilder: cBuilder, api: api)
			        }
			        @inline(never) func __safeDI_cBuilder(up: SafeDIScope_Api.C_Scope.__safeDI_Builder<any Api>) -> C {
			            let mark = Mark()
			            let up_tBuilder = up.tBuilder(SafeDIScope_Api.C_Scope.tBuilder_Values(mark: mark))
			            let tBuilder = Instantiator<T> {
			                __safeDI_tBuilder(mark: { LazilyInstantiated<Mark?> { mark } }, up: up_tBuilder)
			            }
			            return C(mark: mark, tBuilder: tBuilder)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Api.DefaultService_Scope.__safeDI_Builder<any Api>>) -> Inner {
			            _ = Inner.__safeDI_Inner_99BD917DA5EDFC3D.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_apiBuilder.inner_serviceBuilder(SafeDIScope_Api.inner_serviceBuilder_Values(mark: mark)))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_FE00A572427877A6 {}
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
			    .init(service: { __safeDI_placeBuilder() })
			}

			extension Root {
			    public init() {
			        func __safeDI_apiBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Api.__safeDI_Builder<any Api> {
			            .init(inner_serviceBuilder: { values in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) })
			        }
			        func __safeDI_inner_serviceBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Api.DefaultService_Scope.__safeDI_Builder<any Api> {
			            .init(tBuilder: { _ in __safeDI_tBuilder() }, cBuilder: { values in __safeDI_cBuilder() })
			        }
			        func __safeDI_tBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Api.T_Scope.__safeDI_Builder<any Api> {
			            .init(cBuilder: { values in __safeDI_cBuilder() }, api: { values in LiveApi(mark: values.mark) })
			        }
			        func __safeDI_cBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Api.C_Scope.__safeDI_Builder<any Api> {
			            .init(tBuilder: { values in __safeDI_tBuilder() })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_FE00A572427877A6.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_mark: nil, __safeDI_apiBuilder: __safeDI_apiBuilder())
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
	mutating func generate_namesCallsCaseAndInnerScopeApart_whenPlaceAndBuilderFunctionHaveTheirName() async throws {
		// `Outer`'s place `inner_serviceBuilder` keeps its label, so the case of `inner` for `serviceBuilder` takes `_`, as
		// does the payload binding named after it; `DefaultService`'s builder function of its own `inner_serviceBuilder`
		// would hide the inner scope's parameter inside the fill, so that takes `_` too.
		try await expectPlaceInsideFill(
			feature: Self.inner(screen: ["@Forwarded public let id: Int"]),
			middle: [
				seamFixtureType(named: "Widget", declarations: []),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let inner_serviceBuilder: Instantiator<Widget>", "@Instantiated public let gadget: any Gadget"]),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner", "@Instantiated public let inner_serviceBuilder: any Gadget"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received(onlyIfAvailable: true) public let id: Int?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate(2)")],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder__Values {}

			        nonisolated public struct inner_serviceBuilder_Values {
			            public let inner: Inner
			        }

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct gadget_Values {
			                public let inner_serviceBuilder: Instantiator<Widget>
			            }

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
			            public let inner_serviceBuilder_: (inner_serviceBuilder__Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>
			            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Built

			            public init(inner_serviceBuilder_: @escaping (inner_serviceBuilder__Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>, inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Built) {
			                self.inner_serviceBuilder_ = inner_serviceBuilder_
			                self.inner_serviceBuilder = inner_serviceBuilder
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(screenBuilder: __safeDI_screenBuilder(up: up.screenBuilder), service: { values_screenBuilder in __safeDI_service(up: up.service(values_screenBuilder)) })
			        }
			        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(service: { values_id in __safeDI_service(up: up.service(values_id)) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let inner_serviceBuilder = Instantiator<Widget>(__safeDI_inner_serviceBuilder)
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values(inner_serviceBuilder: inner_serviceBuilder))
			            return DefaultService(inner_serviceBuilder: inner_serviceBuilder, gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner_serviceBuilder() -> Widget {
			            Widget()
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_C5CF4A1EC903198D.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder_(SafeDIScope_Gadget.inner_serviceBuilder__Values()))
			        let inner_serviceBuilder: any Gadget = __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values(inner: inner))
			        self.init(inner: inner, inner_serviceBuilder: inner_serviceBuilder)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_1126F910C29A96FD {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_854002DF73AFAA3C<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(service: { values_id in __safeDI_placeBuilder(values_id) })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder_: { _ in __safeDI_inner_serviceBuilder_(__safeDI_placeBuilder: { id in __safeDI_inner_serviceBuilder__(id: id) }) }, inner_serviceBuilder: { values in LiveGadget(id: nil) })
			        }
			        func __safeDI_inner_serviceBuilder_<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			            .init(screenBuilder: __safeDI_level_Inner_854002DF73AFAA3C(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }), service: { values_screenBuilder in __safeDI_placeBuilder(nil) })
			        }
			        func __safeDI_inner_serviceBuilder__(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { values in LiveGadget(id: id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_1126F910C29A96FD.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}
			""",
		)
	}

	// MARK: One case of the inner seam's for several places

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsValueThroughReaderOnRouteThatHoldsIt_whenFirstPlaceOfInnersCaseHoldsNone() async throws {
		// `Inner` builds `Panel` at its root, then in the `Screen` its `screenBuilder` builds, which forwards `id`: one case of
		// `Inner`'s, `Panel_Scope.service`, stands for both places, and `Outer` fills it once. The place inside that fill reads
		// `id` through `Inner`'s scope, which only the `screenBuilder` route holds, though the case's first place, at `Inner`'s
		// root, holds none: `App` passes `nil` on the other route, as inline.
		try await expectPlaceInsideFill(
			feature: Self.panelInner(rootDeclarations: ["@Instantiated public let panel: Panel", "@Instantiated public let screenBuilder: Instantiator<Screen>"]),
			middle: Self.panelMiddle,
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received(onlyIfAvailable: true) public let id: Int?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate(7)")],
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

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(panel: __safeDI_panel(up: up.panel), screenBuilder: { values_panel in __safeDI_screenBuilder(up: up.screenBuilder(values_panel)) })
			        }
			        @inline(never) func __safeDI_panel(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(panel: { values_id in __safeDI_panel(up: up.panel(values_id)) })
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_5D4165CA49C9887C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_6EE1129C869C265E {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_CD25C9E0542C74AA<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_854002DF73AFAA3C<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(panel: { values_id in __safeDI_level_Inner_CD25C9E0542C74AA(__safeDI_placeBuilder: { __safeDI_placeBuilder(values_id) }) })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { id in __safeDI_inner_serviceBuilder_(id: id) }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			            .init(panel: __safeDI_level_Inner_CD25C9E0542C74AA(__safeDI_placeBuilder: { __safeDI_placeBuilder(nil) }), screenBuilder: { values_panel in __safeDI_level_Inner_854002DF73AFAA3C(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }) })
			        }
			        func __safeDI_inner_serviceBuilder_(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_6EE1129C869C265E.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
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
	mutating func generate_readsCallersDeclarationOnRouteThatHoldsNone_whenFirstPlaceOfInnersCaseHoldsTheValue() async throws {
		// As above, with `screenBuilder` declared first, so the case's first place is the one beneath `Screen`, which forwards
		// `session`. `LiveGadget` requires `session`: the reader finds `Screen`'s on that route, and `App` passes `Root`'s own
		// on the route at `Inner`'s root, as inline.
		try await expectPlaceInsideFill(
			feature: Self.panelInner(
				screenDeclarations: ["@Forwarded public let session: Session"],
				rootDeclarations: ["@Instantiated public let screenBuilder: Instantiator<Screen>", "@Instantiated public let panel: Panel"],
			),
			middle: Self.panelMiddle,
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let session: Session"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let session: Session", "@Instantiated public let outer: Outer"]),
			],
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate(Session())")],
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

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(screenBuilder: __safeDI_screenBuilder(up: up.screenBuilder), panel: { values_screenBuilder in __safeDI_panel(up: up.panel(values_screenBuilder)) })
			        }
			        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(panel: { values_session in __safeDI_panel(up: up.panel(values_session)) })
			        }
			        @inline(never) func __safeDI_panel(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_E3D68725FB914E7F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_DE81A6D88D2CA239 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			import class Feature.Session
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_854002DF73AFAA3C<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Session) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(panel: { values_session in __safeDI_level_Inner_CD25C9E0542C74AA(__safeDI_placeBuilder: { __safeDI_placeBuilder(values_session) }) })
			}

			nonisolated func __safeDI_level_Inner_CD25C9E0542C74AA<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			extension Root {
			    public init() {
			        let session = Session()
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { session_handed in __safeDI_inner_serviceBuilder_(session: session_handed) }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Session) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			            .init(screenBuilder: __safeDI_level_Inner_854002DF73AFAA3C(__safeDI_placeBuilder: { session_handed in __safeDI_placeBuilder(session_handed) }), panel: { values_screenBuilder in __safeDI_level_Inner_CD25C9E0542C74AA(__safeDI_placeBuilder: { __safeDI_placeBuilder(session) }) })
			        }
			        func __safeDI_inner_serviceBuilder_(session: Session) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(session: session) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_DE81A6D88D2CA239.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(session: session, outer: outer)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsValueThroughEveryInnerSeamsReader_whenPlaceIsInsideFillOfPlaceInsideFillOfCaseOfTwoPlaces() async throws {
		// `Top`, in `Upper`, fills `Outer`'s `gadget` with `DefaultGadget`, whose `gizmo` only `App` can build. `Outer`'s case
		// for `gadget` stands for the places inside both of `Inner`'s routes, only one of which holds `id`: `App` reads it
		// through `Outer`'s scope, then `Inner`'s, and passes `nil` on the other route, as inline.
		let feature = Self.inner(screen: ["@Forwarded public let id: Int"]) + ["public protocol Gizmo {}"]
		let middle = [
			Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"]),
			seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"]),
		]
		let upper = [
			Self.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Instantiated public let gizmo: any Gizmo"]),
			seamFixtureType(named: "Top", isSeam: true, declarations: ["@Instantiated public let outer: Outer"]),
		]
		let app = [
			Self.fulfillingType(named: "LiveGizmo", fulfilling: "Gizmo", declarations: ["@Received(onlyIfAvailable: true) public let id: Int?"]),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let top: Top"]),
		]
		func modules(feature: [String], middle: [String], upper: [String], app: [String]) -> [ModuleFixture] {
			[
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
				ModuleFixture(name: "Middle", packageName: "Other", swiftFileContent: middle.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
				ModuleFixture(name: "Upper", packageName: "Other", swiftFileContent: upper.map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\nimport Middle\nimport Upper\n\n" + $0 }, dependencies: ["Feature", "Middle", "Upper"]),
			]
		}
		let seamModules = modules(feature: feature, middle: middle, upper: upper, app: app)
		let output = try await executeSafeDIToolMultiModuleTest(modules: seamModules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		for (module, expected) in [("Upper", """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(Middle)
		import Middle
		#endif

		extension Top {
		    nonisolated public enum SafeDIScope_Gizmo {
		        nonisolated public struct outer_gadgetBuilder_Values {}

		        nonisolated public enum DefaultGadget_Scope {
		            nonisolated public struct gizmo_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let gizmo: (gizmo_Values) -> __safeDI_Built

		                public init(gizmo: @escaping (gizmo_Values) -> __safeDI_Built) {
		                    self.gizmo = gizmo
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let outer_gadgetBuilder: (outer_gadgetBuilder_Values) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<SafeDIScope_Gizmo.DefaultGadget_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(outer_gadgetBuilder: @escaping (outer_gadgetBuilder_Values) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<SafeDIScope_Gizmo.DefaultGadget_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.outer_gadgetBuilder = outer_gadgetBuilder
		            }
		        }
		    }

		    // SafeDI counts `Gizmo` as `public`: no module it reads declares it narrower. If `Gizmo` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_gizmoBuilder: SafeDIScope_Gizmo.__safeDI_Builder<any Gizmo>) {
		        @inline(never) func __safeDI_gadgetBuilder(up: __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<SafeDIScope_Gizmo.DefaultGadget_Scope.__safeDI_Builder<any Gizmo>>) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
		            .init(inner_serviceBuilder: { values in __safeDI_inner_serviceBuilder(up: up.inner_serviceBuilder(values)) })
		        }
		        @inline(never) func __safeDI_inner_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<SafeDIScope_Gizmo.DefaultGadget_Scope.__safeDI_Builder<any Gizmo>>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>> {
		            .init(screenBuilder: __safeDI_screenBuilder(up: up.screenBuilder), service: { values_screenBuilder in __safeDI_service(up: up.service(values_screenBuilder)) })
		        }
		        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<SafeDIScope_Gizmo.DefaultGadget_Scope.__safeDI_Builder<any Gizmo>>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>> {
		            .init(service: { values_id in __safeDI_service(up: up.service(values_id)) })
		        }
		        @inline(never) func __safeDI_service(up: __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<SafeDIScope_Gizmo.DefaultGadget_Scope.__safeDI_Builder<any Gizmo>>) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
		            .init(gadget: { values in __safeDI_gadget(up: up.gadget(values)) })
		        }
		        @inline(never) func __safeDI_gadget(up: SafeDIScope_Gizmo.DefaultGadget_Scope.__safeDI_Builder<any Gizmo>) -> DefaultGadget {
		            let gizmo: any Gizmo = up.gizmo(SafeDIScope_Gizmo.DefaultGadget_Scope.gizmo_Values())
		            return DefaultGadget(gizmo: gizmo)
		        }
		        @inline(never) func __safeDI_outer(up: __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<SafeDIScope_Gizmo.DefaultGadget_Scope.__safeDI_Builder<any Gizmo>>) -> Outer {
		            _ = Outer.__safeDI_Outer_5758AE54588F96D3.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder(up: up))
		        }
		        let outer: Outer = __safeDI_outer(up: __safeDI_gizmoBuilder.outer_gadgetBuilder(SafeDIScope_Gizmo.outer_gadgetBuilder_Values()))
		        self.init(outer: outer)
		    }
		}

		public typealias __safeDI_Upper_Top = Top

		extension Top {
		    public enum __safeDI_Top_E07F37CC5AD2056A {}
		}
		"""), ("App", """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(Middle)
		import Middle
		#endif
		#if canImport(Upper)
		import Upper
		#endif

		nonisolated func __safeDI_level_Inner_289BC57053CB6AE4<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
		    .init(service: { values_id in __safeDI_placeBuilder(values_id) })
		}

		nonisolated func __safeDI_level_Outer_9148E0D45A07433D<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built> {
		    .init(gadget: { _ in __safeDI_placeBuilder() })
		}

		extension Root {
		    public init() {
		        func __safeDI_gizmoBuilder() -> __safeDI_Upper_Top.SafeDIScope_Gizmo.__safeDI_Builder<any Gizmo> {
		            .init(outer_gadgetBuilder: { _ in __safeDI_outer_gadgetBuilder(__safeDI_placeBuilder: { id in __safeDI_outer_gadgetBuilder_(id: id) }) })
		        }
		        func __safeDI_outer_gadgetBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<__safeDI_Built> {
		            .init(inner_serviceBuilder: { _ in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { id in __safeDI_level_Outer_9148E0D45A07433D(__safeDI_placeBuilder: { __safeDI_placeBuilder(id) }) }) })
		        }
		        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
		            .init(screenBuilder: __safeDI_level_Inner_289BC57053CB6AE4(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }), service: { values_screenBuilder in __safeDI_placeBuilder(nil) })
		        }
		        func __safeDI_outer_gadgetBuilder_(id: Int?) -> __safeDI_Upper_Top.SafeDIScope_Gizmo.DefaultGadget_Scope.__safeDI_Builder<any Gizmo> {
		            .init(gizmo: { _ in LiveGizmo(id: id) })
		        }
		        func __safeDI_top() -> Top {
		            _ = Top.__safeDI_Top_E07F37CC5AD2056A.self // If this line does not compile, compile the code SafeDI generates for module Upper into Upper: under Bazel, add Upper’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Top(__safeDI_gizmoBuilder: __safeDI_gizmoBuilder())
		        }
		        let top: Top = __safeDI_top()
		        self.init(top: top)
		    }
		}
		""")] {
			let generated = output.modules[module]?.generatedFiles["\(module).swift"]
			#expect(generated == generatedFileHeader + expected)
			if let generated, generated != generatedFileHeader + expected {
				Issue.record(Comment(rawValue: "=== \(module).swift\n" + generated.dropFirst(generatedFileHeader.count)))
			}
		}
		guard compileVerificationIsEnabled else { return }
		let inlineModules = modules(feature: inlineFixture(feature), middle: inlineFixture(middle), upper: inlineFixture(upper), app: inlineFixture(app))
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: seamModules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().top.outer.inner.screenBuilder.instantiate(7)")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsNoPayloadOfCallsCase_whenReaderFindsValueOnEveryRouteOfInners() async throws {
		// `Outer`, `Inner` and `Screen` each forward `id`, so every route of `Inner`'s holds one, nearer than `Outer`'s: the
		// case for `innerBuilder` hands the reader's value on and binds no payload of its own.
		try await expectPlaceInsideFill(
			feature: [
				"public protocol Service {}\npublic protocol Gadget {}",
				seamFixtureType(named: "Screen", declarations: ["@Forwarded public let id: Int", "@Instantiated public let service: any Service"]),
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Forwarded public let id: Int", "@Instantiated public let screenBuilder: Instantiator<Screen>", "@Instantiated public let service: any Service"]),
			],
			middle: [
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"]),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Forwarded public let id: Int", "@Instantiated public let innerBuilder: Instantiator<Inner>"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let id: Int"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outerBuilder: Instantiator<Outer>"]),
			],
			probes: [
				DifferentialValueProbe("Root().outerBuilder.instantiate(1).innerBuilder.instantiate(2)"),
				DifferentialValueProbe("Root().outerBuilder.instantiate(1).innerBuilder.instantiate(2).screenBuilder.instantiate(3)"),
			],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct innerBuilder_serviceBuilder_Values {
			            public let id: Int
			        }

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
			            public let innerBuilder_serviceBuilder: (innerBuilder_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(innerBuilder_serviceBuilder: @escaping (innerBuilder_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.innerBuilder_serviceBuilder = innerBuilder_serviceBuilder
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_id id: Int, __safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(screenBuilder: { values_id in __safeDI_screenBuilder(up: up.screenBuilder(values_id)) }, service: { values_id, values_screenBuilder in __safeDI_service(up: up.service(values_id, values_screenBuilder)) })
			        }
			        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(service: { values_id in __safeDI_service(up: up.service(values_id)) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        @inline(never) func __safeDI_innerBuilder(id: Int, up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_2EFF61BDE0ACCBEC.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_id: id, __safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let __safeDI_gadgetBuilder_innerBuilder_serviceBuilder = __safeDI_gadgetBuilder.innerBuilder_serviceBuilder(SafeDIScope_Gadget.innerBuilder_serviceBuilder_Values(id: id))
			        let innerBuilder = Instantiator<Inner> {
			            __safeDI_innerBuilder(id: $0, up: __safeDI_gadgetBuilder_innerBuilder_serviceBuilder)
			        }
			        self.init(id: id, innerBuilder: innerBuilder)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_BFEC30CB154E8B45 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			    .init(screenBuilder: { values_id in __safeDI_level_Inner_854002DF73AFAA3C(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }) }, service: { values_id, values_screenBuilder in __safeDI_placeBuilder(values_id) })
			}

			nonisolated func __safeDI_level_Inner_854002DF73AFAA3C<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(service: { values_id in __safeDI_placeBuilder(values_id) })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(innerBuilder_serviceBuilder: { values in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { id in __safeDI_innerBuilder_serviceBuilder(id: id) }) })
			        }
			        func __safeDI_innerBuilder_serviceBuilder(id: Int) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id) })
			        }
			        func __safeDI_outerBuilder(id: Int) -> Outer {
			            _ = Outer.__safeDI_Outer_BFEC30CB154E8B45.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_id: id, __safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
			        }
			        let outerBuilder = Instantiator<Outer> {
			            __safeDI_outerBuilder(id: $0)
			        }
			        self.init(outerBuilder: outerBuilder)
			    }
			}
			""",
		)
	}

	// MARK: Places a seam the called seam calls passes up

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesCallsCaseAfterSeamThatHoldsPlace_whenCalledSeamPassesUpPlacesOfTwoSeams() async throws {
		// `Inner` builds `service` itself and calls `DeepB` and `DeepA`, which each hold one it passes up. The fill of each holds
		// the scope value of the seam whose tree holds its place – the value every call of that seam hands a fill passed for it
		// – so `Outer` has a case for each seam, named after it: adding a call to `Inner` renames none.
		try await expectPlaceInsideFill(
			feature: [
				"public protocol Service {}\npublic protocol Gadget {}",
				seamFixtureType(named: "Screen", declarations: ["@Forwarded public let id: Int", "@Instantiated public let service: any Service"]),
				seamFixtureType(named: "DeepB", isSeam: true, declarations: ["@Instantiated public let screenBuilder: Instantiator<Screen>"]),
				seamFixtureType(named: "DeepA", isSeam: true, declarations: ["@Instantiated public let service: any Service"]),
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let deepB: DeepB", "@Instantiated public let service: any Service", "@Instantiated public let deepA: DeepA"]),
			],
			middle: Self.panelMiddle,
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received(onlyIfAvailable: true) public let id: Int?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.inner.deepB.screenBuilder.instantiate(7)")],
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

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(deepB: __safeDI_deepB(up: up.deepB), service: { values_deepB, values_deepA in __safeDI_service(up: up.service(values_deepB, values_deepA)) }, deepA: __safeDI_deepA(up: up.deepA))
			        }
			        @inline(never) func __safeDI_deepB(up: __safeDI_Feature_DeepB.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_DeepB.__safeDI_ServiceCarrier<any Service> {
			            .init(screenBuilder: __safeDI_screenBuilder(up: up.screenBuilder))
			        }
			        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_DeepB.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_DeepB.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(service: { values_id in __safeDI_service(up: up.service(values_id)) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        @inline(never) func __safeDI_deepA(up: __safeDI_Feature_DeepA.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_DeepA.__safeDI_ServiceCarrier<any Service> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_05A5BD1A78D0E095.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_B0F0C2726CC67185 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_DeepB_5179B712611D6B1D<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_DeepB.__safeDI_ServiceCarrier<__safeDI_Built> {
			    .init(screenBuilder: __safeDI_level_DeepB_0ADD5697EE68F98C(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }))
			}

			nonisolated func __safeDI_level_DeepB_0ADD5697EE68F98C<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_DeepB.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(service: { values_id in __safeDI_placeBuilder(values_id) })
			}

			nonisolated func __safeDI_level_DeepA_D74336C04D9A28DE<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_DeepA.__safeDI_ServiceCarrier<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			extension Root {
			    public init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { _ in __safeDI_inner_serviceBuilder(__safeDI_placeBuilder: { id in __safeDI_inner_serviceBuilder_(id: id) }) })
			        }
			        func __safeDI_inner_serviceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
			            .init(deepB: __safeDI_level_DeepB_5179B712611D6B1D(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }), service: { values_deepB, values_deepA in __safeDI_placeBuilder(nil) }, deepA: __safeDI_level_DeepA_D74336C04D9A28DE(__safeDI_placeBuilder: { __safeDI_placeBuilder(nil) }))
			        }
			        func __safeDI_inner_serviceBuilder_(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_B0F0C2726CC67185.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}
			""",
		)
	}

	// MARK: Fills of one builder that differ in whether they carry the inner scope

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesCaseThatCarriesNoInnerScope_whenOneFillOfBuilderBuildsItsTypeInSendableWrapper() async throws {
		// `Inner`'s `makeService` holds a `DefaultService` in a `SendableErasedInstantiator`, whose `@Sendable` function binds
		// nothing the fill was handed, while the one beneath `Screen` is built in plain code inside `Inner`'s `@Sendable`
		// builder. The two fills of `Outer`'s builder take a case each: only the second carries `Inner`'s scope, which a
		// `@Sendable` function could not capture.
		try await expectPlaceInsideFill(
			feature: [
				"public protocol Service: Sendable {}\npublic protocol Gadget: Sendable {}\npublic struct AnyService: Sendable {\n    public init(_ service: some Service) { self.service = service }\n    public let service: any Service\n}",
				seamFixtureType(named: "Screen", declarations: ["@Forwarded public let id: Int", "@Instantiated(fulfilledByType: \"DefaultService\", erasedToConcreteExistential: true) public let service: AnyService"], conformances: ", Sendable"),
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let screenBuilder: SendableInstantiator<Screen>", "@Instantiated(fulfilledByType: \"DefaultService\", erasedToConcreteExistential: true) public let makeService: SendableErasedInstantiator<(), AnyService>"], conformances: ", Sendable"),
			],
			middle: [
				seamFixtureType(named: "DefaultService", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Service, Sendable"),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"], conformances: ", Sendable"),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received(onlyIfAvailable: true) public let id: Int?"], conformances: ", Sendable"),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"]),
			],
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate(7)"),
				DifferentialValueProbe("Root().outer.inner.makeService.instantiate()"),
			],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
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
			    }

			    nonisolated public enum SafeDISendableScope_Gadget {
			        nonisolated public struct inner_defaultService_AnyServiceSendableBuilder_Values: Sendable { public init() {} }

			        nonisolated public struct inner_defaultService_AnyServiceSendableBuilder__Values: Sendable { public init() {} }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let inner_defaultService_AnyServiceSendableBuilder: @Sendable (inner_defaultService_AnyServiceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_DefaultService_AnyServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>
			            public let inner_defaultService_AnyServiceSendableBuilder_: @Sendable (inner_defaultService_AnyServiceSendableBuilder__Values) -> SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(inner_defaultService_AnyServiceSendableBuilder: @escaping @Sendable (inner_defaultService_AnyServiceSendableBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_DefaultService_AnyServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>, inner_defaultService_AnyServiceSendableBuilder_: @escaping @Sendable (inner_defaultService_AnyServiceSendableBuilder__Values) -> SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.inner_defaultService_AnyServiceSendableBuilder = inner_defaultService_AnyServiceSendableBuilder
			                self.inner_defaultService_AnyServiceSendableBuilder_ = inner_defaultService_AnyServiceSendableBuilder_
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget>) {
			        @inline(never) @Sendable nonisolated func __safeDI_defaultService_AnyServiceSendableBuilder(up: __safeDI_Feature_Inner.__safeDI_DefaultService_AnyServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: @escaping @Sendable () -> SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> __safeDI_Feature_Inner.__safeDI_DefaultService_AnyServiceSendableCarrier<AnyService> {
			            .init(screenBuilder: { __safeDI_screenBuilder(up: up.screenBuilder()) }, makeService: { { _ in AnyService(__safeDI_service(up: up_above())) } })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_DefaultService_AnyServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_DefaultService_AnyServiceCarrier_Screen<AnyService> {
			            .init(service: { values_id in AnyService(__safeDI_service(up: up.service(values_id))) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_DefaultService_AnyServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: @escaping @Sendable () -> SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> Inner {
			            _ = Inner.__safeDI_Inner_0568AE4F2C762577.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_defaultService_AnyServiceSendableBuilder: __safeDI_defaultService_AnyServiceSendableBuilder(up: up, up_above: up_above))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetSendableBuilder.inner_defaultService_AnyServiceSendableBuilder(SafeDISendableScope_Gadget.inner_defaultService_AnyServiceSendableBuilder_Values()), up_above: { __safeDI_gadgetSendableBuilder.inner_defaultService_AnyServiceSendableBuilder_(SafeDISendableScope_Gadget.inner_defaultService_AnyServiceSendableBuilder__Values()) })
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_FDEC3F66328579AB {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_068FA8391678976C<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_DefaultService_AnyServiceCarrier_Screen<__safeDI_Built> {
			    .init(service: { values_id in __safeDI_placeBuilder(values_id) })
			}

			extension Root {
			    public init() {
			        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Middle_Outer.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_defaultService_AnyServiceSendableBuilder: { _ in __safeDI_inner_defaultService_AnyServiceSendableBuilder(__safeDI_placeBuilder: { id in __safeDI_inner_defaultService_AnyServiceSendableBuilder_(id: id) }) }, inner_defaultService_AnyServiceSendableBuilder_: { _ in __safeDI_inner_defaultService_AnyServiceSendableBuilder_(id: nil) })
			        }
			        @Sendable nonisolated func __safeDI_inner_defaultService_AnyServiceSendableBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_DefaultService_AnyServiceSendableCarrier<__safeDI_Built> {
			            .init(screenBuilder: { __safeDI_level_Inner_068FA8391678976C(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }) }, makeService: { { _ in __safeDI_placeBuilder(nil) } })
			        }
			        @Sendable nonisolated func __safeDI_inner_defaultService_AnyServiceSendableBuilder_(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_FDEC3F66328579AB.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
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
	mutating func generate_skipsForwardedValueInReadersPattern_whenInnersPlaceIsHeldByInstantiatorThatForwardsValue() async throws {
		// `Inner`'s place is `Screen`'s `serviceBuilder`, an erased instantiator that forwards a `String`, so its case carries
		// the forwarded value after its payload. `Outer` fills it with `DefaultService`, whose `gadget` only `App` can build,
		// and `LiveGadget` reads `id`, which `Screen` forwards: the reader over `Inner`'s `Screen_Scope` binds the payload and
		// skips the forwarded value.
		try await expectPlaceInsideFill(
			feature: Self.forwardingInner(rootDeclarations: ["@Instantiated public let screenBuilder: Instantiator<Screen>"]),
			middle: Self.forwardingMiddle,
			app: Self.forwardingApp,
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(#"Root().outer.inner.screenBuilder.instantiate(4).serviceBuilder.instantiate("n")"#),
			],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_defaultService_ServiceBuilder_Values {
			            public let tag: Tag
			        }

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct gadget_Values {
			                public let name: String
			            }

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
			            public let inner_defaultService_ServiceBuilder: (inner_defaultService_ServiceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_defaultService_ServiceBuilder: @escaping (inner_defaultService_ServiceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_defaultService_ServiceBuilder = inner_defaultService_ServiceBuilder
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>) {
			        let tag = Tag()
			        @inline(never) func __safeDI_defaultService_ServiceBuilder(up: __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<any Service> {
			            .init(screenBuilder: __safeDI_screenBuilder(up: up.screenBuilder))
			        }
			        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier_Screen<any Service> {
			            .init(serviceBuilder: { values_id in { [up_builder = up.serviceBuilder(values_id)] in __safeDI_serviceBuilder(name: $0, up: up_builder($0)) } })
			        }
			        @inline(never) func __safeDI_serviceBuilder(name: String, up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values(name: name))
			            return DefaultService(name: name, gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_05228716944CABE7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_defaultService_ServiceBuilder: __safeDI_defaultService_ServiceBuilder(up: up))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_defaultService_ServiceBuilder(SafeDIScope_Gadget.inner_defaultService_ServiceBuilder_Values(tag: tag)))
			        self.init(tag: tag, inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_A81593A626B0602B {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			import class Feature.Tag
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_7E253B20C19FD780<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<__safeDI_Built> {
			    .init(screenBuilder: __safeDI_level_Inner_1E09CB013E6C2DB3(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }))
			}

			nonisolated func __safeDI_level_Inner_1E09CB013E6C2DB3<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(serviceBuilder: { values_id in { [level = __safeDI_placeBuilder(values_id)] _ in level } })
			}

			extension Root {
			    public convenience init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_defaultService_ServiceBuilder: { values in __safeDI_level_Inner_7E253B20C19FD780(__safeDI_placeBuilder: { [values_tag = values.tag] id in __safeDI_inner_defaultService_ServiceBuilder(id: id, tag: values_tag) }) })
			        }
			        func __safeDI_inner_defaultService_ServiceBuilder(id: Int?, tag: Tag) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { values in LiveGadget(id: id, name: values.name, tag: tag) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_A81593A626B0602B.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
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
	mutating func generate_skipsForwardedValueInReadersPattern_whenInnerAlsoHoldsPlaceHeldByInstantiatorThatForwardsValueAtItsRoot() async throws {
		// As above, and `Inner` holds the place at its root too, where no level holds `id`: the root's reader returns `nil`
		// there, and `LiveGadget` is handed `nil`, as inline.
		try await expectPlaceInsideFill(
			feature: Self.forwardingInner(rootDeclarations: [
				"@Instantiated public let screenBuilder: Instantiator<Screen>",
				#"@Instantiated(fulfilledByType: "DefaultService") public let serviceBuilder: ErasedInstantiator<String, any Service>"#,
			]),
			middle: Self.forwardingMiddle,
			app: Self.forwardingApp,
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(#"Root().outer.inner.screenBuilder.instantiate(4).serviceBuilder.instantiate("n")"#),
				DifferentialValueProbe(#"Root().outer.inner.serviceBuilder.instantiate("m")"#),
			],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_defaultService_ServiceBuilder_Values {
			            public let tag: Tag
			        }

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct gadget_Values {
			                public let name: String
			            }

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
			            public let inner_defaultService_ServiceBuilder: (inner_defaultService_ServiceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_defaultService_ServiceBuilder: @escaping (inner_defaultService_ServiceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_defaultService_ServiceBuilder = inner_defaultService_ServiceBuilder
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>) {
			        let tag = Tag()
			        @inline(never) func __safeDI_defaultService_ServiceBuilder(up: __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<any Service> {
			            .init(screenBuilder: __safeDI_screenBuilder(up: up.screenBuilder), serviceBuilder: { values_screenBuilder in { [up_builder = up.serviceBuilder(values_screenBuilder)] in __safeDI_serviceBuilder(name: $0, up: up_builder($0)) } })
			        }
			        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier_Screen<any Service> {
			            .init(serviceBuilder: { values_id in { [up_builder = up.serviceBuilder(values_id)] in __safeDI_serviceBuilder(name: $0, up: up_builder($0)) } })
			        }
			        @inline(never) func __safeDI_serviceBuilder(name: String, up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values(name: name))
			            return DefaultService(name: name, gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_D4C2754C534E3269.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_defaultService_ServiceBuilder: __safeDI_defaultService_ServiceBuilder(up: up))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_defaultService_ServiceBuilder(SafeDIScope_Gadget.inner_defaultService_ServiceBuilder_Values(tag: tag)))
			        self.init(tag: tag, inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_9DC7EC133CA904E6 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			import class Feature.Tag
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_1E09CB013E6C2DB3<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(serviceBuilder: { values_id in { [level = __safeDI_placeBuilder(values_id)] _ in level } })
			}

			extension Root {
			    public convenience init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_defaultService_ServiceBuilder: { values in __safeDI_inner_defaultService_ServiceBuilder(__safeDI_placeBuilder: { [values_tag = values.tag] id in __safeDI_inner_defaultService_ServiceBuilder_(id: id, tag: values_tag) }) })
			        }
			        func __safeDI_inner_defaultService_ServiceBuilder<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<__safeDI_Built> {
			            .init(screenBuilder: __safeDI_level_Inner_1E09CB013E6C2DB3(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }), serviceBuilder: { values_screenBuilder in { [level = __safeDI_placeBuilder(nil)] _ in level } })
			        }
			        func __safeDI_inner_defaultService_ServiceBuilder_(id: Int?, tag: Tag) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { values in LiveGadget(id: id, name: values.name, tag: tag) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_9DC7EC133CA904E6.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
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
	mutating func generate_callsBuilderOfHandedLevelWithForwardedValue_whenLibraryAboveFillsPlaceWithTypeThatHoldsPlaceOfItsOwn() async throws {
		// As above, with a library between `Middle` and `App`: its `LiveGadget` fills `gadget` and holds `gear`, a place only
		// `App` can build. So `Cover` is handed levels that lead to `gear`, and `Inner`'s instantiator, which forwards `name`,
		// calls the builder of the one it hands on with `name`.
		let feature = Self.forwardingInner(rootDeclarations: [
			"@Instantiated public let screenBuilder: Instantiator<Screen>",
			#"@Instantiated(fulfilledByType: "DefaultService") public let serviceBuilder: ErasedInstantiator<String, any Service>"#,
		])
		let middle = [
			Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Forwarded public let name: String", "@Instantiated public let gadget: any Gadget"]),
			seamFixtureType(named: "Outer", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let inner: Inner"]),
		]
		let upper = [
			"public protocol Gear {}",
			Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received(onlyIfAvailable: true) public let id: Int?", "@Instantiated public let gear: any Gear"]),
			seamFixtureType(named: "Cover", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let outer: Outer"]),
		]
		let app = [
			Self.fulfillingType(named: "LiveGear", fulfilling: "Gear", declarations: []),
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let cover: Cover"]),
		]
		func modules(_ content: ([String]) -> [String]) -> [ModuleFixture] {
			Self.modules(feature: content(feature), middle: content(middle), app: []).dropLast() + [
				ModuleFixture(name: "Upper", packageName: "Other", swiftFileContent: content(upper).map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: content(app).map { "import Feature\nimport Middle\nimport Upper\n\n" + $0 }, dependencies: ["Feature", "Middle", "Upper"]),
			]
		}
		let libraryModules = modules { $0 }
		let output = try await executeSafeDIToolMultiModuleTest(modules: libraryModules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["Upper"]?.generatedFiles["Upper.swift"] == generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(Middle)
		import Middle
		#endif

		extension Cover {
		    nonisolated public enum SafeDIScope_Gear {
		        nonisolated public struct outer_gadgetBuilder_Values {
		            public var id: Int? { __safeDI_id.instance }
		            public let __safeDI_id: LazilyInstantiated<Int?>

		            init(id: LazilyInstantiated<Int?>) {
		                __safeDI_id = id
		            }
		        }

		        nonisolated public enum LiveGadget_Scope {
		            nonisolated public struct gear_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let gear: (gear_Values) -> __safeDI_Built

		                public init(gear: @escaping (gear_Values) -> __safeDI_Built) {
		                    self.gear = gear
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let outer_gadgetBuilder: (outer_gadgetBuilder_Values) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<SafeDIScope_Gear.LiveGadget_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(outer_gadgetBuilder: @escaping (outer_gadgetBuilder_Values) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<SafeDIScope_Gear.LiveGadget_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.outer_gadgetBuilder = outer_gadgetBuilder
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_id: @autoclosure @escaping () -> Int?, __safeDI_gearBuilder: SafeDIScope_Gear.__safeDI_Builder<any Gear>) {
		        let id = LazilyInstantiated<Int?>(__safeDI_id)
		        @inline(never) func __safeDI_gadgetBuilder(up: __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<SafeDIScope_Gear.LiveGadget_Scope.__safeDI_Builder<any Gear>>) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
		            .init(inner_defaultService_ServiceBuilder: { values in __safeDI_inner_defaultService_ServiceBuilder(up: up.inner_defaultService_ServiceBuilder(values)) })
		        }
		        @inline(never) func __safeDI_inner_defaultService_ServiceBuilder(up: __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<__safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<SafeDIScope_Gear.LiveGadget_Scope.__safeDI_Builder<any Gear>>>) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<__safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>> {
		            .init(screenBuilder: __safeDI_screenBuilder(up: up.screenBuilder), serviceBuilder: { values_screenBuilder in { [up_builder = up.serviceBuilder(values_screenBuilder)] in __safeDI_serviceBuilder(id: { id }, up: up_builder($0)) } })
		        }
		        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier_Screen<__safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<SafeDIScope_Gear.LiveGadget_Scope.__safeDI_Builder<any Gear>>>) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier_Screen<__safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>> {
		            .init(serviceBuilder: { values_id in { [up_builder = up.serviceBuilder(values_id)] in __safeDI_serviceBuilder(id: { LazilyInstantiated<Int?> { values_id } }, up: up_builder($0)) } })
		        }
		        @inline(never) func __safeDI_serviceBuilder(id: @escaping () -> LazilyInstantiated<Int?>, up: __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<SafeDIScope_Gear.LiveGadget_Scope.__safeDI_Builder<any Gear>>) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
		            .init(gadget: { values in __safeDI_gadget(id: id, up: up.gadget(values)) })
		        }
		        @inline(never) func __safeDI_gadget(id: @escaping () -> LazilyInstantiated<Int?>, up: SafeDIScope_Gear.LiveGadget_Scope.__safeDI_Builder<any Gear>) -> LiveGadget {
		            let gear: any Gear = up.gear(SafeDIScope_Gear.LiveGadget_Scope.gear_Values())
		            return LiveGadget(id: id().instance, gear: gear)
		        }
		        @inline(never) func __safeDI_outer(up: __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<SafeDIScope_Gear.LiveGadget_Scope.__safeDI_Builder<any Gear>>) -> Outer {
		            _ = Outer.__safeDI_Outer_AD4C651C0A7C179B.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder(up: up))
		        }
		        let outer: Outer = __safeDI_outer(up: __safeDI_gearBuilder.outer_gadgetBuilder(SafeDIScope_Gear.outer_gadgetBuilder_Values(id: id)))
		        self.init(outer: outer)
		    }
		}

		public typealias __safeDI_Upper_Cover = Cover

		extension Cover {
		    public enum __safeDI_Cover_F780DAE1225653C7 {}
		}
		""", "Unexpected output \(output.modules["Upper"]?.generatedFiles["Upper.swift"] ?? "")")
		guard compileVerificationIsEnabled else { return }
		let inlineModules = modules(inlineFixture)
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: libraryModules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: inlineOutput, modules: inlineModules),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(#"Root().cover.outer.inner.screenBuilder.instantiate(4).serviceBuilder.instantiate("n")"#),
				DifferentialValueProbe(#"Root().cover.outer.inner.serviceBuilder.instantiate("m")"#),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsInnersMemberWithForwardedTuple_whenInnersPlaceIsHeldByInstantiatorThatForwardsTwoValues() async throws {
		// As above, with `Screen`'s instantiator forwarding `name` and `size`, both of which `DefaultService` forwards: the
		// builder function of the fill hands the function `Inner`'s member returns the labeled tuple the wrapper forwards.
		try await expectPlaceInsideFill(
			feature: Self.forwardingInner(
				rootDeclarations: ["@Instantiated public let screenBuilder: Instantiator<Screen>"],
				serviceBuilderType: "ErasedInstantiator<(name: String, size: Int), any Service>",
			),
			middle: [
				seamFixtureType(named: "DefaultService", isFinalClass: true, declarations: ["@Forwarded public let name: String", "@Forwarded public let size: Int", "@Instantiated public let gadget: any Gadget"], conformances: ", Service")
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Service.self])\n"),
				Self.forwardingMiddle[1],
			],
			app: [
				seamFixtureType(named: "LiveGadget", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) public let id: Int?", "@Received(onlyIfAvailable: true) public let name: String?", "@Received(onlyIfAvailable: true) public let size: Int?", "@Received public let tag: Tag"], conformances: ", Gadget")
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Gadget.self])\n"),
				Self.forwardingApp[1],
			],
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(#"Root().outer.inner.screenBuilder.instantiate(4).serviceBuilder.instantiate((name: "n", size: 2))"#),
			],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_defaultService_ServiceBuilder_Values {
			            public let tag: Tag
			        }

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct gadget_Values {
			                public let name: String
			                public let size: Int
			            }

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
			            public let inner_defaultService_ServiceBuilder: (inner_defaultService_ServiceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(inner_defaultService_ServiceBuilder: @escaping (inner_defaultService_ServiceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.inner_defaultService_ServiceBuilder = inner_defaultService_ServiceBuilder
			            }
			        }
			    }

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>) {
			        let tag = Tag()
			        @inline(never) func __safeDI_defaultService_ServiceBuilder(up: __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<any Service> {
			            .init(screenBuilder: __safeDI_screenBuilder(up: up.screenBuilder))
			        }
			        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier_Screen<any Service> {
			            .init(serviceBuilder: { values_id in { [up_builder = up.serviceBuilder(values_id)] in __safeDI_serviceBuilder(name: $0.name, size: $0.size, up: up_builder($0)) } })
			        }
			        @inline(never) func __safeDI_serviceBuilder(name: String, size: Int, up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values(name: name, size: size))
			            return DefaultService(name: name, size: size, gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_2C95B4B6EB3E6493.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_defaultService_ServiceBuilder: __safeDI_defaultService_ServiceBuilder(up: up))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_defaultService_ServiceBuilder(SafeDIScope_Gadget.inner_defaultService_ServiceBuilder_Values(tag: tag)))
			        self.init(tag: tag, inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_C8B94190CB69B888 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			import class Feature.Tag
			#endif
			#if canImport(Middle)
			import Middle
			#endif

			nonisolated func __safeDI_level_Inner_7E253B20C19FD780<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier<__safeDI_Built> {
			    .init(screenBuilder: __safeDI_level_Inner_1E09CB013E6C2DB3(__safeDI_placeBuilder: { id in __safeDI_placeBuilder(id) }))
			}

			nonisolated func __safeDI_level_Inner_1E09CB013E6C2DB3<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_DefaultService_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(serviceBuilder: { values_id in { [level = __safeDI_placeBuilder(values_id)] _ in level } })
			}

			extension Root {
			    public convenience init() {
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_defaultService_ServiceBuilder: { values in __safeDI_level_Inner_7E253B20C19FD780(__safeDI_placeBuilder: { [values_tag = values.tag] id in __safeDI_inner_defaultService_ServiceBuilder(id: id, tag: values_tag) }) })
			        }
			        func __safeDI_inner_defaultService_ServiceBuilder(id: Int?, tag: Tag) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { values in LiveGadget(id: id, name: values.name, size: values.size, tag: tag) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_C8B94190CB69B888.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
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
	mutating func generate_buildsPlaceInsideEachFill_whenTwoFillsOfOneCallBuildOneVariant() async throws {
		// `Inner` builds `service`, a hole, in the `Row` its `rowBuilder` builds, in the `Screen` its `screenBuilder` builds,
		// and in the `Row` that `Screen` builds. `DefaultService` reads `session`, which `Screen` declares and `Outer` receives,
		// so the fills at `Screen`'s place and at its `Row`'s are one variant, each reached along its own edge of the call:
		// each binds `gadget` from its own site.
		try await expectPlaceInsideFill(
			feature: [
				"public protocol Service {}\npublic protocol Gadget {}",
				seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Row", isFinalClass: true, declarations: ["@Instantiated public let service: any Service"]),
				seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Instantiated public let service: any Service", "@Instantiated public let session: Session", "@Instantiated public let rowBuilder: Instantiator<Row>"]),
				seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let rowBuilder: Instantiator<Row>", "@Instantiated public let screenBuilder: Instantiator<Screen>"]),
			],
			middle: [
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget", "@Received public let session: Session"]),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"]),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: []),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let session: Session", "@Instantiated public let outer: Outer"]),
			],
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe("Root().outer.inner.rowBuilder.instantiate()"),
				DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate()"),
				DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate().rowBuilder.instantiate()"),
			],
			expectedMiddle: """
			#if canImport(Feature)
			import Feature
			import class Feature.Session
			#endif

			extension Outer {
			    nonisolated public enum SafeDIScope_Gadget {
			        nonisolated public struct inner_serviceBuilder_Values {
			            public var session: Session { __safeDI_session.instance }
			            public let __safeDI_session: LazilyInstantiated<Session>

			            init(session: LazilyInstantiated<Session>) {
			                __safeDI_session = session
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

			    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_session: @autoclosure @escaping () -> Session, __safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<any Gadget>) {
			        let session = LazilyInstantiated<Session>(__safeDI_session)
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<any Service> {
			            .init(rowBuilder: __safeDI_rowBuilder(session: { session }, up: up.rowBuilder), screenBuilder: { values_rowBuilder in __safeDI_screenBuilder(up: up.screenBuilder(values_rowBuilder)) })
			        }
			        @inline(never) func __safeDI_rowBuilder(session: @escaping () -> LazilyInstantiated<Session>, up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Row<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Row<any Service> {
			            .init(service: { __safeDI_service(session: session, up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(session: @escaping () -> LazilyInstantiated<Session>, up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget, session: session().instance)
			        }
			        @inline(never) func __safeDI_screenBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<any Service> {
			            .init(service: { values_session in __safeDI_service(session: { LazilyInstantiated<Session> { values_session } }, up: up.service(values_session)) }, rowBuilder: { values_session, values_service in __safeDI_rowBuilder(session: { LazilyInstantiated<Session> { values_session } }, up: up.rowBuilder(values_session, values_service)) })
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_33F92483BC0E49A8.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values(session: session)))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_4AF7173CE086B722 {}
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
			    .init(rowBuilder: __safeDI_level_Inner_7A35E832B935B1BC(__safeDI_placeBuilder: { __safeDI_placeBuilder() }), screenBuilder: { values_rowBuilder in __safeDI_level_Inner_854002DF73AFAA3C(__safeDI_placeBuilder: { __safeDI_placeBuilder() }) })
			}

			nonisolated func __safeDI_level_Inner_7A35E832B935B1BC<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Row<__safeDI_Built> {
			    .init(service: { __safeDI_placeBuilder() })
			}

			nonisolated func __safeDI_level_Inner_854002DF73AFAA3C<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(service: { values_session in __safeDI_placeBuilder() }, rowBuilder: { values_session, values_service in __safeDI_level_Inner_7A35E832B935B1BC(__safeDI_placeBuilder: { __safeDI_placeBuilder() }) })
			}

			extension Root {
			    public init() {
			        let session = Session()
			        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceBuilder: { values in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) })
			        }
			        func __safeDI_inner_serviceBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget() })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_4AF7173CE086B722.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_session: session, __safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(session: session, outer: outer)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsOnlyLabelsOfWayTaken_whenInnerBuildsTypeHoldingPlaceInsideAndOutsideSendableFunction() async throws {
		// `Inner` builds `Panel` at its root and inside the `@Sendable` function of its `screenBuilder`. `Outer` fills `Panel`'s
		// `service` with `DefaultService`, whose `gadget` only `App` can build. `LiveGadget` reads `id`, which only the way through `screenBuilder` holds.
		try await expectPlaceInsideFill(
			feature: [
				"public protocol Service: Sendable {}\npublic protocol Gadget: Sendable {}",
				seamFixtureType(named: "Mark", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Panel", declarations: ["@Instantiated public let service: any Service"], conformances: ", Sendable"),
				seamFixtureType(named: "Screen", declarations: ["@Forwarded public let id: Int", "@Instantiated public let panel: Panel"], conformances: ", Sendable"),
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let panel: Panel", "@Instantiated public let screenBuilder: SendableInstantiator<Screen>"], conformances: ", Sendable"),
			],
			middle: [
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"], conformances: ", Sendable"),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received(onlyIfAvailable: true) public let id: Int?", "@Received(onlyIfAvailable: true) public let mark: Mark?"], conformances: ", Sendable"),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"], conformances: ", Sendable"),
			],
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate(7)")],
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
			            .init(gadget: { _ in LiveGadget(id: nil, mark: nil) })
			        }
			        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Middle_Outer.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceSendableBuilder: { _ in __safeDI_level_Inner_B5DE6097F33ED541(__safeDI_placeBuilder: { id in __safeDI_inner_serviceSendableBuilder(id: id) }) })
			        }
			        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder(id: Int?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id, mark: nil) })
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
	mutating func generate_readsOnlyValuesBuiltOnWayTaken_whenInnerBuildsTypeHoldingPlaceInsideAndOutsideSendableFunction() async throws {
		// `Inner` builds `Panel` at its root and inside the `@Sendable` function of its `screenBuilder`. `Outer` fills `Panel`'s
		// `service` with `DefaultService`, whose `gadget` only `App` can build. `LiveGadget` reads `id`, and the `mark` that `Screen`
		// builds, which only the way through `screenBuilder` holds.
		try await expectPlaceInsideFill(
			feature: [
				"public protocol Service: Sendable {}\npublic protocol Gadget: Sendable {}",
				seamFixtureType(named: "Mark", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Panel", declarations: ["@Instantiated public let service: any Service"], conformances: ", Sendable"),
				seamFixtureType(named: "Screen", declarations: ["@Forwarded public let id: Int", "@Instantiated public let mark: Mark", "@Instantiated public let panel: Panel"], conformances: ", Sendable"),
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let panel: Panel", "@Instantiated public let screenBuilder: SendableInstantiator<Screen>"], conformances: ", Sendable"),
			],
			middle: [
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"], conformances: ", Sendable"),
			],
			app: [
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received(onlyIfAvailable: true) public let id: Int?", "@Received(onlyIfAvailable: true) public let mark: Mark?"], conformances: ", Sendable"),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"], conformances: ", Sendable"),
			],
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate(7)")],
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
			            .init(panel: { values_id, values_mark in __safeDI_panel_(up: up.panel(values_id, values_mark)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_panel_(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Panel<any Service> {
			            .init(service: { __safeDI_service_(up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
			            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
			            return DefaultService(gadget: gadget)
			        }
			        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
			            _ = Inner.__safeDI_Inner_D390FB8C210BB737.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up), __safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up_above))
			        }
			        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()), up_above: __safeDI_gadgetSendableBuilder.inner_serviceSendableBuilder(SafeDISendableScope_Gadget.inner_serviceSendableBuilder_Values()))
			        self.init(inner: inner)
			    }
			}

			public typealias __safeDI_Middle_Outer = Outer

			extension Outer {
			    public enum __safeDI_Outer_8C401215AF32EA68 {}
			}
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			import class Feature.Mark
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

			nonisolated func __safeDI_level_Inner_B5DE6097F33ED541<__safeDI_Built>(__safeDI_placeBuilder: @escaping @Sendable (Int?, Mark?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			    .init(screenBuilder: { __safeDI_level_Inner_10C866D383716ABD(__safeDI_placeBuilder: { id, mark in __safeDI_placeBuilder(id, mark) }) })
			}

			nonisolated func __safeDI_level_Inner_10C866D383716ABD<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Int?, Mark?) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
			    .init(panel: { values_id, values_mark in __safeDI_level_Inner_1AF53D66BF97AE2B(__safeDI_placeBuilder: { __safeDI_placeBuilder(values_id, values_mark) }) })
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
			            .init(gadget: { _ in LiveGadget(id: nil, mark: nil) })
			        }
			        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Middle_Outer.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(inner_serviceSendableBuilder: { _ in __safeDI_level_Inner_B5DE6097F33ED541(__safeDI_placeBuilder: { id, mark in __safeDI_inner_serviceSendableBuilder(id: id, mark: mark) }) })
			        }
			        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder(id: Int?, mark: Mark?) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { _ in LiveGadget(id: id, mark: mark) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_8C401215AF32EA68.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder(), __safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}
			""",
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Inner`, a seam whose `rootDeclarations` build `Panel`, which builds `service`, a hole, at its root, and, through
	/// `screenBuilder`, in the `Screen` it builds, which declares `screenDeclarations` before its own `panel`: one case of
	/// `Inner`'s, `Panel_Scope.service`, stands for both places. Beside it, the protocols `Service` and `Gadget`, and `Session`.
	private static func panelInner(screenDeclarations: [String] = ["@Forwarded public let id: Int"], rootDeclarations: [String]) -> [String] {
		[
			"public protocol Service {}\npublic protocol Gadget {}",
			seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Panel", declarations: ["@Instantiated public let service: any Service"]),
			seamFixtureType(named: "Screen", declarations: screenDeclarations + ["@Instantiated public let panel: Panel"]),
			seamFixtureType(named: "Inner", isSeam: true, declarations: rootDeclarations),
		]
	}

	/// `Outer`, which calls `Inner`, and `DefaultService`, which fills `Inner`'s `service` and holds `gadget`, a place only
	/// `App` can build.
	private static let panelMiddle = [
		fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"]),
		seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"]),
	]

	/// `Inner`, a seam that builds `service`, a hole, at its root and in the `Screen` its `screenBuilder` builds, which also
	/// declares `screen`; and the protocols `Service` and `Gadget`.
	private static func inner(screen: [String], innerScreenBuilder: String = "Instantiator<Screen>", conformances: String = "") -> [String] {
		[
			"public protocol Service\(conformances.isEmpty ? "" : ": Sendable") {}\npublic protocol Gadget\(conformances.isEmpty ? "" : ": Sendable") {}",
			seamFixtureType(named: "Screen", declarations: screen + ["@Instantiated public let service: any Service"], conformances: conformances),
			seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let screenBuilder: \(innerScreenBuilder)", "@Instantiated public let service: any Service"], conformances: conformances),
		]
	}

	/// `Inner`, a seam whose `Screen` forwards `id` and holds `serviceBuilder`, an erased instantiator of the hole `Service`
	/// that forwards a `String`, or what `serviceBuilderType` forwards, with `rootDeclarations`.
	private static func forwardingInner(rootDeclarations: [String], serviceBuilderType: String = "ErasedInstantiator<String, any Service>") -> [String] {
		[
			"public protocol Service {}\npublic protocol Gadget {}",
			seamFixtureType(named: "Tag", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Forwarded public let id: Int", #"@Instantiated(fulfilledByType: "DefaultService") public let serviceBuilder: "# + serviceBuilderType]),
			seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: rootDeclarations),
		]
	}

	/// `Outer`, which instantiates `tag` and calls `Inner`, and `DefaultService`, which fills `Inner`'s `serviceBuilder`,
	/// forwards `name` and holds `gadget`, a place only `App` can build.
	private static let forwardingMiddle = [
		seamFixtureType(named: "DefaultService", isFinalClass: true, declarations: ["@Forwarded public let name: String", "@Instantiated public let gadget: any Gadget"], conformances: ", Service")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Service.self])\n"),
		seamFixtureType(named: "Outer", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let inner: Inner"]),
	]

	/// `LiveGadget`, which fills `gadget` and reads `tag`, and `id` and `name` only if available, and `Root`.
	private static let forwardingApp = [
		seamFixtureType(named: "LiveGadget", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) public let id: Int?", "@Received(onlyIfAvailable: true) public let name: String?", "@Received public let tag: Tag"], conformances: ", Gadget")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Gadget.self])\n"),
		seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let outer: Outer"]),
	]

	/// Six labels, in the order they sort.
	private static let sixLabels = ["uniform", "victor", "whiskey", "xray", "yankee", "zulu"]

	/// `Outer`, which calls `Inner`, and `DefaultService`, which fills `Inner`'s `service` and holds six places of `Gadget`
	/// labeled `labels`, in order, the last spelled `any Gadget` and the others `Gadget`.
	private static func middleSpellingGadgetSixWays(labels: [String]) -> [String] {
		[
			fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: labels.enumerated().map { "@Instantiated public let \($0.element): \($0.offset == labels.count - 1 ? "any Gadget" : "Gadget")" }),
			seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"]),
		]
	}

	/// `LiveGadget`, which fills every place of `Gadget`, and `Root`.
	private static let appFillingGadget = [
		fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: []),
		seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"]),
	]

	private static func fulfillingType(named name: String, fulfilling fulfilledType: String, declarations: [String], conformances: String = "") -> String {
		seamFixtureType(named: name, declarations: declarations, conformances: ", \(fulfilledType)\(conformances)")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilledType).self])\n")
	}

	/// `Feature`, which declares `Inner`; `Middle`, which declares `Outer` and what fills `Inner`'s holes; and `App`, which
	/// fills `Outer`'s places inside those fills.
	private static func modules(feature: [String], middle: [String], app: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "Middle", packageName: "Other", swiftFileContent: middle.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
	}

	/// Expects `Middle`'s and `App`'s generated files to be exactly `expectedMiddle` and `expectedApp`, each after the file
	/// header, and the modules to build, for each of `probes`, the values the same graph builds with no seam, every tree
	/// built inline.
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
		guard compileVerificationIsEnabled else { return }
		let inlineModules = Self.modules(feature: inlineFixture(feature), middle: inlineFixture(middle), app: inlineFixture(app))
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: inlineOutput, modules: inlineModules),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
