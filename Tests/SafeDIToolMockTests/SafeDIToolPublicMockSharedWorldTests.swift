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

/// The one world a module's public mocks with places of their own share (`PublicMockPlacesWorld`): how it grows with the
/// mocks, the types they share, and loops of mocks, and that a mock reads of it only what the mock itself writes.
struct SafeDIToolPublicMockSharedWorldTests: ~Copyable {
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_holdsEachSharedTypeOnce_whenPublicMocksAboveSharedTypesDouble() async throws {
		// Each mock holds the first of eight types, the last of which holds a place: the types and their places are held once,
		// and a mock adds its own body and its own place alone.
		var bodiesByMockCount = [Int: Int]()
		for mockCount in [2, 4, 8, 16] {
			let types = (0..<8).map { Self.type("Link\($0)", isMocked: false, builds: $0 < 7 ? ["Link\($0 + 1)"] : []) }
			bodiesByMockCount[mockCount] = try await work(of: types + (0..<mockCount).map { Self.type("Panel\($0)", isMocked: true, builds: ["Link0"]) }).bodies
		}
		#expect(bodiesByMockCount == [2: 20, 4: 24, 8: 32, 16: 48])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_holdsEachTypeOnce_whenChainOfPublicMocksDoubles() async throws {
		// A type and its place are held once as a mock’s own and once as what every mock above builds, except the first type,
		// which no mock builds.
		var bodiesByMockCount = [Int: Int]()
		for mockCount in [4, 8, 16] {
			bodiesByMockCount[mockCount] = try await work(of: Self.chainOfMocks(count: mockCount)).bodies
		}
		#expect(bodiesByMockCount == [4: 14, 8: 30, 16: 62])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_holdsNoMoreBodiesThanMocksWrite_whenEveryTypeOfLoopHasPublicMock() async throws {
		// Each mock enters the loop at its own type, and a type's body differs with the entry, so nothing in a loop is shared:
		// the world holds what the mocks write, never more.
		for mockCount in [3, 6, 12] {
			func types(isMocked: (Int) -> Bool) -> [String] {
				(0..<mockCount).map { Self.type("Member\($0)", isMocked: isMocked($0), holdsBuildersOf: ["Member\(($0 + 1) % mockCount)"]) }
			}
			let shared = try await work(of: types(isMocked: { _ in true }))
			let alone = try await work(of: types(isMocked: { $0 == 0 }))
			#expect(shared.bodies == mockCount * (mockCount + 3))
			#expect(shared.bodies <= mockCount * alone.bodies)
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_readsOnlyWhatItWritesItself_whenPublicMocksShareChainsAndLoops() async throws {
		// What the mocks list of the shared world is what each lists of a world of its own, where no other type has a public
		// mock: a mock pays for no type, and no way a type is built, that only another mock writes.
		let mockedTypes = ["Home", "Middle", "Leaf", "Outer", "Inner"]
		func types(mocking mocked: Set<String>) -> [String] {
			[
				Self.type("Home", isMocked: mocked.contains("Home"), builds: ["Middle"], holdsBuildersOf: ["Outer"]),
				Self.type("Middle", isMocked: mocked.contains("Middle"), builds: ["Leaf"]),
				Self.type("Leaf", isMocked: mocked.contains("Leaf")),
				Self.type("Outer", isMocked: mocked.contains("Outer"), builds: ["Leaf"], holdsBuildersOf: ["Inner"]),
				Self.type("Inner", isMocked: mocked.contains("Inner"), holdsBuildersOf: ["Outer"]),
			]
		}
		var listedAlone = 0
		for mockedType in mockedTypes {
			listedAlone += try await work(of: types(mocking: [mockedType])).listed
		}
		let shared = try await work(of: types(mocking: Set(mockedTypes)))
		#expect(shared.listed == listedAlone)
		#expect(shared.listed > shared.bodies)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesSamePublicMocksOnEveryTaskCount_whenModuleHoldsManyIndependentSeams() async throws {
		// The seams are settled first, on as many tasks as `taskCount` says, and each task numbers the types it meets in an
		// order of its own; the public mocks of the loop share one world whose types carry those numbers.
		let mocks = (0..<6).map { index in
			Self.type("Member\(index)", isMocked: true, builds: ["Shared\(index % 2)"], holdsBuildersOf: ["Member\((index + 1) % 6)"])
		}
		let shared = (0..<2).map { Self.type("Shared\($0)", isMocked: false) }
		let seams = (0..<20).flatMap { index in
			[
				seamFixtureType(named: "Leaf\(index)", declarations: ["@Instantiated let engine: Engine"]),
				seamFixtureType(named: "Screen\(index)", isSeam: true, declarations: ["@Instantiated let leaf\(index): Leaf\(index)", "@Instantiated let shared\(index % 2): Shared\(index % 2)"]),
			]
		}
		var filesByTaskCount = [Int: [String: String]]()
		for taskCount in [1, 2, 4, 18] {
			let output = try await SeamSignatureObservation.$width.withValue(taskCount) {
				try await executeSafeDIToolTest(
					swiftFileContent: mocks + shared + seams + [Self.engine],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: taskCount > 1,
					moduleMembershipArguments: ["--module-name", "App"],
				)
			}
			filesByTaskCount[taskCount] = try #require(output.generatedFiles)
		}
		for taskCount in [2, 4, 18] {
			#expect(filesByTaskCount[taskCount] == filesByTaskCount[1], "\(taskCount) tasks generate other code than one task")
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_buildsOtherModulesType_whenMockSettledEarlierHoldsNoneOfItsProperties() async throws {
		// `Router`’s types are read before `Window`’s: a table of the module’s properties as `Router` knows them lacks the
		// builders `Window` receives.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Lib", packageName: "app", swiftFileContent: [
					"""
					import SafeDI

					public protocol Tracking: Sendable {}
					public protocol Routing {}
					public protocol Titling {}

					@Instantiable(fulfillingAdditionalTypes: [Tracking.self], mockOnly: true)
					package final class FakeTracking: Tracking {
					    package init() {}

					    package static func mock() -> FakeTracking {
					        FakeTracking()
					    }
					}

					@Instantiable(generateMock: .public)
					public final class Window: Instantiable {
					    public init(routerBuilder: ErasedInstantiator<(), any Routing>, trackerBuilder: SendableErasedInstantiator<(), any Tracking>) {
					        self.routerBuilder = routerBuilder
					        self.trackerBuilder = trackerBuilder
					    }

					    @Instantiated(fulfilledByType: "Router") let routerBuilder: ErasedInstantiator<(), any Routing>
					    @Received let trackerBuilder: SendableErasedInstantiator<(), any Tracking>
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "app", swiftFileContent: [
					"""
					import Lib
					import SafeDI

					@Instantiable(fulfillingAdditionalTypes: [Routing.self], generateMock: .public)
					public final class Router: Routing, Instantiable {
					    public init(titleBuilder: SendableErasedInstantiator<(), any Titling>) {
					        self.titleBuilder = titleBuilder
					    }

					    @Instantiated(fulfilledByType: "Title") let titleBuilder: SendableErasedInstantiator<(), any Titling>
					}

					@Instantiable(generateMock: .public)
					public final class Tracker: Tracking, Instantiable {
					    public init(windowBuilder: SendableErasedInstantiator<(), Window>) {
					        self.windowBuilder = windowBuilder
					    }

					    @Instantiated(fulfilledByType: "Window") let windowBuilder: SendableErasedInstantiator<(), Window>
					}
					""",
				], dependencies: ["Lib"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == """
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
		extension Router {
		    nonisolated public enum SafeDISendableMockScope_Title_Titling {
		        nonisolated public struct titleBuilder_Values: Sendable {}

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let titleBuilder: @Sendable (titleBuilder_Values) -> SendableErasedInstantiator<(), __safeDI_Built>.Builder

		            public init(titleBuilder: @escaping @Sendable (titleBuilder_Values) -> SendableErasedInstantiator<(), __safeDI_Built>.Builder) {
		                self.titleBuilder = titleBuilder
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                self.init(titleBuilder: { _ in { _ in __safeDI_builder() } })
		            }
		        }
		    }

		    // SafeDI counts `Titling` as `public`: no module it reads declares it narrower. If `Titling` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    public static func mock(
		        title_TitlingSendableBuilder: @escaping @Sendable () -> any Titling
		    ) -> Router {
		        Router.__safeDI_mock(title_TitlingSendableBuilder: .init(__safeDI_noScope: title_TitlingSendableBuilder))
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        title_TitlingSendableBuilder __safeDI_title_TitlingSendableBuilder: Router.SafeDISendableMockScope_Title_Titling.__safeDI_Builder<any Titling>
		    ) -> Router {
		        let titleBuilder = SendableErasedInstantiator<(), any Titling>(__safeDI_title_TitlingSendableBuilder.titleBuilder(SafeDISendableMockScope_Title_Titling.titleBuilder_Values()))
		        return Router(titleBuilder: titleBuilder)
		    }
		}

		extension Router {
		    public enum __safeDI_Router_mock_4397745F7527EB49 {}
		}
		#endif

		#if DEBUG
		extension Tracker {
		    nonisolated public enum SafeDISendableMockScope_Title_Titling {
		        nonisolated public struct windowBuilder_router_RoutingBuilder_Sendable_Values: Sendable { public init() {} }

		        nonisolated public enum Router_Scope {
		            nonisolated public struct titleBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let titleBuilder: @Sendable (titleBuilder_Values) -> SendableErasedInstantiator<(), __safeDI_Built>.Builder

		                public init(titleBuilder: @escaping @Sendable (titleBuilder_Values) -> SendableErasedInstantiator<(), __safeDI_Built>.Builder) {
		                    self.titleBuilder = titleBuilder
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(titleBuilder: { _ in { _ in __safeDI_builder() } })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let windowBuilder_router_RoutingBuilder_Sendable: @Sendable (windowBuilder_router_RoutingBuilder_Sendable_Values) -> SafeDISendableMockScope_Title_Titling.Router_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(windowBuilder_router_RoutingBuilder_Sendable: @escaping @Sendable (windowBuilder_router_RoutingBuilder_Sendable_Values) -> SafeDISendableMockScope_Title_Titling.Router_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.windowBuilder_router_RoutingBuilder_Sendable = windowBuilder_router_RoutingBuilder_Sendable
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                self.init(windowBuilder_router_RoutingBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            trackerBuilder: (@Sendable () -> any Tracking)? = nil,
		            windowBuilder: (@Sendable () -> Window.SafeDIOverrides)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                trackerBuilder: trackerBuilder,
		                windowBuilder: windowBuilder
		            )
		        }

		        public var trackerBuilder: (@Sendable () -> any Tracking)? { __safeDI_storage.trackerBuilder }
		        public var windowBuilder: (@Sendable () -> Window.SafeDIOverrides)? { __safeDI_storage.windowBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                trackerBuilder: (@Sendable () -> any Tracking)?,
		                windowBuilder: (@Sendable () -> Window.SafeDIOverrides)?
		            ) {
		                self.trackerBuilder = trackerBuilder
		                self.windowBuilder = windowBuilder
		            }

		            let trackerBuilder: (@Sendable () -> any Tracking)?
		            let windowBuilder: (@Sendable () -> Window.SafeDIOverrides)?
		        }
		    }

		    public static func mock(
		        title_TitlingSendableBuilder: @escaping @Sendable () -> any Titling,
		        router_RoutingSendableBuilder: (@Sendable () -> any Routing)? = nil,
		        trackerBuilder: SendableErasedInstantiator<(), any Tracking>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Tracker {
		        Tracker.__safeDI_mock(title_TitlingSendableBuilder: .init(__safeDI_noScope: title_TitlingSendableBuilder), router_RoutingSendableBuilder: router_RoutingSendableBuilder, trackerBuilder: trackerBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        title_TitlingSendableBuilder __safeDI_title_TitlingSendableBuilder: Tracker.SafeDISendableMockScope_Title_Titling.__safeDI_Builder<any Titling>,
		        router_RoutingSendableBuilder __safeDI_router_RoutingSendableBuilder: (@Sendable () -> any Routing)? = nil,
		        trackerBuilder: SendableErasedInstantiator<(), any Tracking>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Tracker {
		        @Sendable nonisolated func __safeDI_trackerBuilder(safeDIBuilder: (() -> any Tracking)?) -> any Tracking {
		            if let safeDIBuilder { safeDIBuilder() } else { FakeTracking.mock() }
		        }
		        let __safeDI_trackerBuilder__overrides = safeDIOverrides.trackerBuilder
		        let trackerBuilder = if let trackerBuilder { trackerBuilder } else { SendableErasedInstantiator<(), any Tracking> {
		            __safeDI_trackerBuilder(safeDIBuilder: __safeDI_trackerBuilder__overrides)
		        } }
		        @Sendable nonisolated func __safeDI_router_RoutingBuilder(up: SafeDISendableMockScope_Title_Titling.Router_Scope.__safeDI_Builder<any Titling>) -> Window.SafeDIMockScope_Router_Routing.__safeDI_Builder<any Routing> {
		            .init(routerBuilder: { values in { _ in __safeDI_routerBuilder(up: up) } })
		        }
		        @Sendable nonisolated func __safeDI_routerBuilder(up: SafeDISendableMockScope_Title_Titling.Router_Scope.__safeDI_Builder<any Titling>) -> Router {
		            let titleBuilder = SendableErasedInstantiator<(), any Titling>(up.titleBuilder(SafeDISendableMockScope_Title_Titling.Router_Scope.titleBuilder_Values()))
		            return Router(titleBuilder: titleBuilder)
		        }
		        @Sendable nonisolated func __safeDI_windowBuilder(up: SafeDISendableMockScope_Title_Titling.Router_Scope.__safeDI_Builder<any Titling>, safeDIOverrides: Window.SafeDIOverrides) -> Window {
		            _ = Window.__safeDI_Window_mock_32D7FB3BAD0D1357.self // If this line does not compile, compile the code SafeDI generates for module Lib into Lib: under Bazel, add Lib’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Window.__safeDI_mock(router_RoutingBuilder: __safeDI_router_RoutingSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_router_RoutingBuilder(up: up), trackerBuilder: trackerBuilder, safeDIOverrides: safeDIOverrides)
		        }
		        let __safeDI_windowBuilder__overrides = safeDIOverrides.windowBuilder
		        let windowBuilder = SendableErasedInstantiator<(), Window> {
		            __safeDI_windowBuilder(up: __safeDI_title_TitlingSendableBuilder.windowBuilder_router_RoutingBuilder_Sendable(SafeDISendableMockScope_Title_Titling.windowBuilder_router_RoutingBuilder_Sendable_Values()), safeDIOverrides: __safeDI_windowBuilder__overrides?() ?? .init())
		        }
		        return Tracker(windowBuilder: windowBuilder)
		    }
		}

		extension Tracker {
		    public enum __safeDI_Tracker_mock_0D7E4FE53C6C8CC2 {}
		}
		#endif
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The bodies the mocks of a module of `types` share, and the declarations and calls they list of them.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(of types: [String]) async throws -> (bodies: Int, listed: Int) {
		let workTotals = GenerationWorkTotals()
		try await GenerationWork.$observer.withValue(workTotals.observer) {
			_ = try await executeSafeDIToolTest(
				swiftFileContent: [Self.engine] + types,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// Only the counted work is checked.
				skipCompileVerification: true,
			)
		}
		func total(of step: GenerationWork.Step) -> Int {
			workTotals.recorded.filter { $0.step == step }.map(\.elementCount).reduce(0, +)
		}
		return (total(of: .holdingBodiesPublicMocksShare), total(of: .listingTreesOfPublicMocks))
	}

	/// The type each place of these mocks is of, which nothing fulfills.
	private static let engine = "public final class Engine {\n    public init() {}\n}"

	/// `count` types with a public mock, each of which builds the next.
	private static func chainOfMocks(count: Int) -> [String] {
		(0..<count).map { type("Screen\($0)", isMocked: true, builds: $0 + 1 < count ? ["Screen\($0 + 1)"] : []) }
	}

	/// A type that instantiates an `Engine` no type fulfills, a place of its mock's builder, and builds each of `built` and
	/// holds an `Instantiator` of each of `heldAsBuilders`.
	private static func type(_ name: String, isMocked: Bool, builds built: [String] = [], holdsBuildersOf heldAsBuilders: [String] = []) -> String {
		let properties = [(label: "engine", type: "Engine")]
			+ built.map { (label: $0.lowercased(), type: $0) }
			+ heldAsBuilders.map { (label: "\($0.lowercased())Builder", type: "Instantiator<\($0)>") }
		return """
		@Instantiable\(isMocked ? "(generateMock: .public)" : "")
		public final class \(name): Instantiable {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    @Instantiated let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}
		"""
	}
}
