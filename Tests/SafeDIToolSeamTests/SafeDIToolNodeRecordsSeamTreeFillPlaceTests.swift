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

/// A seam's own tree that calls another module's seam and fills its place with a type whose tree builds a place of the
/// calling seam: the fill is handed the struct of its own level, which each level function on the call's carried route takes
/// as `up` (`FillDispatcher.carriedInnerScopes`, `SeamHoles.innerScope(at:innerKey:)`), and the fill's tree builds the place
/// from it, inside the call's function. Its records lay it out, and build the values the tree builds.
struct SafeDIToolNodeRecordsSeamTreeFillPlaceTests: ~Copyable {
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

	@Test(arguments: [
		(place: "@Instantiated let gizmo: any Gizmo", gizmoForwards: false, panelBuildsRow: false),
		(place: "@Instantiated let gizmo: any Gizmo", gizmoForwards: false, panelBuildsRow: true),
		(place: #"@Instantiated(fulfilledByType: "DefaultGizmo") let makeGizmo: ErasedInstantiator<Int, any Gizmo>"#, gizmoForwards: true, panelBuildsRow: false),
		(place: #"@Instantiated(fulfilledByType: "DefaultGizmo") let makeGizmo: ErasedInstantiator<Int, any Gizmo>"#, gizmoForwards: true, panelBuildsRow: true),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFillHoldingPlaceFromNodeRecords_whenSeamsOwnTreeCallsSeamItFills(place: String, gizmoForwards: Bool, panelBuildsRow: Bool) async throws {
		try await FilledCallRecordsValueChecks.expectRecordsBuildInlineValues(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Service {}",
					seamFixtureType(named: "Row", declarations: ["@Instantiated let service: any Service"]),
					seamFixtureType(named: "Panel", isSeam: true, declarations: (panelBuildsRow ? ["@Instantiated let row: Row"] : []) + ["@Instantiated let service: any Service"]),
				]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
					"public protocol Gizmo {}",
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: [place]),
					seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let panel: Panel"]),
				].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
				// `DefaultGizmo`, which `App` cannot see, fills the place `Screen`'s fill of `Panel`'s place holds.
				ModuleFixture(name: "Main", packageName: "Other", swiftFileContent: [
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGizmo", fulfilling: "Gizmo", declarations: gizmoForwards ? ["@Forwarded let id: Int"] : []),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screen: Screen"]),
				].map { "import App\nimport Feature\n\n" + $0 }, dependencies: ["App", "Feature"]),
			],
			root: "Screen",
			approvedEntries: [],
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFillHoldingPlaceFromNodeRecords_whenSeamsOwnTreeReachesCallOnTwoPaths(rightBindsToken: Bool) async throws {
		// `Screen`'s tree builds `Panel`, which calls `Feature`'s `Panel` seam, beneath both `Left` and `Right`, so the call is
		// one node reached on two paths. Its fill's place is named by the call's node, never by the path
		// (`SeamBuilderFamilies.innerScopeNames`), so one record serves both paths; where only `Right` binds `token`, the
		// two paths' levels differ beneath the call.
		try await FilledCallRecordsValueChecks.expectRecordsBuildInlineValues(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Service {}",
					seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let service: any Service"]),
				]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
					"public protocol Gizmo {}",
					seamFixtureType(named: "Token", declarations: []),
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated let gizmo: any Gizmo"]),
					seamFixtureType(named: "Left", declarations: ["@Instantiated let panel: Panel"]),
					seamFixtureType(named: "Right", declarations: (rightBindsToken ? ["@Instantiated let token: Token"] : []) + ["@Instantiated let panel: Panel"]),
					seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let left: Left", "@Instantiated let right: Right"]),
				].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
				ModuleFixture(name: "Main", packageName: "Other", swiftFileContent: [
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGizmo", fulfilling: "Gizmo", declarations: ["@Received(onlyIfAvailable: true) let token: Token?"]),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screen: Screen"]),
				].map { "import App\nimport Feature\n\n" + $0 }, dependencies: ["App", "Feature"]),
			],
			root: "Screen",
			approvedEntries: [],
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillCallingSeamsParameter_whenSeamsOwnTreeCallsSeamWhoseFillReadsIt() async throws {
		// `Screen` takes `token`, which only the fill of `Panel`'s place reads: the call hands the fill the declaration
		// `Screen`'s initializer binds, the memo of a deferred parameter, so the fill reads its instance, as the tree does.
		try await FilledCallRecordsValueChecks.expectRecordsBuildInlineValues(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Service {}",
					seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let service: any Service"]),
				]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
					seamFixtureType(named: "Token", declarations: []),
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Received let token: Token"]),
					seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let panel: Panel"]),
				].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
				ModuleFixture(name: "Main", packageName: "Other", swiftFileContent: [
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let token: Token", "@Instantiated let screen: Screen"]),
				].map { "import App\nimport Feature\n\n" + $0 }, dependencies: ["App", "Feature"]),
			],
			root: "Screen",
			approvedEntries: [],
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillCallingSeamsParameter_whenSeamsOwnTreeCallsSeamWhoseFillReadsItOnlyIfAvailable(rootInstantiatesToken: Bool) async throws {
		// `Screen` takes `token` only if available, which only the fill of `Panel`'s place reads: the call hands the fill the
		// declaration `Screen`'s initializer binds, whether its caller passes a value or `nil`, as the tree does.
		try await FilledCallRecordsValueChecks.expectRecordsBuildInlineValues(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Service {}",
					seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let service: any Service"]),
				]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
					seamFixtureType(named: "Token", declarations: []),
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Received(onlyIfAvailable: true) let token: Token?"]),
					seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let panel: Panel"]),
				].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
				ModuleFixture(name: "Main", packageName: "Other", swiftFileContent: [
					seamFixtureType(named: "Root", isRoot: true, declarations: (rootInstantiatesToken ? ["@Instantiated let token: Token"] : []) + ["@Instantiated let screen: Screen"]),
				].map { "import App\nimport Feature\n\n" + $0 }, dependencies: ["App", "Feature"]),
			],
			root: "Screen",
			approvedEntries: [],
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsPlaceInsideFillFromItsBuilder_whenFillIsOfHoleCalledSeamPassesUp() async throws {
		// `Mid` calls `Outer`, which passes up the hole `service` of `Panel`, the seam it calls, and fills it with
		// `DefaultService`, whose place `thing` `Mid` passes up: the place's site path holds `Panel` before the hole's property,
		// as the tree's path of a site inside the fill does, so its records build it from its builder, not from `nil`.
		try await FilledCallRecordsValueChecks.expectRecordsBuildInlineValues(
			modules: [
				ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: [
					"public protocol Service {}",
					"public protocol Thing {}",
					seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let service: any Service"]),
					seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated let panel: Panel"]),
				]),
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated let thing: any Thing"]),
					seamFixtureType(named: "Mid", isSeam: true, declarations: ["@Instantiated let outer: Outer"]),
				].map { "import Session\n\n" + $0 }, dependencies: ["Session"]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultThing", fulfilling: "Thing", declarations: []),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let mid: Mid"]),
				].map { "import Feature\nimport Session\n\n" + $0 }, dependencies: ["Feature", "Session"]),
			],
			root: "Mid",
			approvedEntries: [],
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().mid.outer.panel.service")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesUpBuilderCallFillsNoPlaceOf_whenCallFillsAnotherBuildersPlace() async throws {
		// `Outer`'s call of `Inner` fills the place `kept` and passes `passed` up: the call hands the builder of `passed` the
		// member of the struct `Outer` is handed, as a call that fills nothing passes it.
		try await FilledCallRecordsValueChecks.expectRecordsBuildInlineValues(
			modules: [
				ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: [
					"public protocol Kept {}",
					"public protocol Passed {}",
					seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let kept: any Kept", "@Instantiated let passed: any Passed"]),
				]),
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					seamFixtureType(named: "Badge", isFinalClass: true, declarations: []),
					seamFixtureType(named: "Outer", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let badge: Badge", "@Instantiated let innerBuilder: Instantiator<Inner>"]),
					"""
					@Instantiable(fulfillingAdditionalTypes: [Kept.self])
					public final class KeptImpl: Instantiable, Kept {
					    public init(badge: Badge) {
					        self.badge = badge
					    }

					    @Received let badge: Badge
					}
					""",
				].map { "import Session\n\n" + $0 }, dependencies: ["Session"]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
					seamFixtureType(named: "PassedImpl", isFinalClass: true, declarations: [], conformances: ", Passed")
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Passed.self])\n"),
					seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let outer: Outer"]),
				].map { "import Feature\nimport Session\n\n" + $0 }, dependencies: ["Feature", "Session"]),
			],
			root: "Outer",
			approvedEntries: [],
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.innerBuilder.instantiate()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFillOfEachCaseFromNodeRecords_whenCasesOfOneFillTakeCallersReadsApart() async throws {
		// `Panel`'s place `service` is a case of `Outer`'s call at `Panel`, inside `Screen`, which forwards `tag`, and inside
		// `NestImpl`, the fill of `Nest`'s place, built beneath `NestScreen`, which forwards `id`. `DefaultService` reads `id`
		// and `tag` only if available: all three cases reach one fill node, and only the case inside `NestImpl` takes `id`
		// of the caller's reads. Each case's fill takes the caller's reads it takes, as the tree's.
		try await FilledCallRecordsValueChecks.expectRecordsBuildInlineValues(
			modules: [
				ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: [
					"public protocol NestService {}",
					seamFixtureType(named: "NestScreen", declarations: ["@Forwarded let id: Int", "@Instantiated let nestService: any NestService"]),
					seamFixtureType(named: "Nest", isSeam: true, declarations: ["@Instantiated let nestService: any NestService", "@Instantiated let nestScreenBuilder: Instantiator<NestScreen>"]),
				]),
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Service {}",
					seamFixtureType(named: "Tag", declarations: []),
					seamFixtureType(named: "Screen", declarations: ["@Forwarded let tag: Tag", "@Instantiated let service: any Service"]),
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "NestImpl", fulfilling: "NestService", declarations: ["@Instantiated let service: any Service"]),
					seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let service: any Service", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let nestBuilder: Instantiator<Nest>", "@Received(onlyIfAvailable: true) let tag: Tag?"]),
				].map { "import Session\n\n" + $0 }, dependencies: ["Session"]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Received(onlyIfAvailable: true) let id: Int?", "@Received(onlyIfAvailable: true) let tag: Tag?"]),
					seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated let panel: Panel"]),
				].map { "import Feature\nimport Session\n\n" + $0 }, dependencies: ["Feature", "Session"]),
				ModuleFixture(name: "Main", packageName: "Other", swiftFileContent: [
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let outer: Outer"]),
				].map { "import App\nimport Feature\nimport Session\n\n" + $0 }, dependencies: ["App", "Feature", "Session"]),
			],
			root: "Outer",
			approvedEntries: [],
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_returnsFillsSeamCallAsItsWrappersBuilder_whenPlaceHeldInLazyWrapperIsFilledBySeam() async throws {
		// `Panel`'s place is held in a lazy wrapper, and `Screen` fills it with `DefaultService`, itself a seam: the fill's node
		// is a call of `DefaultService` that the call declares where its place is, and the fill returns what the wrapper
		// wraps, as the tree's fill does.
		let defaultService = seamFixtureType(named: "DefaultService", isSeam: true, declarations: ["@Instantiated let token: Token"], conformances: ", Service")
			.replacingOccurrences(of: "@Instantiable(generateDependencyTree: true)\n", with: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Service.self])\n")
		try await FilledCallRecordsValueChecks.expectRecordsBuildInlineValues(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Service {}",
					seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let service: LazilyInstantiated<any Service>"]),
				]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
					seamFixtureType(named: "Token", declarations: []),
					defaultService,
					seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let panel: Panel"]),
				].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
				ModuleFixture(name: "Main", packageName: "Other", swiftFileContent: [
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screen: Screen"]),
				].map { "import App\nimport Feature\n\n" + $0 }, dependencies: ["App", "Feature"]),
			],
			root: "Screen",
			approvedEntries: [],
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().screen.panel.service.instance")],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
