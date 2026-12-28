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

/// The comment a call of `seam`, a seam of `module`, carries under `.moduleInfo`.
private func old412_seamCallComment(seam: String, module: String) -> String {
	MultiModuleIntegration.moduleInfo.seamCallComment(type: seam, declaringModule: module)
}

/// A seam that fills another seam's hole, with a place, or a call of a further seam, inside the fill. When the fill is a
/// `@Sendable` function, what it holds is inside a `@Sendable` function as it is inside a `@Sendable` builder function:
/// a place there is a case of the `@Sendable` enum, and a builder a call inside it passes up is `@Sendable`.
struct Old412SafeDIToolSeamSendableFillTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: A place and an inner call inside a fill

	/// How `Feature` presents the hole `Middle` fills, which decides which functions of the fill are `@Sendable`.
	enum FillRoute: CaseIterable, CustomTestStringConvertible {
		/// `Host` calls `Inner`, which builds `widget` in plain code: the fill is plain.
		case plain
		/// `Host` calls `Shell`, which builds `Inner` in a `SendableInstantiator`: `Shell` takes the builder `@Sendable`.
		case sendableByRoute
		/// `Host` calls `Inner`, which builds `widget` in a `SendableInstantiator`: the fill is `@Sendable`.
		case placeInsideSendableFunction
		/// Both: the fill is `@Sendable`.
		case placeInsideSendableFunctionTakenSendable

		var testDescription: String {
			switch self {
			case .plain:
				"plain"
			case .sendableByRoute:
				"sendableByRoute"
			case .placeInsideSendableFunction:
				"placeInsideSendableFunction"
			case .placeInsideSendableFunctionTakenSendable:
				"placeInsideSendableFunctionTakenSendable"
			}
		}

		var isInsideSendableFunction: Bool {
			switch self {
			case .plain, .sendableByRoute:
				false
			case .placeInsideSendableFunction, .placeInsideSendableFunctionTakenSendable:
				true
			}
		}

		var isThroughShell: Bool {
			switch self {
			case .plain, .placeInsideSendableFunction:
				false
			case .sendableByRoute, .placeInsideSendableFunctionTakenSendable:
				true
			}
		}

		var featureTypes: [String] {
			let leaves = [
				"public protocol Widget: Sendable {}",
				seamFixtureType(named: "Analytics", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Clock", declarations: [], conformances: ", Sendable"),
			]
			let inner = isInsideSendableFunction
				? [
					seamFixtureType(named: "Panel", declarations: ["@Instantiated let analytics: Analytics", "@Instantiated let clock: Clock", "@Instantiated let widget: any Widget"], conformances: ", Sendable"),
					seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated let analytics: Analytics", "@Instantiated let panelBuilder: SendableInstantiator<Panel>"], conformances: ", Sendable"),
				]
				: [seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated let analytics: Analytics", "@Instantiated let widget: any Widget"], conformances: ", Sendable")]
			let shell = isThroughShell ? [seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated let innerBuilder: SendableInstantiator<Inner>"], conformances: ", Sendable")] : []
			return leaves + inner + shell
		}

		var hostDeclaration: String {
			isThroughShell ? "@Instantiated let shell: Shell" : "@Instantiated let inner: Inner"
		}
	}

	/// The types of a fixture, in the modules that declare them.
	private struct ThreeModules {
		let feature: [String]
		let middle: [String]
		let app: [String]
		let root: String

		/// `Feature` (package `Shop`), `Middle` (package `Mid`), which depends on it, and `App` (package `Other`), which
		/// depends on both.
		var modules: [ModuleFixture] {
			[
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
				ModuleFixture(name: "Middle", packageName: "Mid", swiftFileContent: middle.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: (app + [root]).map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
			]
		}

		/// The same graph with every declaration but the root in one module, so no seam has a hole.
		var visibleModules: [ModuleFixture] {
			SafeDIToolSeamBuilderParameterTests.modules(feature: feature + middle + app, app: [root])
		}
	}

	private static let gadget = "public protocol Gadget: Sendable {}"
	private static let session = seamFixtureType(named: "Session", declarations: [], conformances: ", Sendable")
	private static let gear = [
		"public protocol Gear: Sendable {}",
		seamFixtureType(named: "Part", isSeam: true, declarations: ["@Instantiated let gear: any Gear"], conformances: ", Sendable"),
	]
	private static let defaultGadget = SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Received let session: Session", "@Received let analytics: Analytics"])
	private static let defaultGear = SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGear", fulfilling: "Gear", declarations: [])
	/// A `DefaultGadget` that reads only the `session` its seam receives, which a place held in a `Sendable` wrapper reads from
	/// the caller's scope.
	private static let defaultGadgetReadingSession = SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Received let session: Session"])
	private static let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let host: Host"])
	/// A root that instantiates the `session` its `Host` receives, which a fill inside a `@Sendable` function reads from the
	/// root's own scope.
	private static let rootWithSession = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let session: Session", "@Instantiated let host: Host"])

	/// `Feature` declares `route`'s types; `Middle`'s `Host` fills `Widget`'s hole with `DefaultWidget`, whose declarations
	/// are `widgetDeclarations`; and `App` fills what `Host` passes up.
	private static func fixture(
		route: FillRoute,
		featureTypes: [String] = [],
		middleTypes: [String] = [],
		widgetDeclarations: [String] = ["@Received let analytics: Analytics", "@Instantiated let gadget: any Gadget", "@Instantiated let part: Part"],
		appTypes: [String] = [defaultGadget, defaultGear],
		root: String = rootWithSession,
		widgetConformances: String = "Instantiable, Widget",
		hostDeclarations: [String] = [],
	) -> ThreeModules {
		ThreeModules(
			feature: route.featureTypes + gear + featureTypes,
			middle: [gadget, session] + middleTypes + [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: widgetDeclarations)
					.replacingOccurrences(of: "Instantiable, Widget", with: widgetConformances),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Received let session: Session", route.hostDeclaration] + hostDeclarations),
			],
			app: appTypes,
			root: root,
		)
	}

	// MARK: A place in a fill, beneath further `@Sendable` functions

	/// A wrapper of a place inside a `@Sendable` fill, which the seam builds around the place's builder.
	enum PlaceWrapper: CaseIterable, CustomTestStringConvertible {
		case lazilyInstantiated
		case sendableLazilyInstantiated

		var testDescription: String {
			switch self {
			case .lazilyInstantiated:
				"lazilyInstantiated"
			case .sendableLazilyInstantiated:
				"sendableLazilyInstantiated"
			}
		}

		var declaration: String {
			switch self {
			case .lazilyInstantiated:
				"@Instantiated let gadget: LazilyInstantiated<any Gadget>"
			case .sendableLazilyInstantiated:
				"@Instantiated let gadget: SendableLazilyInstantiated<any Gadget>"
			}
		}
	}

	// MARK: Which fills are `@Sendable`

	// MARK: What a seam reads beside a `@Sendable` fill

	// MARK: Shapes beside these, which compiled before a fill counted as a `@Sendable` function

	/// `DefaultWidget`, the fill of `Host`'s place, holds a place of `Gadget` beneath `Holder`, which a
	/// `SendableInstantiator` builds.
	private static var fixtureOfPlaceBeneathSendableBuilderFunctionInsidePlainFill: ThreeModules {
		fixture(
			route: .plain,
			middleTypes: [seamFixtureType(named: "Holder", declarations: ["@Instantiated let analytics: Analytics", "@Instantiated let gadget: any Gadget"], conformances: ", Sendable")],
			widgetDeclarations: ["@Received let analytics: Analytics", "@Instantiated let holderBuilder: SendableInstantiator<Holder>"],
		)
	}

	/// `App` fills `Inner`'s `widget` with `DefaultWidget`, whose `Instantiator<Inner>` builds `Inner` again and passes the
	/// fill on by name, so the fill is a plain function of its own. The root builds the call to `Inner` inside the
	/// `@Sendable` builder function of a `SendableInstantiator`, which cannot call a plain function the root declares, so the
	/// fill stays in its call. The root also opens `Left` and `Right`, which each open `Shared`.
	private static func fixtureOfFillKeptInSendableBuilder(rootDeclarations: [String], appTypes: [String]) -> ThreeModules {
		ThreeModules(
			feature: [
				"public protocol Widget {}",
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated let widget: any Widget"]),
			],
			middle: [seamFixtureType(named: "Leaf", declarations: [])],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: ["@Instantiated let innerBuilder: Instantiator<Inner>"]),
				seamFixtureType(named: "Shared", declarations: ["@Instantiated let leaf: Leaf"]),
				seamFixtureType(named: "Left", declarations: ["@Instantiated let shared: Shared"]),
				seamFixtureType(named: "Right", declarations: ["@Instantiated let shared: Shared"]),
			] + appTypes,
			root: seamFixtureType(named: "Root", isRoot: true, declarations: rootDeclarations + ["@Instantiated let left: Left", "@Instantiated let right: Right"]),
		)
	}

	// MARK: A fill no `@Sendable` function outside it refers to

	// MARK: A place in a `@Sendable` fill whose builder is `@Sendable` for another reason

	/// `Host`, which holds `hostDeclarations`, calls `Shell` with a fill by `DefaultWidget`, which holds `widgetDeclarations`
	/// and builds `gadget`, a place of `Host`, inside a `@Sendable` function.
	private static func fixtureOfSendableFillWithPlace(
		widgetConformances: String = "Instantiable, Widget",
		widgetDeclarations: [String] = ["@Received let analytics: Analytics", "@Instantiated let gadget: any Gadget"],
		middleTypes: [String] = [],
		hostDeclarations: [String] = ["@Received let session: Session", FillRoute.sendableByRoute.hostDeclaration],
		session sessionType: String = session,
		hostConformances: String = ", Sendable",
		gadgetDeclarations: [String] = ["@Received let session: Session", "@Received let analytics: Analytics"],
		root: String = rootWithSession,
	) -> ThreeModules {
		ThreeModules(
			feature: FillRoute.sendableByRoute.featureTypes,
			middle: [gadget, sessionType] + middleTypes + [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: widgetDeclarations)
					.replacingOccurrences(of: "Instantiable, Widget", with: widgetConformances),
				seamFixtureType(named: "Host", isSeam: true, declarations: hostDeclarations, conformances: hostConformances),
			],
			app: [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: gadgetDeclarations)],
			root: root,
		)
	}

	// MARK: The reason a capture in a fill gives

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorSayingFillIsPassedOn_whenFillMadeSendableByAnotherFillCapturesWrapper() async {
		// `Top` takes `firstBuilder` `@Sendable`, so its fill is `@Sendable`. That fill passes the fill of `second` to `SubB`,
		// whose tree has no `@Sendable` function, so the fill of `second` is `@Sendable` only because the first refers to it.
		let feature = [
			"public protocol First: Sendable {}",
			"public protocol Second: Sendable {}",
			seamFixtureType(named: "SubA", isSeam: true, declarations: ["@Instantiated let first: any First"], conformances: ", Sendable"),
			seamFixtureType(named: "SubB", isSeam: true, declarations: ["@Instantiated let second: any Second"], conformances: ", Sendable"),
			seamFixtureType(named: "Top", isSeam: true, declarations: ["@Instantiated let subABuilder: SendableInstantiator<SubA>", "@Instantiated let subB: SubB"]),
		]
		let app = [
			seamFixtureType(named: "Leaf", declarations: []),
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultFirst", fulfilling: "First", declarations: ["@Instantiated let subB: SubB"]),
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultSecond", fulfilling: "Second", declarations: ["@Received let leafBuilder: Instantiator<Leaf>"])
				.replacingOccurrences(of: "Instantiable, Second", with: "Instantiable, Second, @unchecked Sendable"),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let leafBuilder: Instantiator<Leaf>", "@Instantiated let top: Top"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultSecond.swift"]):9:5: error: @Received property `leafBuilder: Instantiator<Leaf>` cannot be received inside a `@Sendable` function in chain: Root -> Top -> DefaultFirst -> SubB -> DefaultSecond. `SubA`’s tree builds `first: any First` on `SubA` inside a `@Sendable` function, so the function SafeDI generates to fill its builder is `@Sendable` too, and it cannot capture `leafBuilder: Instantiator<Leaf>` on `Root`, because `Instantiator<Leaf>` is not `Sendable`. Declare `leafBuilder` on `Root`, and this property, as `SendableInstantiator<Leaf>` to fix. `SendableInstantiator<Leaf>` builds `Leaf` in a `@Sendable` function, so what the tree of `Leaf` receives from outside that function must be `Sendable` too.
			\(fixtures["App"]!["Root.swift"]):10:5: note: `leafBuilder: Instantiator<Leaf>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: A `@Sendable` fill beneath a `@Sendable` builder function

	// MARK: Two sites of one label and type in the seam a fill fills

	/// `Feature`'s `Inner` builds `a: A` and `b: B`, each of which instantiates `widget: any Widget`, a hole, and `alpha` or
	/// `beta` beside it. `Host` calls `Inner`, or `Shell`, which builds `Inner` in a `SendableInstantiator`, and fills both
	/// holes with `DefaultWidget`, which builds `gadget`, a place of `Host`.
	private static func fixtureOfTwoSitesOfOneLabel(throughShell: Bool) -> ThreeModules {
		ThreeModules(
			feature: [
				"public protocol Widget: Sendable {}",
				seamFixtureType(named: "Alpha", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Beta", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "A", declarations: ["@Instantiated let alpha: Alpha", "@Instantiated let widget: any Widget"], conformances: ", Sendable"),
				seamFixtureType(named: "B", declarations: ["@Instantiated let beta: Beta", "@Instantiated let widget: any Widget"], conformances: ", Sendable"),
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated let a: A", "@Instantiated let b: B"], conformances: ", Sendable"),
				seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated let innerBuilder: SendableInstantiator<Inner>"], conformances: ", Sendable"),
			],
			middle: [
				gadget,
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: ["@Instantiated let gadget: any Gadget"]),
				seamFixtureType(named: "Host", isSeam: true, declarations: [throughShell ? "@Instantiated let shell: Shell" : "@Instantiated let inner: Inner"], conformances: ", Sendable"),
			],
			app: [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: [])],
			root: root,
		)
	}

	// MARK: The reason a one-stage fill is `@Sendable`

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorSayingFillIsPassedOn_whenFillIsSendableBecauseCalledSeamBuildsSeamInSendableFunction() async {
		// `Shell` builds `Inner` in a `SendableInstantiator`, and so takes `widgetBuilder` `@Sendable`. `Inner`'s own tree
		// builds `widget` in plain code.
		let app = [
			seamFixtureType(named: "Leaf", declarations: [], conformances: ""),
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: ["@Received let leafBuilder: Instantiator<Leaf>"])
				.replacingOccurrences(of: "Instantiable, Widget", with: "Instantiable, Widget, @unchecked Sendable"),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let leafBuilder: Instantiator<Leaf>", "@Instantiated let shell: Shell"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultWidget.swift"]):9:5: error: @Received property `leafBuilder: Instantiator<Leaf>` cannot be received inside a `@Sendable` function in chain: Root -> Shell -> DefaultWidget. `Inner`’s tree builds `widget: any Widget` on `Inner` inside a `@Sendable` function, so the function SafeDI generates to fill its builder is `@Sendable` too, and it cannot capture `leafBuilder: Instantiator<Leaf>` on `Root`, because `Instantiator<Leaf>` is not `Sendable`. Declare `leafBuilder` on `Root`, and this property, as `SendableInstantiator<Leaf>` to fix. `SendableInstantiator<Leaf>` builds `Leaf` in a `@Sendable` function, so what the tree of `Leaf` receives from outside that function must be `Sendable` too.
			\(fixtures["App"]!["Root.swift"]):10:5: note: `leafBuilder: Instantiator<Leaf>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: SafeDIToolSeamBuilderParameterTests.modules(feature: FillRoute.sendableByRoute.featureTypes, app: app),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: A stage's name, and a generic argument of an enclosing type

	// MARK: A field a site carries beneath a nearer declaration of its label

	/// The `DefaultWidget` and `Holder` shapes that declare `analytics` nearer a place than the field of the fill's struct.
	enum NearerDeclaration: CaseIterable, CustomTestStringConvertible {
		/// `DefaultWidget` instantiates `analytics` beside `gadget`.
		case besideThePlace
		/// `DefaultWidget` instantiates `analytics` beside `holder`, which builds `gadget`.
		case aboveTheOwnerOfThePlace
		/// `holderMaker: Instantiator<Holder>` is handed `analytics`, and `Holder` builds `gadget`.
		case forwardedToTheOwnerOfThePlace

		var testDescription: String {
			switch self {
			case .besideThePlace:
				"besideThePlace"
			case .aboveTheOwnerOfThePlace:
				"aboveTheOwnerOfThePlace"
			case .forwardedToTheOwnerOfThePlace:
				"forwardedToTheOwnerOfThePlace"
			}
		}

		var widgetDeclarations: [String] {
			switch self {
			case .besideThePlace:
				["@Instantiated let analytics: Analytics", "@Instantiated let gadget: any Gadget"]
			case .aboveTheOwnerOfThePlace:
				["@Instantiated let analytics: Analytics", "@Instantiated let holder: Holder"]
			case .forwardedToTheOwnerOfThePlace:
				["@Instantiated let holderMaker: Instantiator<Holder>"]
			}
		}

		var middleTypes: [String] {
			switch self {
			case .besideThePlace:
				[]
			case .aboveTheOwnerOfThePlace:
				[seamFixtureType(named: "Holder", declarations: ["@Instantiated let gadget: any Gadget"], conformances: ", Sendable")]
			case .forwardedToTheOwnerOfThePlace:
				[seamFixtureType(named: "Holder", declarations: ["@Forwarded let analytics: Analytics", "@Instantiated let gadget: any Gadget"], conformances: ", Sendable")]
			}
		}
	}

	// MARK: Raw-identifier labels in the names of stages

	// MARK: A value labeled as the fill's parameter

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_gathersFillReferencesInWorkGrowingWithTheChain_whenEachFillCallsTheNextSeam() async throws {
		// Each seam's hole is filled by a type that calls the next seam, so every call is made inside the fill of the call
		// before it, and the switch to node records is on so each call's records are made. The calls are in `Root`'s own
		// tree, a seam of `App`, and each fill builds a place of `Root` (`gapN`, which nothing in `App` fulfills), since
		// only there can a call inside a fill re-enter a level of the call that makes it. Each call's records gather what
		// the calls inside its fills refer to of its functions, which the walk of the outermost call's fills finds for every
		// call inside them at once (`FillReferencesMemo`), so the chain's fills are walked once, not once from each call.
		var work = [Int: Int]()
		for chainLength in [4, 8] {
			var feature = [String]()
			var fulfillers = [String]()
			for link in 0..<chainLength {
				feature.append("public protocol Api\(link): Sendable {}")
				feature.append(seamFixtureType(named: "Link\(link)", isSeam: true, declarations: ["@Instantiated let api\(link): any Api\(link)"], conformances: ", Sendable"))
				fulfillers.append("public protocol Gap\(link): Sendable {}")
				fulfillers.append(SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultApi\(link)", fulfilling: "Api\(link)", declarations: ["@Instantiated let gap\(link): any Gap\(link)"] + (link < chainLength - 1 ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : [])))
			}
			let root = seamFixtureType(named: "Root", isSeam: true, declarations: ["@Instantiated let link0: Link0"])
			let modules = SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: fulfillers + [root])
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
			for recorded in workTotals.recorded where recorded.step == .gatheringFillReferences {
				work[chainLength, default: 0] += recorded.elementCount
			}
		}
		#expect(work[4, default: 0] > 0)
		#expect(Double(work[8, default: 0]) <= 2.2 * Double(work[4, default: 0]), "\(work)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `generatedFiles` to equal `expected`, recording the files generated when they do not, so a failure shows
	/// the output in full.
	private func expectGeneratedFiles(_ generatedFiles: [String: String]?, _ expected: [String: String], sourceLocation: SourceLocation = #_sourceLocation) {
		#expect(generatedFiles == expected, sourceLocation: sourceLocation)
		if let generatedFiles, generatedFiles != expected {
			Issue.record(Comment(rawValue: generatedFiles.sorted { $0.key < $1.key }.map { "=== \($0.key)\n\($0.value)" }.joined(separator: "\n")), sourceLocation: sourceLocation)
		}
	}

	/// Expects the values `output`, the run of `fixture`, builds for `Root` to equal those of the same graph in one module.
	private mutating func expectValuesEqualVisibleBuild(_ output: MultiModuleTestOutput, _ fixture: ThreeModules, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		try await expectValuesEqualVisibleBuild(output, modules: fixture.modules, visibleModules: fixture.visibleModules, sourceLocation: sourceLocation)
	}

	/// Expects the values `output`, the run of `modules`, builds for `Root` to equal those the run of `visibleModules` builds.
	private mutating func expectValuesEqualVisibleBuild(
		_ output: MultiModuleTestOutput,
		modules: [ModuleFixture],
		visibleModules: [ModuleFixture],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		guard compileVerificationIsEnabled else { return }
		let visibleOutput = try await executeSafeDIToolMultiModuleTest(modules: visibleModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: visibleOutput, modules: visibleModules),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
