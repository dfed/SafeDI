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
	private mutating func expectFillBuildsVisibleBuildsValues(feature: [String], fulfillers: [String], root: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let modules = Self.modules(feature: feature, app: fulfillers + [root])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		try await expectCompiledFillBuildsVisibleBuildsValues(output, feature: feature, fulfillers: fulfillers, root: root, sourceLocation: sourceLocation)
	}

	/// Expects `output`, generated for `app`'s fill of `feature`'s holes with its compilation's outcome returned, to have
	/// compiled and to build the values of the graph with every fulfiller in `Feature`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectCompiledFillBuildsVisibleBuildsValues(_ output: MultiModuleTestOutput, feature: [String], fulfillers: [String], root: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let modules = Self.modules(feature: feature, app: fulfillers + [root])
		let visibleModules = Self.modules(feature: feature + fulfillers, app: [root])
		guard compileVerificationIsEnabled else { return }
		let compilation = try #require(output.compilation, sourceLocation: sourceLocation)
		#expect(compilation.modules.map(\.exitCode) == output.moduleNames.map { _ in 0 }, sourceLocation: sourceLocation)
		let visibleOutput = try await executeSafeDIToolMultiModuleTest(modules: visibleModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: visibleOutput, modules: visibleModules),
			probes: [DifferentialValueProbe("Root()")],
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
