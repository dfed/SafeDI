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

/// A module whose mock calls another module's public mock and reads no plan of it that module's run stored computes the
/// plan itself, over the declaring module's declarations (`DependencyTreeGenerator.publicMockPlans(ofOwnTypes:)`): it
/// promotes the mock's root and reads the plan from the root's world, as the declaring module's run reads the plan of a
/// public mock it leaves with no tree. The root's tree is built only where its world cannot name it, each such plan
/// counted as a tree fallback (`TreeFallback.publicMockPlanTree`). Each test runs under both integrations that compute
/// plans: module info whose stored plans are dropped, and the SwiftPM plugin's target graph, which stores none.
struct SafeDIToolPublicMockPlanWorldTests: ~Copyable {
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

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMockPlan_readsPlanFromWorld_whenAnotherModuleComputesPlanOfPublicMockThatBuildsOnlyTypes(integration: MultiModuleIntegration) async throws {
		// `Service`'s initializer is internal, so `Root`'s mock calls `Service`'s public mock, whose tree builds `Client` alone:
		// the plan is read from the root's world, with no tree.
		let reads = try await planReads(of: [
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": """
				import SafeDI

				@Instantiable
				public final class Client: Instantiable {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public final class Service: Instantiable {
				    init(client: Client) {
				        self.client = client
				    }

				    @Instantiated let client: Client
				}
				""",
			]),
			Self.app(dependencies: ["Services"]),
		], integration: integration)

		#expect(reads.fallbacks == [])
		#expect(reads.plansNamedFromWorld == ["App"])
		#expect(reads.appMockFile(integration) == generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Services)
		import Services
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            service: Service.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service
		            )
		        }

		        var service: Service.SafeDIOverrides { __safeDI_storage.service }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                service: Service.SafeDIOverrides
		            ) {
		                self.service = service
		            }

		            let service: Service.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Service.__safeDI_Service_mock_51799E6AA5E7B634.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		        let service = Service.__safeDI_mock(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMockPlan_buildsTreeForPlan_whenPublicMocksTreeHoldsHole(integration: MultiModuleIntegration) async throws {
		// Nothing `Services` sees fulfills `Api`, so `Service`'s public mock takes a builder for its hole, which its world does
		// not hold: the plan is computed from the root's tree, and counted.
		let reads = try await planReads(of: [
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": """
				import SafeDI

				public protocol Api {}

				@Instantiable(generateMock: .public)
				public final class Service: Instantiable {
				    init(api: any Api) {
				        self.api = api
				    }

				    @Instantiated let api: any Api
				}
				""",
			]),
			Self.app(dependencies: ["Services"], files: [
				"LiveApi.swift": """
				import SafeDI
				import Services

				@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
				public final class LiveApi: Api, Instantiable {
				    public init() {}
				}
				""",
			]),
		], integration: integration)

		#expect(reads.fallbacks == ["Service: public mock plan tree (calls need tree)"])
		#expect(reads.plansNamedFromWorld == [])
		#expect(reads.appMockFile(integration) == generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Services)
		import Services
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            service: ((@escaping () -> any Api) -> Service)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service
		            )
		        }

		        var service: ((@escaping () -> any Api) -> Service)? { __safeDI_storage.service }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                service: ((@escaping () -> any Api) -> Service)?
		            ) {
		                self.service = service
		            }

		            let service: ((@escaping () -> any Api) -> Service)?
		        }
		    }

		    static func mock(
		        apiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_service() -> Service {
		            func __safeDI_apiBuilder_Service_api() -> any Api {
		                let api: any Api = LiveApi()
		                return api
		            }
		            func __safeDI_apiBuilder_Service() -> Service.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		                .init(api: { _ in __safeDI_apiBuilder_Service_api() })
		            }
		            _ = Service.__safeDI_Service_mock_F91541E3071A6041.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder({ if let apiBuilder { apiBuilder() } else { __safeDI_apiBuilder_Service_api() } }) } else { Service.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_Service()) }
		        }
		        let service: Service = __safeDI_service()
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMockPlan_buildsTreeForPlan_whenPublicMocksTreeCallsAnotherModulesPublicMock(integration: MultiModuleIntegration) async throws {
		// `Services` cannot call `Client`'s internal initializer, so `Service`'s public mock calls `Client`'s, a call its world
		// does not hold: `Service`'s plan is computed from its tree, and counted, while `Client`'s, which `Services` computes in
		// turn, is read from its world.
		let reads = try await planReads(of: [
			ModuleFixture(name: "Clients", packageName: "plans", swiftFileContentByFilePath: [
				"Client.swift": """
				import SafeDI

				@Instantiable(generateMock: .public)
				public final class Client: Instantiable {
				    init() {}
				}
				""",
			]),
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": """
				import Clients
				import SafeDI

				@Instantiable(generateMock: .public)
				public final class Service: Instantiable {
				    init(client: Client) {
				        self.client = client
				    }

				    @Instantiated let client: Client
				}
				""",
			], dependencies: ["Clients"]),
			Self.app(dependencies: ["Clients", "Services"]),
		], integration: integration)

		#expect(reads.fallbacks == ["Service: public mock plan tree (calls need tree)"])
		// `Client`'s plan is read from its world by every generator over another module's declarations that computes it:
		// one in `Services`' run and two in `App`'s.
		#expect(reads.plansNamedFromWorld == ["App", "App", "Services"])
		#expect(reads.appMockFile(integration) == generatedFileHeader + """
		#if canImport(Clients)
		import Clients
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Services)
		import Services
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            service: Service.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service
		            )
		        }

		        var service: Service.SafeDIOverrides { __safeDI_storage.service }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                service: Service.SafeDIOverrides
		            ) {
		                self.service = service
		            }

