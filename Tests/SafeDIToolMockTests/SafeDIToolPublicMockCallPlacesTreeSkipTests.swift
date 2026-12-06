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

/// A public mock whose tree calls another module's public mock that fills a place is laid out from its node records with
/// no generator tree, and generates what its tree generates, and stores the plan its tree stores.
struct SafeDIToolPublicMockCallPlacesTreeSkipTests: ~Copyable {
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
	mutating func mock_leavesPublicMockUnbuilt_whenItsCallOfAnotherModulesPublicMockFillsPlace(integration: MultiModuleIntegration) async throws {
		let feed = """
		import SafeDI

		public protocol Service {}

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    init(service: Service) {
		        self.service = service
		    }

		    @Instantiated let service: Service
		}
		"""
		let app = """
		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated let screen: Screen
		}

		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class DefaultService: Service, Instantiable {
		    public init() {}
		}
		"""
		let (mockFile, reports, publicMockPlans) = try await mockOfRoot(feed: feed, app: app, integration: integration)
		// `Root`'s call fills `Screen`'s place of `Service` with `DefaultService`, which its records write.
		#expect(reports == [MockRootTreeSkipReport(root: "Root", outcome: MockRootTreeSkipReport.leftUnbuilt)])
		let withTree = try await mockOfRoot(feed: feed, app: app, integration: integration, leavesTreesUnbuilt: false)
		#expect(mockFile == withTree.mockFile)
		#expect(publicMockPlans == withTree.publicMockPlans)
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	mutating func mock_leavesPublicMockUnbuilt_whenItsCallFillsPlacesBesideHoleOfItsOwn(integration: MultiModuleIntegration) async throws {
		let feed = """
		import SafeDI

		public protocol Service {}
		public protocol Logger {}

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    init(service: Service, logger: Logger) {
		        self.service = service
		        self.logger = logger
		    }

		    @Instantiated let service: Service
		    @Instantiated let logger: Logger
		}
		"""
		let app = """
		public protocol Clock {}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(screen: Screen, clock: Clock) {
		        self.screen = screen
		        self.clock = clock
		    }

		    @Instantiated let screen: Screen
		    @Instantiated let clock: Clock
		}

		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class DefaultService: Service, Instantiable {
		    public init() {}
		}

		@Instantiable(fulfillingAdditionalTypes: [Logger.self])
		public final class DefaultLogger: Logger, Instantiable {
		    public init() {}
		}
		"""
		let (mockFile, reports, publicMockPlans) = try await mockOfRoot(feed: feed, app: app, integration: integration)
		// `Root`'s call fills `Screen`'s places of `Service` and `Logger`, beside `Root`'s own hole of `Clock`.
		#expect(reports == [MockRootTreeSkipReport(root: "Root", outcome: MockRootTreeSkipReport.leftUnbuilt)])
		let withTree = try await mockOfRoot(feed: feed, app: app, integration: integration, leavesTreesUnbuilt: false)
		#expect(mockFile == withTree.mockFile)
		#expect(publicMockPlans == withTree.publicMockPlans)
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	mutating func mock_leavesPublicMockUnbuilt_whenItsCallPassesUpHoleAndAnotherMockOfItsModuleFillsPlace(integration: MultiModuleIntegration) async throws {
		let feed = """
		import SafeDI

		public protocol Service {}
		public protocol Gadget {}

		@Instantiable
		public final class ServiceHost: Instantiable {
		    public init(service: Service) {
		        self.service = service
		    }

		    @Instantiated let service: Service
		}

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    init(serviceHost: LazilyInstantiated<ServiceHost>) {
		        self.serviceHost = serviceHost
		    }

		    @Instantiated let serviceHost: LazilyInstantiated<ServiceHost>
		}

		@Instantiable
		public final class Panel: Instantiable {
		    public init(gadget: Gadget) {
		        self.gadget = gadget
		    }

		    @Instantiated let gadget: Gadget
		}
		"""
		let app = """
		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated let screen: Screen
		}

		@Instantiable(generateMock: true)
		public final class Home: Instantiable {
		    public init(panel: Panel) {
		        self.panel = panel
		    }

		    @Instantiated let panel: Panel
		}

		@Instantiable(fulfillingAdditionalTypes: [Gadget.self])
		public final class LiveGadget: Gadget, Instantiable {
		    public init() {}
		}
		"""
		let (mockFile, reports, publicMockPlans) = try await mockOfRoot(feed: feed, app: app, integration: integration)
		#expect(reports == [MockRootTreeSkipReport(root: "Root", outcome: MockRootTreeSkipReport.leftUnbuilt)])
		let withTree = try await mockOfRoot(feed: feed, app: app, integration: integration, leavesTreesUnbuilt: false)
		#expect(mockFile == withTree.mockFile)
		#expect(publicMockPlans == withTree.publicMockPlans)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `App`'s generated mock of `Root` under `integration`, and what became of `Root`'s tree (`MockRootTreeSkipReport`).
	/// Under `.moduleInfo`, also the bytes of the public mock plans `App`'s `.safedi` file stores.
	private mutating func mockOfRoot(feed: String, app: String, integration: MultiModuleIntegration, leavesTreesUnbuilt: Bool = true) async throws -> (mockFile: String?, reports: [MockRootTreeSkipReport], publicMockPlans: [UInt8]?) {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: MockRootTreeSkipReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await MockRootTreeSkipObservation.$leavesTreesUnbuilt.withValue(leavesTreesUnbuilt) {
				try await MockRootTreeSkipObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, filesToDelete: &filesMade)
				}
			}
		}
		continuation.finish()
		var reports = [MockRootTreeSkipReport]()
		for await report in stream where report.root == "Root" {
			reports.append(report)
		}
		// The SwiftPM plugin writes a file per mocked type, where every other integration writes one file per module.
		let generatedFiles = output.modules["App"]?.generatedFiles
		let moduleInfo = output.modules["App"]?.moduleInfoFile?.publicMockPlans.encoding(writingPositionsAsAbsent: true)
		switch integration {
		case .moduleInfo:
			return (generatedFiles?.values.first, reports, moduleInfo)
		case .swiftPackagePlugin:
			return (generatedFiles?["Root+SafeDIMock.swift"], reports, moduleInfo)
		}
	}
}
