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

/// A cycle a fill closes is judged against the stack the fill was built with: a repeat of a property of the filled seam's
/// path, built for the same concrete type. A property of that label and type built for another fulfiller is built again,
/// as inline builds it.
struct SafeDIToolSeamFillCycleTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Fixtures

	private static let protocols = ["public protocol Widget {}", "public protocol Gadget {}", "public protocol Pane {}", "public protocol Gizmo {}"]
	private static let rootOfInner = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let inner: Inner"])

	private static func modules(feature: [String], app: [String]) -> [ModuleFixture] {
		SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app)
	}

	private static func fulfilling(_ name: String, _ fulfilled: String, _ declarations: [String] = []) -> String {
		seamFixtureType(named: name, declarations: declarations, conformances: ", \(fulfilled)")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilled).self])\n")
	}

	/// Expects `app`'s fill of `feature`'s holes to compile and build the values of the graph with every fulfiller in `Feature`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectFillBuildsVisibleBuildsValues(feature: [String], fulfillers: [String], root: String, probe: String = "Root()", sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let modules = Self.modules(feature: feature, app: fulfillers + [root])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		try await expectCompiledFillBuildsVisibleBuildsValues(output, feature: feature, fulfillers: fulfillers, root: root, probe: probe, sourceLocation: sourceLocation)
	}

	/// Expects `output`, generated for `app`'s fill of `feature`'s holes with its compilation's outcome returned, to have
	/// compiled and to build the values of the graph with every fulfiller in `Feature`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectCompiledFillBuildsVisibleBuildsValues(_ output: MultiModuleTestOutput, feature: [String], fulfillers: [String], root: String, probe: String = "Root()", sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let modules = Self.modules(feature: feature, app: fulfillers + [root])
		let visibleModules = Self.modules(feature: feature + fulfillers, app: [root])
		guard compileVerificationIsEnabled else { return }
		let compilation = try #require(output.compilation, sourceLocation: sourceLocation)
		#expect(compilation.modules.map(\.exitCode) == output.moduleNames.map { _ in 0 }, sourceLocation: sourceLocation)
		let visibleOutput = try await executeSafeDIToolMultiModuleTest(modules: visibleModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: visibleOutput, modules: visibleModules),
			probes: [DifferentialValueProbe(probe)],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	// MARK: A property of the path's label and type, built for another fulfiller

	@Test(arguments: ["any Pane", "LazilyInstantiated<any Pane>"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsFill_whenHolesOwnPropertyRepeatsPathPropertyBuiltForAnotherFulfiller(rowPane: String) async throws {
		try await expectFillBuildsVisibleBuildsValues(
			feature: Self.protocols + [
				seamFixtureType(named: "Row", declarations: ["@Instantiated public let pane: \(rowPane)"]),
				seamFixtureType(named: "PaneA", declarations: ["@Instantiated public let rowMaker: Instantiator<Row>"], conformances: ", Pane"),
				seamFixtureType(named: "Inner", isSeam: true, declarations: [#"@Instantiated(fulfilledByType: "PaneA") public let pane: any Pane"#]),
			],
			fulfillers: [Self.fulfilling("DefaultPane", "Pane")],
			root: Self.rootOfInner,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsFulfillersProperty_whenFillDeclaresPathPropertyBuiltForAnotherFulfiller() async throws {
		try await expectFillBuildsVisibleBuildsValues(
			feature: Self.protocols + [
				seamFixtureType(named: "Row", declarations: ["@Instantiated public let widget: any Widget"]),
				seamFixtureType(named: "PaneA", declarations: ["@Instantiated public let rowMaker: Instantiator<Row>"], conformances: ", Pane"),
				seamFixtureType(named: "PaneC", declarations: [], conformances: ", Pane"),
				seamFixtureType(named: "Inner", isSeam: true, declarations: [#"@Instantiated(fulfilledByType: "PaneA") public let pane: any Pane"#]),
			],
			fulfillers: [Self.fulfilling("DefaultWidget", "Widget", [#"@Instantiated(fulfilledByType: "PaneC") public let pane: any Pane"#])],
			root: Self.rootOfInner,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNestedFill_whenItsHolesOwnPropertyRepeatsNestedSeamsPathPropertyBuiltForAnotherFulfiller() async throws {
		try await expectFillBuildsVisibleBuildsValues(
			feature: Self.protocols + [
				seamFixtureType(named: "RowA", declarations: ["@Instantiated public let widget: any Widget"]),
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let rowMaker: Instantiator<RowA>"]),
				seamFixtureType(named: "RowB", declarations: ["@Instantiated public let pane: any Pane"]),
				seamFixtureType(named: "PaneB", declarations: ["@Instantiated public let rowMaker: Instantiator<RowB>"], conformances: ", Pane"),
				seamFixtureType(named: "Deep", isSeam: true, declarations: [#"@Instantiated(fulfilledByType: "PaneB") public let pane: any Pane"#]),
			],
			fulfillers: [
				Self.fulfilling("DefaultWidget", "Widget", ["@Instantiated public let deep: Deep"]),
				Self.fulfilling("DefaultPane", "Pane"),
			],
			root: Self.rootOfInner,
		)
	}

	// MARK: A closer is judged only against the stack it was built with

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillClosesCycleInSeamTree_namingTheNearestFill_whenNestedFillClosesOnItsSeamsPath() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultGizmo.swift"]):9:5: error: SafeDI cannot fill the builder for `RowB`’s `gizmo: any Gizmo` (`gizmo` of `gizmoBuilder`) in `Deep`’s dependency tree: `DefaultGizmo`, which fills it, instantiates `pane: any Pane`, which `Deep`’s tree is building where it builds `gizmo` (Deep -> pane -> PaneB -> rowMaker -> RowB -> gizmo -> DefaultGizmo -> pane). Code generated outside module `Feature` cannot refer to the function `Deep`’s initializer builds `Pane` with, and building it again would hand it other values than `Deep`’s tree holds. Instantiate `Deep` where `DefaultGizmo` builds `Pane` (`@Instantiated let deepBuilder: Instantiator<Deep>`), so the cycle re-enters through the initializer SafeDI generates for `Deep`, or declare an @Instantiable type that fulfills `Gizmo` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Deep.swift"]):7:5: note: `Deep` instantiates `pane: any Pane` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: Self.protocols + [
						seamFixtureType(named: "RowA", declarations: ["@Instantiated public let widget: any Widget"]),
						seamFixtureType(named: "PaneA", declarations: ["@Instantiated public let rowMaker: Instantiator<RowA>"], conformances: ", Pane"),
						seamFixtureType(named: "Inner", isSeam: true, declarations: [#"@Instantiated(fulfilledByType: "PaneA") public let pane: any Pane"#]),
						seamFixtureType(named: "RowB", declarations: ["@Instantiated public let gizmo: any Gizmo"]),
						seamFixtureType(named: "PaneB", declarations: ["@Instantiated public let rowMaker: Instantiator<RowB>"], conformances: ", Pane"),
						seamFixtureType(named: "Deep", isSeam: true, declarations: [#"@Instantiated(fulfilledByType: "PaneB") public let pane: any Pane"#]),
					],
					app: [
						Self.fulfilling("DefaultWidget", "Widget", ["@Instantiated public let deep: Deep"]),
						Self.fulfilling("DefaultGizmo", "Gizmo", [#"@Instantiated(fulfilledByType: "PaneB") public let pane: any Pane"#]),
						Self.rootOfInner,
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: What a fill's root can repeat

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rejectsFulfillerOfASeamsPathType_whenAnotherModuleDeclaresThatTypeAgain() async {
		// The only way a fill's root, the type that fulfills the hole, could close on a stack entry is to be built for that
		// entry's concrete type, which the seam's module builds. A second declaration of the entry's type in the filler's
		// module, the one way to make a type the seam's module builds fulfill the hole only there, is rejected as a duplicate.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["File.swift"]):3:1: error: Found multiple @Instantiable types or extensions that fulfill `PaneA`, in modules `App` and `Feature`. Each type can be fulfilled by only one @Instantiable declaration a module can name. If `PaneA` names different types, rename one. If it names one type, keep one, and remove `PaneA` from the others’ `fulfillingAdditionalTypes` or remove their @Instantiable.
			\(fixtures["Feature"]!["PaneA.swift"]):1:1: error: Found multiple @Instantiable types or extensions that fulfill `PaneA`, in modules `App` and `Feature`. Each type can be fulfilled by only one @Instantiable declaration a module can name. If `PaneA` names different types, rename one. If it names one type, keep one, and remove `PaneA` from the others’ `fulfillingAdditionalTypes` or remove their @Instantiable.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: Self.protocols + [
						seamFixtureType(named: "Row", declarations: ["@Instantiated public let pane: any Pane"]),
						seamFixtureType(named: "PaneA", declarations: ["@Instantiated public let rowMaker: Instantiator<Row>"]),
						seamFixtureType(named: "Inner", isSeam: true, declarations: [#"@Instantiated(fulfilledByType: "PaneA") public let pane: any Pane"#]),
					],
					app: [
						"""
						@Instantiable(fulfillingAdditionalTypes: [Pane.self])
						extension PaneA: Instantiable, Pane {
						    public static func instantiate(rowMaker: Instantiator<Row>) -> PaneA {
						        PaneA(rowMaker: rowMaker)
						    }
						}
						""",
						Self.rootOfInner,
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: The rename remedy

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillClosesCycleInSeamTree_offeringNoRename_whenClosedOnPropertyDoesNotOwnTheHole() async {
		// `panel` builds `Panel`, which does not declare `widget`, so a rename would build `Panel` again, under the fill,
		// and close the cycle on the same declarations: only re-entering through the seam's initializer stops it.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultGadget.swift"]):10:5: error: SafeDI cannot fill the builder for `DefaultWidget`’s `gadget: any Gadget` (`gadget` of `gadgetBuilder`) in `Host`’s dependency tree: `DefaultGadget`, which fills it, instantiates `panel: Panel`, which `Host`’s tree is building where it builds `gadget` (Host -> shell -> Shell -> inner -> Inner -> panel -> Panel -> rowMaker -> Row -> widget -> DefaultWidget -> gadget -> DefaultGadget -> panel). Code generated outside module `Upper` cannot refer to the function `Host`’s initializer builds `Panel` with, and building it again would hand it other values than `Host`’s tree holds. Instantiate `Host` where `DefaultGadget` builds `Panel` (`@Instantiated let hostBuilder: Instantiator<Host>`), so the cycle re-enters through the initializer SafeDI generates for `Host`, or declare an @Instantiable type that fulfills `Gadget` in module `Upper` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Inner.swift"]):7:5: note: `Inner` instantiates `panel: Panel` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
						"public protocol Widget {}",
						"public protocol Gadget {}",
						seamFixtureType(named: "Row", declarations: ["@Instantiated public let widget: any Widget"]),
						seamFixtureType(named: "Panel", declarations: ["@Instantiated public let rowMaker: Instantiator<Row>"]),
						seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let panel: Panel"]),
						seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated public let inner: Inner"]),
					]),
					ModuleFixture(name: "Upper", packageName: "Other", swiftFileContent: [
						Self.fulfilling("DefaultWidget", "Widget", ["@Instantiated public let gadget: any Gadget"]),
						seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated public let shell: Shell"]),
					].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
					ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
						Self.fulfilling("DefaultGadget", "Gadget", ["@Instantiated public let panel: Panel"]),
						seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let host: Host"]),
					].map { "import Feature\nimport Upper\n\n" + $0 }, dependencies: ["Feature", "Upper"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsFill_afterTheRenameRemedy_whenClosedOnPropertyOwnsTheHole() async throws {
		// The rename the error offers where the property closed on builds the type that declares the hole.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(
				feature: Self.protocols + [
					seamFixtureType(named: "Panel", declarations: ["@Instantiated public let widget: any Widget"]),
					seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let panelMaker: Instantiator<Panel>"]),
				],
				app: [Self.fulfilling("DefaultWidget", "Widget", ["@Instantiated public let renamed: Instantiator<Panel>"]), Self.rootOfInner],
			),
			integration: .moduleInfo,
			compileVerification: .returningOutcomeOnly,
			filesToDelete: &filesToDelete,
		)
		guard compileVerificationIsEnabled else { return }
		let compilation = try #require(output.compilation)
		#expect(compilation.modules.map(\.exitCode) == output.moduleNames.map { _ in 0 })
	}

	// MARK: A cycle a fill closes on a value its seam's tree declares

	// `SignedIn` instantiates `aBuilder` and the hole `router`, and `AScreen`, which `aBuilder` builds, receives `router`.
	// Received only if available, the fill's `aBuilder` would be a value `SignedIn`’s tree binds after it calls the fill’s
	// builder, which that builder’s values struct cannot carry: the cycle’s error states only the removal.

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsCycleStatingOnlyRemoval_whenFillReceivesBuilderItsSeamDeclaresBesideTheHole() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveRouter.swift"]):9:5: error: Dependency cycle: @Instantiated `aBuilder: Instantiator<AScreen>` -> @Received `router: any Router` -> @Received `aBuilder: Instantiator<AScreen>`. `aBuilder: Instantiator<AScreen>` is received while it is still being instantiated. Remove this @Received property.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: Self.routerFeature,
					app: [Self.fulfilling("LiveRouter", "Router", ["@Received public let aBuilder: Instantiator<AScreen>"]), Self.rootOfSignedIn],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsCycleStatingOnlyRemoval_whenTypeTheFillBuildsReceivesBuilderItsSeamDeclaresBesideTheHole() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["RouteLog.swift"]):9:5: error: Dependency cycle: @Instantiated `aBuilder: Instantiator<AScreen>` -> @Received `router: any Router` -> @Received `aBuilder: Instantiator<AScreen>`. `aBuilder: Instantiator<AScreen>` is received while it is still being instantiated. Remove this @Received property.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: Self.routerFeature,
					app: [
						Self.fulfilling("LiveRouter", "Router", ["@Instantiated public let log: RouteLog"]),
						seamFixtureType(named: "RouteLog", declarations: ["@Received public let aBuilder: Instantiator<AScreen>"]),
						Self.rootOfSignedIn,
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsFill_whenFillNoLongerReceivesBuilderAsCycleErrorSays() async throws {
		try await expectFillBuildsVisibleBuildsValues(
			feature: Self.routerFeature,
			fulfillers: [Self.fulfilling("LiveRouter", "Router")],
			root: Self.rootOfSignedIn,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsCycleStatingBothRemedies_whenSeamsModuleDeclaresTheTypeThatReceivesBuilder() async {
		// With `LiveRouter` in `Feature`, `router` is no hole: `SignedIn`’s own tree builds it, and either remedy works.
		await assertThrowsMultiModuleError(inModule: "Feature", diagnostics: { fixtures in
			"""
			\(fixtures["Feature"]!["LiveRouter.swift"]):7:5: error: Dependency cycle: @Instantiated `aBuilder: Instantiator<AScreen>` -> @Received `router: any Router` -> @Received `aBuilder: Instantiator<AScreen>`. `aBuilder: Instantiator<AScreen>` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: Self.routerFeature + [Self.fulfilling("LiveRouter", "Router", ["@Received public let aBuilder: Instantiator<AScreen>"])],
					app: [Self.rootOfSignedIn],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSeam_whenSeamsModuleDeclaresTypeThatReceivesBuilderOnlyIfAvailableAsCycleErrorSays() async throws {
		try await expectFillBuildsVisibleBuildsValues(
			feature: Self.routerFeature + [Self.fulfilling("LiveRouter", "Router", ["@Received(onlyIfAvailable: true) public let aBuilder: Instantiator<AScreen>?"])],
			fulfillers: [],
			root: Self.rootOfSignedIn,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsCycleStatingBothRemedies_whenFillsOwnTreeDeclaresTheBuilderItReceives() async {
		// The cycle lies inside the fill, which declares `screenBuilder` itself: received only if available, it reads the
		// fill's own value, which the fill's builder binds, so either remedy works.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["RouteLog.swift"]):9:5: error: Dependency cycle: @Instantiated `screenBuilder: Instantiator<RouteScreen>` -> @Received `log: RouteLog` -> @Received `screenBuilder: Instantiator<RouteScreen>`. `screenBuilder: Instantiator<RouteScreen>` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: Self.routerFeature,
					app: [
						Self.fulfilling("LiveRouter", "Router", ["@Instantiated public let screenBuilder: Instantiator<RouteScreen>", "@Instantiated public let log: RouteLog"]),
						seamFixtureType(named: "RouteScreen", declarations: ["@Received public let log: RouteLog"]),
						seamFixtureType(named: "RouteLog", declarations: ["@Received public let screenBuilder: Instantiator<RouteScreen>"]),
						Self.rootOfSignedIn,
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsFill_whenFillsOwnTreeReceivesBuilderItDeclaresOnlyIfAvailableAsCycleErrorSays() async throws {
		try await expectFillBuildsVisibleBuildsValues(
			feature: Self.routerFeature,
			fulfillers: [
				Self.fulfilling("LiveRouter", "Router", ["@Instantiated public let screenBuilder: Instantiator<RouteScreen>", "@Instantiated public let log: RouteLog"]),
				seamFixtureType(named: "RouteScreen", declarations: ["@Received public let log: RouteLog"]),
				seamFixtureType(named: "RouteLog", declarations: ["@Received(onlyIfAvailable: true) public let screenBuilder: Instantiator<RouteScreen>?"]),
			],
			root: Self.rootOfSignedIn,
		)
	}

	// MARK: A cycle a fill closes on a value its caller declares

	// `Root` instantiates `aBuilder` and `signedIn`, the fill of `SignedIn`’s `router` receives `aBuilder`, and `AScreen`,
	// which `aBuilder` builds, receives `signedIn`. `SignedIn`’s tree declares no `aBuilder`, so the fill reads `Root`’s, as
	// inline: received only if available, it is `nil` there as inline, and the cycle’s error keeps both remedies.

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsCycleStatingBothRemedies_whenFillReceivesBuilderItsCallerDeclares() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveRouter.swift"]):9:5: error: Dependency cycle: @Instantiated `aBuilder: Instantiator<AScreen>` -> @Received `signedIn: SignedIn` -> @Received `aBuilder: Instantiator<AScreen>`. `aBuilder: Instantiator<AScreen>` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: Self.signedInFeature,
					app: [Self.fulfilling("LiveRouter", "Router", ["@Received public let aBuilder: Instantiator<AScreen>"]), Self.rootOfBuilderAndSignedIn],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsFill_whenFillReceivesBuilderItsCallerDeclaresOnlyIfAvailableAsCycleErrorSays() async throws {
		try await expectFillBuildsVisibleBuildsValues(
			feature: Self.signedInFeature,
			fulfillers: [Self.fulfilling("LiveRouter", "Router", ["@Received(onlyIfAvailable: true) public let aBuilder: Instantiator<AScreen>?"])],
			root: Self.rootOfBuilderAndSignedIn,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsFill_whenFillNoLongerReceivesBuilderItsCallerDeclaresAsCycleErrorSays() async throws {
		try await expectFillBuildsVisibleBuildsValues(
			feature: Self.signedInFeature,
			fulfillers: [Self.fulfilling("LiveRouter", "Router")],
			root: Self.rootOfBuilderAndSignedIn,
		)
	}

	// MARK: A seam call its own fill builds again under the label a route outside the fills builds it under

	// `Live` fills `Home`'s `api` and instantiates `homeBuilder`, which `Root` instantiates too: the fill builds a builder of
	// its own, as inline builds it, rather than closing a cycle on `Root`'s.

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsFillsOwnBuilderOfSeam_whenRootDeclaresBuilderOfSeamUnderFillsLabel() async throws {
		try await expectFillBuildsVisibleBuildsValues(
			feature: ["public protocol Api {}", seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let api: any Api"])],
			fulfillers: [Self.fulfilling("Live", "Api", ["@Instantiated public let homeBuilder: Instantiator<Home>"])],
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home", "@Instantiated public let homeBuilder: Instantiator<Home>"]),
			probe: "{ () -> Any in\n\tlet root = Root()\n\treturn (root, root.homeBuilder.instantiate())\n}()",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsFillsOwnBuilderOfSeam_whenRootDeclaresBuilderOfSeamUnderFillsLabelBesideLoopOfBuilders() async throws {
		// As above, where `Root` also builds a loop of builders (`Join` and `Join2`, which `Y` enters too), so the world is
		// built two ways.
		try await expectFillBuildsVisibleBuildsValues(
			feature: ["public protocol Api {}", seamFixtureType(named: "Other", isSeam: true, declarations: ["@Instantiated public let api: any Api"])],
			fulfillers: [
				Self.fulfilling("A", "Api", ["@Instantiated public let otherBuilder: Instantiator<Other>"]),
				seamFixtureType(named: "Y", declarations: ["@Instantiated public let join2Builder: Instantiator<Join2>"]),
				seamFixtureType(named: "Join", declarations: ["@Instantiated public let join2Builder: Instantiator<Join2>"]),
				seamFixtureType(named: "Join2", declarations: ["@Instantiated public let joinBuilder: Instantiator<Join>"]),
			],
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let joinBuilder: Instantiator<Join>", "@Instantiated public let yBuilder: Instantiator<Y>", "@Instantiated public let otherBuilder: Instantiator<Other>"]),
			probe: "{ () -> Any in\n\tlet root = Root()\n\tlet other = root.otherBuilder.instantiate()\n\treturn (root, other, root.joinBuilder.instantiate().join2Builder.instantiate(), root.yBuilder.instantiate())\n}()",
		)
	}

	// MARK: A seam call built only inside another seam's fill whose own fill is that fill's type

	// `F0` fills both `Inner`'s and `S`'s `p0`, and builds `S`: `S`'s fill is built afresh beneath `S`'s call, as inline
	// builds it, rather than closing on the `F0` of `Inner`'s fill, whose function `S`'s dispatcher does not name.

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsFillOfSeamCallInsideAnotherSeamsFill_whenOneTypeFillsBothSeamsHoles() async throws {
		try await expectFillBuildsVisibleBuildsValues(
			feature: [
				"public protocol P0 {}",
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let p0: any P0"]),
				seamFixtureType(named: "S", isSeam: true, declarations: ["@Instantiated public let p0: any P0"]),
			],
			fulfillers: [Self.fulfilling("F0", "P0", ["@Instantiated public let sBuilder: Instantiator<S>"])],
			root: Self.rootOfInner,
			probe: "{ () -> Any in\n\tlet root = Root()\n\tlet s = (root.inner.p0 as! F0).sBuilder.instantiate()\n\treturn (root, s, (s.p0 as! F0).sBuilder.instantiate())\n}()",
		)
	}

	// `Live` fills `Home`'s `api` and, through a loop of builders (`Join` and `Join2`), builds `Other`, whose own fill is
	// `Live` again, which closes its cycle on `Home`'s fill's `Join`. `Y` builds the loop's `Join2` too, so the world's
	// cycles are laid out from their per-type plan, whose variants hold `Other`'s call between `Join` and the fill, which
	// the plan does not build: the world is refused there (`kind cycleMemberBuiltTwoWays`). Without `Y`, `Other`'s fill is
	// declared where its call is and closes on `Join`'s function, as 2.4.5 builds it.

	@Test
	mutating func generate_refusesSeamWorld_whenSeamCallInsideAnotherSeamsFillIsBuiltAgainByItsOwnFillThroughLoopOfBuilders() async {
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let modules = Self.modules(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let api: any Api"]),
				seamFixtureType(named: "Other", isSeam: true, declarations: ["@Instantiated public let api: any Api"]),
			],
			app: [
				Self.fulfilling("Live", "Api", ["@Instantiated public let joinBuilder: Instantiator<Join>", "@Instantiated public let yBuilder: Instantiator<Y>"]),
				seamFixtureType(named: "Y", declarations: ["@Instantiated public let join2Builder: Instantiator<Join2>"]),
				seamFixtureType(named: "Join", declarations: ["@Instantiated public let join2Builder: Instantiator<Join2>", "@Instantiated public let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "Join2", declarations: ["@Instantiated public let joinBuilder: Instantiator<Join>"]),
				seamFixtureType(named: "B", declarations: ["@Instantiated public let otherBuilder: Instantiator<Other>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home"]),
			],
		)
		var messages = [String]()
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
		} catch {
			messages = "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: seam-world root tree (kind cycleMemberBuiltTwoWays). Please file an issue with this graph."])
	}

	// MARK: A seam call inside another seam's fill, of a seam a route outside the fills calls too

	// `Live` fills both `Home`'s and `Other`'s `api` and builds `Other`, which `Root` builds too: `Other`'s call inside
	// `Home`'s fill names the fill function `Root`'s call of `Other` declares at the root's top, as 2.4.5 declares each
	// call's fill once there, rather than declaring carriers of its own that the fill's shared body cannot reach.

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSeamCallInsideAnotherSeamsFill_whenRootBuildsBuilderOfThatSeamUnderFillsLabel() async throws {
		try await expectFillBuildsVisibleBuildsValues(
			feature: Self.homeAndOtherFeature,
			fulfillers: [Self.fulfilling("Live", "Api", ["@Instantiated public let otherBuilder: Instantiator<Other>"])],
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home", "@Instantiated public let otherBuilder: Instantiator<Other>"]),
			probe: "{ () -> Any in\n\tlet root = Root()\n\tlet other = root.otherBuilder.instantiate()\n\treturn (root, other, (root.home.api as! Live).otherBuilder.instantiate(), (other.api as! Live).otherBuilder.instantiate())\n}()",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSeamCallInsideAnotherSeamsFill_whenRootBuildsThatSeamUnderAnotherLabel() async throws {
		// As above, where `Live` builds `Other` through `B`, under a label `Root` does not build it under.
		try await expectFillBuildsVisibleBuildsValues(
			feature: Self.homeAndOtherFeature,
			fulfillers: [
				Self.fulfilling("Live", "Api", ["@Instantiated public let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "B", declarations: ["@Instantiated public let otherBuilder: Instantiator<Other>"]),
			],
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home", "@Instantiated public let other: Other"]),
			probe: "{ () -> Any in\n\tlet root = Root()\n\tlet other = (root.home.api as! Live).bBuilder.instantiate().otherBuilder.instantiate()\n\treturn (root, other, (other.api as! Live).bBuilder.instantiate(), (root.other.api as! Live).bBuilder.instantiate())\n}()",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSeamCallInsideAnotherSeamsFill_whenFillBuildsThatSeamAsConstantUnderLabelRootBuildsItUnder() async throws {
		// As above, where `B` builds `Other` as a constant under the label `Root` builds it under: the walk copies no call
		// of `Other` beneath the fills, as it copies a builder of it, and the call inside `Home`'s fill builds what inline does.
		try await expectFillBuildsVisibleBuildsValues(
			feature: Self.homeAndOtherFeature,
			fulfillers: [
				Self.fulfilling("Live", "Api", ["@Instantiated public let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "B", declarations: ["@Instantiated public let other: Other"]),
			],
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home", "@Instantiated public let other: Other"]),
			probe: "{ () -> Any in\n\tlet root = Root()\n\tlet other = (root.home.api as! Live).bBuilder.instantiate().other\n\treturn (root, other, (other.api as! Live).bBuilder.instantiate(), (root.other.api as! Live).bBuilder.instantiate())\n}()",
		)
	}

	// `Live` fills both `Home`'s and `Other`'s `api` and builds `Other`, which `Root` builds too, and `Live2` fills `Home`'s
	// `api2` and builds `Other` as well: `Other`'s call inside `Live2` lays out a fill of `Other` of its own, so the root
	// keeps `Other`'s fill functions where each call declares them, and `Other`'s call inside `Home`'s `api` fill builds its
	// fill afresh, as the call inside `Live2` does, rather than naming a fill function nothing around it declares.

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSeamCallInsideAnotherSeamsFill_whenAnotherFillOfThatSeamsCallerBuildsThatSeamToo() async throws {
		try await expectFillBuildsVisibleBuildsValues(
			feature: [
				"public protocol Api {}",
				"public protocol Api2 {}",
				seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let api: any Api", "@Instantiated public let api2: any Api2"]),
				seamFixtureType(named: "Other", isSeam: true, declarations: ["@Instantiated public let api: any Api"]),
			],
			fulfillers: [
				Self.fulfilling("Live", "Api", ["@Instantiated public let otherBuilder: Instantiator<Other>"]),
				Self.fulfilling("Live2", "Api2", ["@Instantiated public let otherBuilder: Instantiator<Other>"]),
			],
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home", "@Instantiated public let other: Other", "@Instantiated public let otherBuilder: Instantiator<Other>"]),
			probe: "{ () -> Any in\n\tlet root = Root()\n\tlet other = (root.home.api as! Live).otherBuilder.instantiate()\n\treturn (root, other, (other.api as! Live).otherBuilder.instantiate(), (root.home.api2 as! Live2).otherBuilder.instantiate(), root.otherBuilder.instantiate())\n}()",
		)
	}

	// MARK: A fill of a seam call inside another seam's fill closing a cycle on that fill's tree

	// `Live` fills both `Home`'s and `Other`'s `api`, and builds `Mid`, which builds `Other`: inside `Home`'s fill, `Other`'s
	// fill builds `Mid` again, which closes the cycle on the `Mid` that `Home`'s fill builds. The fill is declared where
	// `Other`'s call is, in reach of that `Mid`'s function, rather than once at the root's top, out of its reach.

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresFillWhereItsCallIs_whenFillClosesCycleOnPlaceOfEnclosingFill() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(feature: Self.homeAndOtherFeature, app: Self.midBuildingOther + [Self.rootOfHome]),
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_apiBuilder_Home_api() -> any Api {
		            func __safeDI_api() -> Live {
		                func __safeDI_mid() -> Mid {
		                    func __safeDI_otherBuilder() -> Other {
		                        _ = Other.__safeDI_Other_D0DF39ED60BA8025.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        func __safeDI_apiBuilder_Other_api() -> any Api {
		                            func __safeDI_api() -> Live {
		                                let mid: Mid = __safeDI_mid()
		                                return Live(mid: mid)
		                            }
		                            let api: any Api = __safeDI_api()
		                            return api
		                        }
		                        func __safeDI_apiBuilder_Other() -> Other.__safeDI_ApiCarrier<any Api> {
		                            .init(api: { __safeDI_apiBuilder_Other_api() })
		                        }
		                        return Other(__safeDI_apiBuilder: __safeDI_apiBuilder_Other())
		                    }
		                    let otherBuilder = Instantiator<Other>(__safeDI_otherBuilder)
		                    return Mid(otherBuilder: otherBuilder)
		                }
		                let mid: Mid = __safeDI_mid()
		                return Live(mid: mid)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_Home() -> Home.__safeDI_ApiCarrier<any Api> {
		            .init(api: { __safeDI_apiBuilder_Home_api() })
		        }
		        func __safeDI_home() -> Home {
		            _ = Home.__safeDI_Home_59C182C3751C58E0.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Home(__safeDI_apiBuilder: __safeDI_apiBuilder_Home())
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSeamCallInsideAnotherSeamsFill_whenItsFillClosesCycleOnPlaceOfEnclosingFill() async throws {
		try await expectFillBuildsVisibleBuildsValues(
			feature: Self.homeAndOtherFeature,
			fulfillers: Self.midBuildingOther,
			root: Self.rootOfHome,
			probe: "{ () -> Any in\n\tlet root = Root()\n\tlet other = (root.home.api as! Live).mid.otherBuilder.instantiate()\n\treturn (root, other, (other.api as! Live).mid.otherBuilder.instantiate())\n}()",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSeamCallInsideAnotherSeamsFill_whenItsFillClosesCycleOnLoopOfBuildersOfEnclosingFill() async throws {
		// As above, where `Live` builds `Other` through a loop of builders, `Join` and `Join2`, which `Other`'s fill closes on.
		try await expectFillBuildsVisibleBuildsValues(
			feature: Self.homeAndOtherFeature,
			fulfillers: [
				Self.fulfilling("Live", "Api", ["@Instantiated public let joinBuilder: Instantiator<Join>"]),
				seamFixtureType(named: "Join", declarations: ["@Instantiated public let join2Builder: Instantiator<Join2>", "@Instantiated public let otherBuilder: Instantiator<Other>"]),
				seamFixtureType(named: "Join2", declarations: ["@Instantiated public let joinBuilder: Instantiator<Join>"]),
			],
			root: Self.rootOfHome,
			probe: "{ () -> Any in\n\tlet root = Root()\n\tlet join = (root.home.api as! Live).joinBuilder.instantiate()\n\tlet other = join.otherBuilder.instantiate()\n\treturn (root, join, join.join2Builder.instantiate().joinBuilder.instantiate(), other, (other.api as! Live).joinBuilder.instantiate().otherBuilder.instantiate())\n}()",
		)
	}

	// `Live` fills `Home`'s, `Other`'s and `Third`'s `api`, and builds `Other` and `Third`: inside `Other`'s fill, `Third`'s
	// fill is `Live` again, the node of `Other`'s fill, which reads nothing from above. `Third`'s fill calls `Home`'s fill
	// function, which builds what its own tree would, as 2.4.5's fills of every call of the three seams call one shared body.

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsEnclosingCallsFillFunction_whenFillClosesCycleOnFillOfEnclosingCall() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(feature: Self.homeOtherAndThirdFeature, app: [Self.liveBuildingOtherAndThird, Self.rootOfHome]),
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_apiBuilder_Home_api() -> any Api {
		            func __safeDI_api() -> Live {
		                func __safeDI_otherBuilder() -> Other {
		                    _ = Other.__safeDI_Other_D0DF39ED60BA8025.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Other(__safeDI_apiBuilder: __safeDI_apiBuilder_Other())
		                }
		                let otherBuilder = Instantiator<Other>(__safeDI_otherBuilder)
		                func __safeDI_thirdBuilder() -> Third {
		                    _ = Third.__safeDI_Third_F166B17DEFB41F94.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Third(__safeDI_apiBuilder: __safeDI_apiBuilder_Third())
		                }
		                let thirdBuilder = Instantiator<Third>(__safeDI_thirdBuilder)
		                return Live(otherBuilder: otherBuilder, thirdBuilder: thirdBuilder)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_Other_api() -> any Api {
		            func __safeDI_api() -> Live {
		                func __safeDI_otherBuilder() -> Other {
		                    _ = Other.__safeDI_Other_D0DF39ED60BA8025.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Other(__safeDI_apiBuilder: __safeDI_apiBuilder_Other())
		                }
		                let otherBuilder = Instantiator<Other>(__safeDI_otherBuilder)
		                func __safeDI_thirdBuilder() -> Third {
		                    _ = Third.__safeDI_Third_F166B17DEFB41F94.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Third(__safeDI_apiBuilder: __safeDI_apiBuilder_Third())
		                }
		                let thirdBuilder = Instantiator<Third>(__safeDI_thirdBuilder)
		                return Live(otherBuilder: otherBuilder, thirdBuilder: thirdBuilder)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_Third_api() -> any Api {
		            return __safeDI_apiBuilder_Home_api()
		        }
		        func __safeDI_apiBuilder_Third() -> Third.__safeDI_ApiCarrier<any Api> {
		            .init(api: { __safeDI_apiBuilder_Third_api() })
		        }
		        func __safeDI_apiBuilder_Other() -> Other.__safeDI_ApiCarrier<any Api> {
		            .init(api: { __safeDI_apiBuilder_Other_api() })
		        }
		        func __safeDI_apiBuilder_Home() -> Home.__safeDI_ApiCarrier<any Api> {
		            .init(api: { __safeDI_apiBuilder_Home_api() })
		        }
		        func __safeDI_home() -> Home {
		            _ = Home.__safeDI_Home_59C182C3751C58E0.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Home(__safeDI_apiBuilder: __safeDI_apiBuilder_Home())
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		"""])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSeamCallInsideAnotherSeamsFill_whenItsFillClosesCycleOnFillOfEnclosingCall(rootBuildsThird: Bool) async throws {
		// Where `Root` builds `Third` too, the call of `Third` inside `Other`'s fill names the fill function `Root`'s call of
		// `Third` declares, and builds no cycle on `Other`'s fill.
		try await expectFillBuildsVisibleBuildsValues(
			feature: Self.homeOtherAndThirdFeature,
			fulfillers: [Self.liveBuildingOtherAndThird],
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home"] + (rootBuildsThird ? ["@Instantiated public let thirdBuilder: Instantiator<Third>"] : [])),
			probe: "{ () -> Any in\n\tlet root = Root()\n\tlet live = root.home.api as! Live\n\tlet other = live.otherBuilder.instantiate()\n\tlet third = live.thirdBuilder.instantiate()\n\treturn (root, other, third, (other.api as! Live).thirdBuilder.instantiate(), (third.api as! Live).otherBuilder.instantiate())\n}()",
		)
	}

	private static let homeOtherAndThirdFeature = homeAndOtherFeature + [
		seamFixtureType(named: "Third", isSeam: true, declarations: ["@Instantiated public let api: any Api"]),
	]
	private static let liveBuildingOtherAndThird = fulfilling("Live", "Api", ["@Instantiated public let otherBuilder: Instantiator<Other>", "@Instantiated public let thirdBuilder: Instantiator<Third>"])

	private static let midBuildingOther = [
		fulfilling("Live", "Api", ["@Instantiated public let mid: Mid"]),
		seamFixtureType(named: "Mid", declarations: ["@Instantiated public let otherBuilder: Instantiator<Other>"]),
	]
	private static let rootOfHome = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home"])

	// MARK: A fill's shared body holding a call that re-enters its own call's levels

	// `Impl` fills both of `HoleSeam`'s holes and builds `HoleSeam`, which `Root` calls and `HoleBoth`'s tree calls again,
	// naming its fills apart there: the root keeps `HoleSeam`'s dispatcher where each call declares it, so the fills' shared
	// bodies, whose call of `HoleSeam` names that dispatcher, are kept beside it, as 2.4.5 writes them.

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsFillsSharedBodyBesideItsCallsDispatcher_whenFillBuildsTheSeamAgainAndAnotherSeamCallsIt() async throws {
		try await expectFillBuildsVisibleBuildsValues(
			feature: [
				"public protocol Service {}",
				seamFixtureType(named: "HoleSeam", isSeam: true, declarations: ["@Instantiated public let service: any Service", "@Instantiated public let other: any Service"]),
				seamFixtureType(named: "HoleBoth", isSeam: true, declarations: ["@Instantiated public let holeSeam: HoleSeam"]),
			],
			fulfillers: [Self.fulfilling("Impl", "Service", ["@Instantiated public let holeSeamBuilder: Instantiator<HoleSeam>"])],
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let holeSeam: HoleSeam", "@Instantiated public let holeBoth: HoleBoth"]),
			probe: "{ () -> Any in\n\tlet root = Root()\n\treturn (root, (root.holeSeam.service as! Impl).holeSeamBuilder.instantiate(), (root.holeBoth.holeSeam.other as! Impl).holeSeamBuilder.instantiate())\n}()",
		)
	}

	private static let homeAndOtherFeature = [
		"public protocol Api {}",
		seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let api: any Api"]),
		seamFixtureType(named: "Other", isSeam: true, declarations: ["@Instantiated public let api: any Api"]),
	]

	private static let signedInFeature = [
		"public protocol Router {}",
		seamFixtureType(named: "AScreen", declarations: ["@Received public let signedIn: SignedIn"]),
		seamFixtureType(named: "SignedIn", isSeam: true, declarations: ["@Instantiated public let router: any Router"]),
	]
	private static let rootOfBuilderAndSignedIn = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let aBuilder: Instantiator<AScreen>", "@Instantiated public let signedIn: SignedIn"])

	private static let routerFeature = [
		"public protocol Router {}",
		seamFixtureType(named: "AScreen", declarations: ["@Received public let router: any Router"]),
		seamFixtureType(named: "SignedIn", isSeam: true, declarations: ["@Instantiated public let aBuilder: Instantiator<AScreen>", "@Instantiated public let router: any Router"]),
	]
	private static let rootOfSignedIn = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let signedIn: SignedIn"])

	// MARK: A fill that builds the seam it fills again

	// `Seam` instantiates `relay`, whose `Relay` instantiates the hole `widget` and receives `seamBuilder`, so `Seam`
	// passes its own builder up to `Relay`; `App` fills `widget` with `DefaultWidget`, which instantiates `seamBuilder`.
	// The fill builds `Seam` again inside its own body.
	private static let feature = protocols + [
		seamFixtureType(named: "Value", declarations: []),
		seamFixtureType(named: "Relay", declarations: ["@Instantiated public let value: Value", "@Instantiated public let widget: any Widget", "@Received let seamBuilder: Instantiator<Seam>"]),
		seamFixtureType(named: "Seam", isSeam: true, declarations: ["@Instantiated public let relay: Relay", "@Received(onlyIfAvailable: true) public let value: Value?"]),
	]
	private static let fillBuildingSeam = fulfilling("DefaultWidget", "Widget", ["@Instantiated public let seamBuilder: Instantiator<Seam>"])

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsSeamsOwnBuilderInsideCallMadeAgain_whenFillBuildsTheSeamItFills() async throws {
		// `Root` declares `value` too, so the call outside the fill and the one inside it pass a value, each its nearest.
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let value: Value", "@Instantiated public let seamBuilder: Instantiator<Seam>"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(feature: Self.feature, app: [Self.fillBuildingSeam, root]), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_widgetBuilder_Seam_Relay_Scope_widget(_ scope_value: Value) -> any Widget {
		            let value = scope_value
		            func __safeDI_widget() -> DefaultWidget {
		                func __safeDI_seamBuilder() -> Seam {
		                    let seamBuilder = Instantiator<Seam>(__safeDI_seamBuilder)
		                    _ = Seam.__safeDI_Seam_79745D7138ACEF07.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Seam(__safeDI_value: value, __safeDI_seamBuilder: seamBuilder, __safeDI_widgetBuilder: __safeDI_widgetBuilder_Seam())
		                }
		                let seamBuilder = Instantiator<Seam>(__safeDI_seamBuilder)
		                return DefaultWidget(seamBuilder: seamBuilder)
		            }
		            let widget: any Widget = __safeDI_widget()
		            return widget
		        }
		        func __safeDI_widgetBuilder_Seam() -> Seam.__safeDI_WidgetCarrier<any Widget> {
		            .init(relay: { values_value, values_seamBuilder in __safeDI_widgetBuilder_Seam_Relay_Scope() })
		        }
		        func __safeDI_widgetBuilder_Seam_Relay_Scope() -> Seam.__safeDI_WidgetCarrier_Relay<any Widget> {
		            .init(widget: { scope_value in __safeDI_widgetBuilder_Seam_Relay_Scope_widget(scope_value) })
		        }
		        let value = Value()
		        func __safeDI_seamBuilder() -> Seam {
		            let seamBuilder = Instantiator<Seam>(__safeDI_seamBuilder)
		            _ = Seam.__safeDI_Seam_79745D7138ACEF07.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Seam(__safeDI_value: value, __safeDI_seamBuilder: seamBuilder, __safeDI_widgetBuilder: __safeDI_widgetBuilder_Seam())
		        }
		        let seamBuilder = Instantiator<Seam>(__safeDI_seamBuilder)
		        self.init(value: value, seamBuilder: seamBuilder)
		    }
		}
		"""])
		try await expectCompiledFillBuildsVisibleBuildsValues(output, feature: Self.feature, fulfillers: [Self.fillBuildingSeam], root: root)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesValueFillBinds_whenFillBuildsTheSeamItFillsAndSeamReceivesValueOnlyIfAvailable() async throws {
		// Only `Relay` declares `value`, which the fill binds of its case: the call outside the fill passes `nil`, the one
		// inside it the fill's `value`.
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let seamBuilder: Instantiator<Seam>"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(feature: Self.feature, app: [Self.fillBuildingSeam, root]), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_widgetBuilder_Seam_Relay_Scope_widget(_ scope_value: Value) -> any Widget {
		            let value = scope_value
		            func __safeDI_widget() -> DefaultWidget {
		                func __safeDI_seamBuilder() -> Seam {
		                    let seamBuilder = Instantiator<Seam>(__safeDI_seamBuilder)
		                    _ = Seam.__safeDI_Seam_79745D7138ACEF07.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Seam(__safeDI_value: value, __safeDI_seamBuilder: seamBuilder, __safeDI_widgetBuilder: __safeDI_widgetBuilder_Seam())
		                }
		                let seamBuilder = Instantiator<Seam>(__safeDI_seamBuilder)
		                return DefaultWidget(seamBuilder: seamBuilder)
		            }
		            let widget: any Widget = __safeDI_widget()
		            return widget
		        }
		        func __safeDI_widgetBuilder_Seam() -> Seam.__safeDI_WidgetCarrier<any Widget> {
		            .init(relay: { values_value, values_seamBuilder in __safeDI_widgetBuilder_Seam_Relay_Scope() })
		        }
		        func __safeDI_widgetBuilder_Seam_Relay_Scope() -> Seam.__safeDI_WidgetCarrier_Relay<any Widget> {
		            .init(widget: { scope_value in __safeDI_widgetBuilder_Seam_Relay_Scope_widget(scope_value) })
		        }
		        func __safeDI_seamBuilder() -> Seam {
		            let seamBuilder = Instantiator<Seam>(__safeDI_seamBuilder)
		            _ = Seam.__safeDI_Seam_79745D7138ACEF07.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Seam(__safeDI_value: nil, __safeDI_seamBuilder: seamBuilder, __safeDI_widgetBuilder: __safeDI_widgetBuilder_Seam())
		        }
		        let seamBuilder = Instantiator<Seam>(__safeDI_seamBuilder)
		        self.init(seamBuilder: seamBuilder)
		    }
		}
		"""])
		try await expectCompiledFillBuildsVisibleBuildsValues(output, feature: Self.feature, fulfillers: [Self.fillBuildingSeam], root: root)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsSeamsOwnBuilderAndPassesValueEnclosingFillBinds_whenNestedFillBuildsTheEnclosingSeamAgain() async throws {
		// `DefaultWidget` builds `Inner`, whose hole `gadget` `DefaultGadget` fills by building `Seam` again: the call made
		// again inside the nested fill reads the `value` the enclosing fill binds.
		let feature = Self.feature + [seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let gadget: any Gadget"])]
		let fulfillers = [
			Self.fulfilling("DefaultWidget", "Widget", ["@Instantiated public let inner: Inner"]),
			Self.fulfilling("DefaultGadget", "Gadget", ["@Instantiated public let seamBuilder: Instantiator<Seam>"]),
		]
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let seamBuilder: Instantiator<Seam>"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(feature: feature, app: fulfillers + [root]), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_widgetBuilder_Seam_Relay_Scope_widget(_ scope_value: Value) -> any Widget {
		            let value = scope_value
		            func __safeDI_widget() -> DefaultWidget {
		                func __safeDI_inner() -> Inner {
		                    _ = Inner.__safeDI_Inner_972C5D0DA685DBB1.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_gadgetBuilder_Inner_gadget() -> any Gadget {
		                        func __safeDI_gadget() -> DefaultGadget {
		                            func __safeDI_seamBuilder() -> Seam {
		                                let seamBuilder = Instantiator<Seam>(__safeDI_seamBuilder)
		                                _ = Seam.__safeDI_Seam_79745D7138ACEF07.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Seam(__safeDI_value: value, __safeDI_seamBuilder: seamBuilder, __safeDI_widgetBuilder: __safeDI_widgetBuilder_Seam())
		                            }
		                            let seamBuilder = Instantiator<Seam>(__safeDI_seamBuilder)
		                            return DefaultGadget(seamBuilder: seamBuilder)
		                        }
		                        let gadget: any Gadget = __safeDI_gadget()
		                        return gadget
		                    }
		                    func __safeDI_gadgetBuilder_Inner() -> Inner.__safeDI_GadgetCarrier<any Gadget> {
		                        .init(gadget: { __safeDI_gadgetBuilder_Inner_gadget() })
		                    }
		                    return Inner(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder_Inner())
		                }
		                let inner: Inner = __safeDI_inner()
		                return DefaultWidget(inner: inner)
		            }
		            let widget: any Widget = __safeDI_widget()
		            return widget
		        }
		        func __safeDI_widgetBuilder_Seam() -> Seam.__safeDI_WidgetCarrier<any Widget> {
		            .init(relay: { values_value, values_seamBuilder in __safeDI_widgetBuilder_Seam_Relay_Scope() })
		        }
		        func __safeDI_widgetBuilder_Seam_Relay_Scope() -> Seam.__safeDI_WidgetCarrier_Relay<any Widget> {
		            .init(widget: { scope_value in __safeDI_widgetBuilder_Seam_Relay_Scope_widget(scope_value) })
		        }
		        func __safeDI_seamBuilder() -> Seam {
		            let seamBuilder = Instantiator<Seam>(__safeDI_seamBuilder)
		            _ = Seam.__safeDI_Seam_79745D7138ACEF07.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Seam(__safeDI_value: nil, __safeDI_seamBuilder: seamBuilder, __safeDI_widgetBuilder: __safeDI_widgetBuilder_Seam())
		        }
		        let seamBuilder = Instantiator<Seam>(__safeDI_seamBuilder)
		        self.init(seamBuilder: seamBuilder)
		    }
		}
		"""])
		try await expectCompiledFillBuildsVisibleBuildsValues(output, feature: feature, fulfillers: fulfillers, root: root)
	}

	private var filesToDelete: [URL]
}
