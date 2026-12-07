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

/// The plan of a public mock whose calls of another module's public mock fill places, read from its world with no tree
/// (`ScopeGenerator.publicMockPlan(of:parameters:parameterNames:rootLevelProperties:builtInstantiables:treePropertyNodes:filledFamilies:context:)`,
/// as `DependencyTreeGenerator.publicMockOfWorld` reads it), against the plan its tree gives
/// (`MockTreeNamesObservation`): the world's plan takes each filled family's optional builder, under the label and the
/// internal name the tree's plan gives it, so its guard hashes what the tree's hashes. Each such root is laid out from its
/// world, which generates its mock from that plan. Each cell runs
/// under both integrations, and asserts the world's values of the plan's fields beside their equality with the tree's.
struct SafeDIToolPublicMockPlanWorldFilledFamiliesTests: ~Copyable {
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
	mutating func publicMockPlan_takesSendableOptionalBuilderFromWorld_whenCallIsMadeInsideSendableBuilderFunction(integration: MultiModuleIntegration) async throws {
		// `Root` builds `Screen` through a `SendableInstantiator`, so its call fills the place inside a `@Sendable` function.
		let report = try await report(of: "Root", feed: """
		import SafeDI

		public protocol Service: Sendable {}

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable, Sendable {
		    init(service: any Service) {
		        self.service = service
		    }

		    @Instantiated let service: any Service
		}
		""", app: """
		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(screenBuilder: SendableInstantiator<Screen>) {
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated let screenBuilder: SendableInstantiator<Screen>
		}

		@Instantiable(fulfillingAdditionalTypes: [(any Service).self])
		public final class DefaultService: Service, Instantiable, Sendable {
		    public init() {}
		}
		""", integration: integration)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "publicMockGuardTypeName") == "__safeDI_Root_mock_29413C59BD43DD9D")
		#expect(report.worldValue(of: "publicMockParameters") == "serviceSendableBuilder: (@Sendable () -> any Service)? = nil public; safeDIOverrides: SafeDIOverrides = .init() public")
		#expect(report.worldValue(of: "publicMockOptionalBuilders") == "serviceSendableBuilder as __safeDI_serviceSendableBuilder fills serviceBuilder")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_takesFilledFamilysOptionalBuilder_whenCallIsBeneathChildOfRoot() async throws {
		// `Root` builds `Child`, whose tree calls `Screen`'s public mock, which fills its place of `Service`. `Root`'s records
		// lay its mock out with no tree to compare names with: `mock()` takes the fill's family's builder as an optional
		// parameter, which the call reads before its fill, and the function that builds `Child` takes its configuration.
		let generated = try await generatedApp(feed: """
		import SafeDI

		public protocol Service {}

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    init(service: any Service) {
		        self.service = service
		    }

		    @Instantiated let service: any Service
		}
		""", app: """
		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(child: Child) {
		        self.child = child
		    }

		    @Instantiated let child: Child
		}

		@Instantiable
		public final class Child: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated let screen: Screen
		}

		@Instantiable(fulfillingAdditionalTypes: [(any Service).self])
		public final class DefaultService: Service, Instantiable {
		    public init() {}
		}
		""")
		#expect(generated == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            child: __safeDI_App_Child_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                child: child
		            )
		        }

		        public var child: __safeDI_App_Child_MockConfiguration { __safeDI_storage.child }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                child: __safeDI_App_Child_MockConfiguration
		            ) {
		                self.child = child
		            }

		            let child: __safeDI_App_Child_MockConfiguration
		        }
		    }

		    public static func mock(
		        serviceBuilder: (() -> any Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        serviceBuilder __safeDI_serviceBuilder: (() -> any Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_child(safeDIOverrides: __safeDI_App_Child_MockConfiguration) -> Child {
		            func __safeDI_screen() -> Screen {
		                func __safeDI_serviceBuilder_Screen_service() -> any Service {
		                    let service: any Service = DefaultService()
		                    return service
		                }
		                func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
		                    .init(service: { _ in __safeDI_serviceBuilder_Screen_service() })
		                }
		                _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder({ if let __safeDI_serviceBuilder { __safeDI_serviceBuilder() } else { __safeDI_serviceBuilder_Screen_service() } }) } else { Screen.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen()) }
		            }
		            let screen: Screen = __safeDI_screen()
		            return Child.__safeDI_init(screen: screen, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let child: Child = __safeDI_child(safeDIOverrides: safeDIOverrides.child)
		        return Root(child: child)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_E1553F902C7FFA09 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Child` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Child_MockConfiguration {
		    public init(
		        screen: ((@escaping () -> any Service) -> Screen)? = nil,
		        _ safeDIBuilder: ((Screen) -> Child)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            screen: screen,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var screen: ((@escaping () -> any Service) -> Screen)? { __safeDI_storage.screen }
		    /// Overrides how `Child` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Screen) -> Child)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            screen: ((@escaping () -> any Service) -> Screen)?,
		            safeDIBuilder: ((Screen) -> Child)?
		        ) {
		            self.screen = screen
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let screen: ((@escaping () -> any Service) -> Screen)?
		        let safeDIBuilder: ((Screen) -> Child)?
		    }
		}

		extension Child {
		    static func __safeDI_init(screen: Screen, safeDIBuilder: ((Screen) -> Child)?) -> Child {
		        if let safeDIBuilder { safeDIBuilder(screen) } else { Child(screen: screen) }
		    }
		}
		#endif

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The one comparison of `root`'s tree names and plan with its world's (`MockTreeNamesObservation`) that `App`'s run makes,
	/// where `App`, whose files are `app`, depends on `Feed`, whose files are `feed`, under `integration`.
	private mutating func report(of root: String, feed: String, app: String, integration: MultiModuleIntegration) async throws -> MockTreeNamesReport {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: MockTreeNamesReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		// A root left unbuilt has no tree to compare its world's names with, so each root keeps its tree here.
		try await MockTreeNamesObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, filesToDelete: &filesMade)
		}
		continuation.finish()
		var reports = [MockTreeNamesReport]()
		for await report in stream where report.root == root {
			reports.append(report)
		}
		#expect(reports.count == 1)
		return try #require(reports.first)
	}

	/// `App`'s one generated file, where `App`, whose files are `app`, depends on `Feed`, whose files are `feed`. The run
	/// writes each module's code to one file, as Bazel and Tuist do; the plugin writes the same code to a file per type.
	private mutating func generatedApp(feed: String, app: String) async throws -> String? {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
		return try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete).modules["App"]?.generatedFiles["App.swift"]
	}
}
