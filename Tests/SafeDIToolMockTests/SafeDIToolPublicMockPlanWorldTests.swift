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
import Synchronization
import Testing
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A module whose mock calls another module's public mock and reads no plan of it that module's run stored computes the
/// plan itself, over the declaring module's declarations (`DependencyTreeGenerator.computePublicMockPlans(ofOwnTypes:declaredBy:into:)`): it
/// promotes the mock's root and reads the plan from facts worked out once for the run, its builders from the one world
/// the run's mocks with a place share. Each test runs under both integrations that compute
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_readsPlanFromFacts_whenAnotherModuleComputesPlanOfPublicMockThatBuildsOnlyTypes(integration: MultiModuleIntegration) async throws {
		// `Service`'s initializer is internal, so `Root`'s mock calls `Service`'s public mock, whose tree builds `Client` alone:
		// the plan is read from the run's facts, and no world is built for it.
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
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_51799E6AA5E7B634.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_readsBuildersFromFacts_whenPublicMocksRootHoldsHole(integration: MultiModuleIntegration) async throws {
		// Nothing `Services` sees fulfills `Api`, so `Service`'s public mock takes a builder for its hole, on its root: the
		// plan is read from the run's facts, and the builder from the world its mocks share, as the tree shapes it.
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
		        func __safeDI_apiBuilder() -> Service.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		            .init(api: { _ in LiveApi() })
		        }
		        func __safeDI_service(safeDIBuilder: ((@escaping () -> any Api) -> Service)?) -> Service {
		            _ = Service.__safeDI_Service_mock_F91541E3071A6041.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return if let safeDIBuilder { safeDIBuilder({ if let apiBuilder { apiBuilder() } else { LiveApi() } }) } else { Service.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder()) }
		        }
		        let service: Service = __safeDI_service(safeDIBuilder: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_readsPlanFromFacts_whenPublicMocksTreeCallsAnotherModulesPublicMock(integration: MultiModuleIntegration) async throws {
		// `Services` cannot call `Client`'s internal initializer, so `Service`'s public mock calls `Client`'s, a call that fills
		// no builder and passes none up: `Service`'s plan is read from the run's facts, as is `Client`'s, which `Services`
		// computes in turn.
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
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_51799E6AA5E7B634.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_readsPlanFromFacts_whenPublicMocksTreeCallsPublicMockThatReceivesValueOnlyIfAvailable(integration: MultiModuleIntegration) async throws {
		// `Client`'s public mock takes `theme` only if available, which `Service`'s call of it passes: the facts hold what a
		// call passes only if available, so `Service`'s plan is read from them, as a leaf call's is.
		let reads = try await planReads(of: [
			ModuleFixture(name: "Clients", packageName: "plans", swiftFileContentByFilePath: [
				"Client.swift": """
				import SafeDI

				public final class Theme {}

				@Instantiable(generateMock: .public)
				public final class Client: Instantiable {
				    init(theme: Theme?) {
				        self.theme = theme
				    }

				    @Received(onlyIfAvailable: true) let theme: Theme?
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
		            service: Service.SafeDIOverrides = .init(),
		            theme: Theme? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service
		            )
		            self.theme = theme
		        }

		        var service: Service.SafeDIOverrides { __safeDI_storage.service }
		        let theme: Theme?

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
		        let theme: Theme? = safeDIOverrides.theme
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_733E77EBD3C0468D.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(theme: theme, safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_readsPlanFromFacts_whenPublicMocksTreeCallsPublicMockThatReceivesValueOnlyIfAvailableBesideSendableWrapper(integration: MultiModuleIntegration) async throws {
		// `Client`'s public mock takes `theme` only if available, and `Service`'s tree holds a `SendableInstantiator`, inside
		// whose `@Sendable` function a call may read it: the facts tell which calls omit `theme`, as the module's own run
		// does, so the plan is read from them.
		let reads = try await planReads(of: [
			ModuleFixture(name: "Clients", packageName: "plans", swiftFileContentByFilePath: [
				"Client.swift": """
				import SafeDI

				public final class Theme {}

				@Instantiable(generateMock: .public)
				public final class Client: Instantiable {
				    init(theme: Theme?) {
				        self.theme = theme
				    }

				    @Received(onlyIfAvailable: true) let theme: Theme?
				}
				""",
			]),
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": """
				import Clients
				import SafeDI

				@Instantiable
				public final class Gizmo: Instantiable {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public final class Service: Instantiable {
				    init(client: Client, gizmoBuilder: SendableInstantiator<Gizmo>) {
				        self.client = client
				        self.gizmoBuilder = gizmoBuilder
				    }

				    @Instantiated let client: Client
				    @Instantiated let gizmoBuilder: SendableInstantiator<Gizmo>
				}
				""",
			], dependencies: ["Clients"]),
			Self.app(dependencies: ["Clients", "Services"]),
		], integration: integration)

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
		            service: Service.SafeDIOverrides = .init(),
		            theme: Theme? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service
		            )
		            self.theme = theme
		        }

		        var service: Service.SafeDIOverrides { __safeDI_storage.service }
		        let theme: Theme?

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
		        let theme: Theme? = safeDIOverrides.theme
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_733E77EBD3C0468D.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(theme: theme, safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_readsPlanFromFacts_whenSendableInstantiatorIsOnCycleNoReadOfPathReaches(integration: MultiModuleIntegration) async throws {
		// `Service`'s tree builds `B` in a `SendableInstantiator` on the cycle through `A`. No name depends on which path
		// reached a declaration, so the facts give the plan.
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
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_51799E6AA5E7B634.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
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

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_readsPlanFromFacts_whenSendableInstantiatorOnCycleIsAboveDependencyNoHoleCanBuild(integration: MultiModuleIntegration) async throws {
		// `Service`'s tree builds `B` in a `SendableInstantiator` on the cycle through `A`, and `B` instantiates a closure only
		// if available, which nothing fulfills and whose spelling no hole can build (`canBeHole`), so the tree binds it to
		// `nil`. `B` is also on a cycle through `C` that passes no `Sendable` wrapper, but every path to `B` enters through
		// `A`'s `SendableInstantiator`, so the binding is inside a `@Sendable` function on each. The mock takes no builder for
		// it, so the facts give the plan.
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
				    public init(aBuilder: Instantiator<A>, cBuilder: Instantiator<C>, makeIdentifier: (() -> String)?) {
				        self.aBuilder = aBuilder
				        self.cBuilder = cBuilder
				        self.makeIdentifier = makeIdentifier
				    }

				    @Instantiated let aBuilder: Instantiator<A>
				    @Instantiated let cBuilder: Instantiator<C>
				    @Instantiated(onlyIfAvailable: true) let makeIdentifier: (() -> String)?
				}

				@Instantiable
				public final class C: Instantiable {
				    public init(bBuilder: Instantiator<B>) {
				        self.bBuilder = bBuilder
				    }

				    @Instantiated let bBuilder: Instantiator<B>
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
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_51799E6AA5E7B634.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_readsBuildersFromFacts_whenHoleIsDeepInChildsTree(integration: MultiModuleIntegration) async throws {
		// `Child`, which `Service` builds, instantiates `Api`, which nothing `Services` sees fulfills: the site is beneath the
		// root, on `Child`'s level, and the facts read its builder.
		let reads = try await planReads(of: [
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": """
				import SafeDI

				public protocol Api {}

				@Instantiable
				public final class Child: Instantiable {
				    public init(api: any Api) {
				        self.api = api
				    }

				    @Instantiated let api: any Api
				}

				@Instantiable(generateMock: .public)
				public final class Service: Instantiable {
				    init(child: Child) {
				        self.child = child
				    }

				    @Instantiated let child: Child
				}
				""",
			]),
			Self.app(dependencies: ["Services"], files: [
				"LiveApi.swift": Self.liveApi,
			]),
		], integration: integration)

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
		        apiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_apiBuilder() -> Service.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		            .init(child: { _ in __safeDI_child() })
		        }
		        func __safeDI_child() -> Service.SafeDIMockScope_Api.Child_Scope.__safeDI_Builder<any Api> {
		            .init(api: { _ in LiveApi() })
		        }
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_1764C7DE0ED9841F.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_readsBuildersFromFacts_whenFillReadsValueOfRootLevel(integration: MultiModuleIntegration) async throws {
		// `Service` receives `token`, which its mock promotes to its root, and `LiveApi`, which fills `Service`'s hole in `App`,
		// receives it: the place's payload carries the root level's `token`, which the facts read as the tree does.
		let reads = try await planReads(of: [
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": """
				import SafeDI

				public protocol Api {}

				@Instantiable
				public final class Token: Instantiable {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public final class Service: Instantiable {
				    init(token: Token, api: any Api) {
				        self.token = token
				        self.api = api
				    }

				    @Received let token: Token
				    @Instantiated let api: any Api
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "plans", swiftFileContentByFilePath: [
				"LiveApi.swift": """
				import SafeDI
				import Services

				@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
				public final class LiveApi: Api, Instantiable {
				    public init(token: Token) {
				        self.token = token
				    }

				    @Received let token: Token
				}
				""",
				"Root.swift": """
				import SafeDI
				import Services

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(token: Token, service: Service) {
				        self.token = token
				        self.service = service
				    }

				    @Instantiated let token: Token
				    @Instantiated let service: Service
				}
				""",
			], dependencies: ["Services"]),
		], integration: integration)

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
		            token: (() -> Token)? = nil,
		            service: Service.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                service: service
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var service: Service.SafeDIOverrides { __safeDI_storage.service }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                service: Service.SafeDIOverrides
		            ) {
		                self.token = token
		                self.service = service
		            }

		            let token: (() -> Token)?
		            let service: Service.SafeDIOverrides
		        }
		    }

		    static func mock(
		        apiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        func __safeDI_apiBuilder() -> Service.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		            .init(api: { values in LiveApi(token: values.token) })
		        }
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_95363C29B9423428.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), token: token, safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(token: token, service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_readsBuildersNamedApartFromFacts_whenPromotedParameterTakesBuildersLabel(integration: MultiModuleIntegration) async throws {
		// `Service` receives a `Gizmo` labeled `apiBuilder`, which its mock promotes and takes as `apiBuilder: Gizmo? = nil`:
		// the builder of the hole, shaped first as `apiBuilder`, is named apart from that parameter, as the tree names it.
		let reads = try await planReads(of: [
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": """
				import SafeDI

				public protocol Api {}

				@Instantiable
				public final class Gizmo: Instantiable {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public final class Service: Instantiable {
				    init(apiBuilder: Gizmo, api: any Api) {
				        self.apiBuilder = apiBuilder
				        self.api = api
				    }

				    @Received let apiBuilder: Gizmo
				    @Instantiated let api: any Api
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "plans", swiftFileContentByFilePath: [
				"LiveApi.swift": Self.liveApi,
				"Root.swift": """
				import SafeDI
				import Services

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(apiBuilder: Gizmo, service: Service) {
				        self.apiBuilder = apiBuilder
				        self.service = service
				    }

				    @Instantiated let apiBuilder: Gizmo
				    @Instantiated let service: Service
				}
				""",
			], dependencies: ["Services"]),
		], integration: integration)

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
		            apiBuilder: (() -> Gizmo)? = nil,
		            service: Service.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                apiBuilder: apiBuilder,
		                service: service
		            )
		        }

		        var apiBuilder: (() -> Gizmo)? { __safeDI_storage.apiBuilder }
		        var service: Service.SafeDIOverrides { __safeDI_storage.service }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                apiBuilder: (() -> Gizmo)?,
		                service: Service.SafeDIOverrides
		            ) {
		                self.apiBuilder = apiBuilder
		                self.service = service
		            }

		            let apiBuilder: (() -> Gizmo)?
		            let service: Service.SafeDIOverrides
		        }
		    }

		    static func mock(
		        apiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_apiBuilder_ = apiBuilder
		        let apiBuilder = if let safeDIBuilder = safeDIOverrides.apiBuilder { safeDIBuilder() } else { Gizmo() }
		        func __safeDI_apiBuilder__() -> Service.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		            .init(api: { values in LiveApi() })
		        }
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_B423D6D1FAA9F21F.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(apiBuilder_: __safeDI_apiBuilder_.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder__(), apiBuilder: apiBuilder, safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(apiBuilder: apiBuilder, service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_readsBuildersFromFacts_whenHoleIsBesideCycle(integration: MultiModuleIntegration) async throws {
		// `Service`'s tree closes the cycle through `A` and `B` beside its hole, whose site the facts read beside a cycle as the
		// tree does: the plan's builders are read from the run's joined world with no tree.
		let reads = try await planReads(of: [
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": """
				import SafeDI

				public protocol Api {}

				@Instantiable
				public final class A: Instantiable {
				    public init(bBuilder: Instantiator<B>) {
				        self.bBuilder = bBuilder
				    }

				    @Instantiated let bBuilder: Instantiator<B>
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
				    init(a: A, api: any Api) {
				        self.a = a
				        self.api = api
				    }

				    @Instantiated let a: A
				    @Instantiated let api: any Api
				}
				""",
			]),
			Self.app(dependencies: ["Services"], files: [
				"LiveApi.swift": Self.liveApi,
			]),
		], integration: integration)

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
		        apiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_apiBuilder() -> Service.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		            .init(api: { values in LiveApi() })
		        }
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_8F6A9F5D0ADC7195.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_readsBuildersFromFacts_whenHoleIsBesideTypeThatReceivesInstantiator(integration: MultiModuleIntegration) async throws {
		// `User` receives the `Instantiator<Child>` `Service` builds beside its hole: the facts read the hole's site there as the
		// tree does, so the plan's builders are read from the run's joined world with no tree.
		let reads = try await planReads(of: [
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": """
				import SafeDI

				public protocol Api {}

				@Instantiable
				public final class Child: Instantiable {
				    public init() {}
				}

				@Instantiable
				public final class User: Instantiable {
				    public init(childBuilder: Instantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Received let childBuilder: Instantiator<Child>
				}

				@Instantiable(generateMock: .public)
				public final class Service: Instantiable {
				    init(childBuilder: Instantiator<Child>, user: User, api: any Api) {
				        self.childBuilder = childBuilder
				        self.user = user
				        self.api = api
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				    @Instantiated let user: User
				    @Instantiated let api: any Api
				}
				""",
			]),
			Self.app(dependencies: ["Services"], files: [
				"LiveApi.swift": Self.liveApi,
			]),
		], integration: integration)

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
		        apiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_apiBuilder() -> Service.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		            .init(api: { values in LiveApi() })
		        }
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_BAB8B859BD0EC4D5.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_readsBuildersFromFacts_whenBuilderClosesCycleBackToHolesOwner(integration: MultiModuleIntegration) async throws {
		// `Part`’s `stepBuilder` builds a `Step` whose `partBuilder` closes the cycle back on `Part`, which holds the hole
		// `api`: the tree carries the hole’s place through those builders, and the facts read it there as the tree does, so
		// the plan’s builders are read from the run’s joined world with no tree.
		let reads = try await planReads(of: [
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": """
				import SafeDI

				public protocol Api {}

				@Instantiable
				public final class Part: Instantiable {
				    public init(stepBuilder: Instantiator<Step>, api: any Api) {
				        self.stepBuilder = stepBuilder
				        self.api = api
				    }

				    @Instantiated let stepBuilder: Instantiator<Step>
				    @Instantiated let api: any Api
				}

				@Instantiable
				public final class Step: Instantiable {
				    public init(partBuilder: Instantiator<Part>) {
				        self.partBuilder = partBuilder
				    }

				    @Instantiated let partBuilder: Instantiator<Part>
				}

				@Instantiable(generateMock: .public)
				public final class Service: Instantiable {
				    init(part: Part) {
				        self.part = part
				    }

				    @Instantiated let part: Part
				}
				""",
			]),
			Self.app(dependencies: ["Services"], files: [
				"LiveApi.swift": Self.liveApi,
			]),
		], integration: integration)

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
		        apiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_apiBuilder() -> Service.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		            .init(part: { _ in __safeDI_part() })
		        }
		        func __safeDI_part() -> Service.SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<any Api> {
		            .init(stepBuilder: { _ in __safeDI_stepBuilder() }, api: { values in LiveApi() })
		        }
		        func __safeDI_stepBuilder() -> Service.SafeDIMockScope_Api.Step_Scope.__safeDI_Builder<any Api> {
		            .init(partBuilder: { _ in __safeDI_part() })
		        }
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_E57A32A93994A6E9.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_readsBuildersFromFacts_whenHoleSitsInLoopMemberEveryReceiverReceivesOnlyIfAvailable(integration: MultiModuleIntegration) async throws {
		// `A`, which holds the hole `api`, receives `bBuilder` only if available, and `B` receives `aBuilder`: inside `Flow`’s
		// loop the hole’s builder takes `bBuilder` in the optional form the tree gives `A`’s level, which the facts read from
		// their receives, so the plan’s builders are read from the run’s joined world with no tree and match `Service`’s own mock.
		let reads = try await planReads(of: [
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": """
				import SafeDI

				public protocol Api {}

				@Instantiable
				public final class Mark: Instantiable {
				    public init() {}
				}

				@Instantiable
				public final class A: Instantiable {
				    public init(mark: Mark, bBuilder: Instantiator<B>?, api: any Api) {
				        self.mark = mark
				        self.bBuilder = bBuilder
				        self.api = api
				    }

				    @Instantiated let mark: Mark
				    @Received(onlyIfAvailable: true) let bBuilder: Instantiator<B>?
				    @Instantiated let api: any Api
				}

				@Instantiable
				public final class B: Instantiable {
				    public init(aBuilder: Instantiator<A>) {
				        self.aBuilder = aBuilder
				    }

				    @Received let aBuilder: Instantiator<A>
				}

				@Instantiable
				public final class Flow: Instantiable {
				    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
				        self.aBuilder = aBuilder
				        self.bBuilder = bBuilder
				    }

				    @Instantiated let aBuilder: Instantiator<A>
				    @Instantiated let bBuilder: Instantiator<B>
				}

				@Instantiable(generateMock: .public)
				public final class Service: Instantiable {
				    init(flow: Flow, a: A) {
				        self.flow = flow
				        self.a = a
				    }

				    @Instantiated let flow: Flow
				    @Instantiated let a: A
				}
				""",
			]),
			Self.app(dependencies: ["Services"], files: [
				"LiveApi.swift": """
				import SafeDI
				import Services

				@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
				public final class LiveApi: Api, Instantiable {
				    public init(bBuilder: Instantiator<B>?, mark: Mark) {
				        self.bBuilder = bBuilder
				        self.mark = mark
				    }

				    @Received(onlyIfAvailable: true) let bBuilder: Instantiator<B>?
				    @Received let mark: Mark
				}
				""",
			]),
		], integration: integration)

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
		            service: Service.SafeDIOverrides = .init(),
		            bBuilder: Instantiator<B>? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service
		            )
		            self.bBuilder = bBuilder
		        }

		        var service: Service.SafeDIOverrides { __safeDI_storage.service }
		        let bBuilder: Instantiator<B>?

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
		        apiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let bBuilder: Instantiator<B>? = safeDIOverrides.bBuilder
		        func __safeDI_apiBuilder() -> Service.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		            .init(flow: { values in __safeDI_flow() }, a: { values in __safeDI_aBuilder() })
		        }
		        func __safeDI_flow() -> Service.SafeDIMockScope_Api.Flow_Scope.__safeDI_Builder<any Api> {
		            .init(aBuilder: { _ in __safeDI_aBuilder() })
		        }
		        func __safeDI_aBuilder() -> Service.SafeDIMockScope_Api.A_Scope.__safeDI_Builder<any Api> {
		            .init(api: { values in LiveApi(bBuilder: values.bBuilder, mark: values.mark) })
		        }
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_181568B8BE832CB7.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), bBuilder: bBuilder, safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_namesPlanFromWorld_whenHoleIsBesideCallOfAnotherModulesPublicMock(integration: MultiModuleIntegration) async throws {
		// `Service`'s tree calls `Client`'s public mock beside its hole, a call that passes no builder up and fills none: the
		// calls piece reads it, so the holes piece is asked, and the plan's builders are read from the run's joined world.
		// `Client`'s mock takes no builder, so its plan is read from the facts.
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

				public protocol Api {}

				@Instantiable(generateMock: .public)
				public final class Service: Instantiable {
				    init(client: Client, api: any Api) {
				        self.client = client
				        self.api = api
				    }

				    @Instantiated let client: Client
				    @Instantiated let api: any Api
				}
				""",
			], dependencies: ["Clients"]),
			Self.app(dependencies: ["Clients", "Services"], files: [
				"LiveApi.swift": Self.liveApi,
			]),
		], integration: integration)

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
		        apiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_apiBuilder() -> Service.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		            .init(api: { values in LiveApi() })
		        }
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_447333271701BA8F.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_namesPlanFromWorld_whenPublicMocksTreeCallsPublicMockThatTakesBuilder(integration: MultiModuleIntegration) async throws {
		// `Service`'s tree calls `Client`'s public mock and fills its place with `Services`' `LiveApi`: it takes no builder
		// itself, so its plan is read from the facts, and `Client`'s, which takes one, is named from its world in each run
		// that computes it.
		let reads = try await planReads(of: [
			Self.clientsWithHole,
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": Self.serviceCallingClient,
				"LiveApi.swift": """
				import Clients
				import SafeDI

				@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
				public final class LiveApi: Api, Instantiable {
				    public init() {}
				}
				""",
			], dependencies: ["Clients"]),
			Self.app(dependencies: ["Clients", "Services"]),
		], integration: integration)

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
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_BEDDA3C65C73F485.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_namesPlanFromWorld_whenPublicMocksTreePassesUpPlaceOfAnotherModulesPublicMock(integration: MultiModuleIntegration) async throws {
		// `Services` sees nothing that fills `Client`'s place, so `Service`'s call of `Client`'s public mock passes it up to a
		// builder of `Service`'s own, which the holes piece reads beside `Service`'s own sites, so the plan's builders are read from the run's joined world.
		let reads = try await planReads(of: [
			Self.clientsWithHole,
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": Self.serviceCallingClient,
			], dependencies: ["Clients"]),
			Self.app(dependencies: ["Clients", "Services"], files: [
				"LiveApi.swift": """
				import Clients
				import SafeDI

				@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
				public final class LiveApi: Api, Instantiable {
				    public init() {}
				}
				""",
			]),
		], integration: integration)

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
		        apiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_apiBuilder() -> Service.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		            .init(client: { _ in __safeDI_client() })
		        }
		        func __safeDI_client() -> Client.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		            .init(api: { _ in LiveApi() })
		        }
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_5DCF63EE3BE345EB.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMockPlan_reportsDeclarationCallersCannotSee_whenCallersViewBindsHoleSiteApart() async {
		// `Mid` reads `Gizmo`'s declaration from a directory its `#SafeDIConfiguration` adds, which the modules that call
		// `Screen`'s public mock cannot see, so `Mid` computes the plan over their view too. There `Gizmo` is a hole, and
		// `Settings`, which `Screen` receives a builder of, receives `gizmo: Widget`, so the mock would bind the hole's site
		// apart from its label: the callers have no plan of the mock, which differs from `Mid`'s own, so `Mid` reports the
		// declaration its callers cannot see, and no plan keeps a tree. Only the SwiftPM plugin's target graph places a
		// directory's declarations in no module, so the test runs under that integration alone.
		await assertThrowsMultiModuleError(inModule: "Mid", diagnostics: { fixtures in
			"""
			\(NormalizedFilePath(fixtures["Mid"]!.compilerPath(of: "Screen.swift")).path):4:29: error: SafeDI cannot generate the public mock of `Screen`: its signature depends on `Gizmo`, which is declared in a directory this module’s `#SafeDIConfiguration` adds, and the modules that call the mock cannot see that declaration, so their calls would not match the mock. Declare `Gizmo` in a file of this module, or of a module it depends on.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Vendor", packageName: "vendor", swiftFileContent: [
						"""
						import SafeDI

						@Instantiable
						public final class Gizmo: Instantiable {
						    public init() {}
						}
						""",
					], isCheckoutPackage: true),
					ModuleFixture(
						name: "Mid",
						packageName: "mid",
						swiftFileContentByFilePath: [
							"Screen.swift": """
							import SafeDI
							import Vendor

							@Instantiable(generateMock: .public)
							public final class Screen: Instantiable {
							    public init(settingsBuilder: Instantiator<Settings>, gizmo: Gizmo) {
							        fatalError("SafeDI doesn't inspect the initializer body")
							    }

							    @Received public let settingsBuilder: Instantiator<Settings>
							    @Instantiated public let gizmo: Gizmo
							}
							""",
							"Settings.swift": """
							import SafeDI

							@Instantiable
							public final class Settings: Instantiable {
							    public init(gizmo: Widget) {
							        fatalError("SafeDI doesn't inspect the initializer body")
							    }

							    @Received public let gizmo: Widget
							}

							@Instantiable
							public final class Widget: Instantiable {
							    public init() {}
							}
							""",
							"SafeDIConfiguration.swift": "#SafeDIConfiguration(additionalDirectoriesToInclude: [\"$FIXTURE_ROOT/checkouts/vendor/Sources/Vendor\"])",
						],
						dependencies: ["Vendor"],
					),
				],
				integration: .swiftPackagePlugin,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_namesPlanFromWorld_whenPublicMocksTreeCallsPublicMockBeneathCycle(integration: MultiModuleIntegration) async throws {
		// `Service`'s tree builds `LoopA` and `LoopB`, each through a builder of the other, and `LoopB` calls `Client`'s public
		// mock, beside `Service`'s hole: the call passes no builder up, so it presents nothing beneath the cycle either, the
		// calls piece reads it, and the plan's builders are read from the run's joined world.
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

				public protocol Api {}

				@Instantiable(generateMock: .public)
				public final class Service: Instantiable {
				    init(loopA: LoopA, api: any Api) {
				        self.loopA = loopA
				        self.api = api
				    }

				    @Instantiated let loopA: LoopA
				    @Instantiated let api: any Api
				}

				@Instantiable
				public final class LoopA: Instantiable {
				    public init(loopBBuilder: Instantiator<LoopB>) {
				        self.loopBBuilder = loopBBuilder
				    }

				    @Instantiated let loopBBuilder: Instantiator<LoopB>
				}

				@Instantiable
				public final class LoopB: Instantiable {
				    public init(client: Client, loopABuilder: Instantiator<LoopA>) {
				        self.client = client
				        self.loopABuilder = loopABuilder
				    }

				    @Instantiated let client: Client
				    @Instantiated let loopABuilder: Instantiator<LoopA>
				}
				""",
			], dependencies: ["Clients"]),
			Self.app(dependencies: ["Clients", "Services"], files: ["LiveApi.swift": Self.liveApi]),
		], integration: integration)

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
		        apiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_apiBuilder() -> Service.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		            .init(api: { values in LiveApi() })
		        }
		        func __safeDI_service(safeDIOverrides: Service.SafeDIOverrides) -> Service {
		            _ = Service.__safeDI_Service_mock_DCF4F9A2F0C62A81.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		            return Service.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder(), safeDIOverrides: safeDIOverrides)
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMockPlan_readsFills_whenFillOfPublicMocksCallHoldsLoopOfBuilders() async throws {
		// `Service`'s tree fills `Client`'s place with `LiveApi`, which builds `LoopA` and `LoopB`, each through a builder of
		// the other: the fills piece reads the fill's tree, whose walk meets each member once, and neither piece declines.
		try await generateComputingPlans(of: Self.modulesWhoseServiceFillsClient(liveApiBody: """
		    init(loopABuilder: Instantiator<LoopA>, loopBBuilder: Instantiator<LoopB>) {
		        self.loopABuilder = loopABuilder
		        self.loopBBuilder = loopBBuilder
		    }

		    @Instantiated let loopABuilder: Instantiator<LoopA>
		    @Instantiated let loopBBuilder: Instantiator<LoopB>
		""", besideLiveApi: """
		@Instantiable
		public final class LoopA: Instantiable {
		    public init(loopBBuilder: Instantiator<LoopB>) {
		        self.loopBBuilder = loopBBuilder
		    }

		    @Received let loopBBuilder: Instantiator<LoopB>
		}

		@Instantiable
		public final class LoopB: Instantiable {
		    public init(loopABuilder: Instantiator<LoopA>) {
		        self.loopABuilder = loopABuilder
		    }

		    @Received let loopABuilder: Instantiator<LoopA>
		}
		"""))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMockPlan_readsFills_whenFillOfPublicMocksCallBuildsType() async throws {
		// `Service`'s tree fills `Client`'s place with `LiveApi`, which builds `Gadget`: the fills piece reads the fill's tree,
		// which holds no call and no cycle, and the calls piece reads the call, so neither declines.
		try await generateComputingPlans(of: Self.modulesWhoseServiceFillsClient(liveApiBody: """
		    init(gadget: Gadget) {
		        self.gadget = gadget
		    }

		    @Instantiated let gadget: Gadget
		""", besideLiveApi: """
		@Instantiable
		public final class Gadget: Instantiable {
		    public init() {}
		}
		"""))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMockPlan_namesPlanFromWorld_whenFillOfPublicMocksCallHoldsCallBesideOwnSite() async throws {
		// `Service`'s tree fills `Client`'s place with `LiveApi`, which builds `Gadget` through `Gadget`'s public mock, and
		// holds a site of its own, `widget`: the call inside the fill is read as any other call, and the fill's own places as
		// own sites, so the builders of `Service`'s plan are read from the run's joined world.
		try await generateComputingPlans(of: [
			Self.module(named: "Gadgets", declaringPublicMock: "Gadget"),
			Self.clientsWithHole,
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": """
				import Clients
				import SafeDI

				public protocol Widget {}

				@Instantiable(generateMock: .public)
				public final class Service: Instantiable {
				    init(client: Client, widget: any Widget) {
				        self.client = client
				        self.widget = widget
				    }

				    @Instantiated let client: Client
				    @Instantiated let widget: any Widget
				}
				""",
				"LiveApi.swift": """
				import Clients
				import Gadgets
				import SafeDI

				@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
				public final class LiveApi: Api, Instantiable {
				    init(gadget: Gadget) {
				        self.gadget = gadget
				    }

				    @Instantiated let gadget: Gadget
				}
				""",
			], dependencies: ["Gadgets", "Clients"]),
			Self.app(dependencies: ["Gadgets", "Clients", "Services"]),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesPublicMock_whenDirectoryItsCallersCannotSeeDeclaresPublicMockWithPlace() async throws {
		// `Services`' configuration adds `Vendor`, so its run compares `Service`'s plan with the one its callers compute, who
		// don't see `Gizmo`. Each number the types they read from 0 (`TypeFactsModuleTables`), and `Gizmo` takes a number in
		// the module's alone: a comparison that reads one numbering with the other's tables ends in an index out of range.
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "Vendor", packageName: "vendor", swiftFileContent: ["""
			import SafeDI

			public protocol Motor {}

			@Instantiable(generateMock: .public)
			public final class Gizmo: Instantiable {
			    public init(motor: any Motor) {
			        self.motor = motor
			    }

			    @Instantiated let motor: any Motor
			}
			"""], isCheckoutPackage: true),
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": """
				import SafeDI

				public protocol Api {}
				public protocol Store {}

				@Instantiable
				public final class Reader: Instantiable {
				    public init(store: any Store, serviceBuilder: Instantiator<Service>) {
				        self.store = store
				        self.serviceBuilder = serviceBuilder
				    }

				    @Instantiated let store: any Store
				    @Received let serviceBuilder: Instantiator<Service>
				}

				@Instantiable(generateMock: .public)
				public final class Service: Instantiable {
				    public init(api: any Api, reader: Reader) {
				        self.api = api
				        self.reader = reader
				    }

				    @Instantiated let api: any Api
				    @Instantiated let reader: Reader
				}
				""",
				"SafeDIConfiguration.swift": "#SafeDIConfiguration(additionalDirectoriesToInclude: [\"$FIXTURE_ROOT/checkouts/vendor/Sources/Vendor\"])",
			], dependencies: ["Vendor"]),
		], integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)

		#expect(output.modules["Services"]?.generatedFiles["Service+SafeDIMock.swift"] == generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Service {
		    nonisolated public enum SafeDIMockScope_Api {
		        nonisolated public struct api_Values {}

		        nonisolated public struct serviceBuilder_Values {
		            public let api: any Api
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let api: (api_Values) -> __safeDI_Built
		            public let serviceBuilder: (serviceBuilder_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>

		            public init(api: @escaping (api_Values) -> __safeDI_Built, serviceBuilder: @escaping (serviceBuilder_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>) {
		                self.api = api
		                self.serviceBuilder = serviceBuilder
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                self.init(api: { _ in __safeDI_builder() }, serviceBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    nonisolated public enum SafeDIMockScope_Store {
		        nonisolated public struct reader_Values {
		            public let api: any Api
		            public let serviceBuilder: Instantiator<Service>
		        }

		        nonisolated public struct serviceBuilder_Values {
		            public let api: any Api
		        }

		        nonisolated public enum Reader_Scope {
		            nonisolated public struct store_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let store: (store_Values) -> __safeDI_Built

		                public init(store: @escaping (store_Values) -> __safeDI_Built) {
		                    self.store = store
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(store: { _ in __safeDI_builder() })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let reader: (reader_Values) -> SafeDIMockScope_Store.Reader_Scope.__safeDI_Builder<__safeDI_Built>
		            public let serviceBuilder: (serviceBuilder_Values) -> SafeDIMockScope_Store.__safeDI_Builder<__safeDI_Built>

		            public init(reader: @escaping (reader_Values) -> SafeDIMockScope_Store.Reader_Scope.__safeDI_Builder<__safeDI_Built>, serviceBuilder: @escaping (serviceBuilder_Values) -> SafeDIMockScope_Store.__safeDI_Builder<__safeDI_Built>) {
		                self.reader = reader
		                self.serviceBuilder = serviceBuilder
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                self.init(reader: { _ in .init(__safeDI_noScope: __safeDI_builder) }, serviceBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            serviceBuilder: __safeDI_Services_Service_MockConfiguration = .init(),
		            reader: ((any Store, Instantiator<Service>) -> Reader)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                serviceBuilder: serviceBuilder,
		                reader: reader
		            )
		        }

		        public var serviceBuilder: __safeDI_Services_Service_MockConfiguration { __safeDI_storage.serviceBuilder }
		        public var reader: ((any Store, Instantiator<Service>) -> Reader)? { __safeDI_storage.reader }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                serviceBuilder: __safeDI_Services_Service_MockConfiguration,
		                reader: ((any Store, Instantiator<Service>) -> Reader)?
		            ) {
		                self.serviceBuilder = serviceBuilder
		                self.reader = reader
		            }

		            let serviceBuilder: __safeDI_Services_Service_MockConfiguration
		            let reader: ((any Store, Instantiator<Service>) -> Reader)?
		        }
		    }

		    public static func mock(
		        apiBuilder: @escaping () -> any Api,
		        storeBuilder: @escaping () -> any Store,
		        serviceBuilder: Instantiator<Service>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        Service.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), storeBuilder: .init(__safeDI_noScope: storeBuilder), serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        apiBuilder __safeDI_apiBuilder: Service.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
		        storeBuilder __safeDI_storeBuilder: Service.SafeDIMockScope_Store.__safeDI_Builder<any Store>,
		        serviceBuilder: Instantiator<Service>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values())
		        func __safeDI_reader(serviceBuilder: Instantiator<Service>, up: SafeDIMockScope_Store.Reader_Scope.__safeDI_Builder<any Store>, safeDIBuilder: ((any Store, Instantiator<Service>) -> Reader)?) -> Reader {
		            let store: any Store = up.store(SafeDIMockScope_Store.Reader_Scope.store_Values())
		            return if let safeDIBuilder { safeDIBuilder(store, serviceBuilder) } else { Reader(store: store, serviceBuilder: serviceBuilder) }
		        }
		        func __safeDI_serviceBuilder(serviceBuilder: Instantiator<Service>, up: SafeDIMockScope_Api.__safeDI_Builder<any Api>, up_above: SafeDIMockScope_Store.__safeDI_Builder<any Store>, safeDIOverrides: __safeDI_Services_Service_MockConfiguration) -> Service {
		            let api: any Api = up.api(SafeDIMockScope_Api.api_Values())
		            let reader: Reader = __safeDI_reader(serviceBuilder: serviceBuilder, up: up_above.reader(SafeDIMockScope_Store.reader_Values(api: api, serviceBuilder: serviceBuilder)), safeDIBuilder: safeDIOverrides.reader)
		            return Service.__safeDI_init(api: api, reader: reader, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let __safeDI_storeBuilder_serviceBuilder = __safeDI_storeBuilder.serviceBuilder(SafeDIMockScope_Store.serviceBuilder_Values(api: api))
		        let __safeDI_apiBuilder_serviceBuilder = __safeDI_apiBuilder.serviceBuilder(SafeDIMockScope_Api.serviceBuilder_Values(api: api))
		        func __safeDI_make_serviceBuilder() -> Instantiator<Service> {
		            if let serviceBuilder { serviceBuilder } else { Instantiator<Service> {
		                __safeDI_serviceBuilder(serviceBuilder: __safeDI_make_serviceBuilder(), up: __safeDI_apiBuilder_serviceBuilder, up_above: __safeDI_storeBuilder_serviceBuilder, safeDIOverrides: safeDIOverrides.serviceBuilder)
		            } }
		        }
		        let serviceBuilder = __safeDI_make_serviceBuilder()
		        let reader: Reader = __safeDI_reader(serviceBuilder: serviceBuilder, up: __safeDI_storeBuilder.reader(SafeDIMockScope_Store.reader_Values(api: api, serviceBuilder: serviceBuilder)), safeDIBuilder: safeDIOverrides.reader)
		        return Service(api: api, reader: reader)
		    }
		}

		extension Service {
		    public enum __safeDI_Service_mock_8929915EF998D7F8 {}
		}
		#endif
		""", "Unexpected output \(output.modules["Services"]?.generatedFiles["Service+SafeDIMock.swift"] ?? "")")
	}

	/// `Home` and `Settings` each build `Reader`, whose own mock publishes the place, so the graph over the mocks' facts has
	/// three roots and `Reader` is reached from two of them.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_endsWithEachMocksCode_whenTwoPublicMocksBuildTypeWhoseOwnPublicMockHoldsPlace() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				import SafeDI

				public protocol Api {}

				@Instantiable(generateMock: .public)
				public final class Reader: Instantiable {
				    public init(api: any Api) {
				        self.api = api
				    }

				    @Instantiated let api: any Api
				}
				""",
				"""
				import SafeDI

				@Instantiable(generateMock: .public)
				public final class Home: Instantiable {
				    public init(reader: Reader) {
				        self.reader = reader
				    }

				    @Instantiated let reader: Reader
				}
				""",
				"""
				import SafeDI

				@Instantiable(generateMock: .public)
				public final class Settings: Instantiable {
				    public init(reader: Reader) {
				        self.reader = reader
				    }

				    @Instantiated let reader: Reader
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Home+SafeDIMock.swift"] == generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Home {
		    nonisolated public enum SafeDIMockScope_Api {
		        nonisolated public struct reader_Values {}

		        nonisolated public enum Reader_Scope {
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
		            public let reader: (reader_Values) -> SafeDIMockScope_Api.Reader_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(reader: @escaping (reader_Values) -> SafeDIMockScope_Api.Reader_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.reader = reader
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                self.init(reader: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            reader: ((any Api) -> Reader)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                reader: reader
		            )
		        }

		        public var reader: ((any Api) -> Reader)? { __safeDI_storage.reader }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                reader: ((any Api) -> Reader)?
		            ) {
		                self.reader = reader
		            }

		            let reader: ((any Api) -> Reader)?
		        }
		    }

		    public static func mock(
		        apiBuilder: @escaping () -> any Api,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Home {
		        Home.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        apiBuilder __safeDI_apiBuilder: Home.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Home {
		        func __safeDI_reader(up: SafeDIMockScope_Api.Reader_Scope.__safeDI_Builder<any Api>, safeDIBuilder: ((any Api) -> Reader)?) -> Reader {
		            let api: any Api = up.api(SafeDIMockScope_Api.Reader_Scope.api_Values())
		            return if let safeDIBuilder { safeDIBuilder(api) } else { Reader(api: api) }
		        }
		        let reader: Reader = __safeDI_reader(up: __safeDI_apiBuilder.reader(SafeDIMockScope_Api.reader_Values()), safeDIBuilder: safeDIOverrides.reader)
		        return Home(reader: reader)
		    }
		}

		extension Home {
		    public enum __safeDI_Home_mock_808F24487245B11B {}
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Home+SafeDIMock.swift"] ?? "")")
	}

	// MARK: Private

	/// Runs `generate` over `modules` under module info with its stored plans dropped, so that each module computes the plan
	/// of each public mock its mocks call; a plan its world does not give ends the run with an error.
	private mutating func generateComputingPlans(of modules: [ModuleFixture]) async throws {
		_ = try await executeSafeDIToolMultiModuleTest(
			modules: modules,
			integration: .moduleInfo,
			discardsStoredSeamSignatures: true,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Clients`, `Services`, whose `Service` calls `Client`'s public mock and fills its place with `LiveApi`, whose body is
	/// `liveApiBody`, with `besideLiveApi` in its file, and `App`; `otherModules` come first, and `Services` depends on them.
	private static func modulesWhoseServiceFillsClient(liveApiBody: String, besideLiveApi: String, otherModules: [ModuleFixture] = []) -> [ModuleFixture] {
		otherModules + [
			clientsWithHole,
			ModuleFixture(name: "Services", packageName: "plans", swiftFileContentByFilePath: [
				"Service.swift": serviceCallingClient,
				"LiveApi.swift": """
				import Clients
				import SafeDI
				\(besideLiveApi)

				@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
				public final class LiveApi: Api, Instantiable {
				\(liveApiBody)
				}
				""",
			], dependencies: otherModules.map(\.name) + ["Clients"]),
			app(dependencies: otherModules.map(\.name) + ["Clients", "Services"]),
		]
	}

	/// The module `Clients`, whose `Client` has a public mock with a place of `Api`, which `Clients` sees nothing fill.
	private static let clientsWithHole = ModuleFixture(name: "Clients", packageName: "plans", swiftFileContentByFilePath: [
		"Client.swift": """
		import SafeDI

		public protocol Api {}

		@Instantiable(generateMock: .public)
		public final class Client: Instantiable {
		    init(api: any Api) {
		        self.api = api
		    }

		    @Instantiated let api: any Api
		}
		""",
	])

	/// `Services`' `Service`, whose public mock calls `Client`'s, since `Services` cannot call `Client`'s initializer.
	private static let serviceCallingClient = """
	import Clients
	import SafeDI

	@Instantiable(generateMock: .public)
	public final class Service: Instantiable {
	    init(client: Client) {
	        self.client = client
	    }

	    @Instantiated let client: Client
	}
	"""

	/// `App`'s fulfiller of `Services`' `Api`.
	private static let liveApi = """
	import SafeDI
	import Services

	@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
	public final class LiveApi: Api, Instantiable {
	    public init() {}
	}
	"""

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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func planReads(of modules: [ModuleFixture], integration: MultiModuleIntegration) async throws -> PlanReads {
		let storeCount = ElementCount()
		var output: MultiModuleTestOutput?
		try await GenerationWork.$observer.withValue(TaskLocalFunction { work in
			if work.step == .makingRecordFactsStoreOfARun {
				storeCount.elements.add(work.elementCount, ordering: .relaxed)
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
		return PlanReads(appFiles: output?.modules["App"]?.generatedFiles ?? [:], recordFactsStoresMade: storeCount.elements.load(ordering: .sequentiallyConsistent))
	}
}

/// Elements a step counted, added as they are recorded, with no stream and no lock (see `GenerationWorkCount`).
@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
private final class ElementCount: Sendable {
	let elements = Atomic<Int>(0)
}
