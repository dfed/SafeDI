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

/// Node records of filled calls (`NodeRecordsObservation.recordsFilledCalls`) lay out a fill that is handed a seam's
/// deferred parameter's memo, which it binds or takes as the memo and whose instance its tree reads, as the tree writes it.
/// A fill handed a memo where a `@Sendable` function is involved keeps its tree (`NodeRecordRefusal.fillHandedSendableMemo`).
/// One whose world answers a finding is refused for it (`NodeRecordRefusal.fillFinding`), so the world reports it in the
/// tree's place.
struct SafeDIToolNodeRecordsHandedMemoTests: ~Copyable {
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
	mutating func generate_laysOutAFillBindingAMemo_whenAPassedUpPlacesFillReadsTheDeferredValue() async throws {
		// `Inner` passes its place `serviceBuilder` up through `Outer`, and defers `token`: `Root`'s fill binds the memo the
		// place carries and `ServiceImpl` reads its instance.
		let (output, reports) = try await Self.layingOutRoots(SafeDIToolSeamPassedUpDeferredFieldTests.tokenModules(isRequired: true), filesToDelete: &filesToDelete)
		#expect(output.modules["Other"]?.generatedFiles == ["Other.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_serviceImpl_ServiceBuilder_Inner_serviceBuilder(token: LazilyInstantiated<Token>) -> ErasedInstantiator<(), any Service>.Builder {
		            func __safeDI_serviceBuilder() -> ServiceImpl {
		                ServiceImpl(token: token.instance)
		            }
		            return { _ in __safeDI_serviceBuilder() }
		        }
		        func __safeDI_serviceImpl_ServiceBuilder_Outer() -> Outer.__safeDI_ServiceImpl_ServiceCarrier<any Service> {
		            .init(inner: __safeDI_serviceImpl_ServiceBuilder_Inner())
		        }
		        func __safeDI_serviceImpl_ServiceBuilder_Inner() -> Inner.__safeDI_ServiceImpl_ServiceCarrier<any Service> {
		            .init(serviceBuilder: { values_token, values_reader in __safeDI_serviceImpl_ServiceBuilder_Inner_serviceBuilder(token: values_token) })
		        }
		        let token = Token()
		        func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_6A1529841AE42B03.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Outer(__safeDI_token: token, __safeDI_serviceImpl_ServiceBuilder: __safeDI_serviceImpl_ServiceBuilder_Outer())
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(token: token, outer: outer)
		    }
		}
		"""])
		Self.expectLaidOut(reports, root: "Root")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAFillTakingAMemo_whenItsTreeReadsTheValueTwiceThroughASeamDeferringIt() async throws {
		// `TopRoot` declares `chainToken` as a `SendableLazilyInstantiated`, but `Seam` defers it plainly: the fill takes the
		// plain memo as its function's parameter, and `ThingImpl` and `WrapperReader` read its instance.
		let (output, reports) = try await Self.layingOutRoots(
			SafeDIToolSeamPassedUpDeferredFieldTests.chainTokenModules(thingImpl: SafeDIToolSeamPassedUpDeferredFieldTests.thingImplReadingValueTwice, topChainToken: SafeDIToolSeamPassedUpDeferredFieldTests.rootSendableChainToken),
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["Top"]?.generatedFiles == ["Top.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(Other)
		import Other
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension TopRoot {
		    public convenience init() {
		        func __safeDI_thingServiceBuilder_Mid_Worker_Scope_thing(_ scope: Mid.SafeDIScope_ThingService.Worker_Scope.thing_Values, chainToken: LazilyInstantiated<ChainToken>) -> any ThingService {
		            func __safeDI_thing() -> ThingImpl {
		                let reader = WrapperReader(chainToken: chainToken.instance)
		                return ThingImpl(chainToken: chainToken.instance, reader: reader)
		            }
		            let thing: any ThingService = __safeDI_thing()
		            return thing
		        }
		        func __safeDI_thingServiceBuilder_Mid() -> Mid.SafeDIScope_ThingService.__safeDI_Builder<any ThingService> {
		            .init(outer_holeServiceBuilder: { _ in __safeDI_thingServiceBuilder_Mid_Outer() })
		        }
		        func __safeDI_thingServiceBuilder_Mid_HoleImpl_Scope(chainToken: LazilyInstantiated<ChainToken>) -> Mid.SafeDIScope_ThingService.HoleImpl_Scope.__safeDI_Builder<any ThingService> {
		            .init(workerBuilder: { _ in __safeDI_thingServiceBuilder_Mid_Worker_Scope(chainToken: chainToken) })
		        }
		        func __safeDI_thingServiceBuilder_Mid_Worker_Scope(chainToken: LazilyInstantiated<ChainToken>) -> Mid.SafeDIScope_ThingService.Worker_Scope.__safeDI_Builder<any ThingService> {
		            .init(thing: { scope in __safeDI_thingServiceBuilder_Mid_Worker_Scope_thing(scope, chainToken: chainToken) })
		        }
		        func __safeDI_thingServiceBuilder_Mid_Outer() -> Outer.__safeDI_HoleServiceCarrier<Mid.SafeDIScope_ThingService.HoleImpl_Scope.__safeDI_Builder<any ThingService>> {
		            .init(seam: __safeDI_thingServiceBuilder_Mid_Seam())
		        }
		        func __safeDI_thingServiceBuilder_Mid_Seam() -> Seam.__safeDI_HoleServiceCarrier<Mid.SafeDIScope_ThingService.HoleImpl_Scope.__safeDI_Builder<any ThingService>> {
		            .init(holeService: { values_chainToken, values_leafBuilder in __safeDI_thingServiceBuilder_Mid_HoleImpl_Scope(chainToken: values_chainToken) })
		        }
		        @Sendable nonisolated func __safeDI_chainToken() -> ChainToken {
		            ChainToken()
		        }
		        let chainToken = SendableLazilyInstantiated<ChainToken>(__safeDI_chainToken)
		        func __safeDI_mid() -> Mid {
		            _ = Mid.__safeDI_Mid_B2235C50011622D6.self // If this line does not compile, compile the code SafeDI generates for module Other into Other: under Bazel, add Other’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Mid(__safeDI_chainToken: chainToken.instance, __safeDI_thingServiceBuilder: __safeDI_thingServiceBuilder_Mid())
		        }
		        let mid: Mid = __safeDI_mid()
		        self.init(chainToken: chainToken, mid: mid)
		    }
		}
		"""])
		Self.expectLaidOut(reports, root: "TopRoot")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAFillTakingThePlacesOwnWrapper_whenItsTreeReadsOnlyThatWrapper() async throws {
		// The fill's tree reads `token` only as the `LazilyInstantiated` its place carries, so the levels hand that wrapper on
		// past the seam that defers the value, and the fill takes no memo of it.
		let (output, reports) = try await Self.layingOutRoots(SafeDIToolSeamCarriedWrapperReadTests.carriedWrapperModules(outerWrapper: "LazilyInstantiated", innerDefersSendable: false), filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_gizmoBuilder_Outer() -> Outer.SafeDIScope_Gizmo.__safeDI_Builder<any Gizmo> {
		            .init(inner_serviceBuilder: { values in __safeDI_gizmoBuilder_Outer_Inner(token: values.token) })
		        }
		        func __safeDI_gizmoBuilder_Outer_ServiceImpl_Scope(token: LazilyInstantiated<Token>) -> Outer.SafeDIScope_Gizmo.ServiceImpl_Scope.__safeDI_Builder<any Gizmo> {
		            .init(gizmo: { _ in
		                let gizmo: any Gizmo = GizmoImpl(token: token)
		                return gizmo
		            })
		        }
		        func __safeDI_gizmoBuilder_Outer_Inner(token: LazilyInstantiated<Token>) -> Inner.__safeDI_ServiceCarrier<Outer.SafeDIScope_Gizmo.ServiceImpl_Scope.__safeDI_Builder<any Gizmo>> {
		            .init(service: { values_token, values_leafBuilder in __safeDI_gizmoBuilder_Outer_ServiceImpl_Scope(token: token) })
		        }
		        func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_9D577CDC1CB8596F.self // If this line does not compile, compile the code SafeDI generates for module Session into Session: under Bazel, add Session’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Outer(__safeDI_gizmoBuilder: __safeDI_gizmoBuilder_Outer())
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(outer: outer)
		    }
		}
		"""])
		Self.expectLaidOut(reports, root: "Root")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesUpSendableWrapperBesideThePlacesOwnWrapper_whenFillReadsOneLabelOnlyAsThatWrapperAndAnotherAsASendableWrapper() async throws {
		// The fill's tree reads `token` only as the `LazilyInstantiated` its place carries, which leaves the memo of it out,
		// and `SendReader`, beneath it, reads `badge`, which `Inner` defers for `Leaf` and `Hub` passes up, as a
		// `SendableLazilyInstantiated`, so `Hub` takes that wrapper and hands `Outer` its instance.
		let (output, reports) = try await Self.layingOutRoots(Self.placeWrapperBesideSendableBadgeModules, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		extension Hub {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badge badge: SendableLazilyInstantiated<Badge>) {
		        @inline(never) func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_EEE17B52C16B84A6.self // If this line does not compile, compile the code SafeDI generates for module Session into Session: under Bazel, add Session’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) func __safeDI_gizmoBuilder_Outer_ServiceImpl_Scope_gizmo(_ scope: Outer.SafeDIScope_Gizmo.ServiceImpl_Scope.gizmo_Values, token: LazilyInstantiated<Token>) -> any Gizmo {
		                @inline(never) func __safeDI_gizmo() -> GizmoImpl {
		                    @inline(never) func __safeDI_sendReader() -> SendReader {
		                        let other: SendableLazilyInstantiated<Badge> = badge // Declared as SendReader.other
		                        return SendReader(other: other)
		                    }
		                    let sendReader: SendReader = __safeDI_sendReader()
		                    return GizmoImpl(token: token, sendReader: sendReader)
		                }
		                let gizmo: any Gizmo = __safeDI_gizmo()
		                return gizmo
		            }
		            @inline(never) func __safeDI_gizmoBuilder_Outer() -> Outer.SafeDIScope_Gizmo.__safeDI_Builder<any Gizmo> {
		                .init(inner_serviceBuilder: { values in __safeDI_gizmoBuilder_Outer_Inner(token: values.token) })
		            }
		            @inline(never) func __safeDI_gizmoBuilder_Outer_ServiceImpl_Scope(token: LazilyInstantiated<Token>) -> Outer.SafeDIScope_Gizmo.ServiceImpl_Scope.__safeDI_Builder<any Gizmo> {
		                .init(gizmo: { scope in __safeDI_gizmoBuilder_Outer_ServiceImpl_Scope_gizmo(scope, token: token) })
		            }
		            @inline(never) func __safeDI_gizmoBuilder_Outer_Inner(token: LazilyInstantiated<Token>) -> Inner.__safeDI_ServiceCarrier<Outer.SafeDIScope_Gizmo.ServiceImpl_Scope.__safeDI_Builder<any Gizmo>> {
		                .init(service: { values_badge, values_token, values_leafBuilder in __safeDI_gizmoBuilder_Outer_ServiceImpl_Scope(token: token) })
		            }
		            return Outer(__safeDI_badge: badge.instance, __safeDI_gizmoBuilder: __safeDI_gizmoBuilder_Outer())
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(outer: outer)
		    }
		}

		extension Hub {
		    public enum __safeDI_Hub_FA5501AE2A915365 {}
		}
		"""])
		Self.expectLaidOut(reports, root: "Hub")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAFillWhoseCaseCarriesASendableMemo_whenTheSeamDefersTheValueForASendableFunction() async throws {
		// `Inner` builds `Reader` in a `SendableInstantiator`, so it defers `token` as a `@Sendable` closure: the case of the
		// place `serviceBuilder` carries that `SendableLazilyInstantiated`, and `ServiceImpl`, built in plain code, reads its
		// instance.
		let (output, reports) = try await Self.layingOutRoots(Self.sendableTokenModules, filesToDelete: &filesToDelete)
		#expect(output.modules["Other"]?.generatedFiles == ["Other.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_serviceImpl_ServiceBuilder_Inner_serviceBuilder(token: SendableLazilyInstantiated<Token>) -> ErasedInstantiator<(), any Service>.Builder {
		            func __safeDI_serviceBuilder() -> ServiceImpl {
		                ServiceImpl(token: token.instance)
		            }
		            return { _ in __safeDI_serviceBuilder() }
		        }
		        func __safeDI_serviceImpl_ServiceBuilder_Outer() -> Outer.__safeDI_ServiceImpl_ServiceCarrier<any Service> {
		            .init(inner: __safeDI_serviceImpl_ServiceBuilder_Inner())
		        }
		        func __safeDI_serviceImpl_ServiceBuilder_Inner() -> Inner.__safeDI_ServiceImpl_ServiceCarrier<any Service> {
		            .init(serviceBuilder: { values_token, values_reader in __safeDI_serviceImpl_ServiceBuilder_Inner_serviceBuilder(token: values_token) })
		        }
		        let token = Token()
		        func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_006526674BF107E7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Outer(__safeDI_token: token, __safeDI_serviceImpl_ServiceBuilder: __safeDI_serviceImpl_ServiceBuilder_Outer())
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(token: token, outer: outer)
		    }
		}
		"""])
		Self.expectLaidOut(reports, root: "Root")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAFillTakingASendableMemo_whenItsTreeReadsTheMemoInsideASendableFunction() async throws {
		// As in the test above, `Root`'s fill takes the `SendableLazilyInstantiated` the place carries; `ServiceImpl` builds
		// `TokenLeaf`, which reads its instance, inside a `SendableInstantiator`'s `@Sendable` function.
		let (output, reports) = try await Self.layingOutRoots(Self.sendableTokenModulesReadInsideASendableFunction, filesToDelete: &filesToDelete)
		#expect(output.modules["Other"]?.generatedFiles == ["Other.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_serviceImpl_ServiceBuilder_Inner_serviceBuilder(token: SendableLazilyInstantiated<Token>) -> ErasedInstantiator<(), any Service>.Builder {
		            func __safeDI_serviceBuilder() -> ServiceImpl {
		                @Sendable nonisolated func __safeDI_leafBuilder() -> TokenLeaf {
		                    TokenLeaf(token: token.instance)
		                }
		                let leafBuilder = SendableInstantiator<TokenLeaf>(__safeDI_leafBuilder)
		                return ServiceImpl(leafBuilder: leafBuilder)
		            }
		            return { _ in __safeDI_serviceBuilder() }
		        }
		        func __safeDI_serviceImpl_ServiceBuilder_Outer() -> Outer.__safeDI_ServiceImpl_ServiceCarrier<any Service> {
		            .init(inner: __safeDI_serviceImpl_ServiceBuilder_Inner())
		        }
		        func __safeDI_serviceImpl_ServiceBuilder_Inner() -> Inner.__safeDI_ServiceImpl_ServiceCarrier<any Service> {
		            .init(serviceBuilder: { values_token, values_reader in __safeDI_serviceImpl_ServiceBuilder_Inner_serviceBuilder(token: values_token) })
		        }
		        let token = Token()
		        func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_006526674BF107E7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Outer(__safeDI_token: token, __safeDI_serviceImpl_ServiceBuilder: __safeDI_serviceImpl_ServiceBuilder_Outer())
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(token: token, outer: outer)
		    }
		}
		"""])
		Self.expectLaidOut(reports, root: "Root")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAFillTakingASendableMemo_whenItsTreeReadsThatWrapperBesideTheValue() async throws {
		// `ThingImpl` reads `chainToken` and builds `WrapperReader`, which reads `TopRoot`'s `SendableLazilyInstantiated`;
		// `SeamB` defers `chainToken` `@Sendable`, so the fill takes that memo, which its tree reads as the wrapper too
		// (`SafeDIToolSeamPassedUpDeferredFieldTests`' cell of these modules holds the output).
		let (_, reports) = try await Self.layingOutRoots(
			SafeDIToolSeamPassedUpDeferredFieldTests.chainTokenModules(thingImpl: SafeDIToolSeamPassedUpDeferredFieldTests.thingImplReadingValueAndSendableWrapper, topChainToken: "@Instantiated let chainToken: SendableLazilyInstantiated<ChainToken>", outerHoldsOnlySeamB: true),
			filesToDelete: &filesToDelete,
		)
		Self.expectLaidOut(reports, root: "TopRoot")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAFillReadingTheCallersWrapper_whenAFillHandedASendableMemoReadsOnlyThatWrapper() async throws {
		// `ThingImpl` builds `WrapperReader`, which receives `TopRoot`'s `SendableLazilyInstantiated`, and reads no value of
		// `chainToken`: `SeamB` defers `chainToken` `@Sendable`, and the fill reads `TopRoot`'s declaration rather than the memo,
		// so it takes no memo and is declared where the call is, as the tree declares it.
		let (output, reports) = try await Self.layingOutRoots(
			SafeDIToolSeamPassedUpDeferredFieldTests.chainTokenModules(thingImpl: SafeDIToolSeamPassedUpDeferredFieldTests.thingImplReadingOnlySendableWrapper, topChainToken: SafeDIToolSeamPassedUpDeferredFieldTests.rootSendableChainToken, outerHoldsOnlySeamB: true),
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["Top"]?.generatedFiles == ["Top.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(Other)
		import Other
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension TopRoot {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_chainToken() -> ChainToken {
		            ChainToken()
		        }
		        let chainToken = SendableLazilyInstantiated<ChainToken>(__safeDI_chainToken)
		        func __safeDI_mid() -> Mid {
		            _ = Mid.__safeDI_Mid_BE7FCB427F408D90.self // If this line does not compile, compile the code SafeDI generates for module Other into Other: under Bazel, add Other’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_thingServiceBuilder_Mid_Worker_Scope_thing(_ scope: Mid.SafeDIScope_ThingService.Worker_Scope.thing_Values) -> any ThingService {
		                func __safeDI_thing() -> ThingImpl {
		                    let reader = WrapperReader(chainToken: chainToken)
		                    return ThingImpl(reader: reader)
		                }
		                let thing: any ThingService = __safeDI_thing()
		                return thing
		            }
		            func __safeDI_thingServiceBuilder_Mid() -> Mid.SafeDIScope_ThingService.__safeDI_Builder<any ThingService> {
		                .init(outer_holeServiceBuilder: { _ in __safeDI_thingServiceBuilder_Mid_Outer() })
		            }
		            func __safeDI_thingServiceBuilder_Mid_HoleImpl_Scope() -> Mid.SafeDIScope_ThingService.HoleImpl_Scope.__safeDI_Builder<any ThingService> {
		                .init(workerBuilder: { _ in __safeDI_thingServiceBuilder_Mid_Worker_Scope() })
		            }
		            func __safeDI_thingServiceBuilder_Mid_Worker_Scope() -> Mid.SafeDIScope_ThingService.Worker_Scope.__safeDI_Builder<any ThingService> {
		                .init(thing: { scope in __safeDI_thingServiceBuilder_Mid_Worker_Scope_thing(scope) })
		            }
		            func __safeDI_thingServiceBuilder_Mid_Outer() -> Outer.__safeDI_HoleServiceCarrier<Mid.SafeDIScope_ThingService.HoleImpl_Scope.__safeDI_Builder<any ThingService>> {
		                .init(seamB: __safeDI_thingServiceBuilder_Mid_SeamB())
		            }
		            func __safeDI_thingServiceBuilder_Mid_SeamB() -> SeamB.__safeDI_HoleServiceCarrier<Mid.SafeDIScope_ThingService.HoleImpl_Scope.__safeDI_Builder<any ThingService>> {
		                .init(holeService: { values_chainToken, values_leafBuilder in __safeDI_thingServiceBuilder_Mid_HoleImpl_Scope() })
		            }
		            return Mid(__safeDI_chainToken: chainToken.instance, __safeDI_thingServiceBuilder: __safeDI_thingServiceBuilder_Mid())
		        }
		        let mid: Mid = __safeDI_mid()
		        self.init(chainToken: chainToken, mid: mid)
		    }
		}
		"""])
		Self.expectLaidOut(reports, root: "TopRoot")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAPlaceASendableBuilderBuilds_whenAnotherPlaceOfItsCallIsHandedAMemo() async throws {
		// `Inner` defers `token` for `serviceBuilder`'s fill and builds `gadgetBuilder`, another place, in a
		// `SendableErasedInstantiator`: the seam's `@Sendable` builder builds that place, whose fill takes no memo.
		let (output, reports) = try await Self.layingOutRoots(Self.tokenModulesWithSendableGadgetPlace, filesToDelete: &filesToDelete)
		#expect(output.modules["Other"]?.generatedFiles == ["Other.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_gadgetImpl_GadgetSendableBuilder_Inner_gadgetBuilder() -> SendableErasedInstantiator<(), any Gadget>.Builder {
		            @Sendable nonisolated func __safeDI_gadgetBuilder() -> GadgetImpl {
		                GadgetImpl()
		            }
		            return { _ in __safeDI_gadgetBuilder() }
		        }
		        func __safeDI_serviceImpl_ServiceBuilder_Inner_serviceBuilder(token: LazilyInstantiated<Token>) -> ErasedInstantiator<(), any Service>.Builder {
		            func __safeDI_serviceBuilder() -> ServiceImpl {
		                ServiceImpl(token: token.instance)
		            }
		            return { _ in __safeDI_serviceBuilder() }
		        }
		        @Sendable nonisolated func __safeDI_gadgetImpl_GadgetSendableBuilder_Outer() -> Outer.__safeDI_GadgetImpl_GadgetSendableCarrier<any Gadget> {
		            .init(inner_Sendable: __safeDI_gadgetImpl_GadgetSendableBuilder_Inner())
		        }
		        @Sendable nonisolated func __safeDI_gadgetImpl_GadgetSendableBuilder_Inner() -> Inner.__safeDI_GadgetImpl_GadgetSendableCarrier<any Gadget> {
		            .init(gadgetBuilder: { __safeDI_gadgetImpl_GadgetSendableBuilder_Inner_gadgetBuilder() })
		        }
		        func __safeDI_serviceImpl_ServiceBuilder_Outer() -> Outer.__safeDI_ServiceImpl_ServiceCarrier<any Service> {
		            .init(inner: __safeDI_serviceImpl_ServiceBuilder_Inner())
		        }
		        func __safeDI_serviceImpl_ServiceBuilder_Inner() -> Inner.__safeDI_ServiceImpl_ServiceCarrier<any Service> {
		            .init(serviceBuilder: { values_token, values_reader in __safeDI_serviceImpl_ServiceBuilder_Inner_serviceBuilder(token: values_token) })
		        }
		        let token = Token()
		        func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_0F9F72A1FD315B76.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Outer(__safeDI_token: token, __safeDI_gadgetImpl_GadgetSendableBuilder: __safeDI_gadgetImpl_GadgetSendableBuilder_Outer(), __safeDI_serviceImpl_ServiceBuilder: __safeDI_serviceImpl_ServiceBuilder_Outer())
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(token: token, outer: outer)
		    }
		}
		"""])
		Self.expectLaidOut(reports, root: "Root")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAFillReadingTheCallersSendableWrapper_whenAFillHandedAPlainMemoReadsOnlyThatWrapper() async throws {
		// `ThingImpl` and `WrapperReader` receive `chainToken` as a `SendableLazilyInstantiated` and never its value, so the
		// fill binds none of the plain memo `Seam` hands it and reads `TopRoot`'s wrapper, as the tree does.
		let (output, reports) = try await Self.layingOutRoots(
			SafeDIToolSeamPassedUpDeferredFieldTests.chainTokenModules(thingImpl: SafeDIToolSeamPassedUpDeferredFieldTests.thingImplReadingSendableWrapperTwice, topChainToken: SafeDIToolSeamPassedUpDeferredFieldTests.rootSendableChainToken),
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["Top"]?.generatedFiles == ["Top.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(Other)
		import Other
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension TopRoot {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_chainToken() -> ChainToken {
		            ChainToken()
		        }
		        let chainToken = SendableLazilyInstantiated<ChainToken>(__safeDI_chainToken)
		        func __safeDI_mid() -> Mid {
		            _ = Mid.__safeDI_Mid_B2235C50011622D6.self // If this line does not compile, compile the code SafeDI generates for module Other into Other: under Bazel, add Other’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_thingServiceBuilder_Mid_Worker_Scope_thing(_ scope: Mid.SafeDIScope_ThingService.Worker_Scope.thing_Values) -> any ThingService {
		                func __safeDI_thing() -> ThingImpl {
		                    let reader = WrapperReader(chainToken: chainToken)
		                    return ThingImpl(chainToken: chainToken, reader: reader)
		                }
		                let thing: any ThingService = __safeDI_thing()
		                return thing
		            }
		            func __safeDI_thingServiceBuilder_Mid() -> Mid.SafeDIScope_ThingService.__safeDI_Builder<any ThingService> {
		                .init(outer_holeServiceBuilder: { _ in __safeDI_thingServiceBuilder_Mid_Outer() })
		            }
		            func __safeDI_thingServiceBuilder_Mid_HoleImpl_Scope() -> Mid.SafeDIScope_ThingService.HoleImpl_Scope.__safeDI_Builder<any ThingService> {
		                .init(workerBuilder: { _ in __safeDI_thingServiceBuilder_Mid_Worker_Scope() })
		            }
		            func __safeDI_thingServiceBuilder_Mid_Worker_Scope() -> Mid.SafeDIScope_ThingService.Worker_Scope.__safeDI_Builder<any ThingService> {
		                .init(thing: { scope in __safeDI_thingServiceBuilder_Mid_Worker_Scope_thing(scope) })
		            }
		            func __safeDI_thingServiceBuilder_Mid_Outer() -> Outer.__safeDI_HoleServiceCarrier<Mid.SafeDIScope_ThingService.HoleImpl_Scope.__safeDI_Builder<any ThingService>> {
		                .init(seam: __safeDI_thingServiceBuilder_Mid_Seam())
		            }
		            func __safeDI_thingServiceBuilder_Mid_Seam() -> Seam.__safeDI_HoleServiceCarrier<Mid.SafeDIScope_ThingService.HoleImpl_Scope.__safeDI_Builder<any ThingService>> {
		                .init(holeService: { values_chainToken, values_leafBuilder in __safeDI_thingServiceBuilder_Mid_HoleImpl_Scope() })
		            }
		            return Mid(__safeDI_chainToken: chainToken.instance, __safeDI_thingServiceBuilder: __safeDI_thingServiceBuilder_Mid())
		        }
		        let mid: Mid = __safeDI_mid()
		        self.init(chainToken: chainToken, mid: mid)
		    }
		}
		"""])
		Self.expectLaidOut(reports, root: "TopRoot")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAFillReadingTheCallersSendableWrapper_whenAFillHandedAPlainMemoReadsOnlyThatWrapperThroughAnAlias() async throws {
		// As above, with `ThingImpl` reading the wrapper through a rename of `chainToken`.
		let (output, reports) = try await Self.layingOutRoots(
			SafeDIToolSeamPassedUpDeferredFieldTests.chainTokenModules(
				thingImpl: SafeDIToolSeamPassedUpDeferredFieldTests.thingImplReadingThroughAlias(tokenType: "SendableLazilyInstantiated<ChainToken>", readerType: "SendableLazilyInstantiated<ChainToken>"),
				topChainToken: SafeDIToolSeamPassedUpDeferredFieldTests.rootSendableChainToken,
			),
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["Top"]?.generatedFiles == ["Top.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(Other)
		import Other
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension TopRoot {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_chainToken() -> ChainToken {
		            ChainToken()
		        }
		        let chainToken = SendableLazilyInstantiated<ChainToken>(__safeDI_chainToken)
		        func __safeDI_mid() -> Mid {
		            _ = Mid.__safeDI_Mid_B2235C50011622D6.self // If this line does not compile, compile the code SafeDI generates for module Other into Other: under Bazel, add Other’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_thingServiceBuilder_Mid_Worker_Scope_thing(_ scope: Mid.SafeDIScope_ThingService.Worker_Scope.thing_Values) -> any ThingService {
		                func __safeDI_thing() -> ThingImpl {
		                    let token: SendableLazilyInstantiated<ChainToken> = chainToken // Declared as ThingImpl.token
		                    let reader = WrapperReader(chainToken: chainToken)
		                    return ThingImpl(token: token, reader: reader)
		                }
		                let thing: any ThingService = __safeDI_thing()
		                return thing
		            }
		            func __safeDI_thingServiceBuilder_Mid() -> Mid.SafeDIScope_ThingService.__safeDI_Builder<any ThingService> {
		                .init(outer_holeServiceBuilder: { _ in __safeDI_thingServiceBuilder_Mid_Outer() })
		            }
		            func __safeDI_thingServiceBuilder_Mid_HoleImpl_Scope() -> Mid.SafeDIScope_ThingService.HoleImpl_Scope.__safeDI_Builder<any ThingService> {
		                .init(workerBuilder: { _ in __safeDI_thingServiceBuilder_Mid_Worker_Scope() })
		            }
		            func __safeDI_thingServiceBuilder_Mid_Worker_Scope() -> Mid.SafeDIScope_ThingService.Worker_Scope.__safeDI_Builder<any ThingService> {
		                .init(thing: { scope in __safeDI_thingServiceBuilder_Mid_Worker_Scope_thing(scope) })
		            }
		            func __safeDI_thingServiceBuilder_Mid_Outer() -> Outer.__safeDI_HoleServiceCarrier<Mid.SafeDIScope_ThingService.HoleImpl_Scope.__safeDI_Builder<any ThingService>> {
		                .init(seam: __safeDI_thingServiceBuilder_Mid_Seam())
		            }
		            func __safeDI_thingServiceBuilder_Mid_Seam() -> Seam.__safeDI_HoleServiceCarrier<Mid.SafeDIScope_ThingService.HoleImpl_Scope.__safeDI_Builder<any ThingService>> {
		                .init(holeService: { values_chainToken, values_leafBuilder in __safeDI_thingServiceBuilder_Mid_HoleImpl_Scope() })
		            }
		            return Mid(__safeDI_chainToken: chainToken.instance, __safeDI_thingServiceBuilder: __safeDI_thingServiceBuilder_Mid())
		        }
		        let mid: Mid = __safeDI_mid()
		        self.init(chainToken: chainToken, mid: mid)
		    }
		}
		"""])
		Self.expectLaidOut(reports, root: "TopRoot")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersTheFindingFromTheWorld_whenAFillHandedAMemoReadsASendableWrapperItsSeamDoesNotCarry() async {
		// `WrapperReader` reads `Outer`'s `SendableLazilyInstantiated`, which `Seam` does not carry. The records refuse the
		// fill for that finding rather than for the memo, so the root's world answers it in place of the tree
		// (`SafeDIToolSeamPassedUpDeferredFieldTests`' cell of these modules holds the error).
		let fallbacks = await Self.treeFallbacks(
			ofRoot: "TopRoot",
			SafeDIToolSeamPassedUpDeferredFieldTests.chainTokenModules(thingImpl: SafeDIToolSeamPassedUpDeferredFieldTests.thingImplReadingOnlySendableWrapper, outerDeclaresChainToken: true, outerChainToken: "SendableLazilyInstantiated<ChainToken>"),
			filesToDelete: &filesToDelete,
		)
		#expect(fallbacks == [], "The root built a tree: \(fallbacks)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAFillBindingTheValue_whenAFillHandedAMemoBuildsItsReaderInsideASendableFunction() async throws {
		// `HoleImpl` builds `ChainLeaf`, which receives `chainToken`, inside a `SendableInstantiator`'s `@Sendable` function,
		// which cannot capture the `LazilyInstantiated` memo: the fill binds the value instead, as the tree does.
		let (output, reports) = try await Self.layingOutRoots(
			SafeDIToolSeamPassedUpDeferredFieldTests.chainModules(holeImpl: """
			@Instantiable(fulfillingAdditionalTypes: [HoleService.self])
			public final class HoleImpl: Instantiable, HoleService, @unchecked Sendable {
				public init(leafBuilder: SendableInstantiator<ChainLeaf>) { self.leafBuilder = leafBuilder }
				@Instantiated let leafBuilder: SendableInstantiator<ChainLeaf>
			}
			"""),
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["Other"]?.generatedFiles == ["Other.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension OtherRoot {
		    public convenience init() {
		        func __safeDI_holeServiceBuilder_Seam_holeService(_ scope_chainToken: LazilyInstantiated<ChainToken>, _ scope_chainLeaf: ChainLeaf) -> any HoleService {
		            let chainToken = scope_chainToken.instance
		            func __safeDI_holeService() -> HoleImpl {
		                @Sendable nonisolated func __safeDI_leafBuilder() -> ChainLeaf {
		                    ChainLeaf(chainToken: chainToken)
		                }
		                let leafBuilder = SendableInstantiator<ChainLeaf>(__safeDI_leafBuilder)
		                return HoleImpl(leafBuilder: leafBuilder)
		            }
		            let holeService: any HoleService = __safeDI_holeService()
		            return holeService
		        }
		        func __safeDI_holeServiceBuilder_Outer() -> Outer.__safeDI_HoleServiceCarrier<any HoleService> {
		            .init(seam: __safeDI_holeServiceBuilder_Seam())
		        }
		        func __safeDI_holeServiceBuilder_Seam() -> Seam.__safeDI_HoleServiceCarrier<any HoleService> {
		            .init(holeService: { scope_chainToken, scope_chainLeaf in __safeDI_holeServiceBuilder_Seam_holeService(scope_chainToken, scope_chainLeaf) })
		        }
		        let chainToken = ChainToken()
		        func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_F749E2F13816EE85.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Outer(__safeDI_chainToken: chainToken, __safeDI_holeServiceBuilder: __safeDI_holeServiceBuilder_Outer())
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(chainToken: chainToken, outer: outer)
		    }
		}
		"""])
		Self.expectLaidOut(reports, root: "OtherRoot")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAFillBindingTheValue_whenAFillHandedAMemoAlsoCallsASeamWhoseFillReadsNoneOfIt() async throws {
		// `HoleImpl` builds `ChainLeaf`, which receives `chainToken`, inside a `SendableInstantiator`'s `@Sendable` function, and
		// calls the seam `Pin`, filling its place with `PinFill`, whose tree reads no memo: the fill binds the value, as the
		// tree does, whether or not the nested fill's function is `@Sendable`.
		let modules = SafeDIToolSeamPassedUpDeferredFieldTests.chainModules(holeImpl: """
		@Instantiable(fulfillingAdditionalTypes: [PinService.self])
		public final class PinFill: Instantiable, PinService {
			public init() {}
		}

		@Instantiable(fulfillingAdditionalTypes: [HoleService.self])
		public final class HoleImpl: Instantiable, HoleService, @unchecked Sendable {
			public init(leafBuilder: SendableInstantiator<ChainLeaf>, pin: Pin) {
				self.leafBuilder = leafBuilder
				self.pin = pin
			}
			@Instantiated let leafBuilder: SendableInstantiator<ChainLeaf>
			@Instantiated let pin: Pin
		}
		""")
		let pinModule = """
		import SafeDI

		public protocol PinService: Sendable {}

		@Instantiable(generateDependencyTree: true)
		public final class Pin: Instantiable, Sendable {
			public init(pinService: any PinService) { self.pinService = pinService }
			@Instantiated let pinService: any PinService
		}
		"""
		let (output, reports) = try await Self.layingOutRoots(
			[ModuleFixture(name: "Core", packageName: "Min", swiftFileContent: modules[0].swiftFileContent + [pinModule])] + modules.dropFirst(),
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["Other"]?.generatedFiles == ["Other.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension OtherRoot {
		    public convenience init() {
		        func __safeDI_holeServiceBuilder_Seam_holeService(_ scope_chainToken: LazilyInstantiated<ChainToken>, _ scope_chainLeaf: ChainLeaf) -> any HoleService {
		            let chainToken = scope_chainToken.instance
		            func __safeDI_holeService() -> HoleImpl {
		                @Sendable nonisolated func __safeDI_leafBuilder() -> ChainLeaf {
		                    ChainLeaf(chainToken: chainToken)
		                }
		                let leafBuilder = SendableInstantiator<ChainLeaf>(__safeDI_leafBuilder)
		                func __safeDI_pin() -> Pin {
		                    _ = Pin.__safeDI_Pin_CF8BC59DA056F8D6.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Pin(__safeDI_pinServiceBuilder: __safeDI_pinServiceBuilder_Pin())
		                }
		                let pin: Pin = __safeDI_pin()
		                return HoleImpl(leafBuilder: leafBuilder, pin: pin)
		            }
		            let holeService: any HoleService = __safeDI_holeService()
		            return holeService
		        }
		        func __safeDI_pinServiceBuilder_Pin() -> Pin.__safeDI_PinServiceCarrier<any PinService> {
		            .init(pinService: {
		                let pinService: any PinService = PinFill()
		                return pinService
		            })
		        }
		        func __safeDI_holeServiceBuilder_Outer() -> Outer.__safeDI_HoleServiceCarrier<any HoleService> {
		            .init(seam: __safeDI_holeServiceBuilder_Seam())
		        }
		        func __safeDI_holeServiceBuilder_Seam() -> Seam.__safeDI_HoleServiceCarrier<any HoleService> {
		            .init(holeService: { scope_chainToken, scope_chainLeaf in __safeDI_holeServiceBuilder_Seam_holeService(scope_chainToken, scope_chainLeaf) })
		        }
		        let chainToken = ChainToken()
		        func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_F749E2F13816EE85.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Outer(__safeDI_chainToken: chainToken, __safeDI_holeServiceBuilder: __safeDI_holeServiceBuilder_Outer())
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(chainToken: chainToken, outer: outer)
		    }
		}
		"""])
		Self.expectLaidOut(reports, root: "OtherRoot")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAFillReadingTheCallersWrapper_whenAFillHandedNoMemoReadsTheWrapperOfALabelAnotherFillIsHanded() async throws {
		// `Mid` builds `Worker` itself, whose fill of `thing` is handed nothing, while `SeamB`'s route hands its fill a
		// `@Sendable` memo of `chainToken`: the fill `Mid` builds reads `TopRoot`'s `SendableLazilyInstantiated`, as the tree's does.
		let (output, reports) = try await Self.layingOutRoots(
			SafeDIToolSeamPassedUpDeferredFieldTests.chainTokenModules(thingImpl: SafeDIToolSeamPassedUpDeferredFieldTests.thingImplReadingOnlySendableWrapper, topChainToken: SafeDIToolSeamPassedUpDeferredFieldTests.rootSendableChainToken, midWorkerBuilder: true, outerHoldsOnlySeamB: true),
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["Top"]?.generatedFiles == ["Top.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(Other)
		import Other
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension TopRoot {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_chainToken() -> ChainToken {
		            ChainToken()
		        }
		        let chainToken = SendableLazilyInstantiated<ChainToken>(__safeDI_chainToken)
		        func __safeDI_mid() -> Mid {
		            _ = Mid.__safeDI_Mid_7E09C03CD73608BB.self // If this line does not compile, compile the code SafeDI generates for module Other into Other: under Bazel, add Other’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_thingServiceBuilder_Mid_Worker_Scope_thing(_ scope: Mid.SafeDIScope_ThingService.Worker_Scope.thing_Values) -> any ThingService {
		                func __safeDI_thing() -> ThingImpl {
		                    let reader = WrapperReader(chainToken: chainToken)
		                    return ThingImpl(reader: reader)
		                }
		                let thing: any ThingService = __safeDI_thing()
		                return thing
		            }
		            func __safeDI_thingServiceBuilder_Mid() -> Mid.SafeDIScope_ThingService.__safeDI_Builder<any ThingService> {
		                .init(outer_holeServiceBuilder: { _ in __safeDI_thingServiceBuilder_Mid_Outer() }, midWorkerBuilder: { _ in __safeDI_thingServiceBuilder_Mid_Worker_Scope() })
		            }
		            func __safeDI_thingServiceBuilder_Mid_HoleImpl_Scope() -> Mid.SafeDIScope_ThingService.HoleImpl_Scope.__safeDI_Builder<any ThingService> {
		                .init(workerBuilder: { _ in __safeDI_thingServiceBuilder_Mid_Worker_Scope() })
		            }
		            func __safeDI_thingServiceBuilder_Mid_Worker_Scope() -> Mid.SafeDIScope_ThingService.Worker_Scope.__safeDI_Builder<any ThingService> {
		                .init(thing: { scope in __safeDI_thingServiceBuilder_Mid_Worker_Scope_thing(scope) })
		            }
		            func __safeDI_thingServiceBuilder_Mid_Outer() -> Outer.__safeDI_HoleServiceCarrier<Mid.SafeDIScope_ThingService.HoleImpl_Scope.__safeDI_Builder<any ThingService>> {
		                .init(seamB: __safeDI_thingServiceBuilder_Mid_SeamB())
		            }
		            func __safeDI_thingServiceBuilder_Mid_SeamB() -> SeamB.__safeDI_HoleServiceCarrier<Mid.SafeDIScope_ThingService.HoleImpl_Scope.__safeDI_Builder<any ThingService>> {
		                .init(holeService: { values_chainToken, values_leafBuilder in __safeDI_thingServiceBuilder_Mid_HoleImpl_Scope() })
		            }
		            return Mid(__safeDI_chainToken: chainToken.instance, __safeDI_thingServiceBuilder: __safeDI_thingServiceBuilder_Mid())
		        }
		        let mid: Mid = __safeDI_mid()
		        self.init(chainToken: chainToken, mid: mid)
		    }
		}
		"""])
		Self.expectLaidOut(reports, root: "TopRoot")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsHandedMemosInWorkLinearInTheSeamCalls_whenRootMakesManyFilledCalls() async throws {
		// `Root` makes n calls of the seam `S`, each filling its place `api`: the records of each filled call read the memos
		// handed each of its fills once, so the work per call stays the same from 10 calls to 20 and 40.
		var workPerCall = [Double]()
		for callCount in [10, 20, 40] {
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			var filesMade = [URL]()
			_ = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
					try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
						try await executeSafeDIToolMultiModuleTest(modules: Self.modulesOfRootMakingFilledCalls(count: callCount), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
					}
				}
			}
			filesToDelete += filesMade
			continuation.finish()
			var work = 0
			for await counted in stream where counted.step == .readingHandedMemosOfFilledCall {
				work += counted.elementCount
			}
			workPerCall.append(Double(work) / Double(callCount))
		}
		#expect(workPerCall.allSatisfy { $0 > 0 })
		#expect(workPerCall.allSatisfy { $0 <= workPerCall[0] * 1.1 }, "work per call at 10, 20 and 40 calls: \(workPerCall)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsCallersInWorkLinearInTheSeamCalls_whenRootMakesManyFilledCalls() async throws {
		// `Root` makes n calls of the seam `S`, each filling its place `api`. A world maps its variants to their callers once
		// for all of its filled calls, for the sources of their fills' caller reads and for the calls enclosing each, and
		// numbers the labels each declaration declares itself once beside it, so each step's work per call stays the same
		// from 10 calls to 20 and 40. Made for each call, either grew with the calls times the world.
		let steps: [GenerationWork.Step] = [.findingCallersOfVariants, .indexingOwnDeclarationsByLabel]
		var workPerCallByStep = [GenerationWork.Step: [Double]]()
		for callCount in [10, 20, 40] {
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			var filesMade = [URL]()
			_ = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
					try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
						try await executeSafeDIToolMultiModuleTest(modules: Self.modulesOfRootMakingFilledCalls(count: callCount), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
					}
				}
			}
			filesToDelete += filesMade
			continuation.finish()
			var workByStep = [GenerationWork.Step: Int]()
			for await counted in stream where steps.contains(counted.step) {
				workByStep[counted.step, default: 0] += counted.elementCount
			}
			for step in steps {
				workPerCallByStep[step, default: []].append(Double(workByStep[step, default: 0]) / Double(callCount))
			}
		}
		for step in steps {
			let workPerCall = workPerCallByStep[step, default: []]
			#expect(workPerCall.count == 3 && workPerCall.allSatisfy { $0 > 0 }, "\(step.rawValue): \(workPerCall)")
			#expect(workPerCall.allSatisfy { $0 <= workPerCall[0] * 1.1 }, "\(step.rawValue) work per call at 10, 20 and 40 calls: \(workPerCall)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilToTheFillOfTheCaseHandingNothing_whenAnotherCaseOfTheFillHandsTheValuesMemo() async throws {
		// `HoleImpl` fills `holeService` of both `HoleOwner`, whose case hands `holeTangleMark`'s memo, and `HoleStageOwner`,
		// whose case hands nothing, and `HoleTrackerImpl` beneath it calls `HoleSeam`, which reads `holeTangleMark` only if
		// available. `Root0` declares no `holeTangleMark`: `HoleStageOwner`'s fill passes `nil`, `HoleOwner`'s the memo's
		// instance (graph fuzzer seed 4686).
		let (output, reports) = try await Self.layingOutRoots(Self.fillOfCaseHandingNothingModules, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root0 {
		    public convenience init() {
		        func __safeDI_holeTangleServiceBuilder_HoleOuter() -> HoleOuter.__safeDI_HoleTangleServiceCarrier<any HoleTangleService> {
		            .init(holeSeam: __safeDI_holeTangleServiceBuilder_HoleSeam())
		        }
		        @Sendable nonisolated func __safeDI_holeTangleServiceBuilder_HoleSeam() -> HoleSeam.__safeDI_HoleTangleServiceCarrier<any HoleTangleService> {
		            .init(holeTangleTValue: { values_holeTangleMark, values_holeStagerBuilder, values_holeOwnerBuilder in __safeDI_holeTangleServiceBuilder_HoleSeam_HoleTangleT_Scope() })
		        }
		        @Sendable nonisolated func __safeDI_holeTangleServiceBuilder_HoleSeam_HoleTangleT_Scope() -> HoleSeam.__safeDI_HoleTangleServiceCarrier_HoleTangleT<any HoleTangleService> {
		            .init(
		                holeTangleC: { values_holeTangleReader in __safeDI_holeTangleServiceBuilder_HoleSeam_HoleTangleC_Scope() },
		                holeTangleService: { scope_holeTangleReader, scope_holeTangleC in
		                    let holeTangleService: any HoleTangleService = HoleTangleImpl()
		                    return holeTangleService
		                }
		            )
		        }
		        @Sendable nonisolated func __safeDI_holeTangleServiceBuilder_HoleSeam_HoleTangleC_Scope() -> HoleSeam.__safeDI_HoleTangleServiceCarrier_HoleTangleC<any HoleTangleService> {
		            .init(holeTangleT: { __safeDI_holeTangleServiceBuilder_HoleSeam_HoleTangleT_Scope() })
		        }
		        func __safeDI_holeOuter() -> HoleOuter {
		            _ = HoleOuter.__safeDI_HoleOuter_CDAE8A11D8D487F7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @Sendable nonisolated func __safeDI_holeServiceBuilder_HoleSeam_HoleOwner_Scope_holeService(holeTangleMark: LazilyInstantiated<HoleTangleMark?>) -> any HoleService {
		                func __safeDI_holeService() -> HoleImpl {
		                    func __safeDI_holeInner2() -> HoleInner2 {
		                        _ = HoleInner2.__safeDI_HoleInner2_7AA5BC363B9463A6.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        func __safeDI_holeTrackerServiceBuilder_HoleInner2_HoleBadge_Scope_holeService() -> any HoleTrackerService {
		                            func __safeDI_holeService() -> HoleTrackerImpl {
		                                func __safeDI_holeSeamBuilder() -> HoleSeam {
		                                    _ = HoleSeam.__safeDI_HoleSeam_BA37263247B6CA3C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                    return HoleSeam(__safeDI_holeTangleMark: holeTangleMark.instance, __safeDI_holeServiceBuilder: __safeDI_holeServiceBuilder_HoleSeam(), __safeDI_holeServiceSendableBuilder: __safeDI_holeServiceSendableBuilder_HoleSeam(), __safeDI_holeTangleServiceBuilder: __safeDI_holeTangleServiceBuilder_HoleSeam())
		                                }
		                                let holeSeamBuilder = Instantiator<HoleSeam>(__safeDI_holeSeamBuilder)
		                                return HoleTrackerImpl(holeSeamBuilder: holeSeamBuilder)
		                            }
		                            let holeService: any HoleTrackerService = __safeDI_holeService()
		                            return holeService
		                        }
		                        func __safeDI_holeTrackerServiceBuilder_HoleInner2() -> HoleInner2.__safeDI_HoleTrackerServiceCarrier<any HoleTrackerService> {
		                            .init(holeBadgeBuilder: __safeDI_holeTrackerServiceBuilder_HoleInner2_HoleBadge_Scope())
		                        }
		                        func __safeDI_holeTrackerServiceBuilder_HoleInner2_HoleBadge_Scope() -> HoleInner2.__safeDI_HoleTrackerServiceCarrier_HoleBadge<any HoleTrackerService> {
		                            .init(holeService: { __safeDI_holeTrackerServiceBuilder_HoleInner2_HoleBadge_Scope_holeService() })
		                        }
		                        return HoleInner2(__safeDI_holeTrackerServiceBuilder: __safeDI_holeTrackerServiceBuilder_HoleInner2())
		                    }
		                    let holeInner2: HoleInner2 = __safeDI_holeInner2()
		                    return HoleImpl(holeInner2: holeInner2)
		                }
		                let holeService: any HoleService = __safeDI_holeService()
		                return holeService
		            }
		            @Sendable nonisolated func __safeDI_holeServiceSendableBuilder_HoleStager_HoleStageOwner_Scope_holeService() -> any HoleService {
		                func __safeDI_holeService() -> HoleImpl {
		                    func __safeDI_holeInner2() -> HoleInner2 {
		                        _ = HoleInner2.__safeDI_HoleInner2_7AA5BC363B9463A6.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        func __safeDI_holeTrackerServiceBuilder_HoleInner2_HoleBadge_Scope_holeService() -> any HoleTrackerService {
		                            func __safeDI_holeService() -> HoleTrackerImpl {
		                                func __safeDI_holeSeamBuilder() -> HoleSeam {
		                                    _ = HoleSeam.__safeDI_HoleSeam_BA37263247B6CA3C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                    return HoleSeam(__safeDI_holeTangleMark: nil, __safeDI_holeServiceBuilder: __safeDI_holeServiceBuilder_HoleSeam(), __safeDI_holeServiceSendableBuilder: __safeDI_holeServiceSendableBuilder_HoleSeam(), __safeDI_holeTangleServiceBuilder: __safeDI_holeTangleServiceBuilder_HoleSeam())
		                                }
		                                let holeSeamBuilder = Instantiator<HoleSeam>(__safeDI_holeSeamBuilder)
		                                return HoleTrackerImpl(holeSeamBuilder: holeSeamBuilder)
		                            }
		                            let holeService: any HoleTrackerService = __safeDI_holeService()
		                            return holeService
		                        }
		                        func __safeDI_holeTrackerServiceBuilder_HoleInner2() -> HoleInner2.__safeDI_HoleTrackerServiceCarrier<any HoleTrackerService> {
		                            .init(holeBadgeBuilder: __safeDI_holeTrackerServiceBuilder_HoleInner2_HoleBadge_Scope())
		                        }
		                        func __safeDI_holeTrackerServiceBuilder_HoleInner2_HoleBadge_Scope() -> HoleInner2.__safeDI_HoleTrackerServiceCarrier_HoleBadge<any HoleTrackerService> {
		                            .init(holeService: { __safeDI_holeTrackerServiceBuilder_HoleInner2_HoleBadge_Scope_holeService() })
		                        }
		                        return HoleInner2(__safeDI_holeTrackerServiceBuilder: __safeDI_holeTrackerServiceBuilder_HoleInner2())
		                    }
		                    let holeInner2: HoleInner2 = __safeDI_holeInner2()
		                    return HoleImpl(holeInner2: holeInner2)
		                }
		                let holeService: any HoleService = __safeDI_holeService()
		                return holeService
		            }
		            func __safeDI_holeServiceBuilder_HoleOuter() -> HoleOuter.__safeDI_HoleServiceCarrier<any HoleService> {
		                .init(holeSeam: __safeDI_holeServiceBuilder_HoleSeam())
		            }
		            @Sendable nonisolated func __safeDI_holeServiceBuilder_HoleSeam() -> HoleSeam.__safeDI_HoleServiceCarrier<any HoleService> {
		                .init(holeOwnerBuilder: { values_holeTangleMark, values_holeStagerBuilder in __safeDI_holeServiceBuilder_HoleSeam_HoleOwner_Scope(holeTangleMark: values_holeTangleMark) })
		            }
		            @Sendable nonisolated func __safeDI_holeServiceBuilder_HoleSeam_HoleOwner_Scope(holeTangleMark: LazilyInstantiated<HoleTangleMark?>) -> HoleSeam.__safeDI_HoleServiceCarrier_HoleOwner<any HoleService> {
		                .init(holeService: { __safeDI_holeServiceBuilder_HoleSeam_HoleOwner_Scope_holeService(holeTangleMark: holeTangleMark) })
		            }
		            @Sendable nonisolated func __safeDI_holeServiceSendableBuilder_HoleOuter() -> HoleOuter.__safeDI_HoleServiceSendableCarrier<any HoleService> {
		                .init(holeSeam_Sendable: __safeDI_holeServiceSendableBuilder_HoleSeam())
		            }
		            @Sendable nonisolated func __safeDI_holeServiceSendableBuilder_HoleSeam() -> HoleSeam.__safeDI_HoleServiceSendableCarrier<any HoleService> {
		                .init(holeStagerBuilder_Sendable: __safeDI_holeServiceSendableBuilder_HoleStager())
		            }
		            @Sendable nonisolated func __safeDI_holeServiceSendableBuilder_HoleStager() -> HoleStager.__safeDI_HoleServiceSendableCarrier<any HoleService> {
		                .init(holeStageOwnerBuilder: { __safeDI_holeServiceBuilder_HoleStager_HoleStageOwner_Scope() })
		            }
		            @Sendable nonisolated func __safeDI_holeServiceBuilder_HoleStager_HoleStageOwner_Scope() -> HoleStager.__safeDI_HoleServiceCarrier_HoleStageOwner<any HoleService> {
		                .init(holeService: { __safeDI_holeServiceSendableBuilder_HoleStager_HoleStageOwner_Scope_holeService() })
		            }
		            return HoleOuter(__safeDI_holeTangleMark: nil, __safeDI_holeServiceBuilder: __safeDI_holeServiceBuilder_HoleOuter(), __safeDI_holeServiceSendableBuilder: __safeDI_holeServiceSendableBuilder_HoleOuter(), __safeDI_holeTangleServiceBuilder: __safeDI_holeTangleServiceBuilder_HoleOuter())
		        }
		        let holeOuter: HoleOuter = __safeDI_holeOuter()
		        self.init(holeOuter: holeOuter)
		    }
		}
		"""])
		Self.expectLaidOut(reports, root: "Root0")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsTheValueOfAMemoItsTreeReadsInsideASendableFunction_whenACallBeneathTheFillFillsAPlace() async throws {
		// `HoleOwner`'s case hands `holeLogger`'s memo, deferred plainly by `HoleSeam`. `HoleImpl`'s fill reads it inside
		// `holeLoggerReaderBuilder`, a `SendableInstantiator`, and beneath `HoleInner2`'s call, which fills a place: the fill
		// takes the value, which the dispatcher reads of the memo, as 2.4.6 does, so no `@Sendable` function captures the
		// memo (graph fuzzer seed 4686).
		let (output, reports) = try await Self.layingOutRoots(Self.fillReadingMemoInsideSendableBuilderModules, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root0 {
		    public convenience init() {
		        func __safeDI_holeServiceBuilder_HoleSeam_HoleOwner_Scope_holeService(holeLogger: HoleLogger?) -> any HoleService {
		            func __safeDI_holeService() -> HoleImpl {
		                func __safeDI_holeInner2() -> HoleInner2 {
		                    _ = HoleInner2.__safeDI_HoleInner2_7AA5BC363B9463A6.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_holeTrackerServiceBuilder_HoleInner2_HoleBadge_Scope_holeService() -> any HoleTrackerService {
		                        func __safeDI_holeService() -> HoleTrackerImpl {
		                            func __safeDI_holeSeamBuilder() -> HoleSeam {
		                                _ = HoleSeam.__safeDI_HoleSeam_BD13A511403204F4.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return HoleSeam(__safeDI_holeLogger: holeLogger, __safeDI_holeServiceBuilder: __safeDI_holeServiceBuilder_HoleSeam())
		                            }
		                            let holeSeamBuilder = Instantiator<HoleSeam>(__safeDI_holeSeamBuilder)
		                            return HoleTrackerImpl(holeSeamBuilder: holeSeamBuilder)
		                        }
		                        let holeService: any HoleTrackerService = __safeDI_holeService()
		                        return holeService
		                    }
		                    func __safeDI_holeTrackerServiceBuilder_HoleInner2() -> HoleInner2.__safeDI_HoleTrackerServiceCarrier<any HoleTrackerService> {
		                        .init(holeBadgeBuilder: __safeDI_holeTrackerServiceBuilder_HoleInner2_HoleBadge_Scope())
		                    }
		                    func __safeDI_holeTrackerServiceBuilder_HoleInner2_HoleBadge_Scope() -> HoleInner2.__safeDI_HoleTrackerServiceCarrier_HoleBadge<any HoleTrackerService> {
		                        .init(holeService: { __safeDI_holeTrackerServiceBuilder_HoleInner2_HoleBadge_Scope_holeService() })
		                    }
		                    return HoleInner2(__safeDI_holeTrackerServiceBuilder: __safeDI_holeTrackerServiceBuilder_HoleInner2())
		                }
		                let holeInner2: HoleInner2 = __safeDI_holeInner2()
		                @Sendable nonisolated func __safeDI_holeLoggerReaderBuilder() -> HoleLoggerReader {
		                    HoleLoggerReader(holeLogger: holeLogger)
		                }
		                let holeLoggerReaderBuilder = SendableInstantiator<HoleLoggerReader>(__safeDI_holeLoggerReaderBuilder)
		                return HoleImpl(holeInner2: holeInner2, holeLoggerReaderBuilder: holeLoggerReaderBuilder)
		            }
		            let holeService: any HoleService = __safeDI_holeService()
		            return holeService
		        }
		        func __safeDI_holeServiceBuilder_HoleOuter() -> HoleOuter.__safeDI_HoleServiceCarrier<any HoleService> {
		            .init(holeSeam: __safeDI_holeServiceBuilder_HoleSeam())
		        }
		        func __safeDI_holeServiceBuilder_HoleSeam() -> HoleSeam.__safeDI_HoleServiceCarrier<any HoleService> {
		            .init(holeOwnerBuilder: { values_holeLogger in __safeDI_holeServiceBuilder_HoleSeam_HoleOwner_Scope(holeLogger: values_holeLogger.instance) })
		        }
		        func __safeDI_holeServiceBuilder_HoleSeam_HoleOwner_Scope(holeLogger: HoleLogger?) -> HoleSeam.__safeDI_HoleServiceCarrier_HoleOwner<any HoleService> {
		            .init(holeService: { __safeDI_holeServiceBuilder_HoleSeam_HoleOwner_Scope_holeService(holeLogger: holeLogger) })
		        }
		        func __safeDI_holeOuter() -> HoleOuter {
		            _ = HoleOuter.__safeDI_HoleOuter_B0BF9FBDD363C267.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return HoleOuter(__safeDI_holeLogger: nil, __safeDI_holeServiceBuilder: __safeDI_holeServiceBuilder_HoleOuter())
		        }
		        let holeOuter: HoleOuter = __safeDI_holeOuter()
		        self.init(holeOuter: holeOuter)
		    }
		}
		"""])
		Self.expectLaidOut(reports, root: "Root0")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `root`, laid out from node records, to equal its tree.
	private static func expectLaidOut(_ reports: [NodeRecordsReport], root: String, sourceLocation: SourceLocation = #_sourceLocation) {
		let rootReports = reports.filter { $0.root == root }
		#expect(rootReports.map(\.refusal) == [nil], sourceLocation: sourceLocation)
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true], sourceLocation: sourceLocation)
		let outcomes = rootReports.map { NodeRecordsChecks.outcome(of: $0) }
		#expect(outcomes.map(\.differences) == [[]], sourceLocation: sourceLocation)
		#expect(outcomes.map(\.approvedEntries) == [[]], sourceLocation: sourceLocation)
	}

	/// `HoleSeam`, whose `HoleOwner` case hands its deferred `holeTangleMark` and whose `HoleStager` route to `HoleStageOwner`
	/// hands nothing, both filled by `HoleImpl`, and `Root0`, which builds `HoleOuter` and declares no `holeTangleMark`.
	private static var fillOfCaseHandingNothingModules: [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContentByFilePath: [
				"HoleBadge.swift": """
				import SafeDI
				@Instantiable
				public final class HoleBadge: Instantiable, @unchecked Sendable {
					public init(holeService: any HoleTrackerService) {
						self.holeService = holeService
					}

					@Instantiated let holeService: any HoleTrackerService
				}
				""",
				"HoleInner2.swift": """
				import SafeDI
				@Instantiable(generateDependencyTree: true)
				public final class HoleInner2: Instantiable, @unchecked Sendable {
					public init(holeBadgeBuilder: Instantiator<HoleBadge>) {
						self.holeBadgeBuilder = holeBadgeBuilder
					}

					@Instantiated let holeBadgeBuilder: Instantiator<HoleBadge>
				}
				""",
				"HoleOuter.swift": """
				import SafeDI
				@Instantiable(generateDependencyTree: true)
				public final class HoleOuter: Instantiable, @unchecked Sendable {
					public init(holeSeam: HoleSeam) {
						self.holeSeam = holeSeam
					}

					@Instantiated let holeSeam: HoleSeam
				}
				""",
				"HoleOwner.swift": """
				import SafeDI
				@Instantiable
				public final class HoleOwner: Instantiable, @unchecked Sendable {
					public init(holeService: any HoleService) {
						self.holeService = holeService
					}

					@Instantiated let holeService: any HoleService
				}
				""",
				"HoleSeam.swift": """
				import SafeDI
				@Instantiable(generateDependencyTree: true)
				public final class HoleSeam: Instantiable, @unchecked Sendable {
					public init(holeOwnerBuilder: Instantiator<HoleOwner>, holeStagerBuilder: SendableInstantiator<HoleStager>, holeTangleTValue: HoleTangleT) {
						self.holeOwnerBuilder = holeOwnerBuilder
						self.holeStagerBuilder = holeStagerBuilder
						self.holeTangleTValue = holeTangleTValue
					}

					@Instantiated let holeOwnerBuilder: Instantiator<HoleOwner>
					@Instantiated let holeStagerBuilder: SendableInstantiator<HoleStager>
					@Instantiated let holeTangleTValue: HoleTangleT
				}

				public protocol HoleService: Sendable {}

				public protocol HoleTrackerService: Sendable {}

				#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)
				""",
				"HoleStageOwner.swift": """
				import SafeDI
				@Instantiable
				public final class HoleStageOwner: Instantiable, @unchecked Sendable {
					public init(holeService: any HoleService) {
						self.holeService = holeService
					}

					@Instantiated let holeService: any HoleService
				}
				""",
				"HoleStager.swift": """
				import SafeDI
				@Instantiable(generateDependencyTree: true)
				public final class HoleStager: Instantiable, @unchecked Sendable {
					public init(holeStageOwnerBuilder: SendableInstantiator<HoleStageOwner>) {
						self.holeStageOwnerBuilder = holeStageOwnerBuilder
					}

					@Instantiated let holeStageOwnerBuilder: SendableInstantiator<HoleStageOwner>
				}
				""",
				"HoleTangleC.swift": """
				import SafeDI
				@Instantiable
				public final class HoleTangleC: Instantiable, @unchecked Sendable {
					public init(holeTangleT: Instantiator<HoleTangleT>) {
						self.holeTangleT = holeTangleT
					}

					@Instantiated let holeTangleT: Instantiator<HoleTangleT>
				}
				""",
				"HoleTangleMark.swift": """
				import SafeDI
				@Instantiable
				public final class HoleTangleMark: Instantiable, @unchecked Sendable {
					public init() {}
				}
				""",
				"HoleTangleReader.swift": """
				import SafeDI
				@Instantiable
				public final class HoleTangleReader: Instantiable, @unchecked Sendable {
					public init(holeTangleMark: HoleTangleMark?) {
						self.holeTangleMark = holeTangleMark
					}

					@Received(onlyIfAvailable: true) let holeTangleMark: HoleTangleMark?
				}
				""",
				"HoleTangleT.swift": """
				import SafeDI
				@Instantiable
				public final class HoleTangleT: Instantiable, @unchecked Sendable {
					public init(holeTangleReader: HoleTangleReader, holeTangleC: Instantiator<HoleTangleC>, holeTangleService: any HoleTangleService) {
						self.holeTangleReader = holeTangleReader
						self.holeTangleC = holeTangleC
						self.holeTangleService = holeTangleService
					}

					@Instantiated let holeTangleReader: HoleTangleReader
					@Instantiated let holeTangleC: Instantiator<HoleTangleC>
					@Instantiated let holeTangleService: any HoleTangleService
				}

				public protocol HoleTangleService: Sendable {}
				""",
			]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: [
				"HoleImpl.swift": """
				import SafeDI
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [HoleService.self])
				public final class HoleImpl: Instantiable, @unchecked Sendable, HoleService {
					package init(holeInner2: HoleInner2) {
						self.holeInner2 = holeInner2
					}

					@Instantiated let holeInner2: HoleInner2
				}
				""",
				"HoleTangleImpl.swift": """
				import SafeDI
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [HoleTangleService.self])
				public final class HoleTangleImpl: Instantiable, @unchecked Sendable, HoleTangleService {
					public init() {
					}

				}
				""",
				"HoleTrackerImpl.swift": """
				import SafeDI
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [HoleTrackerService.self])
				public final class HoleTrackerImpl: Instantiable, @unchecked Sendable, HoleTrackerService {
					public init(holeSeamBuilder: Instantiator<HoleSeam>) {
						self.holeSeamBuilder = holeSeamBuilder
					}

					@Instantiated let holeSeamBuilder: Instantiator<HoleSeam>
				}
				""",
				"Root0.swift": """
				import SafeDI
				import Feature

				@Instantiable(isRoot: true)
				public final class Root0: Instantiable {
					init(holeOuter: HoleOuter) {
						self.holeOuter = holeOuter
					}

					@Instantiated let holeOuter: HoleOuter
				}
				""",
			], dependencies: ["Feature"]),
		]
	}

	/// `HoleSeam`, whose `HoleOwner` case hands its deferred `holeLogger`, filled by `HoleImpl`, which builds `HoleLoggerReader`,
	/// a reader of `holeLogger`, in a `SendableInstantiator` and calls `HoleSeam` again beneath `HoleInner2`'s fill.
	private static var fillReadingMemoInsideSendableBuilderModules: [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContentByFilePath: [
				"HoleBadge.swift": """
				import SafeDI
				@Instantiable
				public final class HoleBadge: Instantiable, @unchecked Sendable {
					public init(holeService: any HoleTrackerService) {
						self.holeService = holeService
					}

					@Instantiated let holeService: any HoleTrackerService
				}
				""",
				"HoleInner2.swift": """
				import SafeDI
				@Instantiable(generateDependencyTree: true)
				public final class HoleInner2: Instantiable, @unchecked Sendable {
					public init(holeBadgeBuilder: Instantiator<HoleBadge>) {
						self.holeBadgeBuilder = holeBadgeBuilder
					}

					@Instantiated let holeBadgeBuilder: Instantiator<HoleBadge>
				}
				""",
				"HoleLogger.swift": """
				import SafeDI
				@Instantiable
				public final class HoleLogger: Instantiable, @unchecked Sendable {
					public init() {}
				}
				""",
				"HoleOuter.swift": """
				import SafeDI
				@Instantiable(generateDependencyTree: true)
				public final class HoleOuter: Instantiable, @unchecked Sendable {
					public init(holeSeam: HoleSeam) {
						self.holeSeam = holeSeam
					}

					@Instantiated let holeSeam: HoleSeam
				}
				""",
				"HoleOwner.swift": """
				import SafeDI
				@Instantiable
				public final class HoleOwner: Instantiable, @unchecked Sendable {
					public init(holeLogger: HoleLogger?, holeService: any HoleService) {
						self.holeLogger = holeLogger
						self.holeService = holeService
					}

					@Received(onlyIfAvailable: true) let holeLogger: HoleLogger?
					@Instantiated let holeService: any HoleService
				}
				""",
				"HoleSeam.swift": """
				import SafeDI
				@Instantiable(generateDependencyTree: true)
				public final class HoleSeam: Instantiable, @unchecked Sendable {
					public init(holeOwnerBuilder: Instantiator<HoleOwner>) {
						self.holeOwnerBuilder = holeOwnerBuilder
					}

					@Instantiated let holeOwnerBuilder: Instantiator<HoleOwner>
				}

				public protocol HoleService: Sendable {}

				public protocol HoleTrackerService: Sendable {}

				#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)
				""",
			]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: [
				"HoleImpl.swift": """
				import SafeDI
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [HoleService.self])
				public final class HoleImpl: Instantiable, @unchecked Sendable, HoleService {
					package init(holeInner2: HoleInner2, holeLoggerReaderBuilder: SendableInstantiator<HoleLoggerReader>) {
						self.holeInner2 = holeInner2
						self.holeLoggerReaderBuilder = holeLoggerReaderBuilder
					}

					@Instantiated let holeInner2: HoleInner2
					@Instantiated let holeLoggerReaderBuilder: SendableInstantiator<HoleLoggerReader>
				}
				""",
				"HoleLoggerReader.swift": """
				import SafeDI
				import Feature

				@Instantiable
				public final class HoleLoggerReader: Instantiable, @unchecked Sendable {
					public init(holeLogger: HoleLogger?) {
						self.holeLogger = holeLogger
					}

					@Received(onlyIfAvailable: true) let holeLogger: HoleLogger?
				}
				""",
				"HoleTrackerImpl.swift": """
				import SafeDI
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [HoleTrackerService.self])
				public final class HoleTrackerImpl: Instantiable, @unchecked Sendable, HoleTrackerService {
					public init(holeSeamBuilder: Instantiator<HoleSeam>) {
						self.holeSeamBuilder = holeSeamBuilder
					}

					@Instantiated let holeSeamBuilder: Instantiator<HoleSeam>
				}
				""",
				"Root0.swift": """
				import SafeDI
				import Feature

				@Instantiable(isRoot: true)
				public final class Root0: Instantiable {
					init(holeOuter: HoleOuter) {
						self.holeOuter = holeOuter
					}

					@Instantiated let holeOuter: HoleOuter
				}
				""",
			], dependencies: ["Feature"]),
		]
	}

	/// `SafeDIToolSeamPassedUpDeferredFieldTests.tokenModules(isRequired: true)`, with `Inner` building `Reader` in a
	/// `SendableInstantiator`, so that it defers `token` as a `@Sendable` closure.
	/// `carriedWrapperModules` with `Inner`'s `Leaf` also receiving `badge`, which nothing builds, and `GizmoImpl`, which
	/// reads `Outer`'s `LazilyInstantiated<Token>` alone, building `SendReader`, which receives `badge` under another label as
	/// a `SendableLazilyInstantiated`, filled by `Feature`'s seam `Hub`.
	private static var placeWrapperBesideSendableBadgeModules: [ModuleFixture] {
		SafeDIToolSeamCarriedWrapperReadTests.carriedWrapperModules(outerWrapper: "LazilyInstantiated", innerDefersSendable: false, fillingSeam: true)
			.filter { $0.name != "App" }
			.map { module in
				ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContent: module.swiftFileContent.map {
					$0
						.replacingOccurrences(of: """
						public init(token: Token) { self.token = token }
							@Received public let token: Token
						""", with: """
						public init(token: Token, badge: Badge) { self.token = token; self.badge = badge }
							@Received public let token: Token
							@Received public let badge: Badge
						""")
						.replacingOccurrences(of: """
						public final class Token: Instantiable, @unchecked Sendable {
							public init() {}
						}
						""", with: """
						public final class Token: Instantiable, @unchecked Sendable {
							public init() {}
						}

						@Instantiable
						public final class Badge: Instantiable, @unchecked Sendable {
							public init() {}
						}
						""")
						.replacingOccurrences(of: """
						@Instantiable(fulfillingAdditionalTypes: [Gizmo.self])
						public final class GizmoImpl: Instantiable, Gizmo, @unchecked Sendable {
							public init(token: LazilyInstantiated<Token>) { self.token = token }
							@Received public let token: LazilyInstantiated<Token>
						}
						""", with: """
						@Instantiable
						public final class SendReader: Instantiable, @unchecked Sendable {
							public init(other: SendableLazilyInstantiated<Badge>) { self.other = other }
							@Received(fulfilledByDependencyNamed: "badge", ofType: SendableLazilyInstantiated<Badge>.self) public let other: SendableLazilyInstantiated<Badge>
						}

						@Instantiable(fulfillingAdditionalTypes: [Gizmo.self])
						public final class GizmoImpl: Instantiable, Gizmo, @unchecked Sendable {
							public init(token: LazilyInstantiated<Token>, sendReader: SendReader) { self.token = token; self.sendReader = sendReader }
							@Received public let token: LazilyInstantiated<Token>
							@Instantiated public let sendReader: SendReader
						}
						""")
				}, dependencies: module.dependencies)
			}
	}

	private static var sendableTokenModules: [ModuleFixture] {
		var modules = SafeDIToolSeamPassedUpDeferredFieldTests.tokenModules(isRequired: true)
		let feature = modules[1]
		modules[1] = ModuleFixture(name: feature.name, packageName: feature.packageName, swiftFileContent: [feature.swiftFileContent[0]
				.replacingOccurrences(of: "public final class Reader: Instantiable {", with: "public final class Reader: Instantiable, Sendable {")
				.replacingOccurrences(of: "public init(reader: Reader, serviceBuilder:", with: "public init(reader: SendableInstantiator<Reader>, serviceBuilder:")
				.replacingOccurrences(of: "@Instantiated let reader: Reader", with: "@Instantiated let reader: SendableInstantiator<Reader>")], dependencies: feature.dependencies)
		return modules
	}

	/// `sendableTokenModules`, with `ServiceImpl` building `TokenLeaf`, which receives `token`, in a `SendableInstantiator`,
	/// so that the fill reads the memo it takes inside a `@Sendable` function.
	private static var sendableTokenModulesReadInsideASendableFunction: [ModuleFixture] {
		var modules = sendableTokenModules
		let other = modules[2]
		modules[2] = ModuleFixture(name: other.name, packageName: other.packageName, swiftFileContent: [other.swiftFileContent[0]
				.replacingOccurrences(of: """
				public final class ServiceImpl: Instantiable, Service {
					public init(token: Token) { self.token = token }
					@Received let token: Token
				}
				""", with: """
				public final class ServiceImpl: Instantiable, Service {
					public init(leafBuilder: SendableInstantiator<TokenLeaf>) { self.leafBuilder = leafBuilder }
					@Instantiated let leafBuilder: SendableInstantiator<TokenLeaf>
				}

				@Instantiable
				public final class TokenLeaf: Instantiable, Sendable {
					public init(token: Token) { self.token = token }
					@Received let token: Token
				}
				""")], dependencies: other.dependencies)
		return modules
	}

	/// `SafeDIToolSeamPassedUpDeferredFieldTests.tokenModules(isRequired: true)`, with `Inner` also building `gadgetBuilder`,
	/// a place of `Gadget` that `Other`'s `GadgetImpl` fills, in a `SendableErasedInstantiator`.
	private static var tokenModulesWithSendableGadgetPlace: [ModuleFixture] {
		var modules = SafeDIToolSeamPassedUpDeferredFieldTests.tokenModules(isRequired: true)
		let core = modules[0]
		modules[0] = ModuleFixture(name: core.name, packageName: core.packageName, swiftFileContent: [core.swiftFileContent[0] + "\n\npublic protocol Gadget: Sendable {}"], dependencies: core.dependencies)
		let feature = modules[1]
		modules[1] = ModuleFixture(name: feature.name, packageName: feature.packageName, swiftFileContent: [feature.swiftFileContent[0]
				.replacingOccurrences(of: "public init(reader: Reader, serviceBuilder: ErasedInstantiator<(), any Service>) {", with: "public init(reader: Reader, serviceBuilder: ErasedInstantiator<(), any Service>, gadgetBuilder: SendableErasedInstantiator<(), any Gadget>) {\n\t\tself.gadgetBuilder = gadgetBuilder")
				.replacingOccurrences(of: "@Instantiated(fulfilledByType: \"ServiceImpl\") let serviceBuilder: ErasedInstantiator<(), any Service>", with: "@Instantiated(fulfilledByType: \"ServiceImpl\") let serviceBuilder: ErasedInstantiator<(), any Service>\n\t@Instantiated(fulfilledByType: \"GadgetImpl\") let gadgetBuilder: SendableErasedInstantiator<(), any Gadget>")], dependencies: feature.dependencies)
		let other = modules[2]
		modules[2] = ModuleFixture(name: other.name, packageName: other.packageName, swiftFileContent: [other.swiftFileContent[0] + "\n\n@Instantiable\npublic final class GadgetImpl: Instantiable, Gadget {\n\tpublic init() {}\n}"], dependencies: other.dependencies)
		return modules
	}

	/// `S`, a seam of module `Feature` whose place `api` the calling module fills, and `Root`, of module `App`, which makes
	/// `count` calls of it.
	private static func modulesOfRootMakingFilledCalls(count: Int) -> [ModuleFixture] {
		let calls = 0..<count
		let parameters = calls.map { "s\($0): S" }.joined(separator: ", ")
		let assignments = calls.map { "self.s\($0) = s\($0)" }.joined(separator: "; ")
		let properties = calls.map { "\n    @Instantiated let s\($0): S" }.joined()
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}\n\n@Instantiable(generateDependencyTree: true)\npublic final class S: Instantiable {\n    public init(api: any Api) { self.api = api }\n    @Instantiated public let api: any Api\n}",
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\n\n@Instantiable(fulfillingAdditionalTypes: [Api.self])\npublic final class LiveApi: Api, Instantiable {\n    public init() {}\n}",
				"import Feature\n\n@Instantiable(isRoot: true)\npublic final class Root: Instantiable {\n    public init(\(parameters)) { \(assignments) }\(properties)\n}",
			], dependencies: ["Feature"]),
		]
	}

	/// What forced `root` to build a tree, for `modules`, whose generation reports an error.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func treeFallbacks(ofRoot root: String, _ modules: [ModuleFixture], filesToDelete: inout [URL]) async -> [TreeFallback] {
		let (stream, continuation) = AsyncStream.makeStream(of: TreeFallback.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { fallbackRoot, fallback in
				if fallbackRoot == root {
					continuation.yield(fallback)
				}
			}) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
			}
			Issue.record("Expected generation to report an error")
		} catch {}
		continuation.finish()
		var fallbacks = [TreeFallback]()
		for await fallback in stream {
			fallbacks.append(fallback)
		}
		return fallbacks
	}

	/// What `generate` writes for `modules` with records of filled calls on, and every root's report.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func layingOutRoots(_ modules: [ModuleFixture], filesToDelete: inout [URL]) async throws -> (MultiModuleTestOutput, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
				try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
				}
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		// A seam's own root also reports how its place graph's drafts differ from its places, which compares no records.
		for await report in stream where report.placesDraftDifferences == nil {
			reports.append(report)
		}
		return (output, reports)
	}
}
