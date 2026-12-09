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

/// Node records lay out a mock root whose `mock()` binds a value before its nodes the records bind there too, or whose
/// public mock call's parents hold its overrides in both forms. Each test pins, for each mock root, whether the records
/// laid it out (`NodeRecordsObservation`).
struct SafeDIToolNodeRecordsMockBindingsTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests – overrides of a public mock call held in both forms

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRoot_whenPublicMockCallsMockWhoseParentsConfigurationsHoldOverridesInBothForms() async throws {
		// `Root`'s public mock calls `Screen`, another module's public mock, beneath `Middle`, built in a
		// `SendableInstantiator`, and beneath `Other`, built by value, so the call's parents hold its overrides in both forms:
		// each parent's body writes the call, `Middle`'s `@Sendable` function reading them made by the override closure its
		// extraction binds a local of, `Other`'s reading its configuration's field, so the records lay the root out.
		let (_, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.feedAndApp(
					feed: """
					import SafeDI

					@Instantiable
					public final class Session: Instantiable, Sendable {
					    public init() {}
					}

					@Instantiable
					public final class Analytics: Instantiable, Sendable {
					    public init() {}
					}

					@Instantiable(generateMock: .public)
					public final class Screen: Instantiable, Sendable {
					    init(session: Session, analytics: Analytics) {
					        self.session = session
					        self.analytics = analytics
					    }

					    @Received let session: Session
					    @Instantiated let analytics: Analytics
					}
					""",
					app: """
					@Instantiable(generateMock: .public)
					public final class Root: Instantiable, Sendable {
					    public init(middleBuilder: SendableInstantiator<Middle>, other: Other) {
					        self.middleBuilder = middleBuilder
					        self.other = other
					    }

					    @Instantiated let middleBuilder: SendableInstantiator<Middle>
					    @Instantiated let other: Other
					}

					@Instantiable
					public final class Middle: Instantiable, Sendable {
					    public init(session: Session, screen: Screen) {
					        self.session = session
					        self.screen = screen
					    }

					    @Instantiated let session: Session
					    @Instantiated let screen: Screen
					}

					@Instantiable
					public final class Other: Instantiable, Sendable {
					    public init(session: Session, screen: Screen) {
					        self.session = session
					        self.screen = screen
					    }

					    @Instantiated let session: Session
					    @Instantiated let screen: Screen
					}
					""",
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}

		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Root true", "Screen true"])
	}

	// MARK: Tests – values mock() binds before its nodes

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRoot_whenFillsTreeBindsBuildersLabel() async throws {
		// `Root`'s mock fills the place of `F`'s public mock with `Live`, and takes an optional builder for it, `apiBuilder`,
		// which `Live` instantiates a property of, so `mock()` binds the builder apart before the nodes, under the name the
		// call's record reads: the records lay the root out.
		let (_, reports) = try await Self.layingOutMockRoots(recordsFilledCalls: true, filesToDelete: &filesToDelete) { filesToDelete in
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

		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["F true", "Root true"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRoot_whenRootBuildsAnotherModulesPublicMockInlineWhosePlaceIsByValue() async throws {
		// `Root`'s mock calls `F`'s public mock and builds `G`'s inline, whose place `api` reads the builder `mock()` takes for
		// its hole type: the records bind that place to the builder (`MockLowering.inlinePlaceBuilders`), so nothing refuses.
		let (_, reports) = try await Self.layingOutMockRoots(recordsFilledCalls: true, filesToDelete: &filesToDelete) { filesToDelete in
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

		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["F true", "G true", "Root true"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRoot_whenRootBindsAdapterOfBuilderAnotherCallsPlaceTakesPlain() async throws {
		// `First` holds `Gizmo` in an `Instantiator` and `Second` by value, so `Screen`'s mock takes one builder and binds
		// an adapter of it for `First`'s call, which its records declare before their nodes.
		let (_, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Core", packageName: "core", swiftFileContentByFilePath: [
						"Core.swift": """
						import SafeDI

						open class Gizmo: Instantiable {
						    public init() {}
						}

						@Instantiable(generateMock: .public)
						public struct First: Instantiable {
						    init(gizmoBuilder: Instantiator<Gizmo>) {
						        self.gizmoBuilder = gizmoBuilder
						    }

						    @Instantiated let gizmoBuilder: Instantiator<Gizmo>
						}

						@Instantiable(generateMock: .public)
						public struct Second: Instantiable {
						    init(gizmo: Gizmo) {
						        self.gizmo = gizmo
						    }

						    @Instantiated let gizmo: Gizmo
						}
						""",
					]),
					ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: [
						"Screen.swift": """
						import Core
						import SafeDI

						@Instantiable(generateMock: true)
						public struct Screen: Instantiable {
						    public init(first: First, second: Second) {
						        self.first = first
						        self.second = second
						    }

						    @Instantiated let first: First
						    @Instantiated let second: Second
						}
						""",
					], dependencies: ["Core"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}

		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["First true", "Screen true", "Second true"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRoot_whenRootReceivesBuilderItsSendableFunctionPassesUp() async throws {
		// `Root` receives `holeBuilder`, the builder `Panel`'s call inside `Screen`'s `SendableInstantiator` passes up, which
		// the mock binds again under its label from the `@Sendable` builder it takes, before the nodes its records lay out,
		// which read that binding as a declaration of the root's level.
		let (_, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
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

		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Panel true", "Root true"])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Runs `body` with node records laying out mock roots, and making the records of filled calls where
	/// `recordsFilledCalls` holds (`NodeRecordsObservation.recordsFilledCalls`), and returns its output with what the
	/// records reported of each world. The `withValue` calls stay out of line and unoptimized, as
	/// `FulfillmentFoldChecks.comparing(_:)` says why.
	@inline(never) @_optimize(none)
	private static func layingOutMockRoots<Output>(
		recordsFilledCalls: Bool = false,
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$recordsFilledCalls.withValue(recordsFilledCalls || NodeRecordsObservation.recordsFilledCalls) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body(&filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports)
	}

	/// Module `Feed`, whose file is `feed`, and module `App`, which depends on it and whose file is `app` after the imports
	/// of `Feed` and SafeDI.
	private static func feedAndApp(feed: String, app: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
	}
}
