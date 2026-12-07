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

/// A fill of a seam's hole is written once per root as a function of the fields it reads, which each fill of the same tree
/// calls with what its case binds (`ScopeGenerator.sharesFillBody(handedParameterFields:)`), and the root lays that function
/// out by type. A fill whose tree reads a label no field hands keeps its own body, in the path key's layout: a value the
/// caller binds, or a receive only if available its case cannot provide, which it passes `nil`. A body reached inside a
/// `@Sendable` function that is not `@Sendable` itself keeps its attributes, so each fill declares it.
///
/// `Feature` declares `F0` and `F1`, seams that receive `service` and instantiate `api: any Api`, a hole `App` fills with
/// `LiveApi`, whose tree builds `C`. Where a test has `F0` and `F1` call `Inner`, a seam that defers `token` and passes its
/// `api` place up, the place's field of `token` is a memo, which a body that reads the value takes, while a tree that reads
/// another form of `token` reads the caller's declaration and keeps its body in its fill.
struct SafeDIToolSeamSharedFillBodyTests: ~Copyable {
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
	mutating func generate_declaresFillBodyOnce_whenTwoSeamCallsFillHoleWithSameTree() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Fixture().modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_F0_api(_ scope_service: Service) -> any Api {
		            return __safeDI_fillBody_4090EA3CC5C36131(service: scope_service)
		        }
		        func __safeDI_fillBody_4090EA3CC5C36131(service: Service) -> any Api {
		            func __safeDI_api() -> LiveApi {
		                let c = C(service: service)
		                return LiveApi(service: service, c: c)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_F0() -> F0.__safeDI_ApiCarrier<any Api> {
		            .init(api: { scope_service in __safeDI_apiBuilder_F0_api(scope_service) })
		        }
		        func __safeDI_apiBuilder_F1_api(_ scope_service: Service) -> any Api {
		            return __safeDI_fillBody_4090EA3CC5C36131(service: scope_service)
		        }
		        func __safeDI_apiBuilder_F1() -> F1.__safeDI_ApiCarrier<any Api> {
		            .init(api: { scope_service in __safeDI_apiBuilder_F1_api(scope_service) })
		        }
		        let service = Service()
		        func __safeDI_f0() -> F0 {
		            _ = F0.__safeDI_F0_D025DDBE59384E69.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return F0(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F0())
		        }
		        let f0: F0 = __safeDI_f0()
		        func __safeDI_f1() -> F1 {
		            _ = F1.__safeDI_F1_3FF9291B1DFF77D6.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return F1(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F1())
		        }
		        let f1: F1 = __safeDI_f1()
		        self.init(service: service, f0: f0, f1: f1)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresFillBodyPerCase_whenOneCaseLeavesValueTreeReadsUnavailable() async throws {
		// `F0` instantiates `extra` before `api`, which its fill's tree reads where available; `F1` and `Root` bind no `extra`, so
		// `F1`'s fill passes `nil`, and the two bodies differ in text.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Fixture(
				featureTypes: ["@Instantiable public final class Extra: Instantiable { public init() {} }"],
				f0Declarations: ["@Received public let service: Service", "@Instantiated public let extra: Extra", "@Instantiated public let api: any Api"],
				liveApiDeclarations: Fixture.liveApiDeclarations + ["@Received(onlyIfAvailable: true) let extra: Extra?"],
			).modules,
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_F0_api(_ scope_service: Service, _ scope_extra: Extra) -> any Api {
		            let service = scope_service
		            let extra = scope_extra
		            func __safeDI_api() -> LiveApi {
		                let c = C(service: service)
		                return LiveApi(service: service, c: c, extra: extra)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_F0() -> F0.__safeDI_ApiCarrier<any Api> {
		            .init(api: { scope_service, scope_extra in __safeDI_apiBuilder_F0_api(scope_service, scope_extra) })
		        }
		        let service = Service()
		        func __safeDI_f0() -> F0 {
		            _ = F0.__safeDI_F0_40750668F1945F30.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return F0(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F0())
		        }
		        let f0: F0 = __safeDI_f0()
		        func __safeDI_f1() -> F1 {
		            _ = F1.__safeDI_F1_3FF9291B1DFF77D6.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_apiBuilder_F1_api(_ scope_service: Service) -> any Api {
		                let service = scope_service
		                func __safeDI_api() -> LiveApi {
		                    let c = C(service: service)
		                    return LiveApi(service: service, c: c, extra: nil)
		                }
		                let api: any Api = __safeDI_api()
		                return api
		            }
		            func __safeDI_apiBuilder_F1() -> F1.__safeDI_ApiCarrier<any Api> {
		                .init(api: { scope_service in __safeDI_apiBuilder_F1_api(scope_service) })
		            }
		            return F1(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F1())
		        }
		        let f1: F1 = __safeDI_f1()
		        self.init(service: service, f0: f0, f1: f1)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsFillBodyInFill_whenFillTreeReadsValueCallerBinds() async throws {
		// `LiveApi` receives `x`, which `Root` binds and neither seam receives: the fill reads it from the caller.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Fixture(
				appTypes: ["@Instantiable public final class X: Instantiable { public init() {} }"],
				liveApiDeclarations: Fixture.liveApiDeclarations + ["@Received let x: X"],
				rootDeclarations: ["@Instantiated let x: X"] + Fixture.rootDeclarations,
			).modules,
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        let x = X()
		        let service = Service()
		        func __safeDI_f0() -> F0 {
		            _ = F0.__safeDI_F0_D025DDBE59384E69.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_apiBuilder_F0_api(_ scope_service: Service) -> any Api {
		                let service = scope_service
		                func __safeDI_api() -> LiveApi {
		                    let c = C(service: service)
		                    return LiveApi(service: service, c: c, x: x)
		                }
		                let api: any Api = __safeDI_api()
		                return api
		            }
		            func __safeDI_apiBuilder_F0() -> F0.__safeDI_ApiCarrier<any Api> {
		                .init(api: { scope_service in __safeDI_apiBuilder_F0_api(scope_service) })
		            }
		            return F0(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F0())
		        }
		        let f0: F0 = __safeDI_f0()
		        func __safeDI_f1() -> F1 {
		            _ = F1.__safeDI_F1_3FF9291B1DFF77D6.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_apiBuilder_F1_api(_ scope_service: Service) -> any Api {
		                let service = scope_service
		                func __safeDI_api() -> LiveApi {
		                    let c = C(service: service)
		                    return LiveApi(service: service, c: c, x: x)
		                }
		                let api: any Api = __safeDI_api()
		                return api
		            }
		            func __safeDI_apiBuilder_F1() -> F1.__safeDI_ApiCarrier<any Api> {
		                .init(api: { scope_service in __safeDI_apiBuilder_F1_api(scope_service) })
		            }
		            return F1(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F1())
		        }
		        let f1: F1 = __safeDI_f1()
		        self.init(x: x, service: service, f0: f0, f1: f1)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresFillBodyOnce_whenFillTreeCallsFilledSeamAgain() async throws {
		// `C` builds `F0` again through an instantiator, a call of the seam whose fill the body is, which calls the root's
		// dispatcher of `F0` by name.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Fixture(
				cDeclarations: Fixture.cDeclarations + ["@Instantiated let f0Builder: Instantiator<F0>"],
			).modules,
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_F0_api(_ scope_service: Service) -> any Api {
		            return __safeDI_fillBody_1CDF274DEAADB187(service: scope_service)
		        }
		        func __safeDI_fillBody_1CDF274DEAADB187(service: Service) -> any Api {
		            func __safeDI_api() -> LiveApi {
		                func __safeDI_c() -> C {
		                    func __safeDI_f0Builder() -> F0 {
		                        _ = F0.__safeDI_F0_D025DDBE59384E69.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return F0(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F0())
		                    }
		                    let f0Builder = Instantiator<F0>(__safeDI_f0Builder)
		                    return C(service: service, f0Builder: f0Builder)
		                }
		                let c: C = __safeDI_c()
		                return LiveApi(service: service, c: c)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_F0() -> F0.__safeDI_ApiCarrier<any Api> {
		            .init(api: { scope_service in __safeDI_apiBuilder_F0_api(scope_service) })
		        }
		        func __safeDI_apiBuilder_F1_api(_ scope_service: Service) -> any Api {
		            return __safeDI_fillBody_1CDF274DEAADB187(service: scope_service)
		        }
		        func __safeDI_apiBuilder_F1() -> F1.__safeDI_ApiCarrier<any Api> {
		            .init(api: { scope_service in __safeDI_apiBuilder_F1_api(scope_service) })
		        }
		        let service = Service()
		        func __safeDI_f0() -> F0 {
		            _ = F0.__safeDI_F0_D025DDBE59384E69.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return F0(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F0())
		        }
		        let f0: F0 = __safeDI_f0()
		        func __safeDI_f1() -> F1 {
		            _ = F1.__safeDI_F1_3FF9291B1DFF77D6.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return F1(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F1())
		        }
		        let f1: F1 = __safeDI_f1()
		        self.init(service: service, f0: f0, f1: f1)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresFillBodyOnce_whenFillTreeClosesLazyCycleInsideFill() async throws {
		// `F0`'s hole is `Inner`'s, and `C` builds `Inner` through an instantiator, whose `api` closes a lazy cycle on the
		// fill's own builder function of `api`: the fill's tree reads nothing outside the fill, on both calls, so both share
		// the body, which the type key lays out with the cycle.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Fixture(
				featureTypes: [Fixture.type(named: "Inner", attribute: "@Instantiable", conformances: "", declarations: Fixture.seamDeclarations)],
				f0Declarations: ["@Received public let service: Service", "@Instantiated public let inner: Inner"],
				cDeclarations: Fixture.cDeclarations + ["@Instantiated let innerBuilder: Instantiator<Inner>"],
			).modules,
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_F0_Inner_Scope_api(service: Service) -> any Api {
		            return __safeDI_fillBody_76F3A2DA438DEAA5(service: service)
		        }
		        func __safeDI_fillBody_76F3A2DA438DEAA5(service: Service) -> any Api {
		            func __safeDI_api() -> LiveApi {
		                let c: C = __safeDI_c()
		                return LiveApi(service: service, c: c)
		            }
		            func __safeDI_c() -> C {
		                let innerBuilder = Instantiator<Inner>(__safeDI_innerBuilder)
		                return C(service: service, innerBuilder: innerBuilder)
		            }
		            func __safeDI_innerBuilder() -> Inner {
		                let api: any Api = __safeDI_api()
		                return Inner(service: service, api: api)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_F0() -> F0.__safeDI_ApiCarrier<any Api> {
		            .init(inner: { values_service in __safeDI_apiBuilder_F0_Inner_Scope(service: values_service) })
		        }
		        func __safeDI_apiBuilder_F0_Inner_Scope(service: Service) -> F0.__safeDI_ApiCarrier_Inner<any Api> {
		            .init(api: { __safeDI_apiBuilder_F0_Inner_Scope_api(service: service) })
		        }
		        func __safeDI_apiBuilder_F1_api(_ scope_service: Service) -> any Api {
		            return __safeDI_fillBody_76F3A2DA438DEAA5(service: scope_service)
		        }
		        func __safeDI_apiBuilder_F1() -> F1.__safeDI_ApiCarrier<any Api> {
		            .init(api: { scope_service in __safeDI_apiBuilder_F1_api(scope_service) })
		        }
		        let service = Service()
		        func __safeDI_f0() -> F0 {
		            _ = F0.__safeDI_F0_A1D40756FC36A849.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return F0(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F0())
		        }
		        let f0: F0 = __safeDI_f0()
		        func __safeDI_f1() -> F1 {
		            _ = F1.__safeDI_F1_3FF9291B1DFF77D6.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return F1(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F1())
		        }
		        let f1: F1 = __safeDI_f1()
		        self.init(service: service, f0: f0, f1: f1)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsFillBodyInEachFill_whenOneCallIsInsideSendableBuilder() async throws {
		// `Root` builds `F1` through a `SendableInstantiator`: a body reached inside a `@Sendable` function that is not
		// `@Sendable` itself keeps its attributes, so each fill declares it where the root does not.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Fixture(
				isSendable: true,
				rootDeclarations: ["@Instantiated let service: Service", "@Instantiated let f0: F0", "@Instantiated let f1Builder: SendableInstantiator<F1>"],
			).modules,
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        let service = Service()
		        func __safeDI_f0() -> F0 {
		            _ = F0.__safeDI_F0_D025DDBE59384E69.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_apiBuilder_F0_api(_ scope_service: Service) -> any Api {
		                let service = scope_service
		                func __safeDI_api() -> LiveApi {
		                    let c = C(service: service)
		                    return LiveApi(service: service, c: c)
		                }
		                let api: any Api = __safeDI_api()
		                return api
		            }
		            func __safeDI_apiBuilder_F0() -> F0.__safeDI_ApiCarrier<any Api> {
		                .init(api: { scope_service in __safeDI_apiBuilder_F0_api(scope_service) })
		            }
		            return F0(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F0())
		        }
		        let f0: F0 = __safeDI_f0()
		        @Sendable nonisolated func __safeDI_f1Builder() -> F1 {
		            _ = F1.__safeDI_F1_3FF9291B1DFF77D6.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_apiBuilder_F1_api(_ scope_service: Service) -> any Api {
		                let service = scope_service
		                func __safeDI_api() -> LiveApi {
		                    let c = C(service: service)
		                    return LiveApi(service: service, c: c)
		                }
		                let api: any Api = __safeDI_api()
		                return api
		            }
		            func __safeDI_apiBuilder_F1() -> F1.__safeDI_ApiCarrier<any Api> {
		                .init(api: { scope_service in __safeDI_apiBuilder_F1_api(scope_service) })
		            }
		            return F1(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F1())
		        }
		        let f1Builder = SendableInstantiator<F1>(__safeDI_f1Builder)
		        self.init(service: service, f0: f0, f1Builder: f1Builder)
		    }
		}
		"""])
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesFillBodyAlike_whenGuardCommentInFillTreeDiffersBetweenIntegrations(integration: MultiModuleIntegration) async throws {
		// `C` renames `service`, which the body names in a comment, and builds `F0` again, whose guard's comment each
		// integration words apart: the body's name is the same.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Fixture(cDeclarations: [Fixture.renamingDeclaration, "@Instantiated let f0Builder: Instantiator<F0>"]).modules,
			integration: integration,
			filesToDelete: &filesToDelete,
		)
		let app = try #require(output.modules["App"])
		switch integration {
		case .moduleInfo:
			expectGeneratedFiles(app.generatedFiles, ["App.swift": generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public convenience init() {
			        func __safeDI_apiBuilder_F0_api(_ scope_service: Service) -> any Api {
			            return __safeDI_fillBody_35C33C343A7037E4(service: scope_service)
			        }
			        func __safeDI_fillBody_35C33C343A7037E4(service: Service) -> any Api {
			            func __safeDI_api() -> LiveApi {
			                func __safeDI_c() -> C {
			                    let renamedService: Service = service // Declared as C.renamedService
			                    func __safeDI_f0Builder() -> F0 {
			                        _ = F0.__safeDI_F0_D025DDBE59384E69.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			                        return F0(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F0())
			                    }
			                    let f0Builder = Instantiator<F0>(__safeDI_f0Builder)
			                    return C(renamedService: renamedService, f0Builder: f0Builder)
			                }
			                let c: C = __safeDI_c()
			                return LiveApi(service: service, c: c)
			            }
			            let api: any Api = __safeDI_api()
			            return api
			        }
			        func __safeDI_apiBuilder_F0() -> F0.__safeDI_ApiCarrier<any Api> {
			            .init(api: { scope_service in __safeDI_apiBuilder_F0_api(scope_service) })
			        }
			        func __safeDI_apiBuilder_F1_api(_ scope_service: Service) -> any Api {
			            return __safeDI_fillBody_35C33C343A7037E4(service: scope_service)
			        }
			        func __safeDI_apiBuilder_F1() -> F1.__safeDI_ApiCarrier<any Api> {
			            .init(api: { scope_service in __safeDI_apiBuilder_F1_api(scope_service) })
			        }
			        let service = Service()
			        func __safeDI_f0() -> F0 {
			            _ = F0.__safeDI_F0_D025DDBE59384E69.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return F0(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F0())
			        }
			        let f0: F0 = __safeDI_f0()
			        func __safeDI_f1() -> F1 {
			            _ = F1.__safeDI_F1_3FF9291B1DFF77D6.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return F1(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F1())
			        }
			        let f1: F1 = __safeDI_f1()
			        self.init(service: service, f0: f0, f1: f1)
			    }
			}
			"""])
		case .swiftPackagePlugin:
			expectGeneratedFiles(app.generatedFiles, ["Root+SafeDI.swift": generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public convenience init() {
			        func __safeDI_apiBuilder_F0_api(_ scope_service: Service) -> any Api {
			            return __safeDI_fillBody_35C33C343A7037E4(service: scope_service)
			        }
			        func __safeDI_fillBody_35C33C343A7037E4(service: Service) -> any Api {
			            func __safeDI_api() -> LiveApi {
			                func __safeDI_c() -> C {
			                    let renamedService: Service = service // Declared as C.renamedService
			                    func __safeDI_f0Builder() -> F0 {
			                        _ = F0.__safeDI_F0_D025DDBE59384E69.self // If this line does not compile, add the SafeDI plugin to the target that declares F0.
			                        return F0(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F0())
			                    }
			                    let f0Builder = Instantiator<F0>(__safeDI_f0Builder)
			                    return C(renamedService: renamedService, f0Builder: f0Builder)
			                }
			                let c: C = __safeDI_c()
			                return LiveApi(service: service, c: c)
			            }
			            let api: any Api = __safeDI_api()
			            return api
			        }
			        func __safeDI_apiBuilder_F0() -> F0.__safeDI_ApiCarrier<any Api> {
			            .init(api: { scope_service in __safeDI_apiBuilder_F0_api(scope_service) })
			        }
			        func __safeDI_apiBuilder_F1_api(_ scope_service: Service) -> any Api {
			            return __safeDI_fillBody_35C33C343A7037E4(service: scope_service)
			        }
			        func __safeDI_apiBuilder_F1() -> F1.__safeDI_ApiCarrier<any Api> {
			            .init(api: { scope_service in __safeDI_apiBuilder_F1_api(scope_service) })
			        }
			        let service = Service()
			        func __safeDI_f0() -> F0 {
			            _ = F0.__safeDI_F0_D025DDBE59384E69.self // If this line does not compile, add the SafeDI plugin to the target that declares F0.
			            return F0(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F0())
			        }
			        let f0: F0 = __safeDI_f0()
			        func __safeDI_f1() -> F1 {
			            _ = F1.__safeDI_F1_3FF9291B1DFF77D6.self // If this line does not compile, add the SafeDI plugin to the target that declares F1.
			            return F1(__safeDI_service: service, __safeDI_apiBuilder: __safeDI_apiBuilder_F1())
			        }
			        let f1: F1 = __safeDI_f1()
			        self.init(service: service, f0: f0, f1: f1)
			    }
			}
			"""])
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsCallersWrapperInEachFill_whenFillOfPassedUpPlaceReadsWrapperOfLabelInnerSeamDefers() async throws {
		let seamDeclarations = ["@Received public let service: Service", "@Instantiated public let inner: Inner"]
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Fixture(
				featureTypes: [
					"@Instantiable public final class Token: Instantiable, Sendable { public init() {} }",
					Fixture.type(named: "Leaf", attribute: "@Instantiable", conformances: "", declarations: ["@Received public let token: Token"]),
					Fixture.type(named: "Inner", attribute: "@Instantiable(generateDependencyTree: true)", conformances: "", declarations: ["@Instantiated public let leafBuilder: Instantiator<Leaf>", "@Instantiated public let api: any Api"]),
				],
				f0Declarations: seamDeclarations,
				f1Declarations: seamDeclarations,
				appTypes: [Fixture.type(named: "Reader", attribute: "@Instantiable", conformances: ", Sendable", declarations: ["@Received let token: SendableLazilyInstantiated<Token>"])],
				liveApiDeclarations: ["@Instantiated let readerBuilder: SendableInstantiator<Reader>"],
				rootDeclarations: ["@Instantiated let token: SendableLazilyInstantiated<Token>"] + Fixture.rootDeclarations,
			).modules,
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_token() -> Token {
		            Token()
		        }
		        let token = SendableLazilyInstantiated<Token>(__safeDI_token)
		        let service = Service()
		        func __safeDI_f0() -> F0 {
		            _ = F0.__safeDI_F0_E666CFA02F65FBFB.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_apiBuilder_Inner_api(_ scope_token: LazilyInstantiated<Token>, _ scope_leafBuilder: Instantiator<Leaf>) -> any Api {
		                func __safeDI_api() -> LiveApi {
		                    @Sendable nonisolated func __safeDI_readerBuilder() -> Reader {
		                        Reader(token: token)
		                    }
		                    let readerBuilder = SendableInstantiator<Reader>(__safeDI_readerBuilder)
		                    return LiveApi(readerBuilder: readerBuilder)
		                }
		                let api: any Api = __safeDI_api()
		                return api
		            }
		            func __safeDI_apiBuilder_F0() -> F0.__safeDI_ApiCarrier<any Api> {
		                .init(inner: __safeDI_apiBuilder_Inner())
		            }
		            func __safeDI_apiBuilder_Inner() -> Inner.__safeDI_ApiCarrier<any Api> {
		                .init(api: { scope_token, scope_leafBuilder in __safeDI_apiBuilder_Inner_api(scope_token, scope_leafBuilder) })
		            }
		            return F0(__safeDI_service: service, __safeDI_token: token.instance, __safeDI_apiBuilder: __safeDI_apiBuilder_F0())
		        }
		        let f0: F0 = __safeDI_f0()
		        func __safeDI_f1() -> F1 {
		            _ = F1.__safeDI_F1_662E4FC5D4A33B62.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_apiBuilder_Inner_api(_ scope_token: LazilyInstantiated<Token>, _ scope_leafBuilder: Instantiator<Leaf>) -> any Api {
		                func __safeDI_api() -> LiveApi {
		                    @Sendable nonisolated func __safeDI_readerBuilder() -> Reader {
		                        Reader(token: token)
		                    }
		                    let readerBuilder = SendableInstantiator<Reader>(__safeDI_readerBuilder)
		                    return LiveApi(readerBuilder: readerBuilder)
		                }
		                let api: any Api = __safeDI_api()
		                return api
		            }
		            func __safeDI_apiBuilder_F1() -> F1.__safeDI_ApiCarrier<any Api> {
		                .init(inner: __safeDI_apiBuilder_Inner())
		            }
		            func __safeDI_apiBuilder_Inner() -> Inner.__safeDI_ApiCarrier<any Api> {
		                .init(api: { scope_token, scope_leafBuilder in __safeDI_apiBuilder_Inner_api(scope_token, scope_leafBuilder) })
		            }
		            return F1(__safeDI_service: service, __safeDI_token: token.instance, __safeDI_apiBuilder: __safeDI_apiBuilder_F1())
		        }
		        let f1: F1 = __safeDI_f1()
		        self.init(token: token, service: service, f0: f0, f1: f1)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresFillBodyTakingMemo_whenFillOfPassedUpPlaceReadsValueInnerSeamDefers() async throws {
		let seamDeclarations = ["@Received public let service: Service", "@Instantiated public let inner: Inner"]
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Fixture(
				featureTypes: [
					"@Instantiable public final class Token: Instantiable { public init() {} }",
					Fixture.type(named: "Leaf", attribute: "@Instantiable", conformances: "", declarations: ["@Received public let token: Token"]),
					Fixture.type(named: "Inner", attribute: "@Instantiable(generateDependencyTree: true)", conformances: "", declarations: ["@Instantiated public let leafBuilder: Instantiator<Leaf>", "@Instantiated public let api: any Api"]),
				],
				f0Declarations: seamDeclarations,
				f1Declarations: seamDeclarations,
				appTypes: [Fixture.type(named: "Reader", attribute: "@Instantiable", conformances: "", declarations: ["@Received let token: Token"])],
				liveApiDeclarations: ["@Instantiated let reader: Reader"],
				rootDeclarations: ["@Instantiated let token: Token"] + Fixture.rootDeclarations,
			).modules,
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_Inner_api(_ scope_token: LazilyInstantiated<Token>, _ scope_leafBuilder: Instantiator<Leaf>) -> any Api {
		            return __safeDI_fillBody_E477729F92E9E05D(token: scope_token)
		        }
		        func __safeDI_fillBody_E477729F92E9E05D(token: LazilyInstantiated<Token>) -> any Api {
		            func __safeDI_api() -> LiveApi {
		                let reader = Reader(token: token.instance)
		                return LiveApi(reader: reader)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_F0() -> F0.__safeDI_ApiCarrier<any Api> {
		            .init(inner: __safeDI_apiBuilder_Inner())
		        }
		        func __safeDI_apiBuilder_Inner() -> Inner.__safeDI_ApiCarrier<any Api> {
		            .init(api: { scope_token, scope_leafBuilder in __safeDI_apiBuilder_Inner_api(scope_token, scope_leafBuilder) })
		        }
		        func __safeDI_apiBuilder_F1() -> F1.__safeDI_ApiCarrier<any Api> {
		            .init(inner: __safeDI_apiBuilder_Inner())
		        }
		        let token = Token()
		        let service = Service()
		        func __safeDI_f0() -> F0 {
		            _ = F0.__safeDI_F0_E666CFA02F65FBFB.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return F0(__safeDI_service: service, __safeDI_token: token, __safeDI_apiBuilder: __safeDI_apiBuilder_F0())
		        }
		        let f0: F0 = __safeDI_f0()
		        func __safeDI_f1() -> F1 {
		            _ = F1.__safeDI_F1_662E4FC5D4A33B62.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return F1(__safeDI_service: service, __safeDI_token: token, __safeDI_apiBuilder: __safeDI_apiBuilder_F1())
		        }
		        let f1: F1 = __safeDI_f1()
		        self.init(token: token, service: service, f0: f0, f1: f1)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsMemosInstanceInBuilderFunctionOfFillBody_whenFillOfPassedUpErasedBuilderPlaceTakesMemo() async throws {
		let seamDeclarations = ["@Received public let service: Service", "@Instantiated public let inner: Inner"]
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Fixture(
				featureTypes: [
					"@Instantiable public final class Token: Instantiable { public init() {} }",
					Fixture.type(named: "Leaf", attribute: "@Instantiable", conformances: "", declarations: ["@Received public let token: Token"]),
					Fixture.type(named: "Inner", attribute: "@Instantiable(generateDependencyTree: true)", conformances: "", declarations: ["@Instantiated public let leafBuilder: Instantiator<Leaf>", #"@Instantiated(fulfilledByType: "LiveApi") public let apiBuilder: ErasedInstantiator<Void, any Api>"#]),
				],
				f0Declarations: seamDeclarations,
				f1Declarations: seamDeclarations,
				appTypes: [Fixture.type(named: "Reader", attribute: "@Instantiable", conformances: "", declarations: ["@Received let token: Token"])],
				liveApiDeclarations: ["@Instantiated let readerBuilder: Instantiator<Reader>"],
				rootDeclarations: ["@Instantiated let token: Token"] + Fixture.rootDeclarations,
			).modules,
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_liveApi_ApiBuilder_Inner_apiBuilder(token: LazilyInstantiated<Token>) -> ErasedInstantiator<Void, any Api>.Builder {
		            return __safeDI_fillBody_EF575D5719BB7E34(token: token)
		        }
		        func __safeDI_fillBody_EF575D5719BB7E34(token: LazilyInstantiated<Token>) -> ErasedInstantiator<Void, any Api>.Builder {
		            func __safeDI_readerBuilder() -> Reader {
		                Reader(token: token.instance)
		            }
		            func __safeDI_apiBuilder() -> LiveApi {
		                let readerBuilder = Instantiator<Reader>(__safeDI_readerBuilder)
		                return LiveApi(readerBuilder: readerBuilder)
		            }
		            return { _ in __safeDI_apiBuilder() }
		        }
		        func __safeDI_liveApi_ApiBuilder_F0() -> F0.__safeDI_LiveApi_ApiCarrier<any Api> {
		            .init(inner: __safeDI_liveApi_ApiBuilder_Inner())
		        }
		        func __safeDI_liveApi_ApiBuilder_Inner() -> Inner.__safeDI_LiveApi_ApiCarrier<any Api> {
		            .init(apiBuilder: { values_token, values_leafBuilder in __safeDI_liveApi_ApiBuilder_Inner_apiBuilder(token: values_token) })
		        }
		        func __safeDI_liveApi_ApiBuilder_F1() -> F1.__safeDI_LiveApi_ApiCarrier<any Api> {
		            .init(inner: __safeDI_liveApi_ApiBuilder_Inner())
		        }
		        let token = Token()
		        let service = Service()
		        func __safeDI_f0() -> F0 {
		            _ = F0.__safeDI_F0_36D5B0B013A4D31F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return F0(__safeDI_service: service, __safeDI_token: token, __safeDI_liveApi_ApiBuilder: __safeDI_liveApi_ApiBuilder_F0())
		        }
		        let f0: F0 = __safeDI_f0()
		        func __safeDI_f1() -> F1 {
		            _ = F1.__safeDI_F1_0BEBD9B5AB7F5D56.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return F1(__safeDI_service: service, __safeDI_token: token, __safeDI_liveApi_ApiBuilder: __safeDI_liveApi_ApiBuilder_F1())
		        }
		        let f1: F1 = __safeDI_f1()
		        self.init(token: token, service: service, f0: f0, f1: f1)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachCaseOfSharedFillBodyTheWrapper_whenCaseHoldingValueComesFirst() async throws {
		// `Desk` holds `token` as its `LazilyInstantiated` and `Shelf` by value; the fills of `Model`'s and `Bench`'s `api` are
		// laid out once, as one body whose `Panel` call reads the wrapper's instance. The form is the wrapper whichever case
		// comes first: with `shelf` declared before `desk`, `Bench`'s fill is still handed a wrapper of `Shelf`'s value
		// (graph fuzzer seed 1209; `SafeDIToolSeamCallerArgumentFormTests` has the other order).
		let output = try await executeSafeDIToolMultiModuleTest(modules: WrapperAndValueFixture(seamLabels: ["shelf", "bench", "model", "desk"]).modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_F0_Bench_Scope_api(token: LazilyInstantiated<Token>) -> any Api {
		            return __safeDI_fillBody_01D0312F5CD2BC3E(token: token)
		        }
		        func __safeDI_fillBody_01D0312F5CD2BC3E(token: LazilyInstantiated<Token>) -> any Api {
		            func __safeDI_api() -> LiveApi {
		                func __safeDI_panel() -> Panel {
		                    _ = Panel.__safeDI_Panel_9CC66A47349ADC17.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_gadgetBuilder_Panel() -> Panel.__safeDI_GadgetCarrier<any Gadget> {
		                        .init(gadget: {
		                            let gadget: any Gadget = LiveGadget(token: token.instance)
		                            return gadget
		                        })
		                    }
		                    return Panel(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder_Panel())
		                }
		                let panel: Panel = __safeDI_panel()
		                return LiveApi(token: token.instance, panel: panel)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_F0_Model_Scope_api(token: LazilyInstantiated<Token>) -> any Api {
		            return __safeDI_fillBody_01D0312F5CD2BC3E(token: token)
		        }
		        func __safeDI_apiBuilder_F0_Shelf_Scope() -> F0.__safeDI_ApiCarrier_Shelf<any Api> {
		            .init(bench: { values_token in __safeDI_apiBuilder_F0_Bench_Scope(token: LazilyInstantiated<Token>({ [handed = values_token] in handed })) })
		        }
		        func __safeDI_apiBuilder_F0_Bench_Scope(token: LazilyInstantiated<Token>) -> F0.__safeDI_ApiCarrier_Bench<any Api> {
		            .init(api: { __safeDI_apiBuilder_F0_Bench_Scope_api(token: token) })
		        }
		        func __safeDI_apiBuilder_F0_Model_Scope(token: LazilyInstantiated<Token>) -> F0.__safeDI_ApiCarrier_Model<any Api> {
		            .init(api: { __safeDI_apiBuilder_F0_Model_Scope_api(token: token) })
		        }
		        func __safeDI_apiBuilder_F0_Desk_Scope() -> F0.__safeDI_ApiCarrier_Desk<any Api> {
		            .init(model: { values_token in __safeDI_apiBuilder_F0_Model_Scope(token: values_token) })
		        }
		        let token = Token()
		        func __safeDI_f0() -> F0 {
		            _ = F0.__safeDI_F0_D77F1C4ECCCA80BE.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_apiBuilder_F0() -> F0.__safeDI_ApiCarrier<any Api> {
		                .init(shelf: __safeDI_apiBuilder_F0_Shelf_Scope(), bench: { values_shelf in __safeDI_apiBuilder_F0_Bench_Scope(token: LazilyInstantiated<Token>({ token })) }, model: { values_shelf, values_bench in __safeDI_apiBuilder_F0_Model_Scope(token: LazilyInstantiated<Token>({ token })) }, desk: { values_shelf, values_bench, values_model in __safeDI_apiBuilder_F0_Desk_Scope() })
		            }
		            return F0(__safeDI_apiBuilder: __safeDI_apiBuilder_F0())
		        }
		        let f0: F0 = __safeDI_f0()
		        self.init(token: token, f0: f0)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachCaseOfSharedFillBodyTheSendableWrapper_whenOneCaseHoldsLabelAsSendableWrapperAndAnotherAsValue() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: WrapperAndValueFixture(seamLabels: ["desk", "model", "bench", "shelf"], isSendable: true).modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_F0_Model_Scope_api(token: SendableLazilyInstantiated<Token>) -> any Api {
		            return __safeDI_fillBody_B9AC4674F226F718(token: token)
		        }
		        func __safeDI_fillBody_B9AC4674F226F718(token: SendableLazilyInstantiated<Token>) -> any Api {
		            func __safeDI_api() -> LiveApi {
		                func __safeDI_panel() -> Panel {
		                    _ = Panel.__safeDI_Panel_9CC66A47349ADC17.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_gadgetBuilder_Panel() -> Panel.__safeDI_GadgetCarrier<any Gadget> {
		                        .init(gadget: {
		                            let gadget: any Gadget = LiveGadget(token: token.instance)
		                            return gadget
		                        })
		                    }
		                    return Panel(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder_Panel())
		                }
		                let panel: Panel = __safeDI_panel()
		                return LiveApi(token: token.instance, panel: panel)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_F0_Bench_Scope_api(token: SendableLazilyInstantiated<Token>) -> any Api {
		            return __safeDI_fillBody_B9AC4674F226F718(token: token)
		        }
		        func __safeDI_apiBuilder_F0_Desk_Scope() -> F0.__safeDI_ApiCarrier_Desk<any Api> {
		            .init(model: { values_token in __safeDI_apiBuilder_F0_Model_Scope(token: values_token) })
		        }
		        func __safeDI_apiBuilder_F0_Model_Scope(token: SendableLazilyInstantiated<Token>) -> F0.__safeDI_ApiCarrier_Model<any Api> {
		            .init(api: { __safeDI_apiBuilder_F0_Model_Scope_api(token: token) })
		        }
		        func __safeDI_apiBuilder_F0_Bench_Scope(token: SendableLazilyInstantiated<Token>) -> F0.__safeDI_ApiCarrier_Bench<any Api> {
		            .init(api: { __safeDI_apiBuilder_F0_Bench_Scope_api(token: token) })
		        }
		        func __safeDI_apiBuilder_F0_Shelf_Scope() -> F0.__safeDI_ApiCarrier_Shelf<any Api> {
		            .init(bench: { values_token in __safeDI_apiBuilder_F0_Bench_Scope(token: SendableLazilyInstantiated<Token>({ [handed = values_token] in handed })) })
		        }
		        let token = Token()
		        func __safeDI_f0() -> F0 {
		            _ = F0.__safeDI_F0_1C75D52F298A9B6E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_apiBuilder_F0() -> F0.__safeDI_ApiCarrier<any Api> {
		                .init(desk: __safeDI_apiBuilder_F0_Desk_Scope(), model: { values_desk in __safeDI_apiBuilder_F0_Model_Scope(token: SendableLazilyInstantiated<Token>({ token })) }, bench: { values_desk, values_model in __safeDI_apiBuilder_F0_Bench_Scope(token: SendableLazilyInstantiated<Token>({ token })) }, shelf: { values_desk, values_model, values_bench in __safeDI_apiBuilder_F0_Shelf_Scope() })
		            }
		            return F0(__safeDI_apiBuilder: __safeDI_apiBuilder_F0())
		        }
		        let f0: F0 = __safeDI_f0()
		        self.init(token: token, f0: f0)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachCaseOfFillTheSendableWrapper_whenSeamHoldingLabelAsSendableWrapperAndAsValueIsBuiltInsideSendableFunction() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: WrapperAndValueFixture(seamLabels: ["desk", "model", "bench", "shelf"], isSendable: true, rootBuildsSeamInSendableFunction: true).modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        let token = Token()
		        @Sendable nonisolated func __safeDI_f0Builder() -> F0 {
		            _ = F0.__safeDI_F0_1C75D52F298A9B6E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_apiBuilder_F0_Model_Scope_api(token: SendableLazilyInstantiated<Token>) -> any Api {
		                func __safeDI_api() -> LiveApi {
		                    func __safeDI_panel() -> Panel {
		                        _ = Panel.__safeDI_Panel_9CC66A47349ADC17.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        func __safeDI_gadgetBuilder_Panel() -> Panel.__safeDI_GadgetCarrier<any Gadget> {
		                            .init(gadget: {
		                                let gadget: any Gadget = LiveGadget(token: token.instance)
		                                return gadget
		                            })
		                        }
		                        return Panel(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder_Panel())
		                    }
		                    let panel: Panel = __safeDI_panel()
		                    return LiveApi(token: token.instance, panel: panel)
		                }
		                let api: any Api = __safeDI_api()
		                return api
		            }
		            func __safeDI_apiBuilder_F0_Bench_Scope_api(token: SendableLazilyInstantiated<Token>) -> any Api {
		                func __safeDI_api() -> LiveApi {
		                    func __safeDI_panel() -> Panel {
		                        _ = Panel.__safeDI_Panel_9CC66A47349ADC17.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        func __safeDI_gadgetBuilder_Panel() -> Panel.__safeDI_GadgetCarrier<any Gadget> {
		                            .init(gadget: {
		                                let gadget: any Gadget = LiveGadget(token: token.instance)
		                                return gadget
		                            })
		                        }
		                        return Panel(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder_Panel())
		                    }
		                    let panel: Panel = __safeDI_panel()
		                    return LiveApi(token: token.instance, panel: panel)
		                }
		                let api: any Api = __safeDI_api()
		                return api
		            }
		            func __safeDI_apiBuilder_F0() -> F0.__safeDI_ApiCarrier<any Api> {
		                .init(desk: __safeDI_apiBuilder_F0_Desk_Scope(), model: { values_desk in __safeDI_apiBuilder_F0_Model_Scope(token: SendableLazilyInstantiated<Token>({ token })) }, bench: { values_desk, values_model in __safeDI_apiBuilder_F0_Bench_Scope(token: SendableLazilyInstantiated<Token>({ token })) }, shelf: { values_desk, values_model, values_bench in __safeDI_apiBuilder_F0_Shelf_Scope() })
		            }
		            func __safeDI_apiBuilder_F0_Desk_Scope() -> F0.__safeDI_ApiCarrier_Desk<any Api> {
		                .init(model: { values_token in __safeDI_apiBuilder_F0_Model_Scope(token: values_token) })
		            }
		            func __safeDI_apiBuilder_F0_Model_Scope(token: SendableLazilyInstantiated<Token>) -> F0.__safeDI_ApiCarrier_Model<any Api> {
		                .init(api: { __safeDI_apiBuilder_F0_Model_Scope_api(token: token) })
		            }
		            func __safeDI_apiBuilder_F0_Bench_Scope(token: SendableLazilyInstantiated<Token>) -> F0.__safeDI_ApiCarrier_Bench<any Api> {
		                .init(api: { __safeDI_apiBuilder_F0_Bench_Scope_api(token: token) })
		            }
		            func __safeDI_apiBuilder_F0_Shelf_Scope() -> F0.__safeDI_ApiCarrier_Shelf<any Api> {
		                .init(bench: { values_token in __safeDI_apiBuilder_F0_Bench_Scope(token: SendableLazilyInstantiated<Token>({ [handed = values_token] in handed })) })
		            }
		            return F0(__safeDI_apiBuilder: __safeDI_apiBuilder_F0())
		        }
		        let f0Builder = SendableInstantiator<F0>(__safeDI_f0Builder)
		        self.init(token: token, f0Builder: f0Builder)
		    }
		}
		"""])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private struct Fixture {
		static let seamDeclarations = ["@Received public let service: Service", "@Instantiated public let api: any Api"]
		static let liveApiDeclarations = ["@Received let service: Service", "@Instantiated let c: C"]
		static let cDeclarations = ["@Received let service: Service"]
		static let renamingDeclaration = #"@Received(fulfilledByDependencyNamed: "service", ofType: Service.self) let renamedService: Service"#
		static let rootDeclarations = ["@Instantiated let service: Service", "@Instantiated let f0: F0", "@Instantiated let f1: F1"]

		init(
			isSendable: Bool = false,
			featureTypes: [String] = [],
			f0Declarations: [String] = seamDeclarations,
			f1Declarations: [String] = seamDeclarations,
			appTypes: [String] = [],
			liveApiDeclarations: [String] = liveApiDeclarations,
			cDeclarations: [String] = cDeclarations,
			rootDeclarations: [String] = rootDeclarations,
		) {
			let sendable = isSendable ? ", Sendable" : ""
			feature = [
				"public protocol Api\(isSendable ? ": Sendable" : "") {}\n\n@Instantiable public final class Service: Instantiable\(sendable) { public init() {} }",
				Self.type(named: "F0", attribute: "@Instantiable(generateDependencyTree: true)", conformances: sendable, declarations: f0Declarations),
				Self.type(named: "F1", attribute: "@Instantiable(generateDependencyTree: true)", conformances: sendable, declarations: f1Declarations),
			] + featureTypes
			app = appTypes + [
				Self.type(named: "LiveApi", attribute: "@Instantiable(fulfillingAdditionalTypes: [Api.self])", conformances: ", Api\(sendable)", declarations: liveApiDeclarations),
				Self.type(named: "C", attribute: "@Instantiable", conformances: sendable, declarations: cDeclarations),
				Self.type(named: "Root", attribute: "@Instantiable(isRoot: true)", conformances: "", declarations: rootDeclarations),
			]
		}

		var modules: [ModuleFixture] {
			[
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			]
		}

		/// A final class with a memberwise initializer of `declarations`, each `@Attribute [public] let label: Type`.
		static func type(named name: String, attribute: String, conformances: String, declarations: [String]) -> String {
			let properties = declarations.map { declaration in
				let parts = declaration.components(separatedBy: " let ")
				let labelAndType = parts[1].components(separatedBy: ": ")
				return (label: labelAndType[0], type: labelAndType[1...].joined(separator: ": "))
			}
			let parameters = properties.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
			let assignments = properties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")
			return """
			\(attribute) public final class \(name): Instantiable\(conformances) {
				public init(\(parameters)) { \(assignments) }
			\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
			}
			"""
		}

		private let feature: [String]
		private let app: [String]
	}

	/// `Feature` declares `F0`, a seam that builds `Desk`, which holds `token` as its `LazilyInstantiated` (a
	/// `SendableLazilyInstantiated` where `isSendable`) and builds `Model`, `Shelf`, which holds `token` by value and builds
	/// `Bench`, and `Model` and `Bench` beside them; `Model` and `Bench` instantiate `api: any Api`, a hole `App` fills with
	/// `LiveApi`, which receives `token` and builds `Panel`, a seam whose hole `gadget` `App` fills with `LiveGadget`, which
	/// receives `token` too. `Root` builds `token` and `F0`, inside the `@Sendable` function of a `SendableInstantiator<F0>`
	/// where `rootBuildsSeamInSendableFunction`.
	private struct WrapperAndValueFixture {
		init(seamLabels: [String], isSendable: Bool = false, rootBuildsSeamInSendableFunction: Bool = false) {
			let sendable = isSendable ? ", Sendable" : ""
			let wrapper = isSendable ? "SendableLazilyInstantiated" : "LazilyInstantiated"
			let typeByLabel = ["desk": "Desk", "model": "Model", "bench": "Bench", "shelf": "Shelf"]
			feature = [
				"public protocol Api\(isSendable ? ": Sendable" : "") {}\n\npublic protocol Gadget\(isSendable ? ": Sendable" : "") {}\n\n@Instantiable public final class Token: Instantiable\(sendable) { public init() {} }",
				Fixture.type(named: "Panel", attribute: "@Instantiable(generateDependencyTree: true)", conformances: sendable, declarations: ["@Instantiated public let gadget: any Gadget"]),
				Fixture.type(named: "F0", attribute: "@Instantiable(generateDependencyTree: true)", conformances: sendable, declarations: seamLabels.map { "@Instantiated public let \($0): \(typeByLabel[$0] ?? $0)" }),
				Fixture.type(named: "Desk", attribute: "@Instantiable", conformances: sendable, declarations: ["@Instantiated let token: \(wrapper)<Token>", "@Instantiated let model: Model"]),
				Fixture.type(named: "Shelf", attribute: "@Instantiable", conformances: sendable, declarations: ["@Instantiated let token: Token", "@Instantiated let bench: Bench"]),
				Fixture.type(named: "Model", attribute: "@Instantiable", conformances: sendable, declarations: ["@Instantiated let api: any Api"]),
				Fixture.type(named: "Bench", attribute: "@Instantiable", conformances: sendable, declarations: ["@Instantiated let api: any Api"]),
			]
			app = [
				Fixture.type(named: "LiveApi", attribute: "@Instantiable(fulfillingAdditionalTypes: [Api.self])", conformances: ", Api\(sendable)", declarations: ["@Received let token: Token", "@Instantiated let panel: Panel"]),
				Fixture.type(named: "LiveGadget", attribute: "@Instantiable(fulfillingAdditionalTypes: [Gadget.self])", conformances: ", Gadget\(sendable)", declarations: ["@Received let token: Token"]),
				Fixture.type(named: "Root", attribute: "@Instantiable(isRoot: true)", conformances: "", declarations: ["@Instantiated let token: Token", rootBuildsSeamInSendableFunction ? "@Instantiated let f0Builder: SendableInstantiator<F0>" : "@Instantiated let f0: F0"]),
			]
		}

		var modules: [ModuleFixture] {
			[
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			]
		}

		private let feature: [String]
		private let app: [String]
	}

	private func expectGeneratedFiles(_ generatedFiles: [String: String]?, _ expected: [String: String], sourceLocation: SourceLocation = #_sourceLocation) {
		#expect(generatedFiles == expected, sourceLocation: sourceLocation)
		if let generatedFiles, generatedFiles != expected {
			Issue.record(Comment(rawValue: generatedFiles.sorted { $0.key < $1.key }.map { "=== \($0.key)\n\($0.value)" }.joined(separator: "\n")), sourceLocation: sourceLocation)
		}
	}
}
