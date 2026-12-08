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

/// Shapes whose `mock()` binds builders before its nodes, which node records lay out with no refusal site met
/// (`NodeRecordRefusalSiteObservation`, `NodeRecordRefusalSite`). A refused mock root's generation throws, so a test
/// observes sites only of a root that is laid out.
struct SafeDIToolNodeRecordRefusalSiteTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests – mockRootBindsOtherThanNodes

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesNoSite_whenFillsTreeBindsBuildersLabel() async throws {
		// `Root`'s mock fills the place of `F`'s public mock with `Live`, and takes an optional builder for it, `apiBuilder`,
		// which `Live` instantiates a property of, so `mock()` binds the builder apart before the nodes, under the name the
		// call's record reads: the records lay the root out.
		let (_, sites) = try await NodeRecordRefusalSiteChecks.layingOutMockRoots(recordsFilledCalls: true, filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.feedAndApp(
					feed: """
					import SafeDI

					public protocol Api {}

					@Instantiable(generateMock: .public)
					public struct F: Instantiable {
					    init(api: any Api) {
					        self.api = api
					    }

					    @Instantiated public let api: any Api
					}
					""",
					app: """
					@Instantiable(fulfillingAdditionalTypes: [Api.self])
					public struct Live: Api, Instantiable {
					    public init(apiBuilder: Gadget) {
					        self.apiBuilder = apiBuilder
					    }

					    @Instantiated public let apiBuilder: Gadget
					}

					@Instantiable
					public struct Gadget: Instantiable {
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
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}

		#expect(sites == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesNoSite_whenRootBuildsAnotherModulesPublicMockInlineWhosePlaceIsByValue() async throws {
		// `Root`'s mock calls `F`'s public mock and builds `G`'s inline, whose place `api` reads the builder `mock()` takes for
		// its hole type: the records bind that place to the builder (`MockLowering.inlinePlaceBuilders`), so nothing refuses.
		let (_, sites) = try await NodeRecordRefusalSiteChecks.layingOutMockRoots(recordsFilledCalls: true, filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.feedAndApp(
					feed: """
					import SafeDI

					public protocol Api {}

					@Instantiable(generateMock: .public)
					public struct F: Instantiable {
					    init(api: any Api) {
					        self.api = api
					    }

					    @Instantiated public let api: any Api
					}

					@Instantiable(generateMock: .public)
					public struct G: Instantiable {
					    public init(api: any Api) {
					        self.api = api
					    }

					    @Instantiated public let api: any Api
					}
					""",
					app: """
					@Instantiable(fulfillingAdditionalTypes: [Api.self])
					public struct Live: Api, Instantiable {
					    public init() {}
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
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}

		#expect(sites == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesNoSite_whenRootReceivesBuilderItsSendableFunctionPassesUp() async throws {
		// `Root` receives `holeBuilder`, the builder `Panel`'s call inside `Screen`'s `SendableInstantiator` passes up, which
		// the mock binds again under its label from the `@Sendable` builder it takes, before the nodes its records lay out,
		// which read that binding as a declaration of the root's level.
		let (_, sites) = try await NodeRecordRefusalSiteChecks.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: [
						"""
						import SafeDI

						public final class Hole: Instantiable, Sendable {
						    public init() {}
						}

						@Instantiable(generateMock: .public)
						public final class Panel: Instantiable, @unchecked Sendable {
						    init(holeBuilder: Instantiator<Hole>) {
						        self.holeBuilder = holeBuilder
						    }

						    @Instantiated let holeBuilder: Instantiator<Hole>
						}
						""",
					]),
					ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
						"""
						import Core
						import SafeDI

						@Instantiable(generateMock: true)
						public final class Root: Instantiable {
						    public init(screenBuilder: SendableInstantiator<Screen>, holeBuilder: @escaping Instantiator<Hole>.Builder) {
						        self.screenBuilder = screenBuilder
						        self.holeBuilder = holeBuilder
						    }

						    @Instantiated let screenBuilder: SendableInstantiator<Screen>
						    @Received let holeBuilder: Instantiator<Hole>.Builder
						}
						""",
						"""
						import Core
						import SafeDI

						@Instantiable
						public final class Screen: Instantiable, @unchecked Sendable {
						    public init(panel: Panel) {
						        self.panel = panel
						    }

						    @Instantiated let panel: Panel
						}
						""",
					], dependencies: ["Core"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}

		#expect(sites == [])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Module `Feed`, whose file is `feed`, and module `App`, which depends on it and whose file is `app` after the imports
	/// of `Feed` and SafeDI.
	private static func feedAndApp(feed: String, app: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
	}
}
