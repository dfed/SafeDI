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
/// internal name the tree's plan gives it, so its guard hashes what the tree's hashes. Each such root keeps its tree today
/// (`MockRootTreeChecks`' `publicMockNeedsTree`), so the comparison is the only reader of its world's plan. Each cell runs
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
	mutating func publicMockPlan_takesFilledFamilysOptionalBuilderFromWorld_whenCallFillsPlaceOfAnotherModulesPublicMock(integration: MultiModuleIntegration) async throws {
		// `Root`'s call of `Screen`'s public mock fills its place of `Service` with `DefaultService`.
		let report = try await report(of: "Root", feed: """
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
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated let screen: Screen
		}

		@Instantiable(fulfillingAdditionalTypes: [(any Service).self])
		public final class DefaultService: Service, Instantiable {
		    public init() {}
		}
		""", integration: integration)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "publicMockGuardTypeName") == "__safeDI_Root_mock_E1553F902C7FFA09")
		#expect(report.worldValue(of: "publicMockParameters") == "serviceBuilder: (() -> any Service)? = nil public; safeDIOverrides: SafeDIOverrides = .init() public")
		#expect(report.worldValue(of: "publicMockOptionalBuilders") == "serviceBuilder as __safeDI_serviceBuilder fills serviceBuilder")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMockPlan_takesOptionalBuilderPerFilledFamilyFromWorld_whenCallFillsPlacesOfTwoHoleTypes(integration: MultiModuleIntegration) async throws {
		// `Root`'s call fills `Screen`'s places of `Service` and `Logger`, so the mock takes a builder of each, in label order.
		let report = try await report(of: "Root", feed: """
		import SafeDI

		public protocol Service {}
		public protocol Logger {}

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    init(service: any Service, logger: any Logger) {
		        self.service = service
		        self.logger = logger
		    }

		    @Instantiated let service: any Service
		    @Instantiated let logger: any Logger
		}
		""", app: """
		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated let screen: Screen
		}

		@Instantiable(fulfillingAdditionalTypes: [(any Service).self])
		public final class DefaultService: Service, Instantiable {
		    public init() {}
		}

		@Instantiable(fulfillingAdditionalTypes: [(any Logger).self])
		public final class DefaultLogger: Logger, Instantiable {
		    public init() {}
		}
		""", integration: integration)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "publicMockGuardTypeName") == "__safeDI_Root_mock_57368FC352EE179A")
		#expect(report.worldValue(of: "publicMockParameters") == "loggerBuilder: (() -> any Logger)? = nil public; serviceBuilder: (() -> any Service)? = nil public; safeDIOverrides: SafeDIOverrides = .init() public")
		#expect(report.worldValue(of: "publicMockOptionalBuilders") == "loggerBuilder as __safeDI_loggerBuilder fills loggerBuilder; serviceBuilder as __safeDI_serviceBuilder fills serviceBuilder")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMockPlan_takesOneOptionalBuilderFromWorld_whenTwoCallsFillPlacesOfOneHoleType(integration: MultiModuleIntegration) async throws {
		// `Root` calls the public mocks of `Panel` and `Screen`, each of which has a place of `Service`, so one builder fills both.
		let report = try await report(of: "Root", feed: """
		import SafeDI

		public protocol Service {}

		@Instantiable(generateMock: .public)
		public final class Panel: Instantiable {
		    init(service: any Service) {
		        self.service = service
		    }

		    @Instantiated let service: any Service
		}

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
		    public init(screen: Screen, panel: Panel) {
		        self.screen = screen
		        self.panel = panel
		    }

		    @Instantiated let screen: Screen
		    @Instantiated let panel: Panel
		}

		@Instantiable(fulfillingAdditionalTypes: [(any Service).self])
		public final class DefaultService: Service, Instantiable {
		    public init() {}
		}
		""", integration: integration)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "publicMockGuardTypeName") == "__safeDI_Root_mock_E1553F902C7FFA09")
		#expect(report.worldValue(of: "publicMockParameters") == "serviceBuilder: (() -> any Service)? = nil public; safeDIOverrides: SafeDIOverrides = .init() public")
		#expect(report.worldValue(of: "publicMockOptionalBuilders") == "serviceBuilder as __safeDI_serviceBuilder fills serviceBuilder, serviceBuilder")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMockPlan_namesOptionalBuilderApartFromWorldsBuilderFunctions_whenTreeBuildsPropertyOfBuildersLabel(integration: MultiModuleIntegration) async throws {
		// `Root` builds a `serviceBuilder` of its own, whose builder function the body declares, so the optional builder of
		// the place its call fills is bound under a name apart from it.
		let report = try await report(of: "Root", feed: """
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
		    public init(screen: Screen, serviceBuilder: Instantiator<DefaultService>) {
		        self.screen = screen
		        self.serviceBuilder = serviceBuilder
		    }

		    @Instantiated let screen: Screen
		    @Instantiated let serviceBuilder: Instantiator<DefaultService>
		}

		@Instantiable(fulfillingAdditionalTypes: [(any Service).self])
		public final class DefaultService: Service, Instantiable {
		    public init() {}
		}
		""", integration: integration)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "publicMockGuardTypeName") == "__safeDI_Root_mock_E1553F902C7FFA09")
		#expect(report.worldValue(of: "publicMockParameters") == "serviceBuilder: (() -> any Service)? = nil public; safeDIOverrides: SafeDIOverrides = .init() public")
		#expect(report.worldValue(of: "publicMockOptionalBuilders") == "serviceBuilder as __safeDI_serviceBuilder_ fills serviceBuilder")
	}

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

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMockPlan_takesFilledFamilysOptionalBuilderFromWorld_whenCallIsBeneathChildOfRoot(integration: MultiModuleIntegration) async throws {
		// `Root` builds `Child`, whose tree calls `Screen`'s public mock, which fills its place of `Service`.
		let report = try await report(of: "Root", feed: """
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
		""", integration: integration)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "publicMockGuardTypeName") == "__safeDI_Root_mock_E1553F902C7FFA09")
		#expect(report.worldValue(of: "publicMockParameters") == "serviceBuilder: (() -> any Service)? = nil public; safeDIOverrides: SafeDIOverrides = .init() public")
		#expect(report.worldValue(of: "publicMockOptionalBuilders") == "serviceBuilder as __safeDI_serviceBuilder fills serviceBuilder")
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
		try await MockRootTreeSkipObservation.$leavesTreesUnbuilt.withValue(false) {
			try await MockTreeNamesObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, filesToDelete: &filesMade)
			}
		}
		continuation.finish()
		var reports = [MockTreeNamesReport]()
		for await report in stream where report.root == root {
			reports.append(report)
		}
		#expect(reports.count == 1)
		return try #require(reports.first)
	}
}
