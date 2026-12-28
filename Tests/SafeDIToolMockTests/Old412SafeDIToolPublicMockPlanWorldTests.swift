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
/// promotes the mock's root and reads the plan from the root's world, as the declaring module's run reads the plan of a
/// public mock it leaves with no tree. Each test runs under both integrations that compute
/// plans: module info whose stored plans are dropped, and the SwiftPM plugin's target graph, which stores none.
struct Old412SafeDIToolPublicMockPlanWorldTests: ~Copyable {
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_namesPlanFromWorld_whenPublicMocksTreeCallsAnotherModulesPublicMock(integration: MultiModuleIntegration) async throws {
		// `Services` cannot call `Client`'s internal initializer, so `Service`'s public mock calls `Client`'s, a call that fills
		// no builder and passes none up, whose plan's calls the world gives (`PublicMockPlanCalls`): `Service`'s plan is read
		// from its world with no tree, as is `Client`'s, which `Services` computes in turn.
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

		// `Client`'s plan is read from its world once by each run that computes it, `Services`' and `App`'s, and `Service`'s
		// once by `App`'s.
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_readsPlanFromWorld_whenPublicMocksTreeCallsPublicMockThatReceivesValueOnlyIfAvailable(integration: MultiModuleIntegration) async throws {
		// `Client`'s public mock takes `theme` only if available, which `Service`'s call of it passes: the world reads what a
		// call passes only if available, so `Service`'s plan is read from its world, as a leaf call's is.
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
		        _ = Service.__safeDI_Service_mock_733E77EBD3C0468D.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		        let service = Service.__safeDI_mock(theme: theme, safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_namesPlanFromWorld_whenPublicMocksTreeCallsPublicMockThatReceivesValueOnlyIfAvailableBesideSendableWrapper(integration: MultiModuleIntegration) async throws {
		// `Client`'s public mock takes `theme` only if available, and `Service`'s tree holds a `SendableInstantiator`, inside
		// whose `@Sendable` function a call may read it: the world names the calls that omit `theme`, as the module's own run
		// does, so the plan is named from it and `Root`'s mock is the one the tree gave.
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
		        _ = Service.__safeDI_Service_mock_733E77EBD3C0468D.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		        let service = Service.__safeDI_mock(theme: theme, safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_namesPlanFromWorld_whenSendableInstantiatorIsOnCycleNoReadOfPathReaches(integration: MultiModuleIntegration) async throws {
		// `Service`'s tree builds `B` in a `SendableInstantiator` on the cycle through `A`. No name that reads which path
		// reached a declaration is in the world (`MockTreeNamesFromWorld.Refusal.sendableCycle`), so the world names the
		// plan and nothing falls back to the root's tree.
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_namesPlanFromWorld_whenSendableInstantiatorOnCycleIsAboveDependencyNoHoleCanBuild(integration: MultiModuleIntegration) async throws {
		// `Service`'s tree builds `B` in a `SendableInstantiator` on the cycle through `A`, and `B` instantiates a closure only
		// if available, which nothing fulfills and whose spelling no hole can build (`canBeHole`), so the tree binds it to
		// `nil`. `B` is also on a cycle through `C` that passes no `Sendable` wrapper, but every path to `B` enters through
		// `A`'s `SendableInstantiator`, so the binding is inside a `@Sendable` function on each, and the world names the plan's
		// root (`MockTreeNamesFromWorld.Reach.isOnMixedSendableCycle`). A hole there would not do: a public mock's world names
		// a root beneath whose cycle a hole sits, and the holes piece declines it after (`PublicMockHolesDecline.siteBesideCycle`).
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlan_namesPlanFromWorld_whenPublicMocksTreeFillsPlaceOfAnotherModulesPublicMock(integration: MultiModuleIntegration) async throws {
		// `Service`'s tree calls `Client`'s public mock and fills its place with `Services`' `LiveApi`: the calls piece reads
		// the call, and the fills piece reads the fill, so its plan is named from its world.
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
		        _ = Service.__safeDI_Service_mock_BEDDA3C65C73F485.self\(integration.seamCallComment(type: "Service", declaringModule: "Services"))
		        let service = Service.__safeDI_mock(safeDIOverrides: safeDIOverrides.service)
		        return Root(service: service)
		    }
		}
		#endif
		""", "Unexpected output \(reads.appMockFile(integration) ?? "")")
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func planReads(of modules: [ModuleFixture], integration: MultiModuleIntegration) async throws -> PlanReads {
		// One atomic count per module a run can name, known before the run; a run naming another module counts under
		// `unlistedModule`, which then shows in the list the test compares.
		let unlistedModule = "<a module the fixtures do not name>"
		let namingCounts = Dictionary(uniqueKeysWithValues: (modules.map(\.name) + ["", unlistedModule]).map { ($0, Old412ElementCount()) })
		let storeCount = Old412ElementCount()
		var output: MultiModuleTestOutput?
		try await GenerationWork.$observer.withValue(TaskLocalFunction { work in
			if work.step == .namingMockRoots, let run = GenerationLayerObservation.runOfOtherModulesGenerator {
				(namingCounts[run.moduleName ?? ""] ?? namingCounts[unlistedModule])?.elements.add(work.elementCount, ordering: .relaxed)
			} else if work.step == .makingRecordFactsStoreOfARun {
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
		var plansNamedFromWorld = [String]()
		for (moduleName, count) in namingCounts {
			plansNamedFromWorld += Array(repeating: moduleName, count: count.elements.load(ordering: .sequentiallyConsistent))
		}
		return PlanReads(appFiles: output?.modules["App"]?.generatedFiles ?? [:], plansNamedFromWorld: plansNamedFromWorld.sorted(), recordFactsStoresMade: storeCount.elements.load(ordering: .sequentiallyConsistent))
	}
}

/// Elements a step counted, added as they are recorded, with no stream and no lock (see `GenerationWorkCount`).
@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
private final class Old412ElementCount: Sendable {
	let elements = Atomic<Int>(0)
}
