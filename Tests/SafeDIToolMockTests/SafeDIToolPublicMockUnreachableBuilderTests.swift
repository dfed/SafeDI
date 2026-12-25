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

/// A public mock that builds its own type again inside a `@Sendable` function can't hand that type the builders `mock()`
/// takes, which aren't `@Sendable`. `App`'s `Planner` fills `any Uplanding`, a place of `Commons`' `Gateway`, which `Gateway`
/// builds again behind the `SendableInstantiator` of its loop, and `Planner` passes up `Cache`'s place for `any
/// QuartzDetecting`, which nothing provides.
struct SafeDIToolPublicMockUnreachableBuilderTests: ~Copyable {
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
	mutating func generate_throwsUnreachableMockBuilder_whenPublicMockBuildsItsTypeAgainInsideSendableFunction() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Planner.swift"]):3:1: error: SafeDI cannot hand every `Planner` in `Planner`’s public mock the builder that `mock()` takes for `QuartzDetecting`: the mock builds `Planner` again inside a `@Sendable` function, which cannot read it. To fix this, use `generateMock: true` on `Planner`, whose mock then takes no builder, or declare an @Instantiable type that fulfills `QuartzDetecting` in this module or a module it lists among its SafeDI dependencies.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.modules(generateMock: ".public"), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_compiles_whenInternalMockBuildsItsTypeAgainInsideSendableFunction() async throws {
		try await executeSafeDIToolMultiModuleTest(modules: Self.modules(generateMock: "true"), integration: .moduleInfo, filesToDelete: &filesToDelete)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Commons`, whose types build one another again, and `App`, whose `Planner` generates the mock `generateMock` says.
	private static func modules(generateMock: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Commons", packageName: "Shop", swiftFileContentByFilePath: ["Commons.swift": """
			public protocol Uplanding {}

			public protocol QuartzDetecting: Sendable {}

			public struct User: Sendable { public init() {} }

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Gateway: Instantiable {
			    @Forwarded let user: User
			    @Received(onlyIfAvailable: true) let panelBuilder: SendableInstantiator<Panel>?
			    @Instantiated let cache: LazilyInstantiated<Cache>
			    package init(user: User, panelBuilder: SendableInstantiator<Panel>?, cache: LazilyInstantiated<Cache>) {
			        self.user = user
			        self.panelBuilder = panelBuilder
			        self.cache = cache
			    }
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public struct Cache: Instantiable {
			    @Received(onlyIfAvailable: true) let gatewayBuilder: SendableInstantiator<Gateway>?
			    @Instantiated(onlyIfAvailable: true) let quartz: (any QuartzDetecting)?
			    @Instantiated let panel: Panel
			    init(gatewayBuilder: SendableInstantiator<Gateway>?, quartz: (any QuartzDetecting)?, panel: Panel) {
			        self.gatewayBuilder = gatewayBuilder
			        self.quartz = quartz
			        self.panel = panel
			    }
			}

			@Instantiable(generateDependencyTree: true, generateMock: true)
			public final class Panel: Instantiable {
			    @Received(onlyIfAvailable: true) let gatewayBuilder: SendableInstantiator<Gateway>?
			    @Instantiated let uplanding: any Uplanding
			    public init(gatewayBuilder: SendableInstantiator<Gateway>?, uplanding: any Uplanding) {
			        self.gatewayBuilder = gatewayBuilder
			        self.uplanding = uplanding
			    }
			}
			"""]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["Planner.swift": """
			import Commons

			@Instantiable(fulfillingAdditionalTypes: [(any Uplanding).self], generateMock: \(generateMock))
			public struct Planner: Instantiable, Uplanding {
			    @Instantiated let otherGatewayBuilder: Instantiator<Gateway>
			    init(otherGatewayBuilder: Instantiator<Gateway>) {
			        self.otherGatewayBuilder = otherGatewayBuilder
			    }
			}
			"""], dependencies: ["Commons"]),
		]
	}
}
