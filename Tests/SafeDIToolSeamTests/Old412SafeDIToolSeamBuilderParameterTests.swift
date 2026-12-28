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

/// A seam's tree that instantiates a type no `@Instantiable` declaration the seam's module can see fulfills: the
/// generated initializer takes a builder for each place the tree builds it, a closure handed a struct of the values in
/// scope there, and a module that can see a fulfilling declaration fills the builder in the code it generates.
struct Old412SafeDIToolSeamBuilderParameterTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: One hole, filled by a root in another package

	// MARK: The Manual's adoption example

	// MARK: A root that cannot fill a hole

	// MARK: Where the hole sits

	// MARK: What is in scope at the build site

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueTheScopeDoesNotCarry_whenScopeInsideFillDeclaresLabelFillReadsFromCallerAboveCallThatReentersSeamInAppWithLibraryType() async {
		// C1.27, H7 (2)(2): inline, the `Flow` that `Middle` instantiates hands its router `Middle`'s `logger`; the fill,
		// passed to that call, is one function, which reads `Root`'s.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultRouter.swift"]):10:5: error: `DefaultRouter` receives `logger: Logger`, which `Middle` declares on the path from the builder for `Profile`’s `router: any Router` (`router` of `routerBuilder`) to the call by which `Middle` instantiates `Flow` again (`flowBuilder`), but that call passes the builder on as module `App` fills it, which cannot hand it `Middle`’s values. Declare `@Received let logger: Logger` on `Flow`, with `logger` declared on every route to `Flow`, so SafeDI hands it to the builder; receive it only if available on `Flow` and `DefaultRouter`, with `@Received(onlyIfAvailable: true) let logger: Logger?`; or declare an @Instantiable type that fulfills `Router` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["Middle.swift"]):10:5: note: `Middle` declares `logger: Logger` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: addingLibraryType(to: Self.reenteredFlowModules(app: Self.reenteredFlowShadowingApp).modules), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [
		["@Instantiated let router: any Router", "@Instantiated(fulfilledByType: \"DefaultRouter\") let routerLater: ErasedInstantiator<(), any Router>"],
		["@Instantiated(fulfilledByType: \"DefaultRouter\") let routerLater: ErasedInstantiator<(), any Router>", "@Instantiated let router: any Router"],
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueTheScopeDoesNotCarryNamingEveryPathAndRemedyOfEveryPlace_whenTwoBuildersOfOneFillReachCallThatReentersSeamInAppWithLibraryType(profileDeclarations: [String]) async {
		// C1.27 through two builders that `DefaultRouter` fills: `router`'s, `routerBuilder`, and `routerLater`'s,
		// `defaultRouter_RouterBuilder`, which sorts first by label. Both fills reach `Middle`'s call of `Flow`, so the error
		// names the paths from both places, in either order, and its remedy the type each place names, in one error whatever
		// the builders' labels.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultRouter.swift"]):10:5: error: `DefaultRouter` receives `logger: Logger`, which `Middle` declares on the paths from the builders for `Profile`’s `router: any Router` (`router` of `routerBuilder`) and `Profile`’s `routerLater: ErasedInstantiator<(), any Router>` (`routerLater` of `defaultRouter_RouterBuilder`) to the call by which `Middle` instantiates `Flow` again (`flowBuilder`), but that call passes the builder on as module `App` fills it, which cannot hand it `Middle`’s values. Declare `@Received let logger: Logger` on `Flow`, with `logger` declared on every route to `Flow`, so SafeDI hands it to the builder; receive it only if available on `Flow` and `DefaultRouter`, with `@Received(onlyIfAvailable: true) let logger: Logger?`; or declare an @Instantiable type that fulfills `Router` in module `Feature` or a module it lists among its SafeDI dependencies and declare an @Instantiable type that fulfills `DefaultRouter` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["Middle.swift"]):10:5: note: `Middle` declares `logger: Logger` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: addingLibraryType(to: Self.reenteredFlowModules(profileDeclarations: profileDeclarations, app: Self.reenteredFlowShadowingApp).modules),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test(arguments: [
		["@Instantiated let router: any Router", "@Instantiated(fulfilledByType: \"DefaultRouter\") let routerLater: ErasedInstantiator<(), any Router>"],
		["@Instantiated(fulfilledByType: \"DefaultRouter\") let routerLater: ErasedInstantiator<(), any Router>", "@Instantiated let router: any Router"],
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueTheScopeDoesNotCarryNamingEveryPathAndRemedyOfEveryPlace_whenTwoPlacesPassedUpThroughOnePropertyReachCallThatReentersSeamInAppWithLibraryType(profileDeclarations: [String]) async {
		// C1.27 through two places `Flow` declares on `Profile`, which `Shell` passes up through its one property `flow`, so
		// both are reached at one location: `DefaultRouter` fills both, and both fills reach `Middle`'s call of `Shell`. The
		// builder of `routerLater` sorts first by label, so the error names the paths from both places, in either order, and
		// its remedy the type each place names, in one error whatever order the places are declared in.
		let feature = [
			platformConditionedDeclaration("public protocol Router {}"),
			seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Profile", isFinalClass: true, declarations: profileDeclarations),
			seamFixtureType(named: "Flow", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let profileBuilder: Instantiator<Profile>"]),
			seamFixtureType(named: "Shell", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let flow: Flow"]),
		]
		let app = [
			Self.fulfillingType(named: "DefaultRouter", fulfilling: "Router", declarations: ["@Received let logger: Logger", "@Instantiated let middle: Middle"]),
			seamFixtureType(named: "Middle", isFinalClass: true, declarations: ["@Instantiated let logger: Logger", "@Instantiated let shellBuilder: Instantiator<Shell>"]),
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let logger: Logger", "@Instantiated let shell: Shell"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultRouter.swift"]):10:5: error: `DefaultRouter` receives `logger: Logger`, which `Middle` declares on the paths from the builders for `Profile`’s `router: any Router` (`router` of `routerBuilder`) and `Profile`’s `routerLater: ErasedInstantiator<(), any Router>` (`routerLater` of `defaultRouter_RouterBuilder`) to the call by which `Middle` instantiates `Shell` (`shellBuilder`), which instantiates `Flow` again, but that call passes the builder on as module `App` fills it, which cannot hand it `Middle`’s values. Declare `@Received let logger: Logger` on `Flow`, with `logger` declared on every route to `Flow`, so SafeDI hands it to the builder; receive it only if available on `Flow` and `DefaultRouter`, with `@Received(onlyIfAvailable: true) let logger: Logger?`; or declare an @Instantiable type that fulfills `Router` in module `Feature` or a module it lists among its SafeDI dependencies and declare an @Instantiable type that fulfills `DefaultRouter` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["Middle.swift"]):10:5: note: `Middle` declares `logger: Logger` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: addingLibraryType(to: Self.modules(feature: feature, app: app)), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [
		["@Instantiated let zed: any Zed", "@Instantiated let alpha: any Alpha"],
		["@Instantiated let alpha: any Alpha", "@Instantiated let zed: any Zed"],
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueTheScopeDoesNotCarryNamingEveryPath_whenFillsOfSeamCalledInsideFillReachCallThatReentersSeamInAppWithLibraryType(innerDeclarations: [String]) async {
		// C1.27 one seam call down: `DefaultRouter`, which fills `Flow`'s `router`, calls the seam `Inner`, whose two places
		// `App` fills with types that instantiate `MiddleZed` and `MiddleAlpha`, each of which declares `logger` and
		// instantiates `Flow` again. `alphaBuilder` sorts before `zedBuilder` by label, so the error names both paths, in
		// either order of `Inner`'s places, whatever the builders' labels.
		let feature = [
			platformConditionedDeclaration("public protocol Router {}"),
			platformConditionedDeclaration("public protocol Zed {}"),
			platformConditionedDeclaration("public protocol Alpha {}"),
			seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Profile", isFinalClass: true, declarations: ["@Instantiated let router: any Router"]),
			seamFixtureType(named: "Flow", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let profileBuilder: Instantiator<Profile>"]),
			seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: innerDeclarations),
		]
		let app = [
			Self.fulfillingType(named: "DefaultRouter", fulfilling: "Router", declarations: ["@Received let logger: Logger", "@Instantiated let inner: Inner"]),
			Self.fulfillingType(named: "DefaultZed", fulfilling: "Zed", declarations: ["@Instantiated let middleZed: MiddleZed"]),
			Self.fulfillingType(named: "DefaultAlpha", fulfilling: "Alpha", declarations: ["@Instantiated let middleAlpha: MiddleAlpha"]),
			seamFixtureType(named: "MiddleZed", isFinalClass: true, declarations: ["@Instantiated let logger: Logger", "@Instantiated let flowBuilder: Instantiator<Flow>"]),
			seamFixtureType(named: "MiddleAlpha", isFinalClass: true, declarations: ["@Instantiated let logger: Logger", "@Instantiated let flowBuilder: Instantiator<Flow>"]),
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let logger: Logger", "@Instantiated let flow: Flow"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultRouter.swift"]):10:5: error: `DefaultRouter` receives `logger: Logger`, which `MiddleAlpha` declares on the path from the builder for `Profile`’s `router: any Router` (`router` of `routerBuilder`) to the call by which `MiddleAlpha` instantiates `Flow` again (`flowBuilder`) and `MiddleZed` declares on the path from the builder for `Profile`’s `router: any Router` (`router` of `routerBuilder`) to the call by which `MiddleZed` instantiates `Flow` again (`flowBuilder`), but those calls pass the builder on as module `App` fills it, which cannot hand it `MiddleAlpha`’s and `MiddleZed`’s values. Declare `@Received let logger: Logger` on `Flow`, with `logger` declared on every route to `Flow`, so SafeDI hands it to the builder; receive it only if available on `Flow` and `DefaultRouter`, with `@Received(onlyIfAvailable: true) let logger: Logger?`; or declare an @Instantiable type that fulfills `Router` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["MiddleAlpha.swift"]):10:5: note: `MiddleAlpha` declares `logger: Logger` here.
			\(fixtures["App"]!["MiddleZed.swift"]):10:5: note: `MiddleZed` declares `logger: Logger` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: addingLibraryType(to: Self.modules(feature: feature, app: app)), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueTheScopeDoesNotCarryNotingDeclarationsInSourceOrder_whenDeclaringTypesNameOrderReversesTheirFilesOrderInAppWithLibraryType() async {
		// As above, with `MiddleZed` declared in a file that sorts before `MiddleAlpha`'s: the error names the paths in name
		// order, and its notes, each a diagnostic of its own, follow where each declaration is.
		let feature = [
			platformConditionedDeclaration("public protocol Router {}"),
			platformConditionedDeclaration("public protocol Zed {}"),
			platformConditionedDeclaration("public protocol Alpha {}"),
			seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Profile", isFinalClass: true, declarations: ["@Instantiated let router: any Router"]),
			seamFixtureType(named: "Flow", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let profileBuilder: Instantiator<Profile>"]),
			seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let zed: any Zed", "@Instantiated let alpha: any Alpha"]),
		]
		let app = [
			("DefaultRouter.swift", Self.fulfillingType(named: "DefaultRouter", fulfilling: "Router", declarations: ["@Received let logger: Logger", "@Instantiated let inner: Inner"])),
			("DefaultZed.swift", Self.fulfillingType(named: "DefaultZed", fulfilling: "Zed", declarations: ["@Instantiated let middleZed: MiddleZed"])),
			("DefaultAlpha.swift", Self.fulfillingType(named: "DefaultAlpha", fulfilling: "Alpha", declarations: ["@Instantiated let middleAlpha: MiddleAlpha"])),
			("File1.swift", seamFixtureType(named: "MiddleZed", isFinalClass: true, declarations: ["@Instantiated let logger: Logger", "@Instantiated let flowBuilder: Instantiator<Flow>"])),
			("File2.swift", seamFixtureType(named: "MiddleAlpha", isFinalClass: true, declarations: ["@Instantiated let logger: Logger", "@Instantiated let flowBuilder: Instantiator<Flow>"])),
			("Root.swift", seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let logger: Logger", "@Instantiated let flow: Flow"])),
		]
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [], swiftFileContentByFilePath: Dictionary(uniqueKeysWithValues: app.map { ($0.0, "import Feature\n\n" + $0.1) }), dependencies: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultRouter.swift"]):10:5: error: `DefaultRouter` receives `logger: Logger`, which `MiddleAlpha` declares on the path from the builder for `Profile`’s `router: any Router` (`router` of `routerBuilder`) to the call by which `MiddleAlpha` instantiates `Flow` again (`flowBuilder`) and `MiddleZed` declares on the path from the builder for `Profile`’s `router: any Router` (`router` of `routerBuilder`) to the call by which `MiddleZed` instantiates `Flow` again (`flowBuilder`), but those calls pass the builder on as module `App` fills it, which cannot hand it `MiddleAlpha`’s and `MiddleZed`’s values. Declare `@Received let logger: Logger` on `Flow`, with `logger` declared on every route to `Flow`, so SafeDI hands it to the builder; receive it only if available on `Flow` and `DefaultRouter`, with `@Received(onlyIfAvailable: true) let logger: Logger?`; or declare an @Instantiable type that fulfills `Router` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["File1.swift"]):10:5: note: `MiddleZed` declares `logger: Logger` here.
			\(fixtures["App"]!["File2.swift"]):10:5: note: `MiddleAlpha` declares `logger: Logger` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: addingLibraryType(to: modules), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueTheScopeDoesNotCarryNamingEveryPath_whenFillsOfPlacesDeclaredInTwoFilesReachCallThatReentersSeamInAppWithLibraryType(reversesFileNames: Bool) async {
		// C1.27 from two places in two files: `Flow` reaches `Profile`'s `router` and `Screen`'s `screenRouter`, which
		// `DefaultRouter` fills, and each fill reaches `Middle`'s call of `Flow`. Which fill's path a walk meets first follows
		// the order of the files that declare `Profile` and `Screen`, so the error names both paths, in either order.
		let feature = [
			platformConditionedDeclaration("public protocol Router {}"),
			seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Profile", isFinalClass: true, declarations: ["@Instantiated let router: any Router"]),
			seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Instantiated let screenRouter: any Router"]),
			seamFixtureType(named: "Flow", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let profileBuilder: Instantiator<Profile>", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
		]
		let root = seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let logger: Logger", "@Instantiated let flow: Flow"])
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [], swiftFileContentByFilePath: Dictionary(uniqueKeysWithValues: feature.enumerated().map { offset, content in
				("File\(reversesFileNames ? feature.count - offset : offset + 1).swift", content)
			})),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: (Self.reenteredFlowShadowingApp + [root]).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultRouter.swift"]):10:5: error: `DefaultRouter` receives `logger: Logger`, which `Middle` declares on the paths from the builder for `Profile`’s `router: any Router` (`router` of `routerBuilder`) and `Screen`’s `screenRouter: any Router` (`screenRouter` of `routerBuilder`) to the call by which `Middle` instantiates `Flow` again (`flowBuilder`), but that call passes the builder on as module `App` fills it, which cannot hand it `Middle`’s values. Declare `@Received let logger: Logger` on `Flow`, with `logger` declared on every route to `Flow`, so SafeDI hands it to the builder; receive it only if available on `Flow` and `DefaultRouter`, with `@Received(onlyIfAvailable: true) let logger: Logger?`; or declare an @Instantiable type that fulfills `Router` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["Middle.swift"]):10:5: note: `Middle` declares `logger: Logger` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: addingLibraryType(to: modules), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsDeclarationBoundOnPathToReenteringCall_whenCallInsideOneFillPassesSiblingFillBeneathRedeclaredLabelInAppWithLibraryType() async {
		// C1.26b: `Flow` has two holes, so `Root`'s call declares two fills, and `Middle`'s call of `Flow`, inside the
		// router's fill, passes both. Inline, the re-entered `Flow`'s tracker reads `Middle`'s `logger`; the tracker's fill,
		// one function, reads `Root`'s.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultTracker.swift"]):9:5: error: `DefaultTracker` receives `logger: Logger`, which `Middle` declares on the path from the builder for `Profile`’s `router: any Router` (`router` of `routerBuilder`) to the call by which `Middle` instantiates `Flow` again (`flowBuilder`), but that call passes the builder on as module `App` fills it, which cannot hand it `Middle`’s values. Declare `@Received let logger: Logger` on `Flow`, with `logger` declared on every route to `Flow`, so SafeDI hands it to the builder; receive it only if available on `Flow` and `DefaultTracker`, with `@Received(onlyIfAvailable: true) let logger: Logger?`; or declare an @Instantiable type that fulfills `Tracker` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["Middle.swift"]):10:5: note: `Middle` declares `logger: Logger` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: addingLibraryType(to: Self.modules(
					feature: [
						"public protocol Router {}\npublic protocol Tracker {}",
						seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
						seamFixtureType(named: "Profile", declarations: ["@Instantiated let router: any Router"]),
						seamFixtureType(named: "Settings", declarations: ["@Instantiated let tracker: any Tracker"]),
						seamFixtureType(named: "Flow", isSeam: true, declarations: ["@Instantiated let profileBuilder: Instantiator<Profile>", "@Instantiated let settings: Settings"]),
					],
					app: [
						Self.fulfillingType(named: "DefaultRouter", fulfilling: "Router", declarations: ["@Instantiated let middle: Middle"]),
						seamFixtureType(named: "Middle", declarations: ["@Instantiated let logger: Logger", "@Instantiated let flowBuilder: Instantiator<Flow>"]),
						Self.fulfillingType(named: "DefaultTracker", fulfilling: "Tracker", declarations: ["@Received let logger: Logger"]),
						seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let logger: Logger", "@Instantiated let flow: Flow"]),
					],
				)),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Passing a builder up

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueTheScopeDoesNotCarry_whenScopeInsideFillOfPassedUpBuilderDeclaresLabelFillReadsFromCallerAboveCallThatReentersInnerSeamInAppWithLibraryType() async {
		// C1.27b, H7 (2)(2): inline, the `Service` that `X` builds beneath `Middle` hands its `DefaultUserService` `Middle`'s
		// `logger`; the one fill `App` generates reads `Root`'s, which a nested copy of the fill would read again a level down.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultUserService.swift"]):11:5: error: `DefaultUserService` receives `logger: Logger`, which `Middle` declares on the path from the builder for `Profile`’s `userService: any UserService` (`userService` of `userServiceBuilder`) to the call by which `X` instantiates `Service` again (`service`), but that call passes the builder on as module `App` fills it, which cannot hand it `Middle`’s values. Declare `@Received let logger: Logger` on `Service`, with `logger` declared on every route to `Service`, so SafeDI hands it to the builder; receive it only if available on `Service` and `DefaultUserService`, with `@Received(onlyIfAvailable: true) let logger: Logger?`; or declare an @Instantiable type that fulfills `UserService` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["Middle.swift"]):11:5: note: `Middle` declares `logger: Logger` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: addingLibraryType(to: Self.reenteredServiceModules(
					app: [
						Self.fulfillingType(named: "DefaultUserService", fulfilling: "UserService", declarations: ["@Received let logger: Logger", "@Instantiated let middle: Middle"]),
						seamFixtureType(named: "Middle", isFinalClass: true, declarations: ["@Instantiated let logger: Logger", "@Instantiated let xBuilder: Instantiator<X>"]),
					],
					rootDeclarations: ["@Instantiated let logger: Logger", "@Instantiated let shell: Shell"],
				).modules),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: A seam whose tree reaches the seam again

	// MARK: What a fill cannot read

	// MARK: Cycles through a fill

	// MARK: Names

	// MARK: Tiers and field access

	// MARK: Integrations

	// MARK: Shapes the coverage of the rebase onto row 4b reached

	// MARK: Private

	/// What `generate` writes for `modules` with records of filled calls on, and every root's report.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func layingOutRoots(_ modules: [ModuleFixture], filesToDelete: inout [URL]) async throws -> (MultiModuleTestOutput, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
				try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
				}
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		// A seam's own root also reports how its place graph's drafts differ from its places, which compares no records.
		for await report in stream {
			reports.append(report)
		}
		return (output, reports)
	}

	private var filesToDelete: [URL]

	/// `Feature` (package `Shop`), with `featureConfiguration`'s files, and `App` (package `Other`), which depends on it.
	static func modules(feature: [String], app: [String], featureConfiguration: [String: String] = [:]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature, swiftFileContentByFilePath: featureConfiguration),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	/// `Inner`'s hole `widget`, which the seams of `feature` and `middle` pass up to `Host` in `Upper`, which fills it with
	/// `DefaultWidget`, whose own hole `gadget` `App` fills with a type that instantiates `Inner`'s `panelMaker`.
	static func gadgetCycleModules(feature: [String], middle: [String], hostDeclaration: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Widget {}",
				"public protocol Gadget {}",
				seamFixtureType(named: "Panel", declarations: ["@Instantiated let widget: any Widget"]),
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated let panelMaker: Instantiator<Panel>"]),
			] + feature),
			ModuleFixture(name: "Middle", packageName: "Other", swiftFileContent: middle.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(
				name: "Upper",
				packageName: "Other",
				swiftFileContent: [
					fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: ["@Instantiated let gadget: any Gadget"]),
					seamFixtureType(named: "Host", isSeam: true, declarations: [hostDeclaration]),
				].map { "import Feature\nimport Middle\n\n" + $0 },
				dependencies: ["Feature", "Middle"],
			),
			ModuleFixture(
				name: "App",
				packageName: "Other",
				swiftFileContent: [
					fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Instantiated let panelMaker: Instantiator<Panel>"]),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let host: Host"]),
				].map { "import Feature\nimport Middle\nimport Upper\n\n" + $0 },
				dependencies: ["Feature", "Middle", "Upper"],
			),
		]
	}

	/// The error of a fill of `ownerOfHole`'s `gadget` in `Host`'s tree, by `DefaultGadget`, that closes a cycle on
	/// `closingProperty`, which builds `builtType`, printing `chain`. `closer`, beneath `DefaultGadget`, declares the property
	/// when it is given, and `DefaultGadget` does otherwise.
	static func gadgetCycleMessage(
		chain: String,
		ownerOfHole: String = "DefaultWidget",
		closingProperty: String = "panelMaker: Instantiator<Panel>",
		builtType: String = "Panel",
		closer: String? = nil,
		closesOnOwnerOfHole: Bool = false,
		caseName: String? = nil,
		builderLabel: String = "gadgetBuilder",
	) -> String {
		let closingLabel = String(closingProperty.prefix { $0 != ":" })
		let closingType = closer ?? "DefaultGadget"
		let closerDescription = closer.map { "`\($0)`, beneath `DefaultGadget`, which fills it," } ?? "`DefaultGadget`, which fills it,"
		return "SafeDI cannot fill the builder for `\(ownerOfHole)`’s `gadget: any Gadget`\(caseName.map { " (`\($0)` of `\(builderLabel)`)" } ?? "") in `Host`’s dependency tree: \(closerDescription) instantiates `\(closingProperty)`, which `Host`’s tree is building where it builds `gadget` (\(chain)). Code generated outside module `Upper` cannot refer to the function `Host`’s initializer builds `\(builtType)` with, and building it again would hand it other values than `Host`’s tree holds. Instantiate `Host` where `\(closingType)` builds `\(builtType)` (`@Instantiated let hostBuilder: Instantiator<Host>`), so the cycle re-enters through the initializer SafeDI generates for `Host`\(closesOnOwnerOfHole ? ";" : ", or") declare an @Instantiable type that fulfills `Gadget` in module `Upper` or a module it lists among its SafeDI dependencies\(closesOnOwnerOfHole ? "; or give `\(closingLabel)` on `\(closingType)` another label, so the cycle closes at `gadget` itself" : "")."
	}

	/// A spelling of the property on a seam's path and a spelling of the property of a fill that closes a cycle on it.
	enum FillCycleSpelling: CaseIterable, Sendable {
		case instanceOnPathLazyCloser
		case instanceOnPathSendableLazyCloser
		case lazyOnPathInstanceCloser
		case sendableLazyOnPathInstanceCloser
		case lazyOnPathSendableLazyCloser
		case instanceOnPathInstanceCloser

		var path: String {
			switch self {
			case .instanceOnPathLazyCloser, .instanceOnPathSendableLazyCloser, .instanceOnPathInstanceCloser:
				"Panel"
			case .lazyOnPathInstanceCloser, .lazyOnPathSendableLazyCloser:
				"LazilyInstantiated<Panel>"
			case .sendableLazyOnPathInstanceCloser:
				"SendableLazilyInstantiated<Panel>"
			}
		}

		var closer: String {
			switch self {
			case .lazyOnPathInstanceCloser, .sendableLazyOnPathInstanceCloser, .instanceOnPathInstanceCloser:
				"Panel"
			case .instanceOnPathLazyCloser:
				"LazilyInstantiated<Panel>"
			case .instanceOnPathSendableLazyCloser, .lazyOnPathSendableLazyCloser:
				"SendableLazilyInstantiated<Panel>"
			}
		}
	}

	/// Where the instantiator of a cycle a fill closes is: between the path's property and the hole, or inside the fill.
	enum FillCycleHop: CaseIterable, Sendable {
		case onSeamPath
		case insideFill
	}

	/// `Feature`, declaring `Widget`, `Gadget` and `feature`; `Upper`, declaring `upper`; and `App`, declaring `app`, each
	/// depending on those before it.
	static func fillCycleModules(feature: [String], upper: [String], app: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["public protocol Widget {}", "public protocol Gadget {}"] + feature),
			ModuleFixture(name: "Upper", packageName: "Other", swiftFileContent: upper.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\nimport Upper\n\n" + $0 }, dependencies: ["Feature", "Upper"]),
		]
	}

	/// `Panel`'s hole `widget`, of `Inner`, which `Shell` reaches through `Carrier` and passes up, and `Outer` passes up too.
	static let typesPassingWidgetUpThroughTwoSeams = [
		seamFixtureType(named: "Panel", declarations: ["@Instantiated let widget: any Widget"]),
		seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated let panelMaker: Instantiator<Panel>"]),
		seamFixtureType(named: "Carrier", declarations: ["@Instantiated let inner: Inner"]),
		seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated let carrier: Carrier"]),
		seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated let shell: Shell"]),
	]

	static let shellOfInner = seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated let inner: Inner"])
	static let hostOfShell = seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let shell: Shell"])
	static let rootOfHost = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let host: Host"])
	static let widgetWithGadget = fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: ["@Instantiated let gadget: any Gadget"])

	static func gadget(declarations: [String]) -> String {
		fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: declarations)
	}

	/// The first extension of `seam` in `file`, which holds its scope struct and initializer.
	static func seamExtension(in file: String, named seam: String = "Service") -> String {
		let start = file.components(separatedBy: "extension \(seam) {\n").dropFirst().first ?? ""
		return "extension \(seam) {\n" + (start.components(separatedBy: "\n}\n").first ?? "") + "\n}"
	}

	/// The functions of `file` that fill `userServiceBuilder`, then the builder function of `service` that calls them,
	/// unindented to the left margin.
	private static func serviceBuilderFunction(in file: String) -> String {
		let lines = file.components(separatedBy: "\n")
		guard let start = lines.firstIndex(where: { $0.hasSuffix("func __safeDI_userServiceBuilder() -> Service.__safeDI_UserServiceCarrier<any UserService> {") }),
		      let service = lines[start...].firstIndex(where: { $0.hasSuffix("func __safeDI_service() -> Service {") })
		else { return "" }
		let indent = String(lines[start].prefix { $0 == " " })
		guard let end = lines[service...].firstIndex(of: indent + "}") else { return "" }
		return lines[start...end].map { String($0.dropFirst(indent.count)) }.joined(separator: "\n")
	}

	/// C1.16b's graph with a root that instantiates `logger`: `Feature`'s seam `Flow` instantiates `flowDeclarations` and
	/// `profileBuilder`, whose `Profile` instantiates `router: any Router`, which only `App`'s `app` fulfills; `App`'s
	/// `Root` instantiates `logger` and `flow`. The visible modules hold `app` in `Feature`, which builds every value inline.
	private static func reenteredFlowModules(flowDeclarations: [String] = [], profileDeclarations: [String] = ["@Instantiated let router: any Router"], app: [String]) -> (modules: [ModuleFixture], visibleModules: [ModuleFixture]) {
		let feature = [
			platformConditionedDeclaration("public protocol Router {}"),
			seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Profile", isFinalClass: true, declarations: profileDeclarations),
			seamFixtureType(named: "Flow", isSeam: true, isFinalClass: true, declarations: flowDeclarations + ["@Instantiated let profileBuilder: Instantiator<Profile>"]),
		]
		let root = seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let logger: Logger", "@Instantiated let flow: Flow"])
		return (modules(feature: feature, app: app + [root]), modules(feature: feature + app, app: [root]))
	}

	/// C1.27's `App`: `DefaultRouter` receives `logger` and instantiates `Middle`, which instantiates `logger` and `Flow` again.
	private static let reenteredFlowShadowingApp = [
		fulfillingType(named: "DefaultRouter", fulfilling: "Router", declarations: ["@Received let logger: Logger", "@Instantiated let middle: Middle"]),
		seamFixtureType(named: "Middle", isFinalClass: true, declarations: ["@Instantiated let logger: Logger", "@Instantiated let flowBuilder: Instantiator<Flow>"]),
	]

	/// C1.23's graph: `Feature`'s seam `Service` instantiates `analytics` and `profileBuilder`, whose `Profile` instantiates
	/// `userService: any UserService`, and `X` receives `analytics` and instantiates `service`; `Mid`'s seam `Shell`
	/// instantiates `analytics` and `xBuilder`, and passes `Service`'s builder up; `App` holds `app` and `Root`, which
	/// declares `rootDeclarations`. The visible modules hold `app` in `Feature`, which builds every value inline.
	private static func reenteredServiceModules(app: [String], rootDeclarations: [String]) -> (modules: [ModuleFixture], visibleModules: [ModuleFixture]) {
		let feature = [
			userServiceProtocol,
			seamFixtureType(named: "Analytics", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Profile", declarations: ["@Instantiated let userService: any UserService"]),
			seamFixtureType(named: "Service", isSeam: true, declarations: ["@Instantiated let analytics: Analytics", "@Instantiated let profileBuilder: Instantiator<Profile>"]),
			seamFixtureType(named: "X", declarations: ["@Received let analytics: Analytics", "@Instantiated let service: Service"]),
		]
		let mid = [seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated let analytics: Analytics", "@Instantiated let xBuilder: Instantiator<X>"])]
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: rootDeclarations)
		return (threeModules(feature: feature, mid: mid, app: app + [root]), threeModules(feature: feature + app, mid: mid, app: [root]))
	}

	/// G4's graph: `Feature`'s seam `Service` instantiates `analytics`, `xBuilder` (an `xBuilderType`), and `profile`, whose
	/// `Profile` instantiates `userService: any UserService`, which only `App`'s `DefaultUserService` (with
	/// `fulfillerDeclarations`) fulfills; `X` declares `x`, and `Other`, a seam, `other` when given; `App`'s `Root`
	/// instantiates `logger` and `service`. The visible modules hold `DefaultUserService` in `Feature`.
	private static func reenteringServiceModules(
		xBuilderType: String = "Instantiator<X>",
		x: [String],
		other: [String]? = nil,
		fulfillerDeclarations: [String] = ["@Received let analytics: Analytics", "@Received let logger: Logger"],
	) -> (modules: [ModuleFixture], visibleModules: [ModuleFixture]) {
		let feature = [
			userServiceProtocol,
			seamFixtureType(named: "Analytics", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Profile", declarations: ["@Instantiated let userService: any UserService", "@Received let analytics: Analytics"]),
			seamFixtureType(named: "Service", isSeam: true, declarations: ["@Instantiated let analytics: Analytics", "@Instantiated let xBuilder: \(xBuilderType)", "@Instantiated let profile: Profile"]),
			seamFixtureType(named: "X", declarations: x),
		] + (other.map { [seamFixtureType(named: "Other", isSeam: true, declarations: $0)] } ?? [])
		let fulfillers = [fulfillingType(named: "DefaultUserService", fulfilling: "UserService", declarations: fulfillerDeclarations)]
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let logger: Logger", "@Instantiated let service: Service"])
		return (modules(feature: feature, app: fulfillers + [root]), modules(feature: feature + fulfillers, app: [root]))
	}

	/// C9.4b's module: a `#SafeDIConfiguration` that adds a directory, `UserService`, and `Root`, which instantiates
	/// `service`.
	private static let seamInAdditionalDirectoryModule = [
		"""
		#SafeDIConfiguration(
		    additionalDirectoriesToInclude: ["$ADDITIONAL_DIRECTORY"]
		)
		""",
		userServiceProtocol,
		seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let service: Service"]),
	]

	/// C9.4b's added directory: `Service`, a seam, instantiates `profile`, whose `Profile` instantiates `userService`.
	private static let seamInAdditionalDirectory = [
		seamFixtureType(named: "Service", isSeam: true, declarations: ["@Instantiated let profile: Profile"]),
		seamFixtureType(named: "Profile", declarations: ["@Instantiated let userService: any UserService"]),
	]

	/// `Feature` (package `Shop`), `Mid` (package `Other`, importing `Feature`), and `App` (package `Other`, importing both).
	private static func threeModules(feature: [String], mid: [String], app: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "Mid", packageName: "Other", swiftFileContent: mid.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\nimport Mid\n\n" + $0 }, dependencies: ["Feature", "Mid"]),
		]
	}

	/// `Deep`, which declares the canonical hole's owner, `Feature`, which depends on it and declares the seam, and `App`,
	/// which lists only `Feature`, with `appFulfillers`.
	private static func deepOwnerModules(appFulfillers: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Deep", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "Analytics", declarations: []),
				seamFixtureType(named: "Profile", declarations: ["@Instantiated let userService: any UserService", "@Received let analytics: Analytics"]),
				userServiceProtocol,
			]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["import Deep\n\n" + seamFixtureType(named: "Service", isSeam: true, declarations: ["@Instantiated let analytics: Analytics", "@Instantiated let profile: Profile"])], dependencies: ["Deep"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: (appFulfillers + [canonicalRoot]).map { "import Deep\nimport Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	/// The canonical hole's `Feature`, `Mid`, whose seam `Shell` calls `Service`, `Outer`, whose seam `Top` calls `Shell`, and
	/// `App`, which declares `DefaultUserService` and a root that instantiates `top`, listing `appDependencies`.
	private static func twoSeamModules(appDependencies: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: canonicalFeature),
			ModuleFixture(name: "Mid", packageName: "Other", swiftFileContent: ["import Feature\n\n" + seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated let service: Service"])], dependencies: ["Feature"]),
			ModuleFixture(name: "Outer", packageName: "Other", swiftFileContent: ["import Feature\nimport Mid\n\n" + seamFixtureType(named: "Top", isSeam: true, declarations: ["@Instantiated let shell: Shell"])], dependencies: ["Feature", "Mid"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\nimport Mid\nimport Outer\n\n" + fulfillingType(named: "DefaultUserService", fulfilling: "UserService", declarations: ["@Received let analytics: Analytics"]),
				"import Feature\nimport Mid\nimport Outer\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let top: Top"]),
			], dependencies: appDependencies),
		]
	}

	/// `Deep`, which holds the hole's owner; `Feature`, whose seam `Service` holds the hole; `Mid`, whose seam `Shell` calls
	/// `Service`, and which holds `midDeclarations` but does not list `Deep`; `Impl`, holding `impl`, when `impl` is not
	/// empty; `Outer`, whose seam `Top` calls `Shell`, and which lists `Impl`; and `App`, whose root calls `Top`.
	private static func fulfillingTypeInMidModules(midDeclarations: [String], impl: [String] = [], appDependencies: [String]) -> [ModuleFixture] {
		let implModuleNames = impl.isEmpty ? [] : ["Impl"]
		return [
			ModuleFixture(name: "Deep", packageName: "Shop", swiftFileContent: [userServiceProtocol, seamFixtureType(named: "Profile", declarations: ["@Instantiated let userService: any UserService"])]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["import Deep\n\n" + seamFixtureType(named: "Service", isSeam: true, declarations: ["@Instantiated let profile: Profile"])], dependencies: ["Deep"]),
			ModuleFixture(name: "Mid", packageName: "Other", swiftFileContent: midDeclarations + ["import Feature\n\n" + seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated let service: Service"])], dependencies: ["Feature"]),
		] + implModuleNames.map { ModuleFixture(name: $0, packageName: "Other", swiftFileContent: impl, dependencies: ["Deep"]) } + [
			ModuleFixture(name: "Outer", packageName: "Other", swiftFileContent: ["import Mid\n\n" + seamFixtureType(named: "Top", isSeam: true, declarations: ["@Instantiated let shell: Shell"])], dependencies: ["Mid"] + implModuleNames),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: ["import Outer\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let top: Top"])], dependencies: appDependencies),
		]
	}

	/// A declaration, for a module whose compile can import `Deep`, that fulfills the hole of `fulfillingTypeInMidModules`.
	private static let defaultUserService = "import Deep\n\n" + fulfillingType(named: "DefaultUserService", fulfilling: "UserService", declarations: [])

	/// How the error at a root's module tells it to list a module, under each build system that lists modules by hand.
	private static let listModuleRemedy = "list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist, or list its `.safedi` file in the file you pass to `--dependent-module-info-file-path` in a custom build."

	/// The source of `UserService`, a public protocol.
	private static let userServiceProtocol = "public protocol UserService {}"

	/// `UserService`, and `AnyUserService`, which erases it, for places some of which a seam builds erased.
	private static let anyUserServiceDeclarations = """
	public protocol UserService: Sendable {}

	public struct AnyUserService: UserService {
	    public init(_ base: any UserService) {
	        self.base = base
	    }

	    let base: any UserService
	}
	"""

	/// The error at the canonical hole when the run that generates `Service` names no module: one wording for every such
	/// run, the Xcode project plugin's included.
	private static let holeInSeamOfUnnamedModuleMessage = "`Service` generates its dependency tree, and `Profile`’s @Instantiated property `userService: any UserService` in it instantiates `UserService`, which no @Instantiable declaration this module reads fulfills. SafeDI does not know which module declares `Service`, so it cannot know what that module’s callers see, and the initializer it generates cannot take a builder for `userService`. Declare an @Instantiable type that fulfills `UserService` in this module or in a module it depends on, or declare `Service` without `generateDependencyTree: true`. For the initializer to take a builder instead, SafeDI must know `Service`’s module. Under the Xcode project plugin, which cannot name modules, move the modules and the root into a local Swift package that the app target depends on. A SafeDITool run by hand names this module with `--module-name`."

	/// The canonical hole (`h01`): `Service`, the seam, instantiates `analytics` then `profile`; `Profile` instantiates
	/// `userService: any UserService` and receives `analytics`.
	private static let canonicalFeature = [
		seamFixtureType(named: "Analytics", declarations: []),
		seamFixtureType(named: "Profile", declarations: ["@Instantiated let userService: any UserService", "@Received let analytics: Analytics"]),
		seamFixtureType(named: "Service", isSeam: true, declarations: ["@Instantiated let analytics: Analytics", "@Instantiated let profile: Profile"]),
		userServiceProtocol,
	]

	/// `App`'s root, which instantiates `service`, and `DefaultUserService`, which fulfills `UserService` and receives
	/// `analytics`.
	private static let canonicalApp = [
		fulfillingType(named: "DefaultUserService", fulfilling: "UserService", declarations: ["@Received let analytics: Analytics"]),
		seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let service: Service"]),
	]

	/// What `Feature` generates for `Service`, the canonical hole's seam.
	private static let canonicalServiceCode = """
	extension Service {
	    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	    nonisolated public final class __safeDI_UserServiceCarrier<__safeDI_Built> {
	        public let profile: (Analytics) -> __safeDI_UserServiceCarrier_Profile<__safeDI_Built>

	        public init(profile: @escaping (Analytics) -> __safeDI_UserServiceCarrier_Profile<__safeDI_Built>) {
	            self.profile = profile
	        }
	    }

	    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	    nonisolated public final class __safeDI_UserServiceCarrier_Profile<__safeDI_Built> {
	        public let userService: () -> __safeDI_Built

	        public init(userService: @escaping () -> __safeDI_Built) {
	            self.userService = userService
	        }
	    }

	    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
	    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
	    public init(__safeDI_userServiceBuilder: __safeDI_UserServiceCarrier<any UserService>) {
	        let analytics = Analytics()
	        let __safeDI_userServiceBuilder_profile = __safeDI_userServiceBuilder.profile(analytics)
	        @inline(never) func __safeDI_profile() -> Profile {
	            let userService: any UserService = __safeDI_userServiceBuilder_profile.userService()
	            return Profile(userService: userService, analytics: analytics)
	        }
	        let profile: Profile = __safeDI_profile()
	        self.init(analytics: analytics, profile: profile)
	    }
	}

	extension Service {
	    public enum __safeDI_Service_88819F20AD4FA546 {}
	}
	"""

	/// `App`'s root of the canonical hole, which instantiates `service`.
	private static let canonicalRoot = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let service: Service"])

	/// Three modules: `Feature`'s seam `Inner` builds `logger` and holds a place of `Service`; `Middle`'s seam `Outer` builds
	/// `Inner` and fills its place with `DefaultService`, which holds a place of `Gadget` in a `SendableLazilyInstantiated`;
	/// `LiveGadget`, which receives `logger`, fulfills `Gadget` in `Upper`, or, where `liveGadgetInMiddle`, in `Middle`;
	/// `Upper`'s `Root` builds `Outer`.
	private static func declaringSeamModules(liveGadgetInMiddle: Bool) -> [ModuleFixture] {
		let liveGadget = seamFixtureType(named: "LiveGadget", isFinalClass: true, declarations: ["@Received let logger: Logger"], conformances: ", Gadget")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Gadget.self])\n")
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "Logger", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				"public protocol Service: Sendable {}\n\npublic protocol Gadget: Sendable {}",
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated let logger: Logger", "@Instantiated let service: any Service"], conformances: ", Sendable"),
			]),
			ModuleFixture(name: "Middle", packageName: "Mid", swiftFileContent: ([
				seamFixtureType(named: "DefaultService", declarations: ["@Instantiated let gadget: SendableLazilyInstantiated<any Gadget>"], conformances: ", Service")
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Service.self])\n"),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated let inner: Inner"]),
			] + (liveGadgetInMiddle ? [liveGadget] : [])).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "Upper", packageName: "Other", swiftFileContent: ((liveGadgetInMiddle ? [] : [liveGadget]) + [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let outer: Outer"]),
			]).map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
	}

	/// Holes beneath an `Instantiator` (`ServiceI`), a `SendableInstantiator` (`ServiceS`), and two nested ones
	/// (`ServiceN`), each instantiating `analytics` and a non-`Sendable` `session`, the owner instantiating a
	/// non-`Sendable` `cache` before its hole.
	private static let wrapperFeature = [
		"""
		public protocol UserService: Sendable {}
		""",
		seamFixtureType(named: "Analytics", isFinalClass: true, declarations: [], conformances: ", Sendable"),
		seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
		seamFixtureType(named: "Cache", isFinalClass: true, declarations: []),
		seamFixtureType(named: "ProfileI", declarations: ["@Forwarded let name: String", "@Instantiated let cache: Cache", "@Instantiated let userService: any UserService", "@Received let analytics: Analytics"]),
		seamFixtureType(named: "ServiceI", isSeam: true, declarations: ["@Instantiated let analytics: Analytics", "@Instantiated let session: Session", "@Instantiated let profileBuilder: Instantiator<ProfileI>"]),
		seamFixtureType(named: "ProfileS", declarations: ["@Forwarded let name: String", "@Instantiated let cache: Cache", "@Instantiated let userService: any UserService", "@Instantiated let analytics: Analytics"]),
		seamFixtureType(named: "ServiceS", isSeam: true, declarations: ["@Instantiated let analytics: Analytics", "@Instantiated let session: Session", "@Instantiated let profileBuilder: SendableInstantiator<ProfileS>"]),
		seamFixtureType(named: "ProfileN", declarations: ["@Instantiated let userService: any UserService", "@Instantiated let analytics: Analytics", "@Received let title: String"]),
		seamFixtureType(named: "Screen", declarations: ["@Forwarded let title: String", "@Instantiated let cache: Cache", "@Instantiated let profileBuilder: SendableInstantiator<ProfileN>"]),
		seamFixtureType(named: "ServiceN", isSeam: true, declarations: ["@Instantiated let analytics: Analytics", "@Instantiated let session: Session", "@Instantiated let screenBuilder: SendableInstantiator<Screen>"]),
	]

	/// `DefaultUserService`, which fulfills `UserService` and receives `analytics`.
	private static let wrapperFulfillers = [
		fulfillingType(named: "DefaultUserService", fulfilling: "UserService", declarations: ["@Received let analytics: Analytics"]),
	]

	private static let wrapperRoot = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let serviceI: ServiceI", "@Instantiated let serviceS: ServiceS", "@Instantiated let serviceN: ServiceN"])

	/// The canonical hole's `Feature`, `Mid` (package `Other`), whose seam `Shell` instantiates `theme` and `service`, and
	/// `App`, whose root instantiates `shell`, with `appFulfillers`.
	private static func passUpModules(appFulfillers: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: canonicalFeature),
			ModuleFixture(name: "Mid", packageName: "Other", swiftFileContent: [
				"import Feature\n\n" + seamFixtureType(named: "Theme", declarations: []),
				"import Feature\n\n" + seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated let theme: Theme", "@Instantiated let service: Service"]),
			], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: (appFulfillers + [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shell: Shell"])]).map { "import Feature\nimport Mid\n\n" + $0 }, dependencies: ["Feature", "Mid"]),
		]
	}

	/// A public `@Instantiable` struct named `name` that fulfills `fulfilledType`, with `declarations`.
	static func fulfillingType(named name: String, fulfilling fulfilledType: String, declarations: [String]) -> String {
		seamFixtureType(named: name, declarations: declarations, conformances: ", \(fulfilledType)")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilledType).self])\n")
	}

	/// The comment a call to `seam`, a seam of `Feature`, carries under `integration`.
	static func pluginComment(_ integration: MultiModuleIntegration, seam: String) -> String {
		integration.seamCallComment(type: seam, declaringModule: "Feature")
	}

	/// Expects the values `output`, the run of `modules`, builds for each root of `App` to equal those the run of
	/// `visibleModules` builds, the same graph with every fulfilling declaration in the seam's module.
	private mutating func expectValuesEqualVisibleBuild(
		_ output: MultiModuleTestOutput,
		modules: [ModuleFixture],
		visibleModules: [ModuleFixture],
		probes: [DifferentialValueProbe] = [DifferentialValueProbe("Root()")],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		guard compileVerificationIsEnabled else { return }
		let visibleOutput = try await executeSafeDIToolMultiModuleTest(modules: visibleModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: Self.differentialValuePath(of: output, modules: modules),
			knownRight: Self.differentialValuePath(of: visibleOutput, modules: visibleModules),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	/// The path the comparator builds from `output`, the run of `modules`: each module's files as the harness wrote
	/// them, and the files the tool generated for it.
	static func differentialValuePath(of output: MultiModuleTestOutput, modules: [ModuleFixture]) throws -> DifferentialValuePath {
		try DifferentialValuePath(output: output, modules: modules)
	}

	/// Expects `generatedFiles` to equal `expected`, recording the files generated when they do not, so a failure shows
	/// the output in full.
	private func expectGeneratedFiles(_ generatedFiles: [String: String]?, _ expected: [String: String], sourceLocation: SourceLocation = #_sourceLocation) {
		#expect(generatedFiles == expected, sourceLocation: sourceLocation)
		if let generatedFiles, generatedFiles != expected {
			Issue.record(Comment(rawValue: generatedFiles.sorted { $0.key < $1.key }.map { "=== \($0.key)\n\($0.value)" }.joined(separator: "\n")), sourceLocation: sourceLocation)
		}
	}
}
