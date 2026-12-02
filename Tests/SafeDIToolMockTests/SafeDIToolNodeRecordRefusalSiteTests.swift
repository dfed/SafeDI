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

/// Node records refuse a mock root's world at several sites for each of three refusals, `mockOverrideNotParentField`,
/// `mockRootBindsOtherThanNodes` and `mockDefaultValuedParameter`. Each test runs a shape one site refuses, with node
/// records laying out mock roots (and making the records of filled calls, where a call's site is met only so), and pins
/// every site that refuses each root, as `<root> <site id> <refusal> <file of the site>`
/// (`NodeRecordRefusalSiteObservation`, `NodeRecordRefusalSite`). `B2` and `B6` have no cell: no test of the mock suite
/// meets either, under node records' switches or without them.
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

	// MARK: Tests – mockOverrideNotParentField

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesChildBuiltByAnotherParentSite_whenChildNamedApartAtRootIsAlsoBuiltByCyclesFunction() async throws {
		// `Feature` names `t1Builder` apart, and the lazy cycle through `T3` and `T0` builds the same declaration in `T0`'s
		// body, whose configuration holds the bare label.
		let (_, sites) = try await NodeRecordRefusalSiteChecks.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: [
					"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>", "@Instantiated let t3Builder: Instantiator<T3>"])
						.replacingOccurrences(of: "@Instantiable(isRoot: true)", with: "@Instantiable(isRoot: true, generateMock: true)"),
					"Feature.swift": seamFixtureType(named: "Feature", isFinalClass: true, declarations: ["@Received let t3Builder: Instantiator<T3>", "@Received let t1Builder: T1"])
						.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(generateMock: true)"),
					"T3.swift": seamFixtureType(named: "T3", isFinalClass: true, declarations: ["@Instantiated let t0Builder: Instantiator<T0>", "@Received let t1Builder: Instantiator<T1>"]),
					"T0.swift": seamFixtureType(named: "T0", isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>", "@Instantiated let t3Builder: Instantiator<T3>"]),
					"T1.swift": seamFixtureType(named: "T1", isFinalClass: true, declarations: []),
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}

		#expect(sites == ["Feature A2 mockOverrideNotParentField NodeRecords/NodeRecords+MockOverrideNotParentField.swift"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesCallReadingOverridesOfBothFormsSite_whenOneParentsConfigurationIsSendableAndAnothersIsNot() async throws {
		// `Screen`, another module's public mock, is called beneath `Middle`, built in a `SendableInstantiator`, and beneath
		// `Other`, built by value, so the call's parents hold its overrides in both forms.
		let (_, sites) = try await NodeRecordRefusalSiteChecks.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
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
					@Instantiable(generateMock: true)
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

		#expect(sites == ["Root A5 mockOverrideNotParentField NodeRecords/NodeRecords+PublicMockCall.swift"])
	}

	// MARK: Tests – mockRootBindsOtherThanNodes

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesPublicMockOverrideSite_whenPublicMocksTreeReceivesValueOnlyIfAvailable() async throws {
		// `TokenCache`, in `Cache`'s public mock's tree, receives `filter` only if available, which the records bind before
		// the nodes and the walk does not.
		let (_, sites) = try await NodeRecordRefusalSiteChecks.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol FilterProtocol {}

					@Instantiable(generateMock: .public)
					public struct Cache: Instantiable {
					    public init(tokenCache: TokenCache) {
					        self.tokenCache = tokenCache
					    }

					    @Instantiated let tokenCache: TokenCache
					}

					@Instantiable
					public struct TokenCache: Instantiable {
					    public init(filter: (any FilterProtocol)?) {
					        self.filter = filter
					    }

					    @Received(onlyIfAvailable: true) let filter: (any FilterProtocol)?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}

		#expect(sites == ["Cache B1 mockRootBindsOtherThanNodes MockLowering+LevelNames.swift"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesCallBindingBuilderSite_whenFillsTreeBindsBuildersLabel() async throws {
		// `Root`'s mock fills the place of `F`'s public mock with `Live`, and takes an optional builder for it, `apiBuilder`,
		// which `Live` instantiates a property of, so the walk binds the builder apart before the nodes.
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

		#expect(sites == ["Root B3 mockRootBindsOtherThanNodes MockLowering+LevelNames.swift"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesPassedUpBuilderAdapterSite_whenAnotherCallsPlaceOfHoleTypeIsPlain() async throws {
		// `First` holds `Gizmo` in an `Instantiator` and `Second` by value, so `Screen`'s mock takes one builder and binds
		// an adapter of it for `First`'s call.
		let (_, sites) = try await NodeRecordRefusalSiteChecks.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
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

		#expect(sites == ["Screen B4 mockRootBindsOtherThanNodes MockLowering+LevelNames.swift"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesBindingsBeforeNodesSite_whenRootReceivesBuilderItsSendableFunctionPassesUp() async throws {
		// `Root` receives `holeBuilder`, the builder `Panel`'s call inside `Screen`'s `SendableInstantiator` passes up, which
		// the mock binds again under its label from the `@Sendable` builder it takes.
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

		#expect(sites == ["Root B5 mockRootBindsOtherThanNodes MockLowering+LevelNames.swift"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesCallPassedWrapperNamedApartSite_whenPublicMockPromotesALazilyInstantiatedOtherType() async throws {
		// `D`'s child `Leaf` receives `other` lazily, which `D`'s public mock promotes, and `Screen`'s mock passes the call
		// the wrapper it makes under a name apart.
		let (_, sites) = try await NodeRecordRefusalSiteChecks.layingOutMockRoots(recordsFilledCalls: true, filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.feedAndApp(
					feed: """
					import SafeDI

					public protocol Api {}

					@Instantiable(generateMock: .public)
					public final class D: Instantiable {
					    init(leaf: Leaf) {
					        self.leaf = leaf
					    }

					    @Instantiated let leaf: Leaf
					}

					@Instantiable
					public final class Leaf: Instantiable {
					    public init(other: LazilyInstantiated<Other>) {
					        self.other = other
					    }

					    @Received let other: LazilyInstantiated<Other>
					}

					@Instantiable
					public final class Other: Instantiable {
					    init(api: any Api) {
					        self.api = api
					    }

					    @Instantiated let api: any Api
					}
					""",
					app: """
					@Instantiable(fulfillingAdditionalTypes: [Api.self])
					public final class LiveApi: Api, Instantiable {
					    public init() {}
					}

					@Instantiable(generateMock: true)
					public struct Screen: Instantiable {
					    public init(screenD: D) {
					        self.screenD = screenD
					    }

					    @Instantiated let screenD: D
					}
					""",
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}

		#expect(sites == ["Screen B7 mockRootBindsOtherThanNodes NodeRecords/NodeRecords.swift"])
	}

	// MARK: Tests – mockDefaultValuedParameter

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesSendableAutoclosureArgumentSite_whenChildTakingSendableAutoclosureDefaultBuildsChildOfItsOwn() async throws {
		// `Leaf` builds `Detail`, so the walk's locals cover `Detail`'s configuration too, which no record reads yet.
		let (_, sites) = try await NodeRecordRefusalSiteChecks.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					Self.rootInstantiatingLeaf,
					"""
					@Instantiable
					public final class Leaf: Instantiable, Sendable {
					    public init(detail: Detail, tag: @autoclosure @escaping @Sendable () -> String = "tag") {
					        self.detail = detail
					        self.tag = tag
					    }

					    @Instantiated let detail: Detail
					    let tag: @Sendable () -> String
					}
					""",
					"""
					@Instantiable
					public final class Detail: Instantiable, Sendable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}

		#expect(sites == ["Root C1a mockDefaultValuedParameter NodeRecords/NodeRecords+MockDefaultValuedParameter.swift"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesArgumentNamedLikeDependencySite_whenMockOnlyMockTakesDependencysLabelOptionally() async throws {
		// `Leaf`'s `mockOnly` mock takes `shared: Shared?`, which the dependency `shared: Shared` names but does not fulfill.
		let (_, sites) = try await NodeRecordRefusalSiteChecks.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					Self.rootInstantiatingLeaf,
					"""
					@Instantiable
					public struct Leaf: Instantiable {
					    public init(shared: Shared) {
					        self.shared = shared
					    }

					    @Received let shared: Shared
					}

					@Instantiable(mockOnly: true)
					extension Leaf {
					    public static func mock(shared: Shared? = nil) -> Leaf {
					        Leaf(shared: shared ?? Shared())
					    }
					}

					@Instantiable
					public struct Shared: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}

		#expect(sites == ["Root C1b mockDefaultValuedParameter NodeRecords/NodeRecords+MockDefaultValuedParameter.swift"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesArgumentNothingFulfillsSite_whenHandWrittenMockTakesDependencyOnlyAnInactiveClauseDeclares() async throws {
		// Only `#if DEBUG`, which a release build leaves inactive, declares `analytics`, which `DefaultUserService`'s
		// hand-written mock, outside the `#if`, takes with no default.
		let (_, sites) = try await NodeRecordRefusalSiteChecks.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(
						name: "App",
						packageName: "app",
						swiftFileContent: [
							"""
							@Instantiable
							public final class Analytics: Instantiable {
							    public init() {}
							}
							""",
							"""
							@Instantiable(generateMock: true)
							public final class Screen: Instantiable {
							    public init(analytics: Analytics, userService: DefaultUserService) {
							        self.analytics = analytics
							        self.userService = userService
							    }

							    @Instantiated let analytics: Analytics
							    @Instantiated let userService: DefaultUserService
							}
							""",
						],
						swiftFileContentByFilePath: ["DefaultUserService.swift": """
						@Instantiable
						public final class DefaultUserService: Instantiable {
						    #if DEBUG
						    public init(analytics: Analytics) {
						        self.analytics = analytics
						    }

						    @Received let analytics: Analytics
						    #else
						    public init() {}
						    #endif

						    public static func mock(analytics: Analytics) -> DefaultUserService {
						        #if DEBUG
						        DefaultUserService(analytics: analytics)
						        #else
						        DefaultUserService()
						        #endif
						    }
						}
						"""],
						isReleaseConfiguration: true,
					),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}

		#expect(sites == ["Screen C1c mockDefaultValuedParameter NodeRecords/NodeRecords+MockDefaultValuedParameter.swift"])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Root`, whose generated mock instantiates `leaf: Leaf`.
	private static let rootInstantiatingLeaf = """
	@Instantiable(generateMock: true)
	public struct Root: Instantiable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }

	    @Instantiated let leaf: Leaf
	}
	"""

	/// Module `Feed`, whose file is `feed`, and module `App`, which depends on it and whose file is `app` after the imports
	/// of `Feed` and SafeDI.
	private static func feedAndApp(feed: String, app: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
	}
}
