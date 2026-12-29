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

/// A public mock's plan as its module's file holds it (`LevelsRecord`): a module that reads it writes the code it writes when it
/// computes the plan, and generates once. `executeSafeDIToolMultiModuleTest` compares the two runs of every module that calls a
/// public mock, and fails for one that generates twice.
struct SafeDIToolPublicMockPlanReadBackTests: ~Copyable {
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
	mutating func generate_requiresBuilder_whenLoopDeclaresTheValueItsFillReceivesOnlyIfAvailable(integration: MultiModuleIntegration) async throws {
		// `Panel` makes a `token` anew in each round, which doesn't reach the place of `gate` in `Page`: what `Motor` would
		// be handed there is `nil`, so `Home.mock()` asks for the builder.
		let modules = Self.modules(
			page: ["@Instantiated public let gate: any Gate", "@Instantiated public let panelBuilder: Instantiator<Panel>"],
			panel: ["@Instantiated public let token: SendableLazilyInstantiated<Token>", "@Instantiated public let pageBuilder: Instantiator<Page>"],
			motor: ["@Received(onlyIfAvailable: true) public let token: SendableLazilyInstantiated<Token>?"],
			home: ["@Instantiated public let page: Page", "@Instantiated public let token: SendableLazilyInstantiated<Token>"],
		)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles[integration.fileName] == "EXPECTED0")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_ordersLevelParametersByShortestWay_whenMockedTypeOpensItselfBeforeItsPlaces(integration: MultiModuleIntegration) async throws {
		// A computed plan lists the place of `Panel` by the way through `screenBuilder`, which `Screen` declares before `need0`, and
		// the file by the way through `panel`, declared after it.
		let modules = [
			ModuleFixture(name: "Shared", packageName: "shop", swiftFileContentByFilePath: ["Shared.swift": """
			import SafeDI

			public protocol Need0: Sendable {}
			public protocol Need1: Sendable {}

			@Instantiable
			public final class Panel: Instantiable, @unchecked Sendable {
			    public init(need1: any Need1) {
			        self.need1 = need1
			    }

			    @Instantiated public let need1: any Need1
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable, @unchecked Sendable {
			    init(screenBuilder: Instantiator<Screen>, need0: any Need0, panel: Panel) {
			        self.screenBuilder = screenBuilder
			        self.need0 = need0
			        self.panel = panel
			    }

			    @Instantiated public let screenBuilder: Instantiator<Screen>
			    @Instantiated public let need0: any Need0
			    @Instantiated public let panel: Panel
			}
			"""]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: ["App.swift": """
			import SafeDI
			import Shared

			@Instantiable(fulfillingAdditionalTypes: [(any Need0).self])
			public final class Provider0: Instantiable, Need0 {
			    public init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Need1).self])
			public final class Provider1: Instantiable, Need1 {
			    public init() {}
			}

			@Instantiable(generateMock: true)
			public final class Home: Instantiable, @unchecked Sendable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated public let screen: Screen
			}
			"""], dependencies: ["Shared"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles[integration.fileName] == "EXPECTED1")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesEachLevelOnce_whenTwoMocksLeadToOneSendableLoop(integration: MultiModuleIntegration) async throws {
		// The file lists the place of `Panel` beneath `Hall` by a way that opens no `@Sendable` builder, and beneath `Screen` by one
		// that does.
		let modules = [
			ModuleFixture(name: "Shared", packageName: "shop", swiftFileContentByFilePath: ["Shared.swift": """
			import SafeDI

			public protocol Need: Sendable {}

			@Instantiable
			public final class Theme: Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable
			public final class Panel: Instantiable, @unchecked Sendable {
			    public init(need: any Need) {
			        self.need = need
			    }

			    @Instantiated public let need: any Need
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable, @unchecked Sendable {
			    init(screenBuilder: SendableInstantiator<Screen>, theme: Theme, panel: Panel) {
			        self.screenBuilder = screenBuilder
			        self.theme = theme
			        self.panel = panel
			    }

			    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
			    @Received public let theme: Theme
			    @Instantiated public let panel: Panel
			}
			"""]),
			ModuleFixture(name: "Library", packageName: "shop", swiftFileContentByFilePath: ["Library.swift": """
			import SafeDI
			import Shared

			@Instantiable(generateMock: .public)
			public final class Hall: Instantiable, @unchecked Sendable {
			    init(hallScreenBuilder: SendableInstantiator<Screen>, theme: Theme) {
			        self.hallScreenBuilder = hallScreenBuilder
			        self.theme = theme
			    }

			    @Instantiated public let hallScreenBuilder: SendableInstantiator<Screen>
			    @Received public let theme: Theme
			}
			"""], dependencies: ["Shared"]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: ["App.swift": """
			import Library
			import SafeDI
			import Shared

			@Instantiable(fulfillingAdditionalTypes: [(any Need).self])
			public final class Provider: Instantiable, Need {
			    public init() {}
			}

			@Instantiable(generateMock: true)
			public final class Home: Instantiable, @unchecked Sendable {
			    public init(hall: Hall, screen: Screen, theme: Theme) {
			        self.hall = hall
			        self.screen = screen
			        self.theme = theme
			    }

			    @Instantiated public let hall: Hall
			    @Instantiated public let screen: Screen
			    @Instantiated public let theme: Theme
			}
			"""], dependencies: ["Shared", "Library"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles[integration.fileName] == "EXPECTED2")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_storesNoPlan_whenPlainAndSendableBuilderShareALevelsValues() async throws {
		let modules = Self.modules(
			page: ["@Instantiated public let gate: any Gate", "@Instantiated public let panelBuilder: SendableInstantiator<Panel>"],
			panel: ["@Received public let token: SendableLazilyInstantiated<Token>", "@Instantiated public let pageBuilder: Instantiator<Page>"],
			motor: ["@Received(onlyIfAvailable: true) public let token: SendableLazilyInstantiated<Token>?"],
			home: ["@Instantiated public let page: Page", "@Instantiated public let token: SendableLazilyInstantiated<Token>"],
		)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Kit"]?.moduleInfoFile?.publicMockPlans.mockedTypes == [])
	}

	/// The loop of `Page` and `Panel` reads `token` from above it, or `Panel` declares it, through plain and `@Sendable` builders.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_generatesOnce_whenItReadsThePlanOfAMockWithALoop() async throws {
		let builders = ["Instantiator", "SendableInstantiator"]
		let count = GenerationWorkCount(of: [.generatingAgainWithoutStoredBlocks])
		for token in ["Token", "SendableLazilyInstantiated<Token>"] {
			for (panelDeclaresToken, pageBuilders) in [(true, ["Instantiator"]), (false, builders)] {
				for (pageBuilder, panelBuilder) in pageBuilders.flatMap({ pageBuilder in builders.map { (pageBuilder, $0) } }) {
					let modules = Self.modules(
						page: ["@Instantiated public let gate: any Gate", "@Instantiated public let panelBuilder: \(panelBuilder)<Panel>"],
						panel: ["@\(panelDeclaresToken ? "Instantiated" : "Received") public let token: \(token)", "@Instantiated public let pageBuilder: \(pageBuilder)<Page>"],
						motor: ["@Received(onlyIfAvailable: true) public let token: \(token)?"],
						home: ["@Instantiated public let page: Page", "@Instantiated public let token: SendableLazilyInstantiated<Token>"],
					)
					try await GenerationWork.$observer.withValue(count.observer) {
						_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
					}
				}
			}
		}
		#expect(count.elementCount == 0)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Kit` with the loop of `Page`, which has a public mock, and `Panel`, and `App`, whose mocked `Home` holds a `Page` and
	/// fills its `Gate` with `Motor`.
	private static func modules(page: [String], panel: [String], motor: [String], home: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Kit", packageName: "shop", swiftFileContentByFilePath: ["Kit.swift": """
			import SafeDI

			public protocol Gate: AnyObject, Sendable {}

			\(type("Token", properties: []))

			\(type("Page", attribute: "(generateMock: .public)", initializerAccess: "", properties: page))

			\(type("Panel", properties: panel))
			"""]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: ["App.swift": """
			import Kit
			import SafeDI

			\(type("Motor", attribute: "(fulfillingAdditionalTypes: [(any Gate).self])", conformances: "Gate, ", properties: motor))

			\(type("Home", attribute: "(generateMock: true)", properties: home))
			"""], dependencies: ["Kit"]),
		]
	}

	private static func type(_ name: String, attribute: String = "", conformances: String = "", initializerAccess: String = "public ", properties: [String]) -> String {
		let parameters = properties.map { $0.split(separator: " let ", maxSplits: 1)[1] }
		return """
		@Instantiable\(attribute)
		public final class \(name): Instantiable, \(conformances)@unchecked Sendable {
		    \(initializerAccess)init(\(parameters.joined(separator: ", "))) {
		\(parameters.map { $0.prefix { $0 != ":" } }.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    \($0)" }.joined(separator: "\n"))
		}
		"""
	}
}

extension MultiModuleIntegration {
	/// The name of the file that holds the mock of `Home`.
	fileprivate var fileName: String {
		switch self {
		case .moduleInfo:
			"App.swift"
		case .swiftPackagePlugin:
			"Home+SafeDIMock.swift"
		}
	}
}
