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

/// What a public mock's root level holds: the values `mock()` binds itself before it builds its tree – a `@Forwarded`
/// property, a received dependency the mock cannot build, one received only if available, and the wrapper it binds around
/// one received lazily – as a seam's root level holds its parameters. `Detail`, in module `Feature`, is a seam with a public mock and an `internal` initializer, so module
/// `App`, in another package, calls `Detail.mock()`; `Detail` instantiates `api: any Api`, which only `App`'s `Live`
/// fulfills, and `Live` receives the value `Detail` binds before `api`.
struct SafeDIToolPublicMockRootLevelTests: ~Copyable {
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

	@Test(arguments: RootValue.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_carriesValueMockBindsBeforeItsTreeInRootPayload_whenPublicMocksPlaceIsBuiltAtRoot(rootValue: RootValue) async throws {
		// The seam's `api_Values` holds the value; the public mock's must too, so a fill reads it there.
		let modules = Self.publicMockModules(rootValue)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let generated = output.modules["Feature"]?.generatedFiles["Feature.swift"]
		#expect(generated == generatedFileHeader + rootValue.expectedFeature)
		if let generated, generated != generatedFileHeader + rootValue.expectedFeature {
			Issue.record(Comment(rawValue: "=== Feature.swift\n" + generated.dropFirst(generatedFileHeader.count)))
		}
	}

	@Test(arguments: RootValue.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesWhatTheWalkGenerates_whenPublicMocksPlacesComeFromFacts(rootValue: RootValue) async throws {
		// With the places from facts (`NodeRecordsObservation.assemblesPlacesFromFacts`) the public mock's place graph is the
		// one its facts drafts assemble, as a seam's is, and each module's code is the walk's.
		let modules = Self.publicMockModules(rootValue)
		let walked = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let assembled = try await NodeRecordsObservation.$assemblesPlacesFromFacts.withValue(true) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}

		#expect(assembled.modules.mapValues(\.generatedFiles) == walked.modules.mapValues(\.generatedFiles))
	}

	@Test(arguments: RootValue.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPublicMocksPlaceWithValueMockBindsBeforeItsTree_whenCallingMocksFulfillerReceivesIt(rootValue: RootValue) async throws {
		// `Root.mock()` fills `Detail`'s place with `Live`, handing it the value the public mock bound, as the same graph's
		// mock does when it builds `Detail` inline. On a mock root level that carries nothing, `App` passes the place up:
		// `Root.mock()` then takes a required `apiBuilder`, which the probe does not pass, and whose closure cannot read the
		// value either.
		let modules = Self.publicMockModules(rootValue)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		guard compileVerificationIsEnabled else { return }
		let inlineModules = Self.inlineModules(rootValue)
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe(rootValue.probe)],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceBeneathChildWithForwardedValueOfRootLevel_whenFulfillerReceivesIt() async throws {
		// `api` is built in `Panel`, beneath the root: the root level is the first level on its route, and `Live` reads `id`
		// there.
		try await expectPublicMock(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Panel", isFinalClass: true, declarations: ["@Instantiated public let api: any Api"]),
				Self.publicMockType(named: "Detail", declarations: ["@Forwarded public let id: Int", "@Instantiated public let panel: Panel"]),
			],
			app: [
				Self.fulfillingType(named: "Live", declarations: ["@Received public let id: Int"]),
				Self.mockedRoot(declarations: ["@Instantiated public let detailBuilder: Instantiator<Detail>"]),
			],
			probes: [DifferentialValueProbe("Root.mock().detailBuilder.instantiate(7)")],
			expectedFeature: """
			#if DEBUG
			extension Detail {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct panel_Values {
			            public let id: Int
			        }

			        nonisolated public enum Panel_Scope {
			            nonisolated public struct api_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let api: (api_Values) -> __safeDI_Built

			                public init(api: @escaping (api_Values) -> __safeDI_Built) {
			                    self.api = api
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(api: { _ in __safeDI_builder() })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let panel: (panel_Values) -> SafeDIMockScope_Api.Panel_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(panel: @escaping (panel_Values) -> SafeDIMockScope_Api.Panel_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.panel = panel
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(panel: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            panel: ((any Api) -> Panel)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                panel: panel
			            )
			        }

			        public var panel: ((any Api) -> Panel)? { __safeDI_storage.panel }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                panel: ((any Api) -> Panel)?
			            ) {
			                self.panel = panel
			            }

			            let panel: ((any Api) -> Panel)?
			        }
			    }

			    public static func mock(
			        id: Int,
			        apiBuilder: @escaping () -> any Api,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Detail {
			        Detail.__safeDI_mock(id: id, apiBuilder: .init(__safeDI_noScope: apiBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        id: Int,
			        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Detail {
			        func __safeDI_panel(up: SafeDIMockScope_Api.Panel_Scope.__safeDI_Builder<any Api>, safeDIBuilder: ((any Api) -> Panel)?) -> Panel {
			            let api: any Api = up.api(SafeDIMockScope_Api.Panel_Scope.api_Values())
			            return if let safeDIBuilder { safeDIBuilder(api) } else { Panel(api: api) }
			        }
			        let panel: Panel = __safeDI_panel(up: __safeDI_apiBuilder.panel(SafeDIMockScope_Api.panel_Values(id: id)), safeDIBuilder: safeDIOverrides.panel)
			        return Detail(id: id, panel: panel)
			    }
			}

			extension Detail {
			    public enum __safeDI_Detail_mock_6EB1E4FADF952313 {}
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesFulfillerNil_whenItInstantiatesOnlyIfAvailableWhatNothingBuildsBeneathValueThatPublicMocksTypeForwards() async throws {
		// `Live` instantiates `token`, and nothing builds a `Token`, so it is `nil`, as in an app. The one that `Panel` forwards
		// above it in `Feature` is another value, which only a type that receives it gets.
		try await expectPublicMock(
			feature: Self.featureForwardingToken,
			app: [
				Self.fulfillingType(named: "Live", declarations: ["@Instantiated(onlyIfAvailable: true) public let token: Token?"]),
				Self.mockedRoot(declarations: ["@Instantiated public let detailBuilder: Instantiator<Detail>"]),
			],
			probes: [DifferentialValueProbe("Root.mock().detailBuilder.instantiate().panelBuilder.instantiate(Token())")],
			expectedFeature: Self.expectedFeatureForwardingToken,
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            detailBuilder: Detail.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                detailBuilder: detailBuilder
			            )
			        }

			        var detailBuilder: Detail.SafeDIOverrides { __safeDI_storage.detailBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                detailBuilder: Detail.SafeDIOverrides
			            ) {
			                self.detailBuilder = detailBuilder
			            }

			            let detailBuilder: Detail.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_apiBuilder() -> Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			            .init(panelBuilder: { _ in __safeDI_panelBuilder() })
			        }
			        func __safeDI_panelBuilder() -> Detail.SafeDIMockScope_Api.Panel_Scope.__safeDI_Builder<any Api> {
			            .init(api: { values in __safeDI_api() })
			        }
			        func __safeDI_api() -> Live {
			            let token: Token? = nil
			            return Live(token: token)
			        }
			        func __safeDI_detailBuilder(safeDIOverrides: Detail.SafeDIOverrides) -> Detail {
			            _ = Detail.__safeDI_Detail_mock_5C73893887AC59F9.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Detail.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        let detailBuilder = Instantiator<Detail> {
			            __safeDI_detailBuilder(safeDIOverrides: safeDIOverrides.detailBuilder)
			        }
			        return Root(detailBuilder: detailBuilder)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesTypeBeneathFulfillerNil_whenFulfillerInstantiatesOnlyIfAvailableWhatNothingBuildsBeneathValueThatPublicMocksTypeForwards() async throws {
		// `Live` declares `token` nearer to `Badge` than `Panel` does, so `Badge` gets what `Live` has: `nil`, as in an app.
		try await expectPublicMock(
			feature: Self.featureForwardingToken,
			app: [
				Self.fulfillingType(named: "Live", declarations: ["@Instantiated(onlyIfAvailable: true) public let token: Token?", "@Instantiated public let badge: Badge"]),
				seamFixtureType(named: "Badge", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) public let token: Token?"]),
				Self.mockedRoot(declarations: ["@Instantiated public let detailBuilder: Instantiator<Detail>"]),
			],
			probes: [DifferentialValueProbe("Root.mock().detailBuilder.instantiate().panelBuilder.instantiate(Token())")],
			expectedFeature: Self.expectedFeatureForwardingToken,
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            detailBuilder: Detail.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                detailBuilder: detailBuilder
			            )
			        }

			        var detailBuilder: Detail.SafeDIOverrides { __safeDI_storage.detailBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                detailBuilder: Detail.SafeDIOverrides
			            ) {
			                self.detailBuilder = detailBuilder
			            }

			            let detailBuilder: Detail.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_apiBuilder() -> Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			            .init(panelBuilder: { _ in __safeDI_panelBuilder() })
			        }
			        func __safeDI_panelBuilder() -> Detail.SafeDIMockScope_Api.Panel_Scope.__safeDI_Builder<any Api> {
			            .init(api: { values in __safeDI_api() })
			        }
			        func __safeDI_api() -> Live {
			            let token: Token? = nil
			            let badge = Badge(token: nil)
			            return Live(token: token, badge: badge)
			        }
			        func __safeDI_detailBuilder(safeDIOverrides: Detail.SafeDIOverrides) -> Detail {
			            _ = Detail.__safeDI_Detail_mock_5C73893887AC59F9.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Detail.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        let detailBuilder = Instantiator<Detail> {
			            __safeDI_detailBuilder(safeDIOverrides: safeDIOverrides.detailBuilder)
			        }
			        return Root(detailBuilder: detailBuilder)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_carriesWrapperMockBindsInRootLevel_whenFulfillerReceivesInstanceOfLazilyInstantiatedValueMockCannotBuild() async throws {
		// `mock()` takes the instance under the label and binds the wrapper it hands `Detail` under a name apart. The root
		// level holds the wrapper, read from that name, as the seam's holds the wrapper it takes, and `Live`, which receives
		// the instance, is handed the wrapper's instance.
		// A stated divergence: `Live`'s fill reads the instance through `Detail.mock()`'s wrapper, which then reports its
		// instance read, where inline `Live` is handed `Root.mock()`'s instance and `Detail` the wrapper no one read. The
		// instance is the one inline shares, which the wrapper only holds.
		try await expectPublicMock(
			feature: [
				Self.featureTypes,
				Self.publicMockType(named: "Detail", declarations: ["@Received public let session: LazilyInstantiated<Session>", "@Instantiated public let api: any Api"]),
			],
			app: [
				Self.fulfillingType(named: "Live", declarations: ["@Received public let session: Session"]),
				Self.mockedRoot(declarations: ["@Received public let session: LazilyInstantiated<Session>", "@Instantiated public let detailBuilder: Instantiator<Detail>"]),
			],
			probes: [DifferentialValueProbe("Root.mock(session: Session()).detailBuilder.instantiate()")],
			exempting: [DifferentialValueDifference(
				probe: "Root.mock(session: Session()).detailBuilder.instantiate()",
				path: ["<1> Detail", "session"],
				feature: "session: <2> LazilyInstantiated<Session> (already instantiated, instance read last)",
				knownRight: "session: <2> LazilyInstantiated<Session> (instance read last)",
			)],
			expectedFeature: """
			#if DEBUG
			extension Detail {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct api_Values {
			            public let session: LazilyInstantiated<Session>
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let api: (api_Values) -> __safeDI_Built

			            public init(api: @escaping (api_Values) -> __safeDI_Built) {
			                self.api = api
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(api: { _ in __safeDI_builder() })
			            }
			        }
			    }

			    public static func mock(
			        session: LazilyInstantiated<Session>,
			        apiBuilder: @escaping () -> any Api
			    ) -> Detail {
			        Detail.__safeDI_mock(session: session, apiBuilder: .init(__safeDI_noScope: apiBuilder))
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        session: LazilyInstantiated<Session>,
			        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>
			    ) -> Detail {
			        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(session: session))
			        return Detail(session: session, api: api)
			    }
			}

			extension Detail {
			    public enum __safeDI_Detail_mock_D3743CC83456BC05 {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            detailBuilder: ((LazilyInstantiated<Session>, @escaping () -> any Api) -> Detail)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                detailBuilder: detailBuilder
			            )
			        }

			        var detailBuilder: ((LazilyInstantiated<Session>, @escaping () -> any Api) -> Detail)? { __safeDI_storage.detailBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                detailBuilder: ((LazilyInstantiated<Session>, @escaping () -> any Api) -> Detail)?
			            ) {
			                self.detailBuilder = detailBuilder
			            }

			            let detailBuilder: ((LazilyInstantiated<Session>, @escaping () -> any Api) -> Detail)?
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        session: Session,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let session_lazilyInstantiated = LazilyInstantiated<Session> { session }
			        func __safeDI_apiBuilder() -> Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			            .init(api: { values in Live(session: values.session.instance) })
			        }
			        func __safeDI_detailBuilder(safeDIBuilder: ((LazilyInstantiated<Session>, @escaping () -> any Api) -> Detail)?) -> Detail {
			            _ = Detail.__safeDI_Detail_mock_D3743CC83456BC05.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return if let safeDIBuilder { safeDIBuilder(session_lazilyInstantiated, { if let apiBuilder { apiBuilder() } else { Live(session: session_lazilyInstantiated.instance) } }) } else { Detail.__safeDI_mock(session: session_lazilyInstantiated, apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder()) }
			        }
			        let detailBuilder = Instantiator<Detail> {
			            __safeDI_detailBuilder(safeDIBuilder: safeDIOverrides.detailBuilder)
			        }
			        return Root(session: session_lazilyInstantiated, detailBuilder: detailBuilder)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsForwardedFormInRootLevelAndBindsOtherFormAgain_whenTreeReceivesLabelInAnotherForm() async throws {
		try await expectPublicMock(
			feature: Self.labelInTwoFormsFeature(names: .canonical),
			app: Self.labelInTwoFormsApp(names: .canonical),
			// `Root.mock()` takes `Detail.mock()`'s parameter under its name; inline, it takes the receive under its label.
			probes: [DifferentialValueProbe(name: "detail", expression: "Root.mock(id_Token: Token()).detailBuilder.instantiate(7)", knownRightExpression: "Root.mock(id: Token()).detailBuilder.instantiate(7)")],
			expectedFeature: """
			#if DEBUG
			extension Detail {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct first_Values {
			            public let id: Int
			        }

			        nonisolated public enum Child_Scope {
			            nonisolated public struct api_Values {
			                public let id: Token
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let api: (api_Values) -> __safeDI_Built

			                public init(api: @escaping (api_Values) -> __safeDI_Built) {
			                    self.api = api
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(api: { _ in __safeDI_builder() })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let first: (first_Values) -> SafeDIMockScope_Api.Child_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(first: @escaping (first_Values) -> SafeDIMockScope_Api.Child_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.first = first
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(first: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            first: ((Token, any Api) -> Child)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                first: first
			            )
			        }

			        public var first: ((Token, any Api) -> Child)? { __safeDI_storage.first }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                first: ((Token, any Api) -> Child)?
			            ) {
			                self.first = first
			            }

			            let first: ((Token, any Api) -> Child)?
			        }
			    }

			    public static func mock(
			        id: Int,
			        id_Token: Token,
			        apiBuilder: @escaping () -> any Api,
			        first: Child? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Detail {
			        Detail.__safeDI_mock(id: id, id_Token: id_Token, apiBuilder: .init(__safeDI_noScope: apiBuilder), first: first, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        id: Int,
			        id_Token: Token,
			        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        first: Child? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Detail {
			        func __safeDI_first(up: SafeDIMockScope_Api.Child_Scope.__safeDI_Builder<any Api>, safeDIBuilder: ((Token, any Api) -> Child)?) -> Child {
			            let api: any Api = up.api(SafeDIMockScope_Api.Child_Scope.api_Values(id: id_Token))
			            return if let safeDIBuilder { safeDIBuilder(id_Token, api) } else { Child(id: id_Token, api: api) }
			        }
			        let first: Child = if let first { first } else { __safeDI_first(up: __safeDI_apiBuilder.first(SafeDIMockScope_Api.first_Values(id: id)), safeDIBuilder: safeDIOverrides.first) }
			        return Detail(id: id, first: first)
			    }
			}

			extension Detail {
			    public enum __safeDI_Detail_mock_AF0AA72BF18DF7A6 {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            detailBuilder: Detail.SafeDIOverrides = .init(),
			            first: Child? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                detailBuilder: detailBuilder
			            )
			            self.first = first
			        }

			        var detailBuilder: Detail.SafeDIOverrides { __safeDI_storage.detailBuilder }
			        let first: Child?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                detailBuilder: Detail.SafeDIOverrides
			            ) {
			                self.detailBuilder = detailBuilder
			            }

			            let detailBuilder: Detail.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        id_Token: Token,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let first: Child? = safeDIOverrides.first
			        func __safeDI_apiBuilder() -> Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			            .init(first: { values in __safeDI_first() })
			        }
			        func __safeDI_first() -> Detail.SafeDIMockScope_Api.Child_Scope.__safeDI_Builder<any Api> {
			            .init(api: { values in Live(id: values.id) })
			        }
			        func __safeDI_detailBuilder(id: Int, safeDIOverrides: Detail.SafeDIOverrides) -> Detail {
			            _ = Detail.__safeDI_Detail_mock_AF0AA72BF18DF7A6.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Detail.__safeDI_mock(id: id, id_Token: id_Token, apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), first: first, safeDIOverrides: safeDIOverrides)
			        }
			        let detailBuilder = Instantiator<Detail> {
			            __safeDI_detailBuilder(id: $0, safeDIOverrides: safeDIOverrides.detailBuilder)
			        }
			        return Root(detailBuilder: detailBuilder)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsNoRootFieldOfLabelAndBindsEachFormAgain_whenMockNamesBothFormsApart() async throws {
		try await expectPublicMock(
			feature: Self.labelNamedApartFeature(names: .canonical),
			app: Self.labelNamedApartApp(names: .canonical),
			probes: [DifferentialValueProbe("Root.mock(id_Badge: Badge(), id_Token: Token()).detailBuilder.instantiate()")],
			expectedFeature: """
			#if DEBUG
			extension Detail {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct first_Values {}

			        nonisolated public enum Child_Scope {
			            nonisolated public struct api_Values {
			                public let id: Token
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let api: (api_Values) -> __safeDI_Built

			                public init(api: @escaping (api_Values) -> __safeDI_Built) {
			                    self.api = api
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(api: { _ in __safeDI_builder() })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let first: (first_Values) -> SafeDIMockScope_Api.Child_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(first: @escaping (first_Values) -> SafeDIMockScope_Api.Child_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.first = first
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(first: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    nonisolated public enum SafeDIMockScope_Gadget {
			        nonisolated public struct second_Values {
			            public let first: Child
			        }

			        nonisolated public enum Other_Scope {
			            nonisolated public struct gadget_Values {
			                public let id: Badge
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
			            public let second: (second_Values) -> SafeDIMockScope_Gadget.Other_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(second: @escaping (second_Values) -> SafeDIMockScope_Gadget.Other_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.second = second
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(second: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            first: ((Token, any Api) -> Child)? = nil,
			            second: ((Badge, any Gadget) -> Other)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                first: first,
			                second: second
			            )
			        }

			        public var first: ((Token, any Api) -> Child)? { __safeDI_storage.first }
			        public var second: ((Badge, any Gadget) -> Other)? { __safeDI_storage.second }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                first: ((Token, any Api) -> Child)?,
			                second: ((Badge, any Gadget) -> Other)?
			            ) {
			                self.first = first
			                self.second = second
			            }

			            let first: ((Token, any Api) -> Child)?
			            let second: ((Badge, any Gadget) -> Other)?
			        }
			    }

			    public static func mock(
			        id_Badge: Badge,
			        id_Token: Token,
			        apiBuilder: @escaping () -> any Api,
			        gadgetBuilder: @escaping () -> any Gadget,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Detail {
			        Detail.__safeDI_mock(id_Badge: id_Badge, id_Token: id_Token, apiBuilder: .init(__safeDI_noScope: apiBuilder), gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        id_Badge: Badge,
			        id_Token: Token,
			        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        gadgetBuilder __safeDI_gadgetBuilder: Detail.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Detail {
			        func __safeDI_first(up: SafeDIMockScope_Api.Child_Scope.__safeDI_Builder<any Api>, safeDIBuilder: ((Token, any Api) -> Child)?) -> Child {
			            let api: any Api = up.api(SafeDIMockScope_Api.Child_Scope.api_Values(id: id_Token))
			            return if let safeDIBuilder { safeDIBuilder(id_Token, api) } else { Child(id: id_Token, api: api) }
			        }
			        let first: Child = __safeDI_first(up: __safeDI_apiBuilder.first(SafeDIMockScope_Api.first_Values()), safeDIBuilder: safeDIOverrides.first)
			        func __safeDI_second(up: SafeDIMockScope_Gadget.Other_Scope.__safeDI_Builder<any Gadget>, safeDIBuilder: ((Badge, any Gadget) -> Other)?) -> Other {
			            let gadget: any Gadget = up.gadget(SafeDIMockScope_Gadget.Other_Scope.gadget_Values(id: id_Badge))
			            return if let safeDIBuilder { safeDIBuilder(id_Badge, gadget) } else { Other(id: id_Badge, gadget: gadget) }
			        }
			        let second: Other = __safeDI_second(up: __safeDI_gadgetBuilder.second(SafeDIMockScope_Gadget.second_Values(first: first)), safeDIBuilder: safeDIOverrides.second)
			        return Detail(first: first, second: second)
			    }
			}

			extension Detail {
			    public enum __safeDI_Detail_mock_D711E40A95E0DD9B {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            detailBuilder: Detail.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                detailBuilder: detailBuilder
			            )
			        }

			        var detailBuilder: Detail.SafeDIOverrides { __safeDI_storage.detailBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                detailBuilder: Detail.SafeDIOverrides
			            ) {
			                self.detailBuilder = detailBuilder
			            }

			            let detailBuilder: Detail.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        gadgetBuilder: (() -> any Gadget)? = nil,
			        id_Badge: Badge,
			        id_Token: Token,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_apiBuilder() -> Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			            .init(first: { _ in __safeDI_first() })
			        }
			        func __safeDI_first() -> Detail.SafeDIMockScope_Api.Child_Scope.__safeDI_Builder<any Api> {
			            .init(api: { values in Live(id: values.id) })
			        }
			        func __safeDI_gadgetBuilder() -> Detail.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(second: { values in __safeDI_second() })
			        }
			        func __safeDI_second() -> Detail.SafeDIMockScope_Gadget.Other_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { values in LiveGadget(id: values.id) })
			        }
			        func __safeDI_detailBuilder(safeDIOverrides: Detail.SafeDIOverrides) -> Detail {
			            _ = Detail.__safeDI_Detail_mock_D711E40A95E0DD9B.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Detail.__safeDI_mock(id_Badge: id_Badge, id_Token: id_Token, apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), gadgetBuilder: gadgetBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        let detailBuilder = Instantiator<Detail> {
			            __safeDI_detailBuilder(safeDIOverrides: safeDIOverrides.detailBuilder)
			        }
			        return Root(detailBuilder: detailBuilder)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresPackageFieldAndPassesNilFromPublicTier_whenPublicMockReceivesPackageValueOnlyIfAvailable() async throws {
		// `App` is in `Feature`'s package, so it calls the `package` tier, which takes `token`; the `public` tier passes `nil`.
		try await expectPublicMock(
			feature: [
				"public protocol Api {}",
				"package final class Token {\n    package init() {}\n}",
				"""
				@Instantiable(generateMock: .public)
				public final class Detail: Instantiable {
				    init(token: Token?, api: any Api) {
				        self.token = token
				        self.api = api
				    }

				    @Received(onlyIfAvailable: true) package let token: Token?
				    @Instantiated public let api: any Api
				}
				""",
			],
			app: [
				"""
				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public final class Live: Instantiable, Api {
				    package init(token: Token?) {
				        self.token = token
				    }

				    @Received(onlyIfAvailable: true) package let token: Token?
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    package init(token: Token?, detailBuilder: Instantiator<Detail>) {
				        self.token = token
				        self.detailBuilder = detailBuilder
				    }

				    @Received(onlyIfAvailable: true) package let token: Token?
				    @Instantiated public let detailBuilder: Instantiator<Detail>
				}
				""",
			],
			appPackageName: "Shop",
			inlineInitializerAccess: "package",
			probes: [DifferentialValueProbe("Root.mock(safeDIOverrides: .init(token: Token())).detailBuilder.instantiate()")],
			expectedFeature: """
			#if DEBUG
			extension Detail {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct api_Values {
			            package let token: Token?
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let api: (api_Values) -> __safeDI_Built

			            public init(api: @escaping (api_Values) -> __safeDI_Built) {
			                self.api = api
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(api: { _ in __safeDI_builder() })
			            }
			        }
			    }

			    public static func mock(
			        apiBuilder: @escaping () -> any Api
			    ) -> Detail {
			        Detail.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder))
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>
			    ) -> Detail {
			        Detail.__safeDI_mock(apiBuilder: __safeDI_apiBuilder, token: nil)
			    }

			    package static func mock(
			        apiBuilder: @escaping () -> any Api,
			        token: Token? = nil
			    ) -> Detail {
			        Detail.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), token: token)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    package static func __safeDI_mock(
			        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        token: Token? = nil
			    ) -> Detail {
			        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(token: token))
			        return Detail(token: token, api: api)
			    }
			}

			extension Detail {
			    public enum __safeDI_Detail_mock_F3CADF8A7818794A {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            detailBuilder: ((@escaping () -> any Api, Token?) -> Detail)? = nil,
			            token: Token? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                detailBuilder: detailBuilder
			            )
			            self.token = token
			        }

			        var detailBuilder: ((@escaping () -> any Api, Token?) -> Detail)? { __safeDI_storage.detailBuilder }
			        let token: Token?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                detailBuilder: ((@escaping () -> any Api, Token?) -> Detail)?
			            ) {
			                self.detailBuilder = detailBuilder
			            }

			            let detailBuilder: ((@escaping () -> any Api, Token?) -> Detail)?
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let token: Token? = safeDIOverrides.token
			        func __safeDI_apiBuilder() -> Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			            .init(api: { values in Live(token: values.token) })
			        }
			        func __safeDI_detailBuilder(safeDIBuilder: ((@escaping () -> any Api, Token?) -> Detail)?) -> Detail {
			            _ = Detail.__safeDI_Detail_mock_F3CADF8A7818794A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return if let safeDIBuilder { safeDIBuilder({ if let apiBuilder { apiBuilder() } else { Live(token: token) } }, token) } else { Detail.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), token: token) }
			        }
			        let detailBuilder = Instantiator<Detail> {
			            __safeDI_detailBuilder(safeDIBuilder: safeDIOverrides.detailBuilder)
			        }
			        return Root(token: token, detailBuilder: detailBuilder)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsEachBuildsOwnValuesInRootLevel_whenMockedTypeIsBuiltAgainInItsTree() async throws {
		// `Detail` builds itself again through `nextBuilder`: each build's `api` is handed the `id` forwarded to that build and
		// the `session` it receives. `first`, which the mock promotes, receives `id: Token`, which `mock()` names apart beside
		// the forwarded `id`, and holds `gadget`.
		try await expectPublicMock(
			feature: [
				Self.featureTypes,
				"public protocol Gadget {}",
				seamFixtureType(named: "Child", isFinalClass: true, declarations: ["@Received public let id: Token", "@Instantiated public let gadget: any Gadget"])
					.replacingOccurrences(of: "public init(", with: "init("),
				Self.publicMockType(named: "Detail", declarations: [
					"@Forwarded public let id: Int",
					"@Received public let session: Session",
					"@Received public let first: Child",
					"@Instantiated public let api: any Api",
					"@Instantiated public let nextBuilder: Instantiator<Detail>",
				]),
			],
			app: [
				Self.fulfillingType(named: "Live", declarations: ["@Received public let id: Int", "@Received public let session: Session"]),
				Self.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let id: Token"]),
				Self.mockedRoot(declarations: ["@Received public let session: Session", "@Instantiated public let detailBuilder: Instantiator<Detail>"]),
			],
			probes: [DifferentialValueProbe(
				name: "detail",
				expression: "Root.mock(id_Token: Token(), session: Session()).detailBuilder.instantiate(1).nextBuilder.instantiate(2).nextBuilder.instantiate(3)",
				knownRightExpression: "Root.mock(id: Token(), session: Session()).detailBuilder.instantiate(1).nextBuilder.instantiate(2).nextBuilder.instantiate(3)",
			)],
			expectedFeature: """
			#if DEBUG
			extension Detail {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct api_Values {
			            public let id: Int
			            public let session: Session
			        }

			        nonisolated public struct nextBuilder_Values {
			            public let id: Int
			            public let session: Session
			            public let api: any Api
			            public let first: Child
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let api: (api_Values) -> __safeDI_Built
			            public let nextBuilder: (nextBuilder_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>

			            public init(api: @escaping (api_Values) -> __safeDI_Built, nextBuilder: @escaping (nextBuilder_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>) {
			                self.api = api
			                self.nextBuilder = nextBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(api: { _ in __safeDI_builder() }, nextBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    nonisolated public enum SafeDIMockScope_Gadget {
			        nonisolated public struct first_Values {
			            public let id: Int
			            public let session: Session
			            public let api: any Api
			        }

			        nonisolated public enum Child_Scope {
			            nonisolated public struct gadget_Values {
			                public let id: Token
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
			            public let first: (first_Values) -> SafeDIMockScope_Gadget.Child_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(first: @escaping (first_Values) -> SafeDIMockScope_Gadget.Child_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.first = first
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(first: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            first: ((Token, any Gadget) -> Child)? = nil,
			            nextBuilder: __safeDI_Feature_Detail_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                first: first,
			                nextBuilder: nextBuilder
			            )
			        }

			        public var first: ((Token, any Gadget) -> Child)? { __safeDI_storage.first }
			        public var nextBuilder: __safeDI_Feature_Detail_MockConfiguration { __safeDI_storage.nextBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                first: ((Token, any Gadget) -> Child)?,
			                nextBuilder: __safeDI_Feature_Detail_MockConfiguration
			            ) {
			                self.first = first
			                self.nextBuilder = nextBuilder
			            }

			            let first: ((Token, any Gadget) -> Child)?
			            let nextBuilder: __safeDI_Feature_Detail_MockConfiguration
			        }
			    }

			    public static func mock(
			        id: Int,
			        id_Token: Token,
			        session: Session,
			        apiBuilder: @escaping () -> any Api,
			        gadgetBuilder: @escaping () -> any Gadget,
			        first: Child? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Detail {
			        Detail.__safeDI_mock(id: id, id_Token: id_Token, session: session, apiBuilder: .init(__safeDI_noScope: apiBuilder), gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), first: first, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        id: Int,
			        id_Token: Token,
			        session: Session,
			        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        gadgetBuilder __safeDI_gadgetBuilder: Detail.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>,
			        first: Child? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Detail {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(id: id, session: session))
			        func __safeDI_first(up: SafeDIMockScope_Gadget.Child_Scope.__safeDI_Builder<any Gadget>, safeDIBuilder: ((Token, any Gadget) -> Child)?) -> Child {
			            let gadget: any Gadget = up.gadget(SafeDIMockScope_Gadget.Child_Scope.gadget_Values(id: id_Token))
			            return if let safeDIBuilder { safeDIBuilder(id_Token, gadget) } else { Child(id: id_Token, gadget: gadget) }
			        }
			        let first: Child = if let first { first } else { __safeDI_first(up: __safeDI_gadgetBuilder.first(SafeDIMockScope_Gadget.first_Values(id: id, session: session, api: api)), safeDIBuilder: safeDIOverrides.first) }
			        func __safeDI_nextBuilder(id: Int, up: SafeDIMockScope_Api.__safeDI_Builder<any Api>, __safeDI_entered: __safeDI_Entered<__safeDI_Feature_Detail_MockConfiguration>) -> Detail {
			            let api: any Api = up.api(SafeDIMockScope_Api.api_Values(id: id, session: session))
			            let up_nextBuilder = up.nextBuilder(SafeDIMockScope_Api.nextBuilder_Values(id: id, session: session, api: api, first: first))
			            let nextBuilder = Instantiator<Detail> {
			                __safeDI_nextBuilder(id: $0, up: up_nextBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_Feature_Detail_MockConfiguration()))
			            }
			            return Detail.__safeDI_init(id: id, session: session, first: first, api: api, nextBuilder: nextBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        let __safeDI_apiBuilder_nextBuilder = __safeDI_apiBuilder.nextBuilder(SafeDIMockScope_Api.nextBuilder_Values(id: id, session: session, api: api, first: first))
			        let nextBuilder = Instantiator<Detail> {
			            __safeDI_nextBuilder(id: $0, up: __safeDI_apiBuilder_nextBuilder, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.nextBuilder))
			        }
			        return Detail(id: id, session: session, first: first, api: api, nextBuilder: nextBuilder)
			    }
			}

			extension Detail {
			    public enum __safeDI_Detail_mock_8BABAB90A0CB10E8 {}
			}
			#endif

			#if DEBUG
			/// Configuration for how `Detail` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Detail_MockConfiguration {
			    public init(
			        _ safeDIBuilder: ((Int, Session, Child, any Api, Instantiator<Detail>) -> Detail)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// Overrides how `Detail` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Int, Session, Child, any Api, Instantiator<Detail>) -> Detail)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            safeDIBuilder: ((Int, Session, Child, any Api, Instantiator<Detail>) -> Detail)?
			        ) {
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let safeDIBuilder: ((Int, Session, Child, any Api, Instantiator<Detail>) -> Detail)?
			    }
			}

			extension Detail {
			    static func __safeDI_init(id: Int, session: Session, first: Child, api: any Api, nextBuilder: Instantiator<Detail>, safeDIBuilder: ((Int, Session, Child, any Api, Instantiator<Detail>) -> Detail)?) -> Detail {
			        if let safeDIBuilder { safeDIBuilder(id, session, first, api, nextBuilder) } else { Detail(id: id, session: session, first: first, api: api, nextBuilder: nextBuilder) }
			    }
			}

			nonisolated final class __safeDI_Made<Configuration> {
			    init(_ make: @escaping () -> Configuration) {
			        self.make = make
			    }
			    var configuration: Configuration {
			        if let kept { return kept }
			        let made = make()
			        kept = made
			        return made
			    }
			    private var kept: Configuration?
			    let make: () -> Configuration
			}
			nonisolated struct __safeDI_Configured<Configuration> {
			    let made: __safeDI_Made<Configuration>
			}
			nonisolated final class __safeDI_Place {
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
			nonisolated struct __safeDI_Entered<Configuration> {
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

			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            detailBuilder: Detail.SafeDIOverrides = .init(),
			            first: Child? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                detailBuilder: detailBuilder
			            )
			            self.first = first
			        }

			        var detailBuilder: Detail.SafeDIOverrides { __safeDI_storage.detailBuilder }
			        let first: Child?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                detailBuilder: Detail.SafeDIOverrides
			            ) {
			                self.detailBuilder = detailBuilder
			            }

			            let detailBuilder: Detail.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        gadgetBuilder: (() -> any Gadget)? = nil,
			        id_Token: Token,
			        session: Session,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let first: Child? = safeDIOverrides.first
			        func __safeDI_gadgetBuilder() -> Detail.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget> {
			            .init(first: { values in __safeDI_first() })
			        }
			        func __safeDI_first() -> Detail.SafeDIMockScope_Gadget.Child_Scope.__safeDI_Builder<any Gadget> {
			            .init(gadget: { values in LiveGadget(id: values.id) })
			        }
			        func __safeDI_apiBuilder() -> Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			            .init(api: { values in Live(id: values.id, session: values.session) }, nextBuilder: { values in __safeDI_apiBuilder() })
			        }
			        func __safeDI_detailBuilder(id: Int, safeDIOverrides: Detail.SafeDIOverrides) -> Detail {
			            _ = Detail.__safeDI_Detail_mock_8BABAB90A0CB10E8.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Detail.__safeDI_mock(id: id, id_Token: id_Token, session: session, apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), gadgetBuilder: gadgetBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_gadgetBuilder(), first: first, safeDIOverrides: safeDIOverrides)
			        }
			        let detailBuilder = Instantiator<Detail> {
			            __safeDI_detailBuilder(id: $0, safeDIOverrides: safeDIOverrides.detailBuilder)
			        }
			        return Root(session: session, detailBuilder: detailBuilder)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsEachBuildsWrapperInRootLevel_whenMockedTypeReceivingLazilyInstantiatedValueIsBuiltAgain() async throws {
		// `Detail` receives `session` lazily and builds itself again through `nextBuilder`: each build's root level holds the
		// wrapper that build is handed, which `mock()` binds apart from the instance it takes, and the `id` forwarded to it.
		try await expectPublicMock(
			feature: [
				Self.featureTypes,
				Self.publicMockType(named: "Detail", declarations: [
					"@Forwarded public let id: Int",
					"@Received public let session: LazilyInstantiated<Session>",
					"@Instantiated public let api: any Api",
					"@Instantiated public let nextBuilder: Instantiator<Detail>",
				]),
			],
			app: [
				Self.fulfillingType(named: "Live", declarations: ["@Received public let id: Int", "@Received public let session: LazilyInstantiated<Session>"]),
				Self.mockedRoot(declarations: ["@Received public let session: LazilyInstantiated<Session>", "@Instantiated public let detailBuilder: Instantiator<Detail>"]),
			],
			probes: [DifferentialValueProbe("Root.mock(session: Session()).detailBuilder.instantiate(1).nextBuilder.instantiate(2).nextBuilder.instantiate(3)")],
			expectedFeature: """
			#if DEBUG
			extension Detail {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct api_Values {
			            public let id: Int
			            public let session: LazilyInstantiated<Session>
			        }

			        nonisolated public struct nextBuilder_Values {
			            public let id: Int
			            public let session: LazilyInstantiated<Session>
			            public let api: any Api
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let api: (api_Values) -> __safeDI_Built
			            public let nextBuilder: (nextBuilder_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>

			            public init(api: @escaping (api_Values) -> __safeDI_Built, nextBuilder: @escaping (nextBuilder_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>) {
			                self.api = api
			                self.nextBuilder = nextBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(api: { _ in __safeDI_builder() }, nextBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            nextBuilder: __safeDI_Feature_Detail_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                nextBuilder: nextBuilder
			            )
			        }

			        public var nextBuilder: __safeDI_Feature_Detail_MockConfiguration { __safeDI_storage.nextBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                nextBuilder: __safeDI_Feature_Detail_MockConfiguration
			            ) {
			                self.nextBuilder = nextBuilder
			            }

			            let nextBuilder: __safeDI_Feature_Detail_MockConfiguration
			        }
			    }

			    public static func mock(
			        id: Int,
			        session: LazilyInstantiated<Session>,
			        apiBuilder: @escaping () -> any Api,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Detail {
			        Detail.__safeDI_mock(id: id, session: session, apiBuilder: .init(__safeDI_noScope: apiBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        id: Int,
			        session: LazilyInstantiated<Session>,
			        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Detail {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(id: id, session: session))
			        func __safeDI_nextBuilder(id: Int, up: SafeDIMockScope_Api.__safeDI_Builder<any Api>, __safeDI_entered: __safeDI_Entered<__safeDI_Feature_Detail_MockConfiguration>) -> Detail {
			            let api: any Api = up.api(SafeDIMockScope_Api.api_Values(id: id, session: session))
			            let up_nextBuilder = up.nextBuilder(SafeDIMockScope_Api.nextBuilder_Values(id: id, session: session, api: api))
			            let nextBuilder = Instantiator<Detail> {
			                __safeDI_nextBuilder(id: $0, up: up_nextBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_Feature_Detail_MockConfiguration()))
			            }
			            return Detail.__safeDI_init(id: id, session: session, api: api, nextBuilder: nextBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        let __safeDI_apiBuilder_nextBuilder = __safeDI_apiBuilder.nextBuilder(SafeDIMockScope_Api.nextBuilder_Values(id: id, session: session, api: api))
			        let nextBuilder = Instantiator<Detail> {
			            __safeDI_nextBuilder(id: $0, up: __safeDI_apiBuilder_nextBuilder, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.nextBuilder))
			        }
			        return Detail(id: id, session: session, api: api, nextBuilder: nextBuilder)
			    }
			}

			extension Detail {
			    public enum __safeDI_Detail_mock_608EC9119FFC19FB {}
			}
			#endif

			#if DEBUG
			/// Configuration for how `Detail` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Detail_MockConfiguration {
			    public init(
			        _ safeDIBuilder: ((Int, LazilyInstantiated<Session>, any Api, Instantiator<Detail>) -> Detail)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// Overrides how `Detail` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Int, LazilyInstantiated<Session>, any Api, Instantiator<Detail>) -> Detail)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            safeDIBuilder: ((Int, LazilyInstantiated<Session>, any Api, Instantiator<Detail>) -> Detail)?
			        ) {
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let safeDIBuilder: ((Int, LazilyInstantiated<Session>, any Api, Instantiator<Detail>) -> Detail)?
			    }
			}

			extension Detail {
			    static func __safeDI_init(id: Int, session: LazilyInstantiated<Session>, api: any Api, nextBuilder: Instantiator<Detail>, safeDIBuilder: ((Int, LazilyInstantiated<Session>, any Api, Instantiator<Detail>) -> Detail)?) -> Detail {
			        if let safeDIBuilder { safeDIBuilder(id, session, api, nextBuilder) } else { Detail(id: id, session: session, api: api, nextBuilder: nextBuilder) }
			    }
			}

			nonisolated final class __safeDI_Made<Configuration> {
			    init(_ make: @escaping () -> Configuration) {
			        self.make = make
			    }
			    var configuration: Configuration {
			        if let kept { return kept }
			        let made = make()
			        kept = made
			        return made
			    }
			    private var kept: Configuration?
			    let make: () -> Configuration
			}
			nonisolated struct __safeDI_Configured<Configuration> {
			    let made: __safeDI_Made<Configuration>
			}
			nonisolated final class __safeDI_Place {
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
			nonisolated struct __safeDI_Entered<Configuration> {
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

			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            detailBuilder: Detail.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                detailBuilder: detailBuilder
			            )
			        }

			        var detailBuilder: Detail.SafeDIOverrides { __safeDI_storage.detailBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                detailBuilder: Detail.SafeDIOverrides
			            ) {
			                self.detailBuilder = detailBuilder
			            }

			            let detailBuilder: Detail.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        session: Session,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let session_lazilyInstantiated = LazilyInstantiated<Session> { session }
			        func __safeDI_apiBuilder() -> Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			            .init(api: { values in Live(id: values.id, session: values.session) }, nextBuilder: { values in __safeDI_apiBuilder() })
			        }
			        func __safeDI_detailBuilder(id: Int, safeDIOverrides: Detail.SafeDIOverrides) -> Detail {
			            _ = Detail.__safeDI_Detail_mock_608EC9119FFC19FB.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Detail.__safeDI_mock(id: id, session: session_lazilyInstantiated, apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        let detailBuilder = Instantiator<Detail> {
			            __safeDI_detailBuilder(id: $0, safeDIOverrides: safeDIOverrides.detailBuilder)
			        }
			        return Root(session: session_lazilyInstantiated, detailBuilder: detailBuilder)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceWithClosureMockedTypeInstantiates_whenFulfillerReceivesIt() async throws {
		// Nothing can build `format`, a closure, which `mock()` takes as a parameter; `Live` receives it.
		try await expectPublicMock(
			feature: [
				"public protocol Api {}",
				Self.publicMockType(named: "Detail", declarations: ["@Instantiated public let format: (Int) -> String", "@Instantiated public let api: any Api"]),
			],
			app: [
				Self.fulfillingType(named: "Live", declarations: ["@Received public let format: (Int) -> String"]),
				Self.mockedRoot(declarations: ["@Instantiated public let detailBuilder: Instantiator<Detail>"]),
			],
			probes: [DifferentialValueProbe("Root.mock(format: { String($0) }).detailBuilder.instantiate()")],
			expectedFeature: """
			#if DEBUG
			extension Detail {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct api_Values {
			            public let format: (Int) -> String
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let api: (api_Values) -> __safeDI_Built

			            public init(api: @escaping (api_Values) -> __safeDI_Built) {
			                self.api = api
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(api: { _ in __safeDI_builder() })
			            }
			        }
			    }

			    public static func mock(
			        format: @escaping (Int) -> String,
			        apiBuilder: @escaping () -> any Api
			    ) -> Detail {
			        Detail.__safeDI_mock(format: format, apiBuilder: .init(__safeDI_noScope: apiBuilder))
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        format: @escaping (Int) -> String,
			        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>
			    ) -> Detail {
			        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(format: format))
			        return Detail(format: format, api: api)
			    }
			}

			extension Detail {
			    public enum __safeDI_Detail_mock_553EA9E5DDE49BAB {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            detailBuilder: ((@escaping (Int) -> String, @escaping () -> any Api) -> Detail)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                detailBuilder: detailBuilder
			            )
			        }

			        var detailBuilder: ((@escaping (Int) -> String, @escaping () -> any Api) -> Detail)? { __safeDI_storage.detailBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                detailBuilder: ((@escaping (Int) -> String, @escaping () -> any Api) -> Detail)?
			            ) {
			                self.detailBuilder = detailBuilder
			            }

			            let detailBuilder: ((@escaping (Int) -> String, @escaping () -> any Api) -> Detail)?
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        format: @escaping (Int) -> String,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_apiBuilder() -> Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			            .init(api: { values in Live(format: values.format) })
			        }
			        func __safeDI_detailBuilder(safeDIBuilder: ((@escaping (Int) -> String, @escaping () -> any Api) -> Detail)?) -> Detail {
			            _ = Detail.__safeDI_Detail_mock_553EA9E5DDE49BAB.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return if let safeDIBuilder { safeDIBuilder(format, { if let apiBuilder { apiBuilder() } else { Live(format: format) } }) } else { Detail.__safeDI_mock(format: format, apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder()) }
			        }
			        let detailBuilder = Instantiator<Detail> {
			            __safeDI_detailBuilder(safeDIBuilder: safeDIOverrides.detailBuilder)
			        }
			        return Root(detailBuilder: detailBuilder)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesNoBuilder_whenPublicCallingMocksFulfillerReadsValueOfRootLevel() async throws {
		// `Root`'s public mock fills `Detail`'s place itself, so it passes no builder up.
		try await expectPublicMock(
			feature: [
				"public protocol Api {}",
				Self.publicMockType(named: "Detail", declarations: ["@Forwarded public let id: Int", "@Instantiated public let api: any Api"]),
			],
			app: [
				Self.fulfillingType(named: "Live", declarations: ["@Received public let id: Int"]),
				seamFixtureType(named: "Root", isFinalClass: true, declarations: ["@Instantiated public let detailBuilder: Instantiator<Detail>"])
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n"),
			],
			probes: [DifferentialValueProbe("Root.mock().detailBuilder.instantiate(7)")],
			expectedFeature: """
			#if DEBUG
			extension Detail {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct api_Values {
			            public let id: Int
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let api: (api_Values) -> __safeDI_Built

			            public init(api: @escaping (api_Values) -> __safeDI_Built) {
			                self.api = api
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(api: { _ in __safeDI_builder() })
			            }
			        }
			    }

			    public static func mock(
			        id: Int,
			        apiBuilder: @escaping () -> any Api
			    ) -> Detail {
			        Detail.__safeDI_mock(id: id, apiBuilder: .init(__safeDI_noScope: apiBuilder))
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        id: Int,
			        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>
			    ) -> Detail {
			        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(id: id))
			        return Detail(id: id, api: api)
			    }
			}

			extension Detail {
			    public enum __safeDI_Detail_mock_DD9B82BEF924BE71 {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            detailBuilder: ((Int, @escaping () -> any Api) -> Detail)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                detailBuilder: detailBuilder
			            )
			        }

			        public var detailBuilder: ((Int, @escaping () -> any Api) -> Detail)? { __safeDI_storage.detailBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                detailBuilder: ((Int, @escaping () -> any Api) -> Detail)?
			            ) {
			                self.detailBuilder = detailBuilder
			            }

			            let detailBuilder: ((Int, @escaping () -> any Api) -> Detail)?
			        }
			    }

			    public static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        Root.__safeDI_mock(apiBuilder: apiBuilder, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        apiBuilder __safeDI_apiBuilder: (() -> any Api)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_apiBuilder_() -> Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			            .init(api: { values in Live(id: values.id) })
			        }
			        func __safeDI_detailBuilder(id: Int, safeDIBuilder: ((Int, @escaping () -> any Api) -> Detail)?) -> Detail {
			            _ = Detail.__safeDI_Detail_mock_DD9B82BEF924BE71.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return if let safeDIBuilder { safeDIBuilder(id, { if let __safeDI_apiBuilder { __safeDI_apiBuilder() } else { Live(id: id) } }) } else { Detail.__safeDI_mock(id: id, apiBuilder: __safeDI_apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_()) }
			        }
			        let detailBuilder = Instantiator<Detail> {
			            __safeDI_detailBuilder(id: $0, safeDIBuilder: safeDIOverrides.detailBuilder)
			        }
			        return Root(detailBuilder: detailBuilder)
			    }
			}

			extension Root {
			    public enum __safeDI_Root_mock_BEDDA3C65C73F485 {}
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceWithCallersValue_whenPlaceIsBuiltInsideSendableFunction() async throws {
		// `api` is built inside `panelBuilder`'s `@Sendable` function, whose case carries no value of the root level: `Root`
		// fills the place with the `id` it forwards to `Detail`, which its `@Sendable` builder function captures, as inline
		// does.
		try await expectPublicMock(
			feature: [
				"public protocol Api: Sendable {}",
				seamFixtureType(named: "Panel", isFinalClass: true, declarations: ["@Instantiated public let api: any Api"], conformances: ", Sendable"),
				Self.publicMockType(named: "Detail", declarations: ["@Forwarded public let id: Int", "@Instantiated public let panelBuilder: SendableInstantiator<Panel>"]),
			],
			app: [
				Self.fulfillingType(named: "Live", declarations: ["@Received public let id: Int"]),
				Self.mockedRoot(declarations: ["@Instantiated public let detailBuilder: Instantiator<Detail>"]),
			],
			probes: [DifferentialValueProbe(name: "panel", expression: "Root.mock().detailBuilder.instantiate(7).panelBuilder.instantiate()")],
			expectedFeature: """
			#if DEBUG
			extension Detail {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public enum Panel_Scope {
			            nonisolated public struct api_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let api: (api_Values) -> __safeDI_Built

			                public init(api: @escaping (api_Values) -> __safeDI_Built) {
			                    self.api = api
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(api: { _ in __safeDI_builder() })
			                }
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableMockScope_Api {
			        nonisolated public struct panelBuilder_Values: Sendable {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let panelBuilder: @Sendable (panelBuilder_Values) -> SafeDIMockScope_Api.Panel_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(panelBuilder: @escaping @Sendable (panelBuilder_Values) -> SafeDIMockScope_Api.Panel_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.panelBuilder = panelBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
			                self.init(panelBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            panelBuilder: (@Sendable (any Api) -> Panel)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                panelBuilder: panelBuilder
			            )
			        }

			        public var panelBuilder: (@Sendable (any Api) -> Panel)? { __safeDI_storage.panelBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                panelBuilder: (@Sendable (any Api) -> Panel)?
			            ) {
			                self.panelBuilder = panelBuilder
			            }

			            let panelBuilder: (@Sendable (any Api) -> Panel)?
			        }
			    }

			    public static func mock(
			        id: Int,
			        apiSendableBuilder: @escaping @Sendable () -> any Api,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Detail {
			        Detail.__safeDI_mock(id: id, apiSendableBuilder: .init(__safeDI_noScope: apiSendableBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        id: Int,
			        apiSendableBuilder __safeDI_apiSendableBuilder: Detail.SafeDISendableMockScope_Api.__safeDI_Builder<any Api>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Detail {
			        @Sendable nonisolated func __safeDI_panelBuilder(up: SafeDIMockScope_Api.Panel_Scope.__safeDI_Builder<any Api>, safeDIBuilder: ((any Api) -> Panel)?) -> Panel {
			            let api: any Api = up.api(SafeDIMockScope_Api.Panel_Scope.api_Values())
			            return if let safeDIBuilder { safeDIBuilder(api) } else { Panel(api: api) }
			        }
			        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
			        let panelBuilder = SendableInstantiator<Panel> {
			            __safeDI_panelBuilder(up: __safeDI_apiSendableBuilder.panelBuilder(SafeDISendableMockScope_Api.panelBuilder_Values()), safeDIBuilder: __safeDI_panelBuilder__overrides)
			        }
			        return Detail(id: id, panelBuilder: panelBuilder)
			    }
			}

			extension Detail {
			    public enum __safeDI_Detail_mock_77306242221AEE42 {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            detailBuilder: Detail.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                detailBuilder: detailBuilder
			            )
			        }

			        var detailBuilder: Detail.SafeDIOverrides { __safeDI_storage.detailBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                detailBuilder: Detail.SafeDIOverrides
			            ) {
			                self.detailBuilder = detailBuilder
			            }

			            let detailBuilder: Detail.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiSendableBuilder: (@Sendable () -> any Api)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        @Sendable nonisolated func __safeDI_apiSendableBuilder(id: Int) -> Detail.SafeDISendableMockScope_Api.__safeDI_Builder<any Api> {
			            .init(panelBuilder: { _ in __safeDI_panelBuilder(id: id) })
			        }
			        @Sendable nonisolated func __safeDI_panelBuilder(id: Int) -> Detail.SafeDIMockScope_Api.Panel_Scope.__safeDI_Builder<any Api> {
			            .init(api: { _ in Live(id: id) })
			        }
			        func __safeDI_detailBuilder(id: Int, safeDIOverrides: Detail.SafeDIOverrides) -> Detail {
			            _ = Detail.__safeDI_Detail_mock_77306242221AEE42.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Detail.__safeDI_mock(id: id, apiSendableBuilder: apiSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiSendableBuilder(id: id), safeDIOverrides: safeDIOverrides)
			        }
			        let detailBuilder = Instantiator<Detail> {
			            __safeDI_detailBuilder(id: $0, safeDIOverrides: safeDIOverrides.detailBuilder)
			        }
			        return Root(detailBuilder: detailBuilder)
			    }
			}
			#endif
			""",
		)
	}

	@Test(arguments: LabelInTwoFormsShape.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesRootLevelOneShape_whenTypeAndFileNamesArePermuted(shape: LabelInTwoFormsShape) async throws {
		// Which form of `id` keeps the root level's field, and which levels bind a form again, follows `mock()`'s naming rule,
		// whatever the types and the files that declare them are named: each fixture file is named after its type, so the
		// names also order the files. The shape is `Feature`'s enums and its lines that bind a form of `id` again, never
		// `mock()`'s parameter list, which orders the two named-apart forms by `Property.precedesInMockOrder` (label, kind, then
		// type), so their order moves with the names by design.
		let canonicalShape = try await rootLevelShape(of: shape, names: .canonical)
		let names = ["Alpha", "Bravo", "Charlie", "Delta", "Echo"]
		// Every fifth of the 120 orders, so each name takes each role.
		for (index, permutation) in Self.permutations(of: names).enumerated() where index.isMultiple(of: 5) {
			let permutedNames = LabelInTwoFormsNames(mocked: permutation[0], first: permutation[1], second: permutation[2], firstValue: permutation[3], secondValue: permutation[4])
			let permutedShape = try await rootLevelShape(of: shape, names: permutedNames)
			#expect(permutedShape == canonicalShape, "\(permutation)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceBeneathChild_whenFulfillerBeneathReadsWrapperRootLevelHolds() async throws {
		// The root level holds the wrapper `mock()` binds as `session_lazilyInstantiated` around the instance it takes, which it
		// hands `Panel` by that name, never binding it again under the label: `Live`, beneath `Panel`, reads the wrapper from the
		// root level, so `Root` fills the place, as inline.
		try await expectPublicMock(
			feature: [
				Self.featureTypes,
				seamFixtureType(named: "Panel", isFinalClass: true, declarations: ["@Received public let session: LazilyInstantiated<Session>", "@Instantiated public let api: any Api"]),
				Self.publicMockType(named: "Detail", declarations: ["@Received public let session: LazilyInstantiated<Session>", "@Instantiated public let panel: Panel"]),
			],
			app: [
				Self.fulfillingType(named: "Live", declarations: ["@Received public let session: LazilyInstantiated<Session>"]),
				Self.mockedRoot(declarations: ["@Received public let session: LazilyInstantiated<Session>", "@Instantiated public let detailBuilder: Instantiator<Detail>"]),
			],
			probes: [DifferentialValueProbe("Root.mock(session: Session()).detailBuilder.instantiate()")],
			expectedFeature: """
			#if DEBUG
			extension Detail {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct panel_Values {
			            public let session: LazilyInstantiated<Session>
			        }

			        nonisolated public enum Panel_Scope {
			            nonisolated public struct api_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let api: (api_Values) -> __safeDI_Built

			                public init(api: @escaping (api_Values) -> __safeDI_Built) {
			                    self.api = api
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(api: { _ in __safeDI_builder() })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let panel: (panel_Values) -> SafeDIMockScope_Api.Panel_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(panel: @escaping (panel_Values) -> SafeDIMockScope_Api.Panel_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.panel = panel
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(panel: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            panel: ((LazilyInstantiated<Session>, any Api) -> Panel)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                panel: panel
			            )
			        }

			        public var panel: ((LazilyInstantiated<Session>, any Api) -> Panel)? { __safeDI_storage.panel }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                panel: ((LazilyInstantiated<Session>, any Api) -> Panel)?
			            ) {
			                self.panel = panel
			            }

			            let panel: ((LazilyInstantiated<Session>, any Api) -> Panel)?
			        }
			    }

			    public static func mock(
			        session: LazilyInstantiated<Session>,
			        apiBuilder: @escaping () -> any Api,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Detail {
			        Detail.__safeDI_mock(session: session, apiBuilder: .init(__safeDI_noScope: apiBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        session: LazilyInstantiated<Session>,
			        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Detail {
			        func __safeDI_panel(up: SafeDIMockScope_Api.Panel_Scope.__safeDI_Builder<any Api>, safeDIBuilder: ((LazilyInstantiated<Session>, any Api) -> Panel)?) -> Panel {
			            let api: any Api = up.api(SafeDIMockScope_Api.Panel_Scope.api_Values())
			            return if let safeDIBuilder { safeDIBuilder(session, api) } else { Panel(session: session, api: api) }
			        }
			        let panel: Panel = __safeDI_panel(up: __safeDI_apiBuilder.panel(SafeDIMockScope_Api.panel_Values(session: session)), safeDIBuilder: safeDIOverrides.panel)
			        return Detail(session: session, panel: panel)
			    }
			}

			extension Detail {
			    public enum __safeDI_Detail_mock_3EFA137283847F39 {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            detailBuilder: Detail.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                detailBuilder: detailBuilder
			            )
			        }

			        var detailBuilder: Detail.SafeDIOverrides { __safeDI_storage.detailBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                detailBuilder: Detail.SafeDIOverrides
			            ) {
			                self.detailBuilder = detailBuilder
			            }

			            let detailBuilder: Detail.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        session: Session,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let session_lazilyInstantiated = LazilyInstantiated<Session> { session }
			        func __safeDI_apiBuilder() -> Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			            .init(panel: { values in __safeDI_panel(session: values.session) })
			        }
			        func __safeDI_panel(session: LazilyInstantiated<Session>) -> Detail.SafeDIMockScope_Api.Panel_Scope.__safeDI_Builder<any Api> {
			            .init(api: { _ in Live(session: session) })
			        }
			        func __safeDI_detailBuilder(safeDIOverrides: Detail.SafeDIOverrides) -> Detail {
			            _ = Detail.__safeDI_Detail_mock_3EFA137283847F39.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Detail.__safeDI_mock(session: session_lazilyInstantiated, apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        let detailBuilder = Instantiator<Detail> {
			            __safeDI_detailBuilder(safeDIOverrides: safeDIOverrides.detailBuilder)
			        }
			        return Root(session: session_lazilyInstantiated, detailBuilder: detailBuilder)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsFulfillingPropertyInRootLevel_whenMockedTypeReceivesValueUnderAlias() async throws {
		// `Detail` receives `session` as `renamed`: `mock()` takes `session`, which the root level holds, and binds `renamed`
		// from it, as a child of the root.
		try await expectPublicMock(
			feature: [
				Self.featureTypes,
				Self.publicMockType(named: "Detail", declarations: [#"@Received(fulfilledByDependencyNamed: "session", ofType: Session.self) public let renamed: Session"#, "@Instantiated public let api: any Api"]),
			],
			app: [
				Self.fulfillingType(named: "Live", declarations: ["@Received public let session: Session", "@Received public let renamed: Session"]),
				Self.mockedRoot(declarations: ["@Received public let session: Session", "@Instantiated public let detailBuilder: Instantiator<Detail>"]),
			],
			probes: [DifferentialValueProbe("Root.mock(session: Session()).detailBuilder.instantiate()")],
			expectedFeature: """
			#if DEBUG
			extension Detail {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct api_Values {
			            public let session: Session
			            public let renamed: Session
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let api: (api_Values) -> __safeDI_Built

			            public init(api: @escaping (api_Values) -> __safeDI_Built) {
			                self.api = api
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(api: { _ in __safeDI_builder() })
			            }
			        }
			    }

			    public static func mock(
			        session: Session,
			        apiBuilder: @escaping () -> any Api
			    ) -> Detail {
			        Detail.__safeDI_mock(session: session, apiBuilder: .init(__safeDI_noScope: apiBuilder))
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        session: Session,
			        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>
			    ) -> Detail {
			        let renamed: Session = session // Declared as Detail.renamed
			        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(session: session, renamed: renamed))
			        return Detail(renamed: renamed, api: api)
			    }
			}

			extension Detail {
			    public enum __safeDI_Detail_mock_4E6EBE8BE0A10D68 {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init() {}
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        session: Session,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_apiBuilder() -> Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			            .init(api: { values in Live(session: values.session, renamed: values.renamed) })
			        }
			        func __safeDI_detailBuilder() -> Detail {
			            _ = Detail.__safeDI_Detail_mock_4E6EBE8BE0A10D68.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Detail.__safeDI_mock(session: session, apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder())
			        }
			        let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
			        return Root(session: session, detailBuilder: detailBuilder)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_appendsUnderscoreToHoleBuildersLabel_whenDefaultValuedParameterOfMockOutsideRootLevelTakesIt() async throws {
		// `Detail`'s initializer takes `apiBuilder: Int = 0`, which is not a dependency: `mock()` takes it as a flat parameter
		// that the root level does not hold, so the label of the builder of `api`'s place takes `_` and its enum keeps its name.
		try await expectPublicMock(
			feature: [
				"public protocol Api {}",
				"""
				@Instantiable(generateMock: .public)
				public final class Detail: Instantiable {
				    init(api: any Api, apiBuilder: Int = 0) {
				        self.api = api
				        self.apiBuilder = apiBuilder
				    }

				    @Instantiated public let api: any Api
				    public let apiBuilder: Int
				}
				""",
			],
			app: [
				Self.fulfillingType(named: "Live", declarations: []),
				Self.mockedRoot(declarations: ["@Instantiated public let detail: Detail"]),
			],
			probes: [DifferentialValueProbe("Root.mock().detail.apiBuilder")],
			expectedFeature: """
			#if DEBUG
			extension Detail {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct api_Values {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let api: (api_Values) -> __safeDI_Built

			            public init(api: @escaping (api_Values) -> __safeDI_Built) {
			                self.api = api
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(api: { _ in __safeDI_builder() })
			            }
			        }
			    }

			    public static func mock(
			        apiBuilder: Int? = nil,
			        apiBuilder_: @escaping () -> any Api
			    ) -> Detail {
			        Detail.__safeDI_mock(apiBuilder: apiBuilder, apiBuilder_: .init(__safeDI_noScope: apiBuilder_))
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        apiBuilder: Int? = nil,
			        apiBuilder_ __safeDI_apiBuilder_: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>
			    ) -> Detail {
			        let apiBuilder = apiBuilder ?? (0)
			        let api: any Api = __safeDI_apiBuilder_.api(SafeDIMockScope_Api.api_Values())
			        return Detail(api: api, apiBuilder: apiBuilder)
			    }
			}

			extension Detail {
			    public enum __safeDI_Detail_mock_606B5BFE7EDD787F {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            detail: ((@escaping () -> any Api) -> Detail)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                detail: detail
			            )
			        }

			        var detail: ((@escaping () -> any Api) -> Detail)? { __safeDI_storage.detail }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                detail: ((@escaping () -> any Api) -> Detail)?
			            ) {
			                self.detail = detail
			            }

			            let detail: ((@escaping () -> any Api) -> Detail)?
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_apiBuilder_() -> Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			            .init(api: { _ in Live() })
			        }
			        func __safeDI_detail(safeDIBuilder: ((@escaping () -> any Api) -> Detail)?) -> Detail {
			            _ = Detail.__safeDI_Detail_mock_606B5BFE7EDD787F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return if let safeDIBuilder { safeDIBuilder({ if let apiBuilder { apiBuilder() } else { Live() } }) } else { Detail.__safeDI_mock(apiBuilder_: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_()) }
			        }
			        let detail: Detail = __safeDI_detail(safeDIBuilder: safeDIOverrides.detail)
			        return Root(detail: detail)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillReadsCallersValueOfLabel_whenMockNamesApartInstantiatedClosureOfLabelThatFulfillerReceives() async throws {
		// `Detail` instantiates `handler: () -> Void` and `Panel`, in its tree, `handler: () -> Int`, which nothing builds:
		// `mock()` takes both, named apart, so the root level holds no field of `handler`, and the fill of `api`'s place,
		// whose fulfiller `Live` receives `handler`, reads the caller's: `Root.mock()` takes it.
		try await expectPublicMock(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Panel", isFinalClass: true, declarations: ["@Instantiated public let handler: () -> Int"]),
				Self.publicMockType(named: "Detail", declarations: ["@Instantiated public let handler: () -> Void", "@Instantiated public let panel: Panel", "@Instantiated public let api: any Api"]),
			],
			app: [
				Self.fulfillingType(named: "Live", declarations: ["@Received public let handler: () -> Void"]),
				Self.mockedRoot(declarations: ["@Instantiated public let detail: Detail"]),
			],
			probes: [],
			expectedFeature: """
			#if DEBUG
			extension Detail {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct api_Values {
			            public let panel: Panel
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let api: (api_Values) -> __safeDI_Built

			            public init(api: @escaping (api_Values) -> __safeDI_Built) {
			                self.api = api
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(api: { _ in __safeDI_builder() })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            panel: ((@escaping () -> Int) -> Panel)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                panel: panel
			            )
			        }

			        public var panel: ((@escaping () -> Int) -> Panel)? { __safeDI_storage.panel }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                panel: ((@escaping () -> Int) -> Panel)?
			            ) {
			                self.panel = panel
			            }

			            let panel: ((@escaping () -> Int) -> Panel)?
			        }
			    }

			    public static func mock(
			        handler_Void_to_Void: @escaping () -> Void,
			        handler_Void_to_Int: @escaping () -> Int,
			        apiBuilder: @escaping () -> any Api,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Detail {
			        Detail.__safeDI_mock(handler_Void_to_Void: handler_Void_to_Void, handler_Void_to_Int: handler_Void_to_Int, apiBuilder: .init(__safeDI_noScope: apiBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        handler_Void_to_Void: @escaping () -> Void,
			        handler_Void_to_Int: @escaping () -> Int,
			        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Detail {
			        let panel = if let safeDIBuilder = safeDIOverrides.panel { safeDIBuilder(handler_Void_to_Int) } else { Panel(handler: handler_Void_to_Int) }
			        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(panel: panel))
			        return Detail(handler: handler_Void_to_Void, panel: panel, api: api)
			    }
			}

			extension Detail {
			    public enum __safeDI_Detail_mock_6306552ABAD2ADAB {}
			}
			#endif
			""",
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            detail: Detail.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                detail: detail
			            )
			        }

			        var detail: Detail.SafeDIOverrides { __safeDI_storage.detail }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                detail: Detail.SafeDIOverrides
			            ) {
			                self.detail = detail
			            }

			            let detail: Detail.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        handler: @escaping () -> Void,
			        handler_Void_to_Int: @escaping () -> Int,
			        handler_Void_to_Void: @escaping () -> Void,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_apiBuilder() -> Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			            .init(api: { values in Live(handler: handler) })
			        }
			        func __safeDI_detail(safeDIOverrides: Detail.SafeDIOverrides) -> Detail {
			            _ = Detail.__safeDI_Detail_mock_6306552ABAD2ADAB.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Detail.__safeDI_mock(handler_Void_to_Void: handler_Void_to_Void, handler_Void_to_Int: handler_Void_to_Int, apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), safeDIOverrides: safeDIOverrides)
			        }
			        let detail: Detail = __safeDI_detail(safeDIOverrides: safeDIOverrides.detail)
			        return Root(detail: detail)
			    }
			}
			#endif
			""",
		)
	}

	// MARK: RootValue

	/// The two graphs whose root binds `id` in two forms.
	enum LabelInTwoFormsShape: CaseIterable, CustomTestStringConvertible {
		/// The mocked type forwards `id: Int`, and a type the mock promotes receives `id: <firstValue>`.
		case forwardedBesidePromotedReceive
		/// Two types of the mocked type's tree receive `id` in two forms, both of which `mock()` names apart.
		case twoFormsNamedApart

		var testDescription: String {
			switch self {
			case .forwardedBesidePromotedReceive:
				"forwarded beside a promoted type's receive"
			case .twoFormsNamedApart:
				"two forms named apart"
			}
		}
	}

	/// A value `Detail.mock()` binds before it builds its tree, which `Live` receives.
	enum RootValue: CaseIterable, CustomTestStringConvertible {
		/// `@Forwarded public let id: Int`, a parameter of `mock()` and of the instantiator that builds `Detail`.
		case forwarded
		/// `@Received public let session: Session`, of a type no `@Instantiable` declaration fulfills: a required
		/// parameter of `mock()`.
		case receivedThatMockCannotBuild
		/// `@Received(onlyIfAvailable: true) public let token: Token?`: an optional parameter of `mock()`.
		case receivedOnlyIfAvailable
		/// `@Received public let session: LazilyInstantiated<Session>`, of a type no `@Instantiable` declaration fulfills:
		/// `mock()` takes the instance and binds the wrapper under a name apart, and the root level holds the wrapper, as the
		/// seam's does.
		case receivedLazilyInstantiated
		/// `@Received(onlyIfAvailable: true) public let session: LazilyInstantiated<Session>?`: `mock()` takes an optional
		/// instance and binds the optional wrapper around it under a name apart, which the root level holds.
		case receivedLazilyInstantiatedOnlyIfAvailable

		var testDescription: String {
			switch self {
			case .forwarded:
				"forwarded"
			case .receivedThatMockCannotBuild:
				"received that the mock cannot build"
			case .receivedOnlyIfAvailable:
				"received only if available"
			case .receivedLazilyInstantiated:
				"received lazily instantiated"
			case .receivedLazilyInstantiatedOnlyIfAvailable:
				"received lazily instantiated only if available"
			}
		}

		/// `Detail`'s declaration of the value.
		var detailDeclaration: String {
			switch self {
			case .forwarded:
				"@Forwarded public let id: Int"
			case .receivedThatMockCannotBuild:
				"@Received public let session: Session"
			case .receivedOnlyIfAvailable:
				"@Received(onlyIfAvailable: true) public let token: Token?"
			case .receivedLazilyInstantiated:
				"@Received public let session: LazilyInstantiated<Session>"
			case .receivedLazilyInstantiatedOnlyIfAvailable:
				"@Received(onlyIfAvailable: true) public let session: LazilyInstantiated<Session>?"
			}
		}

		/// `Live`'s receive of the value.
		var liveDeclaration: String {
			switch self {
			case .forwarded:
				"@Received public let id: Int"
			case .receivedThatMockCannotBuild:
				"@Received public let session: Session"
			case .receivedOnlyIfAvailable:
				"@Received(onlyIfAvailable: true) public let token: Token?"
			case .receivedLazilyInstantiated:
				"@Received public let session: LazilyInstantiated<Session>"
			case .receivedLazilyInstantiatedOnlyIfAvailable:
				"@Received(onlyIfAvailable: true) public let session: LazilyInstantiated<Session>?"
			}
		}

		/// What `Root` declares beside `detailBuilder`: the value `Root.mock()` passes `Detail.mock()`.
		var rootDeclarations: [String] {
			switch self {
			case .forwarded:
				[]
			case .receivedThatMockCannotBuild:
				["@Received public let session: Session"]
			case .receivedOnlyIfAvailable:
				["@Received public let token: Token"]
			case .receivedLazilyInstantiated, .receivedLazilyInstantiatedOnlyIfAvailable:
				["@Received public let session: LazilyInstantiated<Session>"]
			}
		}

		/// What the test builds through `Root.mock()`: a `Detail`, whose `api` is a `Live`.
		var probe: String {
			switch self {
			case .forwarded:
				"Root.mock().detailBuilder.instantiate(7)"
			case .receivedThatMockCannotBuild:
				"Root.mock(session: Session()).detailBuilder.instantiate()"
			case .receivedOnlyIfAvailable:
				"Root.mock(token: Token()).detailBuilder.instantiate()"
			case .receivedLazilyInstantiated, .receivedLazilyInstantiatedOnlyIfAvailable:
				"Root.mock(session: Session()).detailBuilder.instantiate()"
			}
		}

		/// `Feature`'s generated file after its header. The public mock's `api_Values` holds what the seam's does, and the
		/// mock's guard hashes it.
		var expectedFeature: String {
			switch self {
			case .forwarded:
				"""
				extension Detail {
				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let api: (Int) -> __safeDI_Built

				        public init(api: @escaping (Int) -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_id id: Int, __safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
				        let api: any Api = __safeDI_apiBuilder.api(id)
				        self.init(id: id, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_5BF800DF64AF87BC {}
				}

				#if DEBUG
				extension Detail {
				    nonisolated public enum SafeDIMockScope_Api {
				        nonisolated public struct api_Values {
				            public let id: Int
				        }

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let api: (api_Values) -> __safeDI_Built

				            public init(api: @escaping (api_Values) -> __safeDI_Built) {
				                self.api = api
				            }

				            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
				                self.init(api: { _ in __safeDI_builder() })
				            }
				        }
				    }

				    public static func mock(
				        id: Int,
				        apiBuilder: @escaping () -> any Api
				    ) -> Detail {
				        Detail.__safeDI_mock(id: id, apiBuilder: .init(__safeDI_noScope: apiBuilder))
				    }

				    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
				    public static func __safeDI_mock(
				        id: Int,
				        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>
				    ) -> Detail {
				        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(id: id))
				        return Detail(id: id, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_mock_DD9B82BEF924BE71 {}
				}
				#endif
				"""
			case .receivedThatMockCannotBuild:
				"""
				extension Detail {
				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let api: (Session) -> __safeDI_Built

				        public init(api: @escaping (Session) -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_session session: Session, __safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
				        let api: any Api = __safeDI_apiBuilder.api(session)
				        self.init(session: session, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_4B1BB82FBB5FCB74 {}
				}

				#if DEBUG
				extension Detail {
				    nonisolated public enum SafeDIMockScope_Api {
				        nonisolated public struct api_Values {
				            public let session: Session
				        }

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let api: (api_Values) -> __safeDI_Built

				            public init(api: @escaping (api_Values) -> __safeDI_Built) {
				                self.api = api
				            }

				            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
				                self.init(api: { _ in __safeDI_builder() })
				            }
				        }
				    }

				    public static func mock(
				        session: Session,
				        apiBuilder: @escaping () -> any Api
				    ) -> Detail {
				        Detail.__safeDI_mock(session: session, apiBuilder: .init(__safeDI_noScope: apiBuilder))
				    }

				    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
				    public static func __safeDI_mock(
				        session: Session,
				        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>
				    ) -> Detail {
				        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(session: session))
				        return Detail(session: session, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_mock_761E40A8BF1136DD {}
				}
				#endif
				"""
			case .receivedOnlyIfAvailable:
				"""
				extension Detail {
				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let api: (Token?) -> __safeDI_Built

				        public init(api: @escaping (Token?) -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_token token: Token?, __safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
				        let api: any Api = __safeDI_apiBuilder.api(token)
				        self.init(token: token, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_1E431DCF4CE7D9F8 {}
				}

				#if DEBUG
				extension Detail {
				    nonisolated public enum SafeDIMockScope_Api {
				        nonisolated public struct api_Values {
				            public let token: Token?
				        }

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let api: (api_Values) -> __safeDI_Built

				            public init(api: @escaping (api_Values) -> __safeDI_Built) {
				                self.api = api
				            }

				            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
				                self.init(api: { _ in __safeDI_builder() })
				            }
				        }
				    }

				    public static func mock(
				        apiBuilder: @escaping () -> any Api,
				        token: Token? = nil
				    ) -> Detail {
				        Detail.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), token: token)
				    }

				    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
				    public static func __safeDI_mock(
				        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
				        token: Token? = nil
				    ) -> Detail {
				        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(token: token))
				        return Detail(token: token, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_mock_7C2A6CBE62BC0F52 {}
				}
				#endif
				"""
			case .receivedLazilyInstantiated:
				"""
				extension Detail {
				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let api: (LazilyInstantiated<Session>) -> __safeDI_Built

				        public init(api: @escaping (LazilyInstantiated<Session>) -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_session session: LazilyInstantiated<Session>, __safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
				        let api: any Api = __safeDI_apiBuilder.api(session)
				        self.init(session: session, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_DCB57C82D400ADD0 {}
				}

				#if DEBUG
				extension Detail {
				    nonisolated public enum SafeDIMockScope_Api {
				        nonisolated public struct api_Values {
				            public let session: LazilyInstantiated<Session>
				        }

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let api: (api_Values) -> __safeDI_Built

				            public init(api: @escaping (api_Values) -> __safeDI_Built) {
				                self.api = api
				            }

				            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
				                self.init(api: { _ in __safeDI_builder() })
				            }
				        }
				    }

				    public static func mock(
				        session: LazilyInstantiated<Session>,
				        apiBuilder: @escaping () -> any Api
				    ) -> Detail {
				        Detail.__safeDI_mock(session: session, apiBuilder: .init(__safeDI_noScope: apiBuilder))
				    }

				    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
				    public static func __safeDI_mock(
				        session: LazilyInstantiated<Session>,
				        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>
				    ) -> Detail {
				        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(session: session))
				        return Detail(session: session, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_mock_D3743CC83456BC05 {}
				}
				#endif
				"""
			case .receivedLazilyInstantiatedOnlyIfAvailable:
				"""
				extension Detail {
				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let api: (LazilyInstantiated<Session>?) -> __safeDI_Built

				        public init(api: @escaping (LazilyInstantiated<Session>?) -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_session session: LazilyInstantiated<Session>?, __safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
				        let api: any Api = __safeDI_apiBuilder.api(session)
				        self.init(session: session, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_6DF06B279E8F6E82 {}
				}

				#if DEBUG
				extension Detail {
				    nonisolated public enum SafeDIMockScope_Api {
				        nonisolated public struct api_Values {
				            public let session: LazilyInstantiated<Session>?
				        }

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let api: (api_Values) -> __safeDI_Built

				            public init(api: @escaping (api_Values) -> __safeDI_Built) {
				                self.api = api
				            }

				            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
				                self.init(api: { _ in __safeDI_builder() })
				            }
				        }
				    }

				    public static func mock(
				        apiBuilder: @escaping () -> any Api,
				        session: LazilyInstantiated<Session>? = nil
				    ) -> Detail {
				        Detail.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), session: session)
				    }

				    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
				    public static func __safeDI_mock(
				        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
				        session: LazilyInstantiated<Session>? = nil
				    ) -> Detail {
				        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(session: session))
				        return Detail(session: session, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_mock_770E6EEE74775C78 {}
				}
				#endif
				"""
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutFilledCallFromNodeRecords_whenFulfillerReceivesInstanceOfLazilyInstantiatedValueMockCannotBuild() async throws {
		// `Root`’s mock binds the wrapper it hands `Detail`’s mock under a name apart, and the call fills `Detail`’s builder
		// with `Live`: the call’s record reads the wrapper by that name, as the walk passes it.
		try await expectLaidOutFromNodeRecords(
			of: Self.modules(
				feature: [
					Self.featureTypes,
					Self.publicMockType(named: "Detail", declarations: ["@Received public let session: LazilyInstantiated<Session>", "@Instantiated public let api: any Api"]),
				],
				app: [
					Self.fulfillingType(named: "Live", declarations: ["@Received public let session: Session"]),
					Self.mockedRoot(declarations: ["@Received public let session: LazilyInstantiated<Session>", "@Instantiated public let detailBuilder: Instantiator<Detail>"]),
				],
			),
			roots: ["Root"],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutCallFromNodeRecords_whenCalledMockReceivesValueSiblingsReceiveLazilyOnlyIfAvailable() async throws {
		// `Root`’s mock promotes `session` as the `LazilyInstantiated` `Feed` reads only if available, binds it under a name apart
		// beside the instance, and hands `Cache`’s mock the wrapper by that name: the call’s record reads it there, as the walk
		// passes it.
		try await expectLaidOutFromNodeRecords(
			of: Self.modules(
				feature: [
					Self.featureTypes,
					seamFixtureType(named: "Entry", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) public let session: LazilyInstantiated<Session>?"]),
					Self.publicMockType(named: "Cache", declarations: ["@Received public let session: Session", "@Instantiated public let entry: Entry"]),
				],
				app: [
					seamFixtureType(named: "Feed", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) public let session: LazilyInstantiated<Session>?"]),
					seamFixtureType(named: "Page", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) public let session: Session?"]),
					Self.mockedRoot(declarations: ["@Received public let token: Token", "@Instantiated public let cache: Cache", "@Instantiated public let feed: Feed", "@Instantiated public let pageBuilder: Instantiator<Page>"]),
				],
			),
			roots: ["Root"],
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects node records, making the records of filled calls, to lay out the mock of each of `roots` in `modules`, writing
	/// for every module the text the walk writes.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectLaidOutFromNodeRecords(
		of modules: [ModuleFixture],
		roots: [String],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let walkOutput = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade, sourceLocation: sourceLocation)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.isMockRoot && roots.contains(report.root) {
			reports.append(report)
		}
		#expect(reports.sorted { $0.root < $1.root }.map { "\($0.root) \($0.isLaidOutFromNodeRecords)" } == roots.map { "\($0) true" }, sourceLocation: sourceLocation)
		#expect(output.modules.mapValues(\.generatedFiles) == walkOutput.modules.mapValues(\.generatedFiles), sourceLocation: sourceLocation)
	}

	/// A public final class named `name` that generates a public mock and has an `internal` initializer, so another module
	/// calls its mock.
	private static func publicMockType(named name: String, declarations: [String]) -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: declarations)
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
			.replacingOccurrences(of: "public init(", with: "init(")
	}

	/// `Root`, which generates a mock, with `declarations`.
	private static func mockedRoot(declarations: [String]) -> String {
		seamFixtureType(named: "Root", isFinalClass: true, declarations: declarations)
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")
	}

	/// A final class named `name` that fulfills `fulfilledType`.
	private static func fulfillingType(named name: String, fulfilling fulfilledType: String = "Api", declarations: [String]) -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: ", \(fulfilledType)")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilledType).self])\n")
	}

	/// The names of the types of a graph whose root binds one label in two forms, which the test of rule 6 permutes.
	struct LabelInTwoFormsNames: Equatable {
		/// The public mock.
		var mocked = "Detail"
		/// The type in `Feature` that receives the first form and holds `api`.
		var first = "Child"
		/// The type in `Feature` that receives the second form and holds `gadget`.
		var second = "Other"
		/// The first form's type.
		var firstValue = "Token"
		/// The second form's type.
		var secondValue = "Badge"

		static let canonical = LabelInTwoFormsNames()

		var all: [String] {
			[mocked, first, second, firstValue, secondValue]
		}
	}

	/// `Feature`'s types where `mocked` forwards `id: Int` and receives `first`, which receives `id: <firstValue>` and holds
	/// the place `api`. Production builds `first` above `mocked`, where the forwarded `id` hides nothing; the mock promotes it
	/// to its root, beside the forwarded `id`, so `mock()` takes `id: Int` and names `id_<firstValue>` apart. `first` has an
	/// `internal` initializer, so a caller in another module cannot build it, and the mock builds it with its place.
	private static func labelInTwoFormsFeature(names: LabelInTwoFormsNames) -> [String] {
		[
			"public protocol Api {}",
			"public final class \(names.firstValue) {\n    public init() {}\n}",
			seamFixtureType(named: names.first, isFinalClass: true, declarations: ["@Received public let id: \(names.firstValue)", "@Instantiated public let api: any Api"])
				.replacingOccurrences(of: "public init(", with: "init("),
			publicMockType(named: names.mocked, declarations: ["@Forwarded public let id: Int", "@Received public let first: \(names.first)"]),
		]
	}

	/// `App`'s types for `labelInTwoFormsFeature(names:)`: `Live` reads the first form.
	private static func labelInTwoFormsApp(names: LabelInTwoFormsNames) -> [String] {
		[
			fulfillingType(named: "Live", declarations: ["@Received public let id: \(names.firstValue)"]),
			mockedRoot(declarations: ["@Instantiated public let detailBuilder: Instantiator<\(names.mocked)>"]),
		]
	}

	/// `Feature`'s types where `mocked` builds `first`, which receives `id: <firstValue>` and holds `api`, and `second`, which
	/// receives `id: <secondValue>` and holds `gadget`.
	private static func labelNamedApartFeature(names: LabelInTwoFormsNames) -> [String] {
		[
			"public protocol Api {}",
			"public protocol Gadget {}",
			"public final class \(names.firstValue) {\n    public init() {}\n}",
			"public final class \(names.secondValue) {\n    public init() {}\n}",
			seamFixtureType(named: names.first, isFinalClass: true, declarations: ["@Received public let id: \(names.firstValue)", "@Instantiated public let api: any Api"]),
			seamFixtureType(named: names.second, isFinalClass: true, declarations: ["@Received public let id: \(names.secondValue)", "@Instantiated public let gadget: any Gadget"]),
			publicMockType(named: names.mocked, declarations: ["@Instantiated public let first: \(names.first)", "@Instantiated public let second: \(names.second)"]),
		]
	}

	/// `App`'s types for `labelNamedApartFeature(names:)`: `Live` reads the first form and `LiveGadget` the second.
	private static func labelNamedApartApp(names: LabelInTwoFormsNames) -> [String] {
		[
			fulfillingType(named: "Live", declarations: ["@Received public let id: \(names.firstValue)"]),
			fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let id: \(names.secondValue)"]),
			mockedRoot(declarations: ["@Instantiated public let detailBuilder: Instantiator<\(names.mocked)>"]),
		]
	}

	/// The shape of the root level of `shape`'s graph with `names`, spelled with the canonical names: the enums of the public
	/// mock's file, and the lines of `mock()`'s body that bind a form of `id` again.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func rootLevelShape(of shape: LabelInTwoFormsShape, names: LabelInTwoFormsNames) async throws -> [String] {
		let feature = switch shape {
		case .forwardedBesidePromotedReceive:
			Self.labelInTwoFormsFeature(names: names)
		case .twoFormsNamedApart:
			Self.labelNamedApartFeature(names: names)
		}
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature)],
			integration: .moduleInfo,
			compileVerification: .skipped,
			filesToDelete: &filesToDelete,
		)
		var generated = try #require(output.modules["Feature"]?.generatedFiles["Feature.swift"])
		for (name, canonicalName) in zip(names.all, LabelInTwoFormsNames.canonical.all) where name != canonicalName {
			generated = generated.replacingOccurrences(of: "(?<![A-Za-z])\(name)(?![a-z])", with: canonicalName, options: .regularExpression)
		}
		let lines = generated.components(separatedBy: "\n")
		let enumLines = lines.drop { !$0.contains("nonisolated public enum") }.prefix { !$0.contains("/// Overrides") && !$0.contains("public static func mock(") }
		return Array(enumLines) + lines.filter { $0.contains("let id: ") && $0.contains(" = id_") }.map { $0.trimmingCharacters(in: .whitespaces) }
	}

	private static func permutations(of elements: [String]) -> [[String]] {
		guard !elements.isEmpty else { return [[]] }
		return elements.indices.flatMap { index in
			var rest = elements
			let element = rest.remove(at: index)
			return permutations(of: rest).map { [element] + $0 }
		}
	}

	/// `Feature`, which declares the public mock, and `App`, which calls it: in another package unless `appPackageName` says.
	private static func modules(feature: [String], app: [String], appPackageName: String = "Other") -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: appPackageName, swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	/// Expects `Feature`'s generated file to be exactly `expectedFeature` after the file header, and `App`'s exactly
	/// `expectedApp` where given, both modules to compile, and `App`'s mock to build, for each of `probes`, the values the same
	/// graph's mock builds with no public mock, every `internal` initializer at `inlineInitializerAccess`, every fulfiller in
	/// `Feature` and the tree built inline, but for `exemptions`. The last of `app` is the mocked root; the others are
	/// fulfillers.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectPublicMock(
		feature: [String],
		app: [String],
		appPackageName: String = "Other",
		inlineInitializerAccess: String = "public",
		probes: [DifferentialValueProbe],
		exempting exemptions: [DifferentialValueDifference] = [],
		expectedFeature: String,
		expectedApp: String? = nil,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let modules = Self.modules(feature: feature, app: app, appPackageName: appPackageName)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		for (moduleName, expected) in [("Feature", Optional(expectedFeature)), ("App", expectedApp)] {
			guard let expected, let moduleOutput = output.modules[moduleName] else { continue }
			let generated = moduleOutput.generatedFiles["\(moduleName).swift"]
			#expect(generated == generatedFileHeader + expected, sourceLocation: sourceLocation)
			if let generated, generated != generatedFileHeader + expected {
				Issue.record(Comment(rawValue: "=== \(moduleName).swift\n" + generated.dropFirst(generatedFileHeader.count)), sourceLocation: sourceLocation)
			}
		}
		guard compileVerificationIsEnabled, !probes.isEmpty else { return }
		let inlineModules = Self.modules(
			feature: (feature + app.dropLast()).map { file in
				file.replacingOccurrences(of: "generateMock: .public", with: "generateMock: true").replacingOccurrences(of: "\n    init(", with: "\n    \(inlineInitializerAccess) init(")
			},
			app: app.suffix(1),
			appPackageName: appPackageName,
		)
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: probes,
			exempting: exemptions,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	/// `Feature`, where `Panel`, which the public mock of `Detail` builds, forwards a `token` above the place for `api`.
	private static let featureForwardingToken = [
		"""
		public protocol Api {}

		public final class Token {
		    public init() {}
		}
		""",
		seamFixtureType(named: "Panel", isFinalClass: true, declarations: ["@Forwarded public let token: Token", "@Instantiated public let api: any Api"]),
		Self.publicMockType(named: "Detail", declarations: ["@Instantiated public let panelBuilder: Instantiator<Panel>"]),
	]

	/// What SafeDI generates for `featureForwardingToken`.
	private static let expectedFeatureForwardingToken = """
	#if DEBUG
	extension Detail {
	    nonisolated public enum SafeDIMockScope_Api {
	        nonisolated public struct panelBuilder_Values {}

	        nonisolated public enum Panel_Scope {
	            nonisolated public struct api_Values {
	                public let token: Token
	            }

	            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
	                public let api: (api_Values) -> __safeDI_Built

	                public init(api: @escaping (api_Values) -> __safeDI_Built) {
	                    self.api = api
	                }

	                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
	                    self.init(api: { _ in __safeDI_builder() })
	                }
	            }
	        }

	        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
	            public let panelBuilder: (panelBuilder_Values) -> SafeDIMockScope_Api.Panel_Scope.__safeDI_Builder<__safeDI_Built>

	            public init(panelBuilder: @escaping (panelBuilder_Values) -> SafeDIMockScope_Api.Panel_Scope.__safeDI_Builder<__safeDI_Built>) {
	                self.panelBuilder = panelBuilder
	            }

	            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
	                self.init(panelBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
	            }
	        }
	    }

	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            panelBuilder: ((Token, any Api) -> Panel)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                panelBuilder: panelBuilder
	            )
	        }

	        public var panelBuilder: ((Token, any Api) -> Panel)? { __safeDI_storage.panelBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                panelBuilder: ((Token, any Api) -> Panel)?
	            ) {
	                self.panelBuilder = panelBuilder
	            }

	            let panelBuilder: ((Token, any Api) -> Panel)?
	        }
	    }

	    public static func mock(
	        apiBuilder: @escaping () -> any Api,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Detail {
	        Detail.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Detail {
	        func __safeDI_panelBuilder(token: Token, up: SafeDIMockScope_Api.Panel_Scope.__safeDI_Builder<any Api>, safeDIBuilder: ((Token, any Api) -> Panel)?) -> Panel {
	            let api: any Api = up.api(SafeDIMockScope_Api.Panel_Scope.api_Values(token: token))
	            return if let safeDIBuilder { safeDIBuilder(token, api) } else { Panel(token: token, api: api) }
	        }
	        let __safeDI_apiBuilder_panelBuilder = __safeDI_apiBuilder.panelBuilder(SafeDIMockScope_Api.panelBuilder_Values())
	        let panelBuilder = Instantiator<Panel> {
	            __safeDI_panelBuilder(token: $0, up: __safeDI_apiBuilder_panelBuilder, safeDIBuilder: safeDIOverrides.panelBuilder)
	        }
	        return Detail(panelBuilder: panelBuilder)
	    }
	}

	extension Detail {
	    public enum __safeDI_Detail_mock_5C73893887AC59F9 {}
	}
	#endif
	"""

	/// The plain types `Feature` declares: the hole's protocol and the types of the received values.
	private static let featureTypes = """
	public protocol Api {}

	public final class Session {
	    public init() {}
	}

	public final class Token {
	    public init() {}
	}
	"""

	/// `Feature`, where `Detail` is a seam with a public mock and an `internal` initializer, and `App`, another package,
	/// which calls `Detail.mock()`.
	private static func publicMockModules(_ rootValue: RootValue) -> [ModuleFixture] {
		let detail = seamFixtureType(named: "Detail", isFinalClass: true, declarations: [rootValue.detailDeclaration, "@Instantiated public let api: any Api"])
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateDependencyTree: true, generateMock: .public)\n")
			.replacingOccurrences(of: "public init(", with: "init(")
		return modules(feature: [featureTypes, detail], rootValue: rootValue)
	}

	/// The same graph with `Detail` a plain `@Instantiable` with a `public` initializer, so `Root.mock()` builds its tree
	/// inline.
	private static func inlineModules(_ rootValue: RootValue) -> [ModuleFixture] {
		modules(feature: [featureTypes, seamFixtureType(named: "Detail", isFinalClass: true, declarations: [rootValue.detailDeclaration, "@Instantiated public let api: any Api"])], rootValue: rootValue)
	}

	private static func modules(feature: [String], rootValue: RootValue) -> [ModuleFixture] {
		let live = seamFixtureType(named: "Live", isFinalClass: true, declarations: [rootValue.liveDeclaration], conformances: ", Api")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n")
		let root = seamFixtureType(named: "Root", isFinalClass: true, declarations: rootValue.rootDeclarations + ["@Instantiated public let detailBuilder: Instantiator<Detail>"])
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [live, root].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}
}
