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

/// A place built inside a `@Sendable` function is a case of its hole type's `@Sendable` enum, nested by type as the plain
/// enum is: the `@Sendable` builder is handed the chain of cases from the seam to the innermost `@Sendable` function that
/// builds the place, which carry no values, and beneath it the plain enum of the type that function builds, whose cases
/// carry what the function binds. A fill that reads a value bound outside that function is an error; the seam's
/// parameters it reads from the caller's own scope. These tests hold the values each fill builds to those of the same
/// graph built inline.
struct Old412SafeDIToolSeamSendableScopeByTypeTests: ~Copyable {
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
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsValueBoundOutsideSendableFunction_whenSendableInstantiatorTangleBuildsTypeAgainBeneathTypeThatDeclaresValue() async {
		// The tangle of the graph fuzzer's seed 605 through a `SendableInstantiator`: the `T` that `C` builds again reads
		// `C`'s `mark` inline, which `C` declares outside the `@Sendable` function that builds that `T`.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `mark: Mark?`, which `C` declares outside the `@Sendable` function that builds `tBuilder: SendableInstantiator<T>`, and SafeDI hands the builder for `T`’s `api: any Api` (`api` of `apiSendableBuilder`) only what that function binds. Declare `@Forwarded let mark: Mark` on `T`, so that function binds it, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["C.swift"]):8:5: note: `C` declares `mark: Mark` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: SafeDIToolSeamBuilderParameterTests.modules(
					feature: [
						"public protocol Api {}",
						seamFixtureType(named: "Mark", declarations: []),
						seamFixtureType(named: "MarkReader", declarations: ["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
						seamFixtureType(named: "T", declarations: ["@Instantiated public let reader: MarkReader", "@Instantiated public let cBuilder: Instantiator<C>", "@Instantiated public let api: any Api"]),
						seamFixtureType(named: "C", declarations: ["@Instantiated public let mark: Mark", "@Instantiated public let tBuilder: SendableInstantiator<T>"]),
						seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let tBuilder: SendableInstantiator<T>", "@Instantiated public let cBuilder: Instantiator<C>"]),
					],
					app: [
						SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
						seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hub: Hub"]),
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func sendableMark_reportsValueBoundOutsideSendableFunction_whenSendableInstantiatorTangleBuildsTypeAgainBeneathTypeThatDeclaresValue() async {
		// The tangle of the graph fuzzer's seed 605 through a `SendableInstantiator`: the `T` that `C` builds again reads
		// `C`'s `mark` inline, which `C` declares outside the `@Sendable` function that builds that `T`.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `mark: Mark?`, which `C` declares outside the `@Sendable` function that builds `tBuilder: SendableInstantiator<T>`, and SafeDI hands the builder for `T`’s `api: any Api` (`api` of `apiSendableBuilder`) only what that function binds. Declare `@Forwarded let mark: Mark` on `T`, so that function binds it, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["C.swift"]):8:5: note: `C` declares `mark: Mark` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: SafeDIToolSeamBuilderParameterTests.modules(
					feature: [
						"public protocol Api {}",
						seamFixtureType(named: "Mark", declarations: [], conformances: ", Sendable"),
						seamFixtureType(named: "MarkReader", declarations: ["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
						seamFixtureType(named: "T", declarations: ["@Instantiated public let reader: MarkReader", "@Instantiated public let cBuilder: Instantiator<C>", "@Instantiated public let api: any Api"]),
						seamFixtureType(named: "C", declarations: ["@Instantiated public let mark: Mark", "@Instantiated public let tBuilder: SendableInstantiator<T>"]),
						seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let tBuilder: SendableInstantiator<T>", "@Instantiated public let cBuilder: Instantiator<C>"]),
					],
					app: [
						SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
						seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hub: Hub"]),
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Private

	/// Expects `Hub`'s seam build, whose `A` holds `api`'s place on a cycle through `B` and `C` that closes on
	/// `Hub`'s `aBuilder`, to build the values the same graph built inline builds, on the first two laps and the third.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectFillReadsEachLevelsTag(aBuilderType: String, cBuilderType: String, hubDeclarations: [String], sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let receive = "@Received(onlyIfAvailable: true) public let tag: Tag?"
		let feature = [
			"public protocol Api: Sendable {}",
			seamFixtureType(named: "Tag", declarations: [], conformances: ", Sendable"),
			seamFixtureType(named: "Reader", declarations: [receive], conformances: ", Sendable"),
			seamFixtureType(named: "A", declarations: ["@Instantiated public let reader: Reader", "@Instantiated public let api: any Api", "@Instantiated public let bBuilder: Instantiator<B>"], conformances: ", @unchecked Sendable"),
			seamFixtureType(named: "B", declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let cBuilder: \(cBuilderType)"], conformances: ", @unchecked Sendable"),
			seamFixtureType(named: "C", declarations: ["@Instantiated public let aBuilder: \(aBuilderType)"], conformances: ", @unchecked Sendable"),
			seamFixtureType(named: "Hub", isSeam: true, declarations: hubDeclarations + ["@Instantiated public let aBuilder: \(aBuilderType)"], conformances: ", @unchecked Sendable"),
		]
		let liveApi = SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: [receive])
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hub: Hub"])
		let modules = SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: [liveApi, root])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		guard compileVerificationIsEnabled else { return }
		let visibleModules = SafeDIToolSeamBuilderParameterTests.modules(feature: inlineFixture(feature + [liveApi]), app: [root])
		let visibleOutput = try await executeSafeDIToolMultiModuleTest(modules: visibleModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let firstLap = "Root().hub.aBuilder.instantiate()"
		let secondLap = firstLap + ".bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: visibleOutput, modules: visibleModules),
			probes: [
				DifferentialValueProbe(firstLap),
				DifferentialValueProbe(secondLap),
				DifferentialValueProbe(secondLap + ".bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	private var filesToDelete: [URL]

	private static let tag = """
	@Instantiable
	public struct Tag: Instantiable, Sendable, CustomStringConvertible {
	    public init() { value = "root" }
	    public init(value: String) { self.value = value }
	    public let value: String
	    public var description: String { value }
	}
	"""

	/// `Api`, `Tag`, `TagReader`, `A`, `B`, `C` and `Hub`: `A`'s `reader` requires `tag`, which `B` forwards before it builds
	/// `A` again, so the function that builds `A` takes `tag`; `A` builds `C`, with `c`'s declarations, in a `@Sendable`
	/// function, and `C` holds the hole `api`.
	private static func cycleThroughSendableFunction(c: [String]) -> [String] {
		[
			"public protocol Api {}",
			tag,
			seamFixtureType(named: "TagReader", declarations: ["@Received public let tag: Tag"]),
			seamFixtureType(named: "A", declarations: ["@Instantiated public let reader: TagReader", "@Instantiated public let cBuilder: SendableInstantiator<C>", "@Instantiated public let bBuilder: Instantiator<B>"]),
			seamFixtureType(named: "B", declarations: ["@Forwarded public let tag: Tag", "@Instantiated public let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: "C", declarations: c + ["@Instantiated public let api: any Api"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let aBuilder: Instantiator<A>"]),
		]
	}

	/// `cycleThroughSendableFunction(c: [])` with a second cycle inside the first: `B` also builds `typeBuildingBAgain`,
	/// which instantiates a `tag` of its own and builds `B` again. The type's name decides whether its file precedes `B`'s.
	private static func secondCycleThroughSendableFunction(typeBuildingBAgain: String) -> [String] {
		[
			"public protocol Api {}",
			tag,
			seamFixtureType(named: "TagReader", declarations: ["@Received public let tag: Tag"]),
			seamFixtureType(named: "A", declarations: ["@Instantiated public let reader: TagReader", "@Instantiated public let cBuilder: SendableInstantiator<C>", "@Instantiated public let bBuilder: Instantiator<B>"]),
			seamFixtureType(named: "B", declarations: ["@Forwarded public let tag: Tag", "@Instantiated public let stepBuilder: Instantiator<\(typeBuildingBAgain)>", "@Instantiated public let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: typeBuildingBAgain, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let bBuilder: Instantiator<B>"]),
			seamFixtureType(named: "C", declarations: ["@Instantiated public let api: any Api"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let aBuilder: Instantiator<A>"]),
		]
	}

	/// `Hub`, a seam of `Feature` that receives `tag` and holds the place `api` in a `@Sendable` function; `Mid`, a seam of
	/// `Middle` with `midDeclarations`, which calls `Hub` and passes its builder up; and `App`'s root, which holds a `tag` of
	/// its own, and `LiveApi`, which reads `tag` only if available and fulfills `Api` in `App`, or in `Feature` where
	/// `fulfillerInFeature`.
	/// `Mid` instantiates `tag` and calls `Hub` and `Hub2`, which each receive `tag` and build `A`'s or `B`'s `api: any Api`
	/// in a `SendableInstantiator`, `Hub` `A` unless `swapsOwners`; `App` fills both with `LiveApi`, which reads `tag`. With
	/// `reversesFileNames`, `Feature`'s files are named so their order reverses.
	private static func twoPassingUpModules(swapsOwners: Bool, reversesFileNames: Bool) -> [ModuleFixture] {
		let liveApi = SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received(onlyIfAvailable: true) public let tag: Tag?"])
		let (hubOwner, hub2Owner) = swapsOwners ? ("B", "A") : ("A", "B")
		let feature = [
			("Api", "public protocol Api {}"),
			("Tag", tag),
			("A", seamFixtureType(named: "A", declarations: ["@Instantiated public let api: any Api"])),
			("B", seamFixtureType(named: "B", declarations: ["@Instantiated public let api: any Api"])),
			("Hub", seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Received public let tag: Tag", "@Instantiated public let ownerBuilder: SendableInstantiator<\(hubOwner)>"])),
			("Hub2", seamFixtureType(named: "Hub2", isSeam: true, declarations: ["@Received public let tag: Tag", "@Instantiated public let ownerBuilder: SendableInstantiator<\(hub2Owner)>"])),
		]
		let featureModule = if reversesFileNames {
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [], swiftFileContentByFilePath: Dictionary(uniqueKeysWithValues: feature.enumerated().map { ("File\(feature.count - $0.offset).swift", $0.element.1) }))
		} else {
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature.map(\.1))
		}
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let mid: Mid"])
		return [
			featureModule,
			ModuleFixture(name: "Middle", packageName: "Other", swiftFileContent: ["import Feature\n\n" + seamFixtureType(named: "Mid", isSeam: true, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let hub: Hub", "@Instantiated public let hub2: Hub2"])], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [liveApi, root].map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
	}

	/// `Hub`, a seam of `Feature` that receives `tag` and builds `A`'s place `api` in a `SendableInstantiator`, and `D`, which
	/// holds the place `api`; `Mid`, a seam of `Middle` that instantiates `tag`, builds `D` in a `SendableInstantiator` and
	/// calls `Hub`, passing its builder up; and `App`'s `LiveApi`, which fills `Api` and reads `tag`. With `reversesFileNames`,
	/// `Feature`'s files are named so their order reverses, which puts `D`'s place before `A`'s.
	private static func passingUpAndSendablePlaceModules(reversesFileNames: Bool) -> [ModuleFixture] {
		let liveApi = SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received(onlyIfAvailable: true) public let tag: Tag?"])
		let feature = [
			"public protocol Api {}",
			tag,
			seamFixtureType(named: "A", declarations: ["@Instantiated public let api: any Api"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Received public let tag: Tag", "@Instantiated public let aBuilder: SendableInstantiator<A>"]),
			seamFixtureType(named: "D", declarations: ["@Instantiated public let api: any Api"]),
		]
		let featureModule = ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [], swiftFileContentByFilePath: Dictionary(uniqueKeysWithValues: feature.enumerated().map { ("File\(reversesFileNames ? feature.count - $0.offset : $0.offset + 1).swift", $0.element) }))
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let mid: Mid"])
		return [
			featureModule,
			ModuleFixture(name: "Middle", packageName: "Other", swiftFileContent: ["import Feature\n\n" + seamFixtureType(named: "Mid", isSeam: true, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let dBuilder: SendableInstantiator<D>", "@Instantiated public let hub: Hub"])], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [liveApi, root].map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
	}

	private static func passingUpModules(midDeclarations: [String], fulfillerInFeature: Bool = false) -> [ModuleFixture] {
		let liveApi = SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received(onlyIfAvailable: true) public let tag: Tag?"])
		let feature = [
			"public protocol Api {}",
			tag,
			seamFixtureType(named: "A", declarations: ["@Instantiated public let api: any Api"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Received public let tag: Tag", "@Instantiated public let aBuilder: SendableInstantiator<A>"]),
		]
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let mid: Mid"])
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature + (fulfillerInFeature ? [liveApi] : [])),
			ModuleFixture(name: "Middle", packageName: "Other", swiftFileContent: ["import Feature\n\n" + seamFixtureType(named: "Mid", isSeam: true, declarations: midDeclarations + ["@Instantiated public let hub: Hub"])], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: (fulfillerInFeature ? [root] : [liveApi, root]).map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
	}

	/// `Widget`, `Part`, `Shell`, with `shell`'s declarations and the place `widgetBuilder` held in a `Sendable` wrapper,
	/// and `Host`, a seam with `host`'s declarations; `App`'s `DefaultWidget`, which reads `widgetReads`, and its root.
	private static func wrapperModules(shell: [String], widgetReads: String, host: [String]) -> [ModuleFixture] {
		SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Widget: Sendable {}",
				seamFixtureType(named: "Part", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Shell", declarations: shell + [#"@Instantiated(fulfilledByType: "DefaultWidget") public let widgetBuilder: SendableErasedInstantiator<Int, any Widget>"#]),
				seamFixtureType(named: "Host", isSeam: true, declarations: host),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: ["@Forwarded public let id: Int", widgetReads]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let host: Host"]),
			],
		)
	}

	/// `Feature`, where the seam `Home` instantiates `appService` and `mid`, whose `screenBuilder` builds `Screen`, which holds
	/// a place of `Api`, in a `@Sendable` function. `Mid` declares `service` as `midService` says.
	private static func innerAliasFeature(midService: String) -> [String] {
		[
			"public protocol Api: Sendable {}",
			seamFixtureType(named: "Service", isFinalClass: true, declarations: [], conformances: ", Sendable"),
			seamFixtureType(named: "Screen", declarations: ["@Instantiated public let api: any Api"], conformances: ", Sendable"),
			seamFixtureType(named: "Mid", declarations: [midService, "@Instantiated public let screenBuilder: SendableInstantiator<Screen>"], conformances: ", Sendable"),
			seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let appService: Service", "@Instantiated public let mid: Mid"], conformances: ", Sendable"),
		]
	}

	private static let moduleInfoComment = "If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes."

	/// Expects `feature`'s seam and `App`'s fill of it, the fulfillers and the root in `App`, to generate `expectedFeature`
	/// and `expectedApp`, and the values `probes` read to equal those of the same graph built with every fulfiller in
	/// `Feature`, where no hole is left.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSeam(
		feature: [String],
		fulfillers: [String],
		root: String,
		probes: [DifferentialValueProbe],
		expectedFeature: String,
		expectedApp: String,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let modules = SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: fulfillers + [root])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles["Feature.swift"] == generatedFileHeader + expectedFeature, sourceLocation: sourceLocation)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + expectedApp, sourceLocation: sourceLocation)
		guard compileVerificationIsEnabled else { return }
		let visibleModules = SafeDIToolSeamBuilderParameterTests.modules(feature: feature + fulfillers, app: [root])
		let visibleOutput = try await executeSafeDIToolMultiModuleTest(modules: visibleModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: visibleOutput, modules: visibleModules),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