		            let service: Service.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Service.__safeDI_Service_mock_51799E6AA5E7B634.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		        let service = Service.__safeDI_mock(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMockPlan_buildsTreeForPlan_whenWorldCannotNameSendableInstantiatorOnCycle(integration: MultiModuleIntegration) async throws {
		// `Service`'s tree builds `B` in a `SendableInstantiator` on the cycle through `A`, which its world does not name
		// (`MockTreeNamesFromWorld.Refusal.sendableCycle`): the plan is computed from the root's tree, and counted.
		let reads = try await planReads(of: [
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": """
				import SafeDI

				@Instantiable
				public final class A: Instantiable {
				    public init(bBuilder: SendableInstantiator<B>) {
				        self.bBuilder = bBuilder
				    }

				    @Instantiated let bBuilder: SendableInstantiator<B>
				}

				@Instantiable
				public final class B: Instantiable {
				    public init(aBuilder: Instantiator<A>) {
				        self.aBuilder = aBuilder
				    }

				    @Instantiated let aBuilder: Instantiator<A>
				}

				@Instantiable(generateMock: .public)
				public final class Service: Instantiable {
				    init(aBuilder: Instantiator<A>) {
				        self.aBuilder = aBuilder
				    }

				    @Instantiated let aBuilder: Instantiator<A>
				}
				""",
			]),
			Self.app(dependencies: ["Services"]),
		], integration: integration)

		#expect(reads.fallbacks == ["Service: public mock plan tree (treeNames)"])
		#expect(reads.plansNamedFromWorld == ["App"])
		#expect(reads.appMockFile(integration) == generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Services)
		import Services
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            service: Service.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service
		            )
		        }

		        var service: Service.SafeDIOverrides { __safeDI_storage.service }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                service: Service.SafeDIOverrides
		            ) {
		                self.service = service
		            }

		            let service: Service.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        _ = Service.__safeDI_Service_mock_51799E6AA5E7B634.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		        let service = Service.__safeDI_mock(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMockPlans_makeOneRecordFactsStorePerModuleWhosePlansAreComputed_whenMockRootsCallingThemGrow(integration: MultiModuleIntegration) async throws {
		// One, two and four mock roots in `App`, each calling the public mocks of `Service` and `Widget`, declared in two other
		// modules: `App`'s run computes each module's plans once, in one store of record facts, however many roots call them.
		var storesMade = [Int]()
		for rootCount in [1, 2, 4] {
			let reads = try await planReads(of: [
				Self.module(named: "Services", declaringPublicMock: "Service"),
				Self.module(named: "Widgets", declaringPublicMock: "Widget"),
				ModuleFixture(name: "App", packageName: "plans", swiftFileContentByFilePath: Dictionary(uniqueKeysWithValues: (0..<rootCount).map { index in
					("Root\(index).swift", """
					import SafeDI
					import Services
					import Widgets

					@Instantiable(generateMock: true)
					public final class Root\(index): Instantiable {
					    public init(service: Service, widget: Widget) {
					        self.service = service
					        self.widget = widget
					    }

					    @Instantiated let service: Service
					    @Instantiated let widget: Widget
					}
					""")
				}), dependencies: ["Services", "Widgets"]),
			], integration: integration)
			storesMade.append(reads.recordFactsStoresMade)
		}

		#expect(storesMade == [2, 2, 2])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The module `App`, whose `Root` has a generated mock that calls `Service`'s public mock, with `files` beside it.
	private static func app(dependencies: [String], files: [String: String] = [:]) -> ModuleFixture {
		ModuleFixture(name: "App", packageName: "plans", swiftFileContentByFilePath: files.merging([
			"Root.swift": """
			import SafeDI
			import Services

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(service: Service) {
			        self.service = service
			    }

			    @Instantiated let service: Service
			}
			""",
		]) { first, _ in first }, dependencies: dependencies)
	}

	/// A module named `moduleName` that declares a public mock of `typeName`, whose initializer is internal, so that a mock in
	/// another module calls the public mock, whose tree builds a `Client` of its own module alone.
	private static func module(named moduleName: String, declaringPublicMock typeName: String) -> ModuleFixture {
		ModuleFixture(name: moduleName, packageName: "plans", swiftFileContentByFilePath: [
			"\(typeName).swift": """
			import SafeDI

			@Instantiable
			public final class \(typeName)Client: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class \(typeName): Instantiable {
			    init(client: \(typeName)Client) {
			        self.client = client
			    }

			    @Instantiated let client: \(typeName)Client
			}
			""",
		])
	}

	/// What a run of `generate` over `modules` reads of the plans of other modules' public mocks.
	private struct PlanReads {
		/// `App`'s generated files, by name.
		let appFiles: [String: String]
		/// Each plan computed from its mock root's tree (`TreeFallback.publicMockPlanTree`), as `<mocked type>: <fallback>`.
		let fallbacks: [String]
		/// The run of each module whose generator over another module's declarations named a plan's mock root from its world
		/// (`GenerationWork.Step.namingMockRoots`), sorted.
		let plansNamedFromWorld: [String]
		/// The record-facts stores the run made for runs that no module store serves
		/// (`GenerationWork.Step.makingRecordFactsStoreOfARun`).
		let recordFactsStoresMade: Int

		/// `App`'s file that holds `Root`'s mock under `integration`.
		func appMockFile(_ integration: MultiModuleIntegration) -> String? {
			switch integration {
			case .moduleInfo:
				appFiles["App.swift"]
			case .swiftPackagePlugin:
				appFiles["Root+SafeDIMock.swift"]
			}
		}
	}

	/// Runs `generate` over `modules` under `integration`, where every module computes the plan of each public mock its mocks
	/// call: module info's stored plans are dropped, and the SwiftPM plugin's flow stores none.
	private mutating func planReads(of modules: [ModuleFixture], integration: MultiModuleIntegration) async throws -> PlanReads {
		let (fallbackStream, fallbackContinuation) = AsyncStream.makeStream(of: String.self)
		let (namingStream, namingContinuation) = AsyncStream.makeStream(of: String.self)
		let (storeStream, storeContinuation) = AsyncStream.makeStream(of: Int.self)
		var output: MultiModuleTestOutput?
		try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { root, fallback in
			if case .publicMockPlanTree = fallback {
				fallbackContinuation.yield("\(root): \(fallback.description)")
			}
		}) {
			try await GenerationWork.$observer.withValue(TaskLocalFunction { work in
				if work.step == .namingMockRoots, let run = GenerationLayerObservation.runOfOtherModulesGenerator {
					for _ in 0..<work.elementCount {
						namingContinuation.yield(run.moduleName ?? "")
					}
				} else if work.step == .makingRecordFactsStoreOfARun {
					storeContinuation.yield(work.elementCount)
				}
			}) {
				output = try await executeSafeDIToolMultiModuleTest(
					modules: modules,
					integration: integration,
					// Module info carries the plans each module's run computed, which a module above reads rather than computes.
					discardsStoredSeamSignatures: integration == .moduleInfo,
					filesToDelete: &filesToDelete,
				)
			}
		}
		fallbackContinuation.finish()
		namingContinuation.finish()
		storeContinuation.finish()
		var fallbacks = [String]()
		for await fallback in fallbackStream {
			fallbacks.append(fallback)
		}
		var plansNamedFromWorld = [String]()
		for await run in namingStream {
			plansNamedFromWorld.append(run)
		}
		var recordFactsStoresMade = 0
		for await storeCount in storeStream {
			recordFactsStoresMade += storeCount
		}
		return PlanReads(appFiles: output?.modules["App"]?.generatedFiles ?? [:], fallbacks: fallbacks, plansNamedFromWorld: plansNamedFromWorld.sorted(), recordFactsStoresMade: recordFactsStoresMade)
	}
}
