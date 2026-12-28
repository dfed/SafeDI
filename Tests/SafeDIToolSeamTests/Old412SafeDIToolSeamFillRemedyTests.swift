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

/// The remedies of the errors a caller's module reports where it fills a seam's hole with a type that reads a value the
/// seam's builder is not handed. Each error's remedy is applied in a cell of its own, whose graph every module generates
/// and compiles, and whose seam build constructs the values the same graph builds inline, with no type a seam.
struct Old412SafeDIToolSeamFillRemedyTests: ~Copyable {
	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: A value an inner seam's caller binds

	// MARK: An instantiator the seam's tree builds after the place

	// MARK: An instantiator a place's fill reads, whose own place's fill reads what the seam binds

	// MARK: A value the library declares after the place whose fill reads it

	// MARK: A value declared on a cycle

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorOfferingReceiveOnTheTypeBuiltAgain_whenFillReadsValueTheCycleDeclaresAgain() async {
		// Inline, the `Step` that `Screen` builds again hands `Live` that `Screen`'s `cache`; a receive of `cache` on `Step`
		// makes each `Step` take its own level's.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Live.swift"]):9:5: error: `Live` receives `cache: Cache`, which `Screen` declares between where `Screen` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI hands the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Screen.swift"]):8:5: note: `Screen` declares `cache: Cache` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.screenCycleModules(stepDeclarations: ["@Instantiated public let api: any Api"]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorOfferingReceiveOnTheTypeBuiltAgain_whenPlaceIsBeneathTheTypeBuiltAgain() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Live.swift"]):9:5: error: `Live` receives `cache: Cache`, which `Screen` declares between where `Screen` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI hands the builder for `Panel`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Screen.swift"]):8:5: note: `Screen` declares `cache: Cache` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.screenCycleModules(stepDeclarations: ["@Instantiated public let panel: Panel"]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorOfferingReceiveOnTheConcreteTypeBuiltAgain_whenCycleClosesOnErasedInstantiator() async {
		// The cycle closes on an instantiator erased to `any StepScreen`: the receive goes on `Step`, the type it builds.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Live.swift"]):9:5: error: `Live` receives `cache: Cache`, which `Screen` declares between where `Screen` instantiates `stepBuilder: ErasedInstantiator<(), any StepScreen>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI hands the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Screen.swift"]):8:5: note: `Screen` declares `cache: Cache` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.screenCycleModules(stepBuilder: Self.erasedStepBuilder, stepDeclarations: ["@Instantiated public let api: any Api"]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	// MARK: A value bound outside a `@Sendable` function

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Core`, which declares `Api` and `Db`; `Inner`, a seam whose tree instantiates `api: any Api`, with
	/// `innerDeclarations` before it; `Feature`, a seam that instantiates `db` and then `inner`; and `App`, whose `Live`
	/// fills `Api` and receives `db` only if available, and whose root instantiates `feature`. `App` lists every module, so
	/// its root can build the tree inline.
	private static func innerSeamModules(innerDeclarations: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: ["public protocol Api {}", seamFixtureType(named: "Db", isFinalClass: true, declarations: [])]),
			ModuleFixture(name: "Inner", packageName: "Shop", swiftFileContent: ["import Core\n\n" + seamFixtureType(named: "Inner", isSeam: true, declarations: innerDeclarations + ["@Instantiated public let api: any Api"])], dependencies: ["Core"]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["import Core\nimport Inner\n\n" + seamFixtureType(named: "Feature", isSeam: true, declarations: ["@Instantiated public let db: Db", "@Instantiated public let inner: Inner"])], dependencies: ["Core", "Inner"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Core\nimport Inner\nimport Feature\n\n" + SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Live", fulfilling: "Api", declarations: ["@Received(onlyIfAvailable: true) public let db: Db?"]),
				"import Core\nimport Inner\nimport Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let feature: Feature"]),
			], dependencies: ["Core", "Inner", "Feature"]),
		]
	}

	/// `Feature`, whose seam `Home`, with `homeDeclarations`, instantiates `api: any Api` and `Step`, which instantiates
	/// `cache` and `Home` again; and `App`, whose `Live` fills `Api` and receives `cache` only if available.
	private static func homeBuiltAgainModules(homeDeclarations: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				seamFixtureType(named: "Cache", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Home", isSeam: true, declarations: homeDeclarations + ["@Instantiated public let api: any Api", "@Instantiated public let stepBuilder: Instantiator<Step>"]),
				seamFixtureType(named: "Step", declarations: ["@Instantiated public let cache: Cache", "@Instantiated public let homeBuilder: Instantiator<Home>"]),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\n\n" + SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Live", fulfilling: "Api", declarations: ["@Received(onlyIfAvailable: true) public let cache: Cache?"]),
				"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home"]),
			], dependencies: ["Feature"]),
		]
	}

	/// `Feature`, whose seam `SignedIn` holds `signedInDeclarations`, and whose `A`, which fulfills `AScreen`, receives
	/// `user` and `bBuilder`; and `App`, with `app`, whose `B` fulfills `BScreen` and receives `aBuilder`, and whose root
	/// instantiates an instantiator of `SignedIn`.
	private static func signedInModules(signedInDeclarations: [String], app: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol AScreen {}\npublic protocol BScreen {}\npublic protocol Pair {}",
				seamFixtureType(named: "User", isFinalClass: true, declarations: []),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "A", fulfilling: "AScreen", declarations: ["@Received public let user: User", "@Received public let bBuilder: ErasedInstantiator<(), any BScreen>"]),
				seamFixtureType(named: "SignedIn", isSeam: true, declarations: signedInDeclarations),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: (app + [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "B", fulfilling: "BScreen", declarations: ["@Received public let aBuilder: ErasedInstantiator<(), any AScreen>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let signedInBuilder: Instantiator<SignedIn>"]),
			]).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	/// `Feature`, whose seam `Home` instantiates `Screen`, which instantiates `cache` and then `stepBuilder`, an instantiator
	/// of `Step`, which fulfills `StepScreen`, with `stepDeclarations` and an instantiator of `Screen`, and `Panel`, which
	/// instantiates `api: any Api`; and `App`, whose `Live` fills `Api` and receives `cache`.
	private static func screenCycleModules(stepBuilder: String = "@Instantiated public let stepBuilder: Instantiator<Step>", stepDeclarations: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}\npublic protocol StepScreen {}",
				seamFixtureType(named: "Cache", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let screen: Screen"]),
				seamFixtureType(named: "Screen", declarations: ["@Instantiated public let cache: Cache", stepBuilder]),
				seamFixtureType(named: "Step", declarations: stepDeclarations + ["@Instantiated public let screenBuilder: Instantiator<Screen>"], conformances: ", StepScreen"),
				seamFixtureType(named: "Panel", declarations: ["@Instantiated public let api: any Api"]),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\n\n" + SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Live", fulfilling: "Api", declarations: ["@Received public let cache: Cache"]),
				"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home"]),
			], dependencies: ["Feature"]),
		]
	}

	/// An instantiator of `Step` erased to `any StepScreen`, for `screenCycleModules`.
	private static let erasedStepBuilder = #"@Instantiated(fulfilledByType: "Step") public let stepBuilder: ErasedInstantiator<(), any StepScreen>"#

	/// Whether the `Live` beneath the `Step` that `Home`'s `Screen` builds, at `api` from the step, reads that `Screen`'s
	/// `cache`, and whether the one beneath the `Step` that `Screen` builds again reads that `Screen`'s. Each built step is
	/// cast as `castingStepTo` says.
	private static func liveCacheAtEachLevel(api: String, castingStepTo cast: String = "") -> DifferentialValueProbe {
		DifferentialValueProbe(
			name: "Live's cache at each level",
			expression: """
			{ () -> [Bool] in
			    let screen = Root().home.screen
			    let step = screen.stepBuilder.instantiate()\(cast)
			    let screenAgain = step.screenBuilder.instantiate()
			    let stepAgain = screenAgain.stepBuilder.instantiate()\(cast)
			    return [(step.\(api) as? Live)?.cache === screen.cache, (stepAgain.\(api) as? Live)?.cache === screenAgain.cache]
			}()
			""",
		)
	}

	/// `Feature`, with `feature`, whose seam instantiates an instantiator of `Mid`, with `mid`, and whose `K`, with `k`, and
	/// `U`, which receives `n`, are `Sendable`, as are its protocols `Api` and `Usage`; and `App`, with `app`, whose `Live`
	/// fills `Api` with `live`.
	private static func midModules(k: [String], mid: [String], live: [String], feature: [String] = [], app: [String] = []) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api: Sendable {}\npublic protocol Usage: Sendable {}",
				seamFixtureType(named: "U", declarations: ["@Received public let n: Int"], conformances: ", Sendable"),
				seamFixtureType(named: "K", declarations: k, conformances: ", Sendable"),
				seamFixtureType(named: "Mid", declarations: mid),
				seamFixtureType(named: "Feature", isSeam: true, declarations: ["@Instantiated public let midBuilder: Instantiator<Mid>"]),
			] + feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: ([
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Live", fulfilling: "Api", declarations: live),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let feature: Feature"]),
			] + app).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	/// `Feature`, which declares `Detail`, `Settings` and `Pair`, and whose seam `Screen` holds `screen`; and `App`, which
	/// declares `app`, and whose root holds `root`. `Feature` declares `feature` too.
	private static func screenModules(screen: [String], app: [String], root: [String], feature: [String] = []) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Detail {}\npublic protocol Settings {}\npublic protocol Pair {}",
				seamFixtureType(named: "Screen", isSeam: true, declarations: screen),
			] + feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: (app + [
				seamFixtureType(named: "Root", isRoot: true, declarations: root),
			]).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	private static let detailBuilder = #"@Instantiated(fulfilledByType: "DefaultDetail") public let detailBuilder: ErasedInstantiator<(), any Detail>"#
	private static let settingsBuilder = #"@Instantiated(fulfilledByType: "DefaultSettings") public let settingsBuilder: ErasedInstantiator<(), any Settings>"#
	private static let screen = "@Instantiated public let screen: Screen"
	private static let detail = "@Instantiated public let detail: any Detail"
	private static let note = "@Instantiated public let note: Note"
	private static let settings = "@Instantiated public let settings: any Settings"
	private static let settingsFill = seamFixtureType(named: "LiveSettings", isFinalClass: true, declarations: [], conformances: ", Settings")
		.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Settings.self])\n")
	private static let receivedDetailBuilder = "@Received public let detailBuilder: ErasedInstantiator<(), any Detail>"
	private static let receivedSettingsBuilder = "@Received public let settingsBuilder: ErasedInstantiator<(), any Settings>"

	/// `App`'s `DefaultDetail`, which fills `detail`, with `receive`.
	private static func detailFill(receiving receive: String) -> String {
		SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDetail", fulfilling: "Detail", declarations: [receive])
	}

	/// `Feature`'s class `Note`, with `declarations`.
	private static func noteType(declarations: [String] = []) -> String {
		seamFixtureType(named: "Note", isFinalClass: true, declarations: declarations)
	}

	/// `App`'s `DefaultDetail`, which fulfills `Detail`, with `declarations`.
	private static func defaultDetail(declarations: [String]) -> String {
		seamFixtureType(named: "DefaultDetail", declarations: declarations, conformances: ", Detail")
	}

	/// `App`'s `DefaultSettings`, which fulfills `Settings`, with `declarations`.
	private static func defaultSettings(declarations: [String]) -> String {
		seamFixtureType(named: "DefaultSettings", declarations: declarations, conformances: ", Settings")
	}

	/// `Feature`, whose seam `Hub` instantiates an instantiator of `A`, with `aDeclarations`, which forwards `name` and
	/// instantiates `api: any Api` and an instantiator of `B`, which forwards `count` and instantiates `A` again; and `App`,
	/// whose `LiveApi` fills `Api` and receives `name` and `count` only if available.
	private static func hubCycleModules(aDeclarations: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				seamFixtureType(named: "A", declarations: ["@Forwarded public let name: String"] + aDeclarations + ["@Instantiated public let api: any Api", "@Instantiated public let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "B", declarations: ["@Forwarded public let count: Int", "@Instantiated public let aBuilder: Instantiator<A>"]),
				seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let aBuilder: Instantiator<A>"]),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\n\n" + SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received(onlyIfAvailable: true) public let name: String?", "@Received(onlyIfAvailable: true) public let count: Int?"]),
				"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hub: Hub"]),
			], dependencies: ["Feature"]),
		]
	}

	/// `Feature`, whose seam `Hub` instantiates an instantiator of `A`, with `aDeclarations`, which instantiates
	/// `api: any Api` and an instantiator of `X`, which forwards `count` and instantiates an instantiator of `B`, which
	/// instantiates one of `C`, which forwards `count` and builds `B` again, and one of `A` again; and `App`, whose
	/// `LiveApi` fills `Api` and receives `count` only if available.
	private static func nestedCycleModules(aDeclarations: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				seamFixtureType(named: "A", declarations: aDeclarations + ["@Instantiated public let api: any Api", "@Instantiated public let xBuilder: Instantiator<X>"]),
				seamFixtureType(named: "X", declarations: ["@Forwarded public let count: Int", "@Instantiated public let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "B", declarations: ["@Received(onlyIfAvailable: true) public let count: Int?", "@Instantiated public let cBuilder: Instantiator<C>", "@Instantiated public let aBuilder: Instantiator<A>"]),
				seamFixtureType(named: "C", declarations: ["@Forwarded public let count: Int", "@Instantiated public let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let aBuilder: Instantiator<A>"]),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\n\n" + SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received(onlyIfAvailable: true) public let count: Int?"]),
				"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hub: Hub"]),
			], dependencies: ["Feature"]),
		]
	}

	/// Expects `modules`, a remedied graph, to generate and compile in every module, and its seam build to construct the
	/// values that `probe` describes as the same graph does with no type a seam, which its root builds inline.
	private mutating func expectRemedyBuildsInlineValues(_ modules: [ModuleFixture], probe: DifferentialValueProbe, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		guard compileVerificationIsEnabled else { return }
		let inlineModules = modules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: inlineFixture($0.swiftFileContent), dependencies: $0.dependencies) }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: [probe],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
