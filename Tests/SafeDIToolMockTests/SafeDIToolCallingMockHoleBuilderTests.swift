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

/// A calling mock takes an optional builder for each hole type and family whose places its calls of other modules' public
/// mocks fill: passed, it replaces every such fill, and an override of the called type is handed it, so that neither is
/// ignored.
struct SafeDIToolCallingMockHoleBuilderTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests – values

	/// Each combination of the builder and an override of the called type `F`, as the calling mock builds it and as the
	/// inline mock of the same types in one module builds it with `F`'s `api` overridden alike.
	enum Combination: String, CaseIterable, CustomTestStringConvertible {
		case neither
		case builderOnly
		case overrideOnly
		case both

		var testDescription: String {
			rawValue
		}

		/// The expression the calling mock's path evaluates.
		var featureExpression: String {
			switch self {
			case .neither:
				"App.Root.mock()"
			case .builderOnly:
				"App.Root.mock(apiBuilder: { App.Fake() })"
			case .overrideOnly:
				"App.Root.mock(safeDIOverrides: .init(f: { _ in Feat.F.mock(apiBuilder: { App.Other() }) }))"
			case .both:
				"App.Root.mock(apiBuilder: { App.Fake() }, safeDIOverrides: .init(f: { apiBuilder in Feat.F.mock(apiBuilder: apiBuilder) }))"
			}
		}

		/// The expression the inline path evaluates, which builds the values the calling mock should.
		var knownRightExpression: String {
			switch self {
			case .neither:
				"App.Root.mock()"
			case .builderOnly, .both:
				"App.Root.mock(safeDIOverrides: .init(f: .init(api: { App.Fake() })))"
			case .overrideOnly:
				"App.Root.mock(safeDIOverrides: .init(f: .init(api: { App.Other() })))"
			}
		}
	}

	@Test(arguments: ["@Instantiable(generateMock: true)", "@Instantiable(generateMock: .public)"], Combination.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWhatInlineBuilds_whenCallingMockIsPassedBuilderOrOverrideOfFilledHole(rootAttribute: String, combination: Combination) async throws {
		let modules = Self.modules(rootAttribute: rootAttribute)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		guard compileVerificationIsEnabled else { return }
		let compilation = try #require(output.compilation)
		#expect(compilation.failure == nil, "\(compilation.failure.map { "\($0)" } ?? "")")
		guard compilation.failure == nil else { return }
		let inline = Self.inlineModules
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inline, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let comparison = try #require(try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inline),
			probes: [DifferentialValueProbe(name: "App.Root", expression: combination.featureExpression, knownRightExpression: combination.knownRightExpression)],
			filesToDelete: &filesToDelete,
		))
		for difference in comparison.differences {
			Issue.record("The calling mock builds other values than inline for \(difference)\n\(comparison.report)")
		}
	}

	@Test
	mutating func mock_readsSendableBuilderOfFilledHoleInsideSendableFunction_whenCallIsBuiltBeneathTypeSendableCycleCloserBuildsAgain() async throws {
		// `RingStep` builds `Ring` again through a `SendableInstantiator`, so `RingHost.mock()` builds `RingInner`, and its call
		// of `Plug`’s public mock, both inside a `@Sendable` function and outside every one. `mock()` takes the builder of the
		// places the call fills in both families, and the call made inside the `@Sendable` function must read the `@Sendable`
		// one, which it can capture.
		let modules = [
			ModuleFixture(name: "Lib", packageName: "Lib", swiftFileContentByFilePath: [
				"LibTypes.swift": """
				import SafeDI

				public protocol PlugApi: Sendable {}

				@Instantiable(generateMock: .public)
				public final class Plug: Instantiable, Sendable {
				    init(plugApi: any PlugApi) {
				        self.plugApi = plugApi
				    }

				    @Instantiated let plugApi: any PlugApi
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Lib
				import SafeDI

				@Instantiable(fulfillingAdditionalTypes: [PlugApi.self])
				public final class PlugImpl: Instantiable, PlugApi, Sendable {
				    public init() {}
				}

				@Instantiable
				public final class RingInner: Instantiable, Sendable {
				    public init(plug: Plug) {
				        self.plug = plug
				    }

				    @Instantiated let plug: Plug
				}

				@Instantiable
				public final class RingStep: Instantiable, Sendable {
				    public init(ringBuilder: SendableInstantiator<Ring>) {
				        self.ringBuilder = ringBuilder
				    }

				    @Instantiated let ringBuilder: SendableInstantiator<Ring>
				}

				@Instantiable
				public final class Ring: Instantiable, Sendable {
				    public init(ringStep: RingStep, ringInner: RingInner) {
				        self.ringStep = ringStep
				        self.ringInner = ringInner
				    }

				    @Instantiated let ringStep: RingStep
				    @Instantiated let ringInner: RingInner
				}

				@Instantiable(generateMock: true)
				public final class RingHost: Instantiable, Sendable {
				    public init(ring: Ring) {
				        self.ring = ring
				    }

				    @Instantiated let ring: Ring
				}
				""",
			], dependencies: ["Lib"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": Self.expectedFileWhereSendableCycleCloserBuildsCallAgain])
		guard compileVerificationIsEnabled else { return }
		let compilation = try #require(output.compilation)
		#expect(compilation.failure == nil, "\(compilation.failure.map { "\($0)" } ?? "")")
	}

	// MARK: Tests – generated code

	@Test
	mutating func mock_rebindsReceiveNamedApartUnderItsLabelInsideCallsBuilderFunction_whenCallFillsBuilderAndMockPromotesLabelInTwoForms() async throws {
		// `F` receives `user: User` and its sibling `G` receives `user: Draft`, so `Root.mock()` promotes both, named apart, and
		// the call of `F`’s public mock, which fills `api` and so is made in a builder function of its own, binds `user` again
		// there from `user_User`, as the leaf receives it.
		let modules = [
			ModuleFixture(name: "Base", packageName: "Base", swiftFileContentByFilePath: [
				"BaseTypes.swift": """
				import SafeDI

				public protocol Api {}

				@Instantiable
				public struct User: Instantiable {
				    public init() {}
				}
				""",
			]),
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": """
				import Base
				import SafeDI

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
			], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Base
				import Feat
				import SafeDI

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
			], dependencies: ["Base", "Feat"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Base)
		import Base
		#endif
		#if canImport(Feat)
		import Feat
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
		            _ = F.__safeDI_F_mock_5CBE8C3D67CB9542.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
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
		"""])
	}

	@Test
	mutating func mock_handsCallTheBuilderMockTakes_whenPublicMockCallsPublicMockThatFillsHolesInsideInstantiator() async throws {
		// `Root`’s public mock builds `F` through an `Instantiator` whose function calls `F`’s public mock, which fills `api` and
		// `store`: `Root.mock(apiBuilder:storeBuilder:)` takes each builder optional, and the call hands `F` the builder where a
		// test passes one, and the fill where none is passed.
		let modules = [
			ModuleFixture(name: "Base", packageName: "Base", swiftFileContentByFilePath: [
				"BaseTypes.swift": """
				import SafeDI

				public protocol Api {}

				public protocol Store {}

				public final class Session: Sendable {
				    public init() {}
				}
				""",
			]),
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": """
				import Base
				import SafeDI

				@Instantiable(generateMock: .public)
				public struct F: Instantiable {
				    init(session: Session, store: any Store, api: any Api) {
				        self.session = session
				        self.store = store
				        self.api = api
				    }

				    @Received(fulfilledByDependencyNamed: "mainSession", ofType: Session.self) let session: Session
				    @Instantiated let store: any Store
				    @Instantiated let api: any Api
				}
				""",
			], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Base
				import Feat
				import SafeDI

				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public struct Live: Api, Instantiable {
				    public init(session: Session, store: any Store) {
				        self.session = session
				        self.store = store
				    }

				    @Received let session: Session
				    @Received let store: any Store
				}

				@Instantiable(fulfillingAdditionalTypes: [Store.self])
				public struct StoreLive: Store, Instantiable {
				    public init() {}
				}

				@Instantiable
				extension Session: @retroactive Instantiable {
				    public static func instantiate() -> Session {
				        Session()
				    }
				}

				@Instantiable(generateMock: .public)
				public struct Root: Instantiable {
				    public init(session: Session, mainSession: Session, fBuilder: Instantiator<F>) {
				        self.session = session
				        self.mainSession = mainSession
				        self.fBuilder = fBuilder
				    }

				    @Instantiated let session: Session
				    @Instantiated let mainSession: Session
				    @Instantiated let fBuilder: Instantiator<F>
				}
				""",
			], dependencies: ["Base", "Feat"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Base)
		import Base
		#endif
		#if canImport(Feat)
		import Feat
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
		            mainSession: (() -> Session)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                mainSession: mainSession
		            )
		        }

		        public var session: (() -> Session)? { __safeDI_storage.session }
		        public var mainSession: (() -> Session)? { __safeDI_storage.mainSession }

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

		    // SafeDI counts `Api` and `Store` as `public`: no module it reads declares them narrower. If one is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    public static func mock(
		        apiBuilder: (() -> any Api)? = nil,
		        storeBuilder: (() -> any Store)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(apiBuilder: apiBuilder, storeBuilder: storeBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        apiBuilder __safeDI_apiBuilder: (() -> any Api)? = nil,
		        storeBuilder __safeDI_storeBuilder: (() -> any Store)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let session: Session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session.instantiate() }
		        let mainSession: Session = if let safeDIBuilder = safeDIOverrides.mainSession { safeDIBuilder() } else { Session.instantiate() }
		        func __safeDI_fBuilder() -> F {
		            func __safeDI_apiBuilder_F() -> F.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		                .init(api: { scope in
		                    let session = scope.session
		                    let store = scope.store
		                    let api: any Api = Live(session: session, store: store)
		                    return api
		                })
		            }
		            func __safeDI_storeBuilder_F() -> F.SafeDIMockScope_Store.__safeDI_Builder<any Store> {
		                .init(store: { _ in
		                    let store: any Store = StoreLive()
		                    return store
		                })
		            }
		            _ = F.__safeDI_F_mock_3DD943004C03B965.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return F.__safeDI_mock(mainSession: mainSession, apiBuilder: __safeDI_apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_F(), storeBuilder: __safeDI_storeBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_storeBuilder_F())
		        }
		        let fBuilder = Instantiator<F>(__safeDI_fBuilder)
		        return Root(session: session, mainSession: mainSession, fBuilder: fBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_B0E447943B9B0F4E {}
		}
		#endif
		"""])
	}

	// MARK: Tests – work

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_findsEachRootEnumInWorkLinearInTheBuilders_whenCallOfPublicMockFillsManyHoleTypes() async throws {
		// `Root`'s mock calls `F`'s public mock, which takes a builder for each of n hole types, and fills them all. Each enum
		// and place case of the call's dispatchers asks for the root enum of its hole type's family: scanned for among the
		// builders, that took work growing with n squared; looked up, it grows with n.
		var workPerBuilder = [Double]()
		for holeTypeCount in [20, 40, 80] {
			let modules = Self.modulesOfCallFillingEveryHoleType(count: holeTypeCount)
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			continuation.finish()
			var work = 0
			for await counted in stream where counted.step == .findingRootEnumOfAFamily {
				work += counted.elementCount
			}
			workPerBuilder.append(Double(work) / Double(holeTypeCount))
		}
		#expect(workPerBuilder.allSatisfy { $0 > 0 })
		#expect(workPerBuilder.allSatisfy { $0 <= workPerBuilder[0] * 1.1 }, "work per builder at 20, 40 and 80 hole types: \(workPerBuilder)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_findsCallsDispatchersOnce_whenRecordsOfFilledCallNameWhatTheyFound() async throws {
		// Each time the records of a call of `F`'s public mock are made, they found its dispatchers once to claim their names
		// and again to name them; they now name what they found.
		let modules = Self.modulesOfCallFillingEveryHoleType(count: 3)
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		_ = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) { [modules] in
			try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
				}
			}
		}
		continuation.finish()
		var findings = 0
		var recordsMade = 0
		for await counted in stream {
			if counted.step == .findingDispatchersOfAFilledCall {
				findings += counted.elementCount
			} else if counted.step == .makingRecordsOfAFilledCall {
				recordsMade += counted.elementCount
			}
		}
		#expect(recordsMade > 0)
		#expect(findings == recordsMade)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesRecordsOfFilledCallOncePerWorld_whenClaimRefusalAndPlaceEachReadThem() async throws {
		// The call's claim, the refusal of its fills and its place each read the records of `Root`'s call of `F`'s public
		// mock, which `Root`'s world makes once.
		let modules = Self.modulesOfCallFillingEveryHoleType(count: 3)
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		_ = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) { [modules] in
			try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
				}
			}
		}
		continuation.finish()
		var recordsMade = 0
		for await counted in stream where counted.step == .makingRecordsOfAFilledCall {
			recordsMade += counted.elementCount
		}
		#expect(recordsMade == 1)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesRecordsOfFilledCallOncePerModule_whenTwentyRootsMakeCallOfOneKey() async throws {
		// Twenty mock roots each call `F`'s public mock and fill its three places with the same types: one key, whose call
		// part the module makes once, in the first root's world, and every other root's world reads.
		let modules = Self.modulesOfRootsCallingMockFillingEveryHoleType(rootCount: 20, holeTypeCount: 3)
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		_ = try await Self.withMockSwitches(sharesMockWorlds: true) { [modules] in
			try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
		}
		continuation.finish()
		var recordsMade = 0
		for await counted in stream where counted.step == .makingRecordsOfAFilledCall {
			recordsMade += counted.elementCount
		}
		#expect(recordsMade == 1)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_spellsEachFillFunctionOncePerModule_whenTwentyRootsMakeCallOfOneKey() async throws {
		// Twenty mock roots each call `F`'s public mock and fill its three places with the same types: the first root's
		// lowering spells each fill's function, and every other root reads it from the module's call part.
		let modules = Self.modulesOfRootsCallingMockFillingEveryHoleType(rootCount: 20, holeTypeCount: 3)
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		_ = try await Self.withMockSwitches(sharesMockWorlds: true) { [modules] in
			try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
		}
		continuation.finish()
		var functionsSpelled = 0
		for await counted in stream where counted.step == .spellingFillFunction {
			functionsSpelled += counted.elementCount
		}
		#expect(functionsSpelled == 3)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesEachRootsCallAsItsOwnWorldMakesIt_whenTwentyRootsDeclareFillsNamesInPermutedOrders() async throws {
		// The roots differ in everything outside the call's key: each declares, in its own order, values labeled as the
		// call's fills and builders are. The part one root's world makes, which every root's call reads, writes what each
		// world makes of its call alone, where the module shares no mock world.
		let modules = Self.modulesOfRootsCallingMockFillingEveryHoleType(rootCount: 20, holeTypeCount: 3)
		var files = [Bool: [String: String]]()
		for sharesMockWorlds in [true, false] {
			let output = try await Self.withMockSwitches(sharesMockWorlds: sharesMockWorlds) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: sharesMockWorlds ? .recordingIssues : .skipped, filesToDelete: &filesToDelete)
			}
			files[sharesMockWorlds] = output.modules["App"]?.generatedFiles
		}
		#expect(files[true] != nil)
		#expect(files[true] == files[false])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesEachRootsCallAsItsOwnWorldMakesIt_whenTwentyRootsPassOnePlaceUpAndFillAnother() async throws {
		// Each root passes `F`'s place of `Api0` up, which no type of `App` fulfills, and fills its place of `Api1`: the
		// call's key holds a place passed up before a fill, and the part one root's world makes writes what each world makes.
		let modules = Self.modulesOfRootsCallingMockFillingEveryHoleType(rootCount: 20, holeTypeCount: 2, holeTypesPassedUp: 1)
		var files = [Bool: [String: String]]()
		for sharesMockWorlds in [true, false] {
			let output = try await Self.withMockSwitches(sharesMockWorlds: sharesMockWorlds) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: sharesMockWorlds ? .recordingIssues : .skipped, filesToDelete: &filesToDelete)
			}
			files[sharesMockWorlds] = output.modules["App"]?.generatedFiles
		}
		#expect(files[true] != nil)
		#expect(files[true] == files[false])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `F`, in module `Feat`, with a public mock, instantiating one value of each of `count` protocols of module `Base`; a
	/// mock root of module `App` that instantiates `F`, beside a fulfilling type of each protocol.
	private static func modulesOfCallFillingEveryHoleType(count: Int) -> [ModuleFixture] {
		let holeTypes = 0..<count
		let protocols = holeTypes.map { "public protocol Api\($0): Sendable {}" }.joined(separator: "\n")
		let parameters = holeTypes.map { "api\($0): any Api\($0)" }.joined(separator: ", ")
		let assignments = holeTypes.map { "\n        self.api\($0) = api\($0)" }.joined()
		let properties = holeTypes.map { "\n    @Instantiated let api\($0): any Api\($0)" }.joined()
		let fulfillers = holeTypes.map { "\n\n@Instantiable(fulfillingAdditionalTypes: [(any Api\($0)).self])\npublic struct Live\($0): Api\($0), Instantiable {\n    public init() {}\n}" }.joined()
		return [
			ModuleFixture(name: "Base", packageName: "Base", swiftFileContentByFilePath: ["BaseTypes.swift": "import SafeDI\n\n\(protocols)"]),
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": "import Base\nimport SafeDI\n\n@Instantiable(generateMock: .public)\npublic struct F: Instantiable {\n    init(\(parameters)) {\(assignments)\n    }\n\(properties)\n}",
			], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": "import Base\nimport Feat\nimport SafeDI\(fulfillers)\n\n@Instantiable(generateMock: true)\npublic struct Root: Instantiable {\n    public init(f: F) {\n        self.f = f\n    }\n\n    @Instantiated let f: F\n}",
			], dependencies: ["Base", "Feat"]),
		]
	}

	/// Runs `body` with mock roots laid out from node records and filled calls recorded, the module sharing its mock worlds
	/// or not, pinned so that a sweep's switch cannot move it.
	private static func withMockSwitches<Result>(sharesMockWorlds: Bool, _ body: () async throws -> Result) async throws -> Result {
		try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await NodeRecordsObservation.$sharesMockWorlds.withValue(sharesMockWorlds) {
					try await NodeRecordsChecks.$pinnedSharesMockWorlds.withValue(sharesMockWorlds) {
						try await body()
					}
				}
			}
		}
	}

	/// `F`, in module `Feat`, with a public mock, instantiating one value of each of `holeTypeCount` protocols of module
	/// `Base`; and `rootCount` mock roots of module `App` that each instantiate `F`, beside a fulfilling type of each
	/// protocol but the first `holeTypesPassedUp`, whose places each call passes up. Each root also instantiates `Live`
	/// values labeled as `F`'s fills and their builders are, each root in an order of its own.
	private static func modulesOfRootsCallingMockFillingEveryHoleType(rootCount: Int, holeTypeCount: Int, holeTypesPassedUp: Int = 0) -> [ModuleFixture] {
		let holeTypes = 0..<holeTypeCount
		let filledHoleTypes = holeTypesPassedUp..<holeTypeCount
		let protocols = holeTypes.map { "public protocol Api\($0): Sendable {}" }.joined(separator: "\n")
		let parameters = holeTypes.map { "api\($0): any Api\($0)" }.joined(separator: ", ")
		let assignments = holeTypes.map { "\n        self.api\($0) = api\($0)" }.joined()
		let properties = holeTypes.map { "\n    @Instantiated let api\($0): any Api\($0)" }.joined()
		let fulfillers = filledHoleTypes.map { "\n\n@Instantiable(fulfillingAdditionalTypes: [(any Api\($0)).self])\npublic struct Live\($0): Api\($0), Instantiable {\n    public init() {}\n}" }.joined()
		// The labels a root declares beside `f`: those of `F`'s fills and of their builders.
		let labels = filledHoleTypes.flatMap { holeType in ["api\(holeType)", "api\(holeType)Builder"].map { label in (label: label, type: "Live\(holeType)") } }
		let roots = (0..<rootCount).map { index in
			// Each root's own order: the labels rotated by its index, reversed for every other root.
			let rotated = Array(labels[index % labels.count..<labels.count] + labels[0..<index % labels.count])
			let declared = [(label: "f", type: "F")] + (index.isMultiple(of: 2) ? rotated : rotated.reversed())
			let initializerParameters = declared.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
			let initializerAssignments = declared.map { "\n        self.\($0.label) = \($0.label)" }.joined()
			let rootProperties = declared.map { "\n    @Instantiated let \($0.label): \($0.type)" }.joined()
			return "\n\n@Instantiable(generateMock: true)\npublic struct Root\(index): Instantiable {\n    public init(\(initializerParameters)) {\(initializerAssignments)\n    }\n\(rootProperties)\n}"
		}.joined()
		return [
			ModuleFixture(name: "Base", packageName: "Base", swiftFileContentByFilePath: ["BaseTypes.swift": "import SafeDI\n\n\(protocols)"]),
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": "import Base\nimport SafeDI\n\n@Instantiable(generateMock: .public)\npublic struct F: Instantiable {\n    init(\(parameters)) {\(assignments)\n    }\n\(properties)\n}",
			], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": "import Base\nimport Feat\nimport SafeDI\(fulfillers)\(roots)",
			], dependencies: ["Base", "Feat"]),
		]
	}

	/// `Root`, in module `App`, instantiates `F`, whose public mock module `Feat` generates, and `F` instantiates `api`,
	/// which only `App`'s `Live` fulfills: `Root`'s mock calls `F`'s and fills `api` with `Live`.
	private static func modules(rootAttribute: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Base", packageName: "Base", swiftFileContentByFilePath: [
				"BaseTypes.swift": """
				import SafeDI

				public protocol Api {}
				""",
			]),
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": """
				import Base
				import SafeDI

				@Instantiable(generateMock: .public)
				public struct F: Instantiable {
				    init(api: any Api) {
				        self.api = api
				    }

				    @Instantiated let api: any Api
				}
				""",
			], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Base
				import Feat
				import SafeDI

				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public struct Live: Api, Instantiable {
				    public init() {}
				}

				public struct Fake: Api {
				    public init() {}
				}

				public struct Other: Api {
				    public init() {}
				}

				\(rootAttribute)
				public struct Root: Instantiable {
				    public init(f: F) {
				        self.f = f
				    }

				    @Instantiated let f: F
				}
				""",
			], dependencies: ["Base", "Feat"]),
		]
	}

	/// The same types in one module, whose mock builds `F` inline.
	private static let inlineModules = [
		ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
			"AppTypes.swift": """
			import SafeDI

			public protocol Api {}

			@Instantiable
			public struct F: Instantiable {
			    init(api: any Api) {
			        self.api = api
			    }

			    @Instantiated let api: any Api
			}

			@Instantiable(fulfillingAdditionalTypes: [Api.self])
			public struct Live: Api, Instantiable {
			    public init() {}
			}

			public struct Fake: Api {
			    public init() {}
			}

			public struct Other: Api {
			    public init() {}
			}

			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(f: F) {
			        self.f = f
			    }

			    @Instantiated let f: F
			}
			""",
		]),
	]

	private static let expectedFileWhereSendableCycleCloserBuildsCallAgain = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(Lib)
	import Lib
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension RingHost {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            ring: Ring.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                ring: ring
	            )
	        }

	        var ring: Ring.SafeDIMockConfiguration { __safeDI_storage.ring }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                ring: Ring.SafeDIMockConfiguration
	            ) {
	                self.ring = ring
	            }

	            let ring: Ring.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        plugApiBuilder: (() -> any PlugApi)? = nil,
	        plugApiSendableBuilder: (@Sendable () -> any PlugApi)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> RingHost {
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
	            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
	                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
	            }
	        }
	        let __safeDI_entered = __safeDI_Entered(configuration: ())
	        @Sendable nonisolated func __safeDI_ringStep(__safeDI_entered: __safeDI_Entered<RingStep.SafeDIMockConfiguration>) -> RingStep {
	            let ringBuilder = SendableInstantiator<Ring> { __safeDI_ringBuilder(__safeDI_entered: __safeDI_entered.entering(1, Ring.SafeDIMockConfiguration(), nearestOfType: true)) }
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(ringBuilder) } else { RingStep(ringBuilder: ringBuilder) }
	        }
	        @Sendable nonisolated func __safeDI_ringBuilder(__safeDI_entered: __safeDI_Entered<Ring.SafeDIMockConfiguration>) -> Ring {
	            let ringStep: RingStep = __safeDI_ringStep(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.ringStep))
	            let ringInner: RingInner = __safeDI_ringInner(safeDIOverrides: __safeDI_entered.configuration.ringInner)
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(ringStep, ringInner) } else { Ring(ringStep: ringStep, ringInner: ringInner) }
	        }
	        @Sendable nonisolated func __safeDI_ringInner(safeDIOverrides: RingInner.SafeDIMockConfiguration) -> RingInner {
	            func __safeDI_plug() -> Plug {
	                func __safeDI_plugApiBuilder_Plug_plugApi() -> any PlugApi {
	                    let plugApi: any PlugApi = PlugImpl()
	                    return plugApi
	                }
	                func __safeDI_plugApiBuilder_Plug() -> Plug.SafeDIMockScope_PlugApi.__safeDI_Builder<any PlugApi> {
	                    .init(plugApi: { _ in __safeDI_plugApiBuilder_Plug_plugApi() })
	                }
	                _ = Plug.__safeDI_Plug_mock_9F6F9930ABD6B317.self // If this line does not compile, compile the code SafeDI generates for module Lib into Lib: under Bazel, add Lib’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
	                return if let safeDIBuilder = safeDIOverrides.plug { safeDIBuilder({ if let plugApiSendableBuilder { plugApiSendableBuilder() } else { __safeDI_plugApiBuilder_Plug_plugApi() } }) } else { Plug.__safeDI_mock(plugApiBuilder: plugApiSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_plugApiBuilder_Plug()) }
	            }
	            let plug: Plug = __safeDI_plug()
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(plug) } else { RingInner(plug: plug) }
	        }
	        func __safeDI_ringInner_(safeDIOverrides: RingInner.SafeDIMockConfiguration) -> RingInner {
	            func __safeDI_plug() -> Plug {
	                func __safeDI_plugApiBuilder_Plug_plugApi() -> any PlugApi {
	                    let plugApi: any PlugApi = PlugImpl()
	                    return plugApi
	                }
	                func __safeDI_plugApiBuilder_Plug() -> Plug.SafeDIMockScope_PlugApi.__safeDI_Builder<any PlugApi> {
	                    .init(plugApi: { _ in __safeDI_plugApiBuilder_Plug_plugApi() })
	                }
	                _ = Plug.__safeDI_Plug_mock_9F6F9930ABD6B317.self // If this line does not compile, compile the code SafeDI generates for module Lib into Lib: under Bazel, add Lib’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
	                return if let safeDIBuilder = safeDIOverrides.plug { safeDIBuilder({ if let plugApiBuilder { plugApiBuilder() } else { __safeDI_plugApiBuilder_Plug_plugApi() } }) } else { Plug.__safeDI_mock(plugApiBuilder: plugApiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_plugApiBuilder_Plug()) }
	            }
	            let plug: Plug = __safeDI_plug()
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(plug) } else { RingInner(plug: plug) }
	        }
	        func __safeDI_ring(__safeDI_entered: __safeDI_Entered<Ring.SafeDIMockConfiguration>) -> Ring {
	            let ringStep: RingStep = __safeDI_ringStep(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.ringStep))
	            let ringInner: RingInner = __safeDI_ringInner_(safeDIOverrides: __safeDI_entered.configuration.ringInner)
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(ringStep, ringInner) } else { Ring(ringStep: ringStep, ringInner: ringInner) }
	        }
	        let ring: Ring = __safeDI_ring(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.ring))
	        return RingHost(ring: ring)
	    }
	}
	#endif

	#if DEBUG
	extension RingStep {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            _ safeDIBuilder: (@Sendable (SendableInstantiator<Ring>) -> RingStep)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (SendableInstantiator<Ring>) -> RingStep)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                safeDIBuilder: (@Sendable (SendableInstantiator<Ring>) -> RingStep)?
	            ) {
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let safeDIBuilder: (@Sendable (SendableInstantiator<Ring>) -> RingStep)?
	        }
	    }
	}

	extension RingInner {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            plug: (@Sendable (@escaping () -> any PlugApi) -> Plug)? = nil,
	            _ safeDIBuilder: (@Sendable (Plug) -> RingInner)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                plug: plug,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var plug: (@Sendable (@escaping () -> any PlugApi) -> Plug)? { __safeDI_storage.plug }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (Plug) -> RingInner)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                plug: (@Sendable (@escaping () -> any PlugApi) -> Plug)?,
	                safeDIBuilder: (@Sendable (Plug) -> RingInner)?
	            ) {
	                self.plug = plug
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let plug: (@Sendable (@escaping () -> any PlugApi) -> Plug)?
	            let safeDIBuilder: (@Sendable (Plug) -> RingInner)?
	        }
	    }
	}

	extension Ring {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            ringStep: RingStep.SafeDIMockConfiguration = .init(),
	            ringInner: RingInner.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: (@Sendable (RingStep, RingInner) -> Ring)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                ringStep: ringStep,
	                ringInner: ringInner,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var ringStep: RingStep.SafeDIMockConfiguration { __safeDI_storage.ringStep }
	        var ringInner: RingInner.SafeDIMockConfiguration { __safeDI_storage.ringInner }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (RingStep, RingInner) -> Ring)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                ringStep: RingStep.SafeDIMockConfiguration,
	                ringInner: RingInner.SafeDIMockConfiguration,
	                safeDIBuilder: (@Sendable (RingStep, RingInner) -> Ring)?
	            ) {
	                self.ringStep = ringStep
	                self.ringInner = ringInner
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let ringStep: RingStep.SafeDIMockConfiguration
	            let ringInner: RingInner.SafeDIMockConfiguration
	            let safeDIBuilder: (@Sendable (RingStep, RingInner) -> Ring)?
	        }
	    }
	}
	#endif

	"""
}
