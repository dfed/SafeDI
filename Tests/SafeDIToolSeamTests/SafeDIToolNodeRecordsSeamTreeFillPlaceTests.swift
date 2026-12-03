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
		try await FilledCallRecordsValueChecks.expectRecordsBuildTreesValues(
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
		try await FilledCallRecordsValueChecks.expectRecordsBuildTreesValues(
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
	mutating func generate_laysOutFillHoldingPlaceFromNodeRecords_whenFilledPlaceIsBeneathLevelOfCalledSeam() async throws {
		// `Panel`'s place is `Row`'s, a level beneath `Panel`'s root: the place inside `Screen`'s fill of it is at `Row`'s
		// path in `Panel`'s tree (`SeamSignature.Hole.pathBeforePropertyInItsFill`), which its records read it at.
		try await FilledCallRecordsValueChecks.expectRecordsBuildTreesValues(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Service {}",
					seamFixtureType(named: "Row", declarations: ["@Instantiated let service: any Service"]),
					seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let row: Row"]),
				]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
					"public protocol Gizmo {}",
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated let gizmo: any Gizmo"]),
					seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let panel: Panel"]),
				].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
				ModuleFixture(name: "Main", packageName: "Other", swiftFileContent: [
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGizmo", fulfilling: "Gizmo", declarations: []),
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
	mutating func generate_laysOutFilledCallFromNodeRecords_whenSeamsOwnTreeFillsCalledSeamWithTypeHoldingNoPlace() async throws {
		// `Hub`'s own tree calls `Screen` and fills its place with `DefaultApi`, whose tree holds no place of `Hub` and reads
		// the `token` `Hub` builds before the call.
		try await FilledCallRecordsValueChecks.expectRecordsBuildTreesValues(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Api {}",
					seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let api: any Api"]),
				]),
				ModuleFixture(name: "Mid", packageName: "Other", swiftFileContent: [
					seamFixtureType(named: "Token", declarations: []),
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultApi", fulfilling: "Api", declarations: ["@Received let token: Token"]),
					seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated let token: Token", "@Instantiated let screen: Screen"]),
				].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let hub: Hub"]),
				].map { "import Feature\nimport Mid\n\n" + $0 }, dependencies: ["Feature", "Mid"]),
			],
			root: "Hub",
			approvedEntries: [],
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFilledCallFromNodeRecords_whenCaseOfCalledSeamHoldsTwoPlaces(callerIsSeam: Bool) async throws {
		// `Screen` builds `Row` twice, so its one case `api` of `Row_Scope` holds two places, whose fills `Hub`'s call
		// reaches as two nodes: one fill emits code for both (`ScopeGenerator.fillCaseKey(of:)`), and the other node is laid
		// out as nothing.
		try await FilledCallRecordsValueChecks.expectRecordsBuildTreesValues(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Api {}",
					seamFixtureType(named: "Row", declarations: ["@Instantiated let api: any Api"]),
					seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let first: Row", "@Instantiated let second: Row"]),
				]),
				ModuleFixture(name: "Mid", packageName: "Other", swiftFileContent: [
					seamFixtureType(named: "Token", declarations: []),
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultApi", fulfilling: "Api", declarations: ["@Received let token: Token"]),
					seamFixtureType(named: "Hub", isSeam: callerIsSeam, declarations: ["@Instantiated let token: Token", "@Instantiated let screen: Screen"]),
				].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let hub: Hub"]),
				].map { "import Feature\nimport Mid\n\n" + $0 }, dependencies: ["Feature", "Mid"]),
			],
			root: callerIsSeam ? "Hub" : "Root",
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
		try await FilledCallRecordsValueChecks.expectRecordsBuildTreesValues(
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
		try await FilledCallRecordsValueChecks.expectRecordsBuildTreesValues(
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

	// MARK: Private

	private var filesToDelete: [URL]
}
