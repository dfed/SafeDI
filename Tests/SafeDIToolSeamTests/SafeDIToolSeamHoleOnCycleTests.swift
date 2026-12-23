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

/// A hole on a cycle in a seam's tree. `Hub`, a seam in `Feature`, builds `A`, which builds `B`, whose `aBuilder`
/// re-enters the function `Hub`'s tree builds `A` with. `A` instantiates `api: any Api`, which `Feature` cannot build (a
/// hole), and `App` fills it with `LiveApi`. Inline, the `A` that `B` builds again receives `B`'s declarations through the
/// function's parameters; a fill reads the scope struct or the caller's scope, which hold the same values at every level.
struct SafeDIToolSeamHoleOnCycleTests: ~Copyable {
	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Rejected

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenHoleSitsOnInstantiatorCycleAndFillReceivesLabelOnlyIfAvailable() async {
		// Inline, the `A` that `B` forwarded `2` builds again hands `LiveApi` `count` 2; the fill would read `nil` again.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):11:5: error: `LiveApi` receives `count: Int?`, which `B` declares between where `Hub` instantiates `aBuilder: Instantiator<A>` and where `B` instantiates it again. Inline, the `A` built again receives `B`’s `count`, but SafeDI hands the builder for `A`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let count: Int?` on `A`, so each `A` receives the `count` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["B.swift"]):8:5: note: `B` declares `count: Int` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: Self.feature(b: ["@Forwarded public let count: Int"]),
					app: [Self.liveApi(["@Received(onlyIfAvailable: true) public let name: String?", "@Received(onlyIfAvailable: true) public let count: Int?"]), Self.root([])],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenFillRequiresLabelTheCallerAlsoProvides() async {
		// Inline, the `A` that `B` builds again hands `LiveApi` `B`'s `tag`; the fill would read `Root`'s at every level.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `tag: Tag`, which `B` declares between where `Hub` instantiates `aBuilder: Instantiator<A>` and where `B` instantiates it again. Inline, the `A` built again receives `B`’s `tag`, but SafeDI hands the builder for `A`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let tag: Tag` on `A`, so each `A` receives the `tag` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["B.swift"]):8:5: note: `B` declares `tag: Tag` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: [Self.tag] + Self.feature(b: ["@Forwarded public let tag: Tag"]),
					app: [Self.liveApi(["@Received public let tag: Tag"]), Self.root(["@Instantiated public let tag: Tag"])],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenFillRequiresLabelTheSeamCarriesFromAboveTheCycle() async {
		// `Hub`'s `tag` is a field of the scope struct, bound above the function the cycle closes on, so the fill would read
		// it at every level, where inline the `A` that `B` builds again hands `LiveApi` `B`'s.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `tag: Tag`, which `B` declares between where `Hub` instantiates `aBuilder: Instantiator<A>` and where `B` instantiates it again. Inline, the `A` built again receives `B`’s `tag`, but SafeDI hands the builder for `A`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let tag: Tag` on `A`, so each `A` receives the `tag` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["B.swift"]):8:5: note: `B` declares `tag: Tag` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: [Self.tag] + Self.feature(b: ["@Forwarded public let tag: Tag"], hub: ["@Instantiated public let tag: Tag"]),
					app: [Self.liveApi(["@Received public let tag: Tag"]), Self.root([])],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenHoleSitsOnLazyCycle() async {
		// `B`'s `a` closes on `Hub`'s `a`, a lazily instantiated `A`.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `count: Int?`, which `B` declares between where `Hub` instantiates `a: LazilyInstantiated<A>` and where `B` instantiates it again. Inline, the `A` built again receives `B`’s `count`, but SafeDI hands the builder for `A`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let count: Int?` on `A`, so each `A` receives the `count` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["B.swift"]):8:5: note: `B` declares `count: Int` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: [
						"public protocol Api {}",
						seamFixtureType(named: "A", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let bBuilder: Instantiator<B>"]),
						seamFixtureType(named: "B", declarations: ["@Forwarded public let count: Int", "@Instantiated public let a: LazilyInstantiated<A>"]),
						seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let a: LazilyInstantiated<A>"]),
					],
					app: [Self.liveApi(["@Received(onlyIfAvailable: true) public let count: Int?"]), Self.root([])],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenSeamThatCallsHubPassesBuilderUp() async {
		// `Shell`, a seam of `Feature` too, calls `Hub` and cannot fill its builder, which it passes up to `Root`.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `count: Int?`, which `B` declares between where `Hub` instantiates `aBuilder: Instantiator<A>` and where `B` instantiates it again. Inline, the `A` built again receives `B`’s `count`, but SafeDI hands the builder for `A`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let count: Int?` on `A`, so each `A` receives the `count` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["B.swift"]):8:5: note: `B` declares `count: Int` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: Self.feature(b: ["@Forwarded public let count: Int"]) + [
						seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated public let hub: Hub"]),
					],
					app: [
						Self.liveApi(["@Received(onlyIfAvailable: true) public let count: Int?"]),
						seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let shell: Shell"]),
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenSeamPassesUpPlaceOfCallInsideCycleOfItsOwnTree(throughSecondCycle: Bool) async {
		// `Shell` builds `W`, which calls `Hub` and whose cycle declares `l` again: `P` directly, or `P` in a second cycle
		// through `U`. `Shell` cannot fill `Hub`'s `api` and passes it up. Inline, the `W` built again beneath `P` hands its
		// `Hub`'s `api` `P`'s `l`; no function of `Shell`'s tree takes `l`, so the fill would read `Root`'s at every level.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `l: L`, \(throughSecondCycle
				? "which `U`’s builder function takes as a parameter between where `Shell` instantiates `wBuilder: Instantiator<W>` and where `U` instantiates it again, because a cycle inside `U`’s tree passes it (`P` declares `l: L`). Inline, the `W` built again receives the `l` that parameter is passed,"
				: "which `P` declares between where `Shell` instantiates `wBuilder: Instantiator<W>` and where `P` instantiates it again. Inline, the `W` built again receives `P`’s `l`,") but SafeDI hands the builder for `Hub`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let l: L` on `Hub`, so each `W` passes its `Hub` the `l` of its own level, which the builder is then handed, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["P.swift"]):8:5: note: `P` declares `l: L` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: Self.shellCallingHubInsideCycle(throughSecondCycle: throughSecondCycle),
					app: [
						Self.liveApi(["@Received public let l: L"]),
						seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let l: L", "@Instantiated public let shell: Shell"]),
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenSecondSeamPassesOnPlacePassedUpFromInsideCycle() async {
		// `Outer`, a seam too, calls `Shell` and passes the place on: the copy keeps what `Shell`'s cycle declares again.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `l: L`, which `P` declares between where `Shell` instantiates `wBuilder: Instantiator<W>` and where `P` instantiates it again. Inline, the `W` built again receives `P`’s `l`, but SafeDI hands the builder for `Hub`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let l: L` on `Hub`, so each `W` passes its `Hub` the `l` of its own level, which the builder is then handed, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["P.swift"]):8:5: note: `P` declares `l: L` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: [
						"public protocol Api {}",
						seamFixtureType(named: "L", isFinalClass: true, declarations: []),
						seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let api: any Api"]),
						seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated public let wBuilder: Instantiator<W>"]),
						seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let shell: Shell"]),
						seamFixtureType(named: "W", declarations: ["@Instantiated public let hub: Hub", "@Instantiated public let pBuilder: Instantiator<P>"]),
						seamFixtureType(named: "P", declarations: ["@Instantiated public let l: L", "@Instantiated public let wBuilder: Instantiator<W>"]),
					],
					app: [
						Self.liveApi(["@Received public let l: L"]),
						seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let l: L", "@Instantiated public let outer: Outer"]),
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenSeamCalledInsideCycleReceivesLabelItsPassedUpPlacesFillReads(callsInsideSendableFunction: Bool) async throws {
		// The remedy of the error above: `Hub` receives `l`, so `W`'s function takes it, each call of `Hub` is passed the
		// `l` of its level, and `Hub`'s scope carries it to the fill. With every type `Sendable` and every builder a
		// `SendableInstantiator`, each call of `Hub` is made inside a `@Sendable` function, which the remedy holds for too.
		let instantiator = callsInsideSendableFunction ? "SendableInstantiator" : "Instantiator"
		let conformances = callsInsideSendableFunction ? ", Sendable" : ""
		try await expectValuesEqualInlineBuild(
			feature: [
				"public protocol Api\(callsInsideSendableFunction ? ": Sendable" : "") {}",
				seamFixtureType(named: "L", isFinalClass: true, declarations: [], conformances: conformances),
				seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Received public let l: L", "@Instantiated public let api: any Api"], conformances: conformances),
				seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated public let wBuilder: \(instantiator)<W>"], conformances: conformances),
				seamFixtureType(named: "W", declarations: ["@Instantiated public let hub: Hub", "@Instantiated public let pBuilder: \(instantiator)<P>"], conformances: conformances),
				seamFixtureType(named: "P", declarations: ["@Instantiated public let l: L", "@Instantiated public let wBuilder: \(instantiator)<W>"], conformances: conformances),
			],
			fulfiller: Self.liveApi(["@Received public let l: L"], conformances: conformances),
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let l: L", "@Instantiated public let shell: Shell"]),
			probe: DifferentialValueProbe(
				name: "whose l the api of each W's Hub holds",
				expression: """
				{ () -> [String] in
				    let root = Root()
				    let w = root.shell.wBuilder.instantiate()
				    let p = w.pBuilder.instantiate()
				    let wAgain = p.wBuilder.instantiate()
				    func l(of w: W) -> L { (w.hub.api as! LiveApi).l }
				    return ["\\(l(of: w) === root.l)", "\\(l(of: wAgain) === p.l)", "\\(l(of: wAgain) === root.l)"]
				}()
				""",
			),
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenSeamCalledInsideCyclePassesUpPlaceOfCallInsideFillOfAnotherSeam() async throws {
		// `W`, on a cycle in `Shell`'s tree, calls `Deep`, a seam of `Base` whose `widget` `Feature` fills with
		// `DefaultWidget`, which calls `Hub`. `Shell` cannot fill `Hub`'s `api` and passes it up, along a route through that
		// fill. `Hub` receives `l`, which `P` declares again, so each `W`'s fill hands its `Hub` the `l` of its own level.
		let base = [
			"public protocol Widget {}",
			seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let widget: any Widget"]),
		]
		let feature = [
			"public protocol Api {}",
			seamFixtureType(named: "L", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Received public let l: L", "@Instantiated public let api: any Api"]),
			seamFixtureType(named: "DefaultWidget", declarations: ["@Instantiated public let hub: Hub"], conformances: ", Widget")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Widget.self])\n"),
			seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated public let wBuilder: Instantiator<W>"]),
			seamFixtureType(named: "W", declarations: ["@Instantiated public let deep: Deep", "@Instantiated public let pBuilder: Instantiator<P>"]),
			seamFixtureType(named: "P", declarations: ["@Instantiated public let l: L", "@Instantiated public let wBuilder: Instantiator<W>"]),
		]
		let fulfiller = Self.liveApi(["@Received public let l: L"])
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let l: L", "@Instantiated public let shell: Shell"])
		func modules(feature: [String], app: [String]) -> [ModuleFixture] {
			[
				ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: base),
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature.map { "import Base\n\n" + $0 }, dependencies: ["Base"]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Base\nimport Feature\n\n" + $0 }, dependencies: ["Base", "Feature"]),
			]
		}
		let seamModules = modules(feature: feature, app: [fulfiller, root])
		let output = try await executeSafeDIToolMultiModuleTest(modules: seamModules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		guard compileVerificationIsEnabled else { return }
		let inlineModules = modules(feature: feature + [fulfiller], app: [root])
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: seamModules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe(
				name: "whose l the api of each W's Hub holds",
				expression: """
				{ () -> [String] in
				    let root = Root()
				    let w = root.shell.wBuilder.instantiate()
				    let p = w.pBuilder.instantiate()
				    let wAgain = p.wBuilder.instantiate()
				    func l(of w: W) -> L { ((w.deep.widget as! DefaultWidget).hub.api as! LiveApi).l }
				    return ["\\(l(of: w) === root.l)", "\\(l(of: wAgain) === p.l)", "\\(l(of: wAgain) === root.l)"]
				}()
				""",
			)],
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenSeamIsCalledInBuilderNestedInFunctionThatTakesItsReceivedValueByValue(throughPanel: Bool) async throws {
		// `Home`'s own tree takes `tag` as a `LazilyInstantiated`. `Outer` and `Inner` build each other and `Redeclarer`,
		// between them, declares `tag` again, so `Outer`'s function takes `tag` by value. `Outer` builds `Screen` through an
		// instantiator, and `Screen`, itself or through `Panel`'s instantiator, calls `Hub`, which receives `tag`: the builders
		// between take what `Outer`'s function was passed, the value, never the wrapper above it.
		let hubOwner = throughPanel ? "Panel" : "Screen"
		let hubOfOuter = throughPanel ? "outer.screenBuilder.instantiate().panelBuilder.instantiate().hub" : "outer.screenBuilder.instantiate().hub"
		let hubOfOuterAgain = hubOfOuter.replacingOccurrences(of: "outer.", with: "outerAgain.")
		try await expectValuesEqualInlineBuild(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Received public let tag: Tag", "@Instantiated public let api: any Api"]),
			],
			fulfiller: Self.liveApi(["@Received public let tag: Tag"]),
			root: ([
				seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let outerBuilder: Instantiator<Outer>"]),
				seamFixtureType(named: "Outer", declarations: ["@Instantiated public let innerBuilder: Instantiator<Inner>", "@Instantiated public let screenBuilder: Instantiator<Screen>"]),
				seamFixtureType(named: "Inner", declarations: ["@Instantiated public let redeclarerBuilder: Instantiator<Redeclarer>", "@Instantiated public let outerBuilder: Instantiator<Outer>"]),
				seamFixtureType(named: "Redeclarer", declarations: ["@Instantiated public let innerBuilder: Instantiator<Inner>", "@Instantiated public let tag: Tag"]),
				seamFixtureType(named: "Screen", declarations: [throughPanel ? "@Instantiated public let panelBuilder: Instantiator<Panel>" : "@Instantiated public let hub: Hub"]),
			] + (throughPanel ? [seamFixtureType(named: "Panel", declarations: ["@Instantiated public let hub: Hub"])] : []) + [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let home: Home"]),
			]).joined(separator: "\n\n"),
			probe: DifferentialValueProbe(
				name: "which tag the api of each \(hubOwner)'s Hub holds",
				expression: """
				{ () -> [String] in
				    let root = Root()
				    let outer = root.home.outerBuilder.instantiate()
				    let redeclarer = outer.innerBuilder.instantiate().redeclarerBuilder.instantiate()
				    let outerAgain = redeclarer.innerBuilder.instantiate().outerBuilder.instantiate()
				    func tag(of hub: Hub) -> Tag { (hub.api as! LiveApi).tag }
				    return ["\\(tag(of: \(hubOfOuter)) === root.tag)", "\\(tag(of: \(hubOfOuterAgain)) === redeclarer.tag)", "\\(tag(of: \(hubOfOuterAgain)) === root.tag)"]
				}()
				""",
			),
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenSeamIsCalledInBuilderNestedInCycleFunctionThatTakesNoParameterOfItsReceivedLabel() async throws {
		// `Home`'s own tree takes `tag` as a `LazilyInstantiated`. `Outer` and `Inner` build each other, and nothing between
		// them declares `tag` again, so `Outer`'s function takes no parameter of it. `Outer` builds `Screen` through an
		// instantiator, and `Screen` calls `Hub`, which receives `tag`: the fill reads the wrapper above the cycle, whose
		// instance it reads as it would beside the cycle.
		try await expectValuesEqualInlineBuild(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Received public let tag: Tag", "@Instantiated public let api: any Api"]),
			],
			fulfiller: Self.liveApi(["@Received public let tag: Tag"]),
			root: [
				seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let outerBuilder: Instantiator<Outer>"]),
				seamFixtureType(named: "Outer", declarations: ["@Instantiated public let innerBuilder: Instantiator<Inner>", "@Instantiated public let screenBuilder: Instantiator<Screen>"]),
				seamFixtureType(named: "Inner", declarations: ["@Instantiated public let outerBuilder: Instantiator<Outer>"]),
				seamFixtureType(named: "Screen", declarations: ["@Instantiated public let hub: Hub"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let home: Home"]),
			].joined(separator: "\n\n"),
			probe: DifferentialValueProbe(
				name: "which tag the api of each Screen's Hub holds",
				expression: """
				{ () -> [String] in
				    let root = Root()
				    let outer = root.home.outerBuilder.instantiate()
				    let outerAgain = outer.innerBuilder.instantiate().outerBuilder.instantiate()
				    func tag(of hub: Hub) -> Tag { (hub.api as! LiveApi).tag }
				    return ["\\(tag(of: outer.screenBuilder.instantiate().hub) === root.tag)", "\\(tag(of: outerAgain.screenBuilder.instantiate().hub) === root.tag)"]
				}()
				""",
			),
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenLabelIsParameterOfNestedCycleBetween() async {
		// `C` builds `B` again, so `B`'s function takes `count`, which `X` passes it first and `C` from then on. `B` receives
		// `count` from `X`, inside the function `B`'s `aBuilder` closes on, so that function takes no `count` and the scope
		// carries none. Inline, `LiveApi` makes `A`'s function take `count`, and the `A` that `B` builds again hands it the
		// `count` `B`'s function was passed; the fill would read `nil`.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `count: Int?`, which `B`’s builder function takes as a parameter between where `Hub` instantiates `aBuilder: Instantiator<A>` and where `B` instantiates it again, because a cycle inside `B`’s tree passes it (`C` declares `count: Int`). Inline, the `A` built again receives the `count` that parameter is passed, but SafeDI hands the builder for `A`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let count: Int?` on `A`, so each `A` receives the `count` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["C.swift"]):8:5: note: `C` declares `count: Int` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: [
						"public protocol Api {}",
						seamFixtureType(named: "A", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let xBuilder: Instantiator<X>"]),
						seamFixtureType(named: "X", declarations: ["@Forwarded public let count: Int", "@Instantiated public let bBuilder: Instantiator<B>"]),
						seamFixtureType(named: "B", declarations: ["@Received(onlyIfAvailable: true) public let count: Int?", "@Instantiated public let cBuilder: Instantiator<C>", "@Instantiated public let aBuilder: Instantiator<A>"]),
						seamFixtureType(named: "C", declarations: ["@Forwarded public let count: Int", "@Instantiated public let bBuilder: Instantiator<B>"]),
						seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let aBuilder: Instantiator<A>"]),
					],
					app: [Self.liveApi(["@Received(onlyIfAvailable: true) public let count: Int?"]), Self.root([])],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenLabelIsParameterOfCycleNestedTwiceBetween() async {
		// `D` builds `C` again, so `C`'s function takes `count`, which `D` forwards, and `C` builds `B` again, so `B`'s
		// function takes `count` too, which `C`'s parameter passes it: the value `B`'s parameter carries is `D`'s. `B` receives
		// `count` from `X`, inside the function `B`'s `aBuilder` closes on, so that function takes no `count`.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `count: Int?`, which `B`’s builder function takes as a parameter between where `Hub` instantiates `aBuilder: Instantiator<A>` and where `B` instantiates it again, because a cycle inside `B`’s tree passes it (`D` declares `count: Int`). Inline, the `A` built again receives the `count` that parameter is passed, but SafeDI hands the builder for `A`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let count: Int?` on `A`, so each `A` receives the `count` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["D.swift"]):8:5: note: `D` declares `count: Int` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: [
						"public protocol Api {}",
						seamFixtureType(named: "A", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let xBuilder: Instantiator<X>"]),
						seamFixtureType(named: "X", declarations: ["@Forwarded public let count: Int", "@Instantiated public let bBuilder: Instantiator<B>"]),
						seamFixtureType(named: "B", declarations: ["@Received(onlyIfAvailable: true) public let count: Int?", "@Instantiated public let cBuilder: Instantiator<C>", "@Instantiated public let aBuilder: Instantiator<A>"]),
						seamFixtureType(named: "C", declarations: ["@Received(onlyIfAvailable: true) public let count: Int?", "@Instantiated public let dBuilder: Instantiator<D>", "@Instantiated public let bBuilder: Instantiator<B>"]),
						seamFixtureType(named: "D", declarations: ["@Forwarded public let count: Int", "@Instantiated public let cBuilder: Instantiator<C>"]),
						seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let aBuilder: Instantiator<A>"]),
					],
					app: [Self.liveApi(["@Received(onlyIfAvailable: true) public let count: Int?"]), Self.root([])],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test(arguments: [3, 64])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenLabelIsParameterOfCyclesNestedManyTimesBetween(depth: Int) async {
		// As `…NestedTwiceBetween`, with `depth` cycles nested on the way down (`nestedCycles(depth:)`). The re-entries of the
		// outermost cycle read those of every cycle nested inside it, as deep as the chain, on no stack of calls.
		let feature = Self.nestedCycles(depth: depth)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `count: Int?`, which `B1`’s builder function takes as a parameter between where `Hub` instantiates `aBuilder: Instantiator<A>` and where `B1` instantiates it again, because a cycle inside `B1`’s tree passes it (`D` declares `count: Int`). Inline, the `A` built again receives the `count` that parameter is passed, but SafeDI hands the builder for `A`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let count: Int?` on `A`, so each `A` receives the `count` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["D.swift"]):8:5: note: `D` declares `count: Int` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(feature: feature, app: [Self.liveApi(["@Received(onlyIfAvailable: true) public let count: Int?"]), Self.root([])]),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenLabelIsParameterOfAHundredCyclesNestedBetweenOnAHalfMegabyteStack() async {
		// Each `B`'s builder function takes `count` where the function of a `B` between it and the `D` that closes on it
		// takes it, which reads the functions of the `B`s between that one and `D` in turn: asking each of them by a call of
		// its own overflowed a thread of half a megabyte.
		await withHalfMegabyteStack {
			await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
				"""
				\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `count: Int?`, which `B1`’s builder function takes as a parameter between where `Hub` instantiates `aBuilder: Instantiator<A>` and where `B1` instantiates it again, because a cycle inside `B1`’s tree passes it (`D` declares `count: Int`). Inline, the `A` built again receives the `count` that parameter is passed, but SafeDI hands the builder for `A`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let count: Int?` on `A`, so each `A` receives the `count` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
				\(fixtures["Feature"]!["D.swift"]):8:5: note: `D` declares `count: Int` here.
				"""
			}) {
				try await executeSafeDIToolMultiModuleTest(
					modules: Self.modules(feature: Self.nestedCycles(depth: 100), app: [Self.liveApi(["@Received(onlyIfAvailable: true) public let count: Int?"]), Self.root([])]),
					integration: .moduleInfo,
					filesToDelete: &filesToDelete,
				)
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenTangleOfCyclesBuildsTypeAgainThroughFunctionThatTakesNoParameter() async {
		// The graph fuzzer's seed 605, reduced, by the ruling that a seam's tree hands a place the values inline does, never
		// the caller's: `Hub` builds `T` and `C`, each of which builds the other, a tangle no type always encloses. Inline,
		// the `T` that `C` builds again inside `Hub`'s `T` hands `LiveApi` `C`'s `mark`; nothing in `Feature` receives `mark`,
		// so the function that builds `T` takes no parameter, and the fill, handed the chain of the first build, would read
		// `Root`'s nothing.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `mark: Mark?`, which `C` declares between where `Hub` instantiates `tBuilder: Instantiator<T>` and where `C` instantiates it again. Inline, the `T` built again receives `C`’s `mark`, but SafeDI hands the builder for `T`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let mark: Mark?` on `T`, so each `T` receives the `mark` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["C.swift"]):8:5: note: `C` declares `mark: Mark` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: Self.tangle(t: []),
					app: [Self.liveApi(["@Received(onlyIfAvailable: true) public let mark: Mark?"]), Self.root([])],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenCycleNestedBetweenDeclaresLabelNoFunctionTakes() async {
		// `U` builds `W` again, and `P` builds `U` again and declares `l`. Nothing in `Feature` receives `l`, so no builder
		// function takes it, and no declaration on the path from `W` to the `W` built again declares it. Inline, `LiveApi`
		// makes the functions of `W` and `U` take `l`, and the `W` that the `U` beneath `P` builds again hands it `P`'s; the
		// fill would read `Hub`'s at every level.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `l: L`, which `U`’s builder function takes as a parameter between where `Hub` instantiates `wBuilder: Instantiator<W>` and where `U` instantiates it again, because a cycle inside `U`’s tree passes it (`P` declares `l: L`). Inline, the `W` built again receives the `l` that parameter is passed, but SafeDI hands the builder for `V`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let l: L` on `W`, so each `W` receives the `l` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["P.swift"]):8:5: note: `P` declares `l: L` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: Self.typeBuiltAgainThroughSecondCycle(w: []),
					app: [Self.liveApi(["@Received public let l: L"]), Self.root([])],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenLabelIsDeclaredInCycleNestedInsideCycleNestedBetween(declaresAfterCloser: Bool) async {
		// Three cycles, one inside another: `U` builds `W` again, `T` builds `U` again, and `P` builds `T` again and declares
		// `l`. The path from `U` to the `U` built again declares no `l`: it reaches `U` only as what the cycle on `T`, a scope
		// on that path, declares. `T` builds `U` again before or after `P`, the order the paths are read in.
		let tDeclares = ["@Instantiated public let uBuilder: Instantiator<U>", "@Instantiated public let pBuilder: Instantiator<P>"]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `l: L`, which `U`’s builder function takes as a parameter between where `Hub` instantiates `wBuilder: Instantiator<W>` and where `U` instantiates it again, because a cycle inside `U`’s tree passes it (`P` declares `l: L`). Inline, the `W` built again receives the `l` that parameter is passed, but SafeDI hands the builder for `V`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let l: L` on `W`, so each `W` receives the `l` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["P.swift"]):8:5: note: `P` declares `l: L` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: [
						"public protocol Api {}",
						seamFixtureType(named: "L", isFinalClass: true, declarations: []),
						seamFixtureType(named: "W", declarations: ["@Instantiated public let uBuilder: Instantiator<U>", "@Instantiated public let vBuilder: Instantiator<V>"]),
						seamFixtureType(named: "U", declarations: ["@Instantiated public let tBuilder: Instantiator<T>", "@Instantiated public let wBuilder: Instantiator<W>"]),
						seamFixtureType(named: "T", declarations: declaresAfterCloser ? tDeclares : tDeclares.reversed()),
						seamFixtureType(named: "P", declarations: ["@Instantiated public let l: L", "@Instantiated public let tBuilder: Instantiator<T>"]),
						seamFixtureType(named: "V", declarations: ["@Instantiated public let api: any Api"]),
						seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let l: L", "@Instantiated public let wBuilder: Instantiator<W>"]),
					],
					app: [Self.liveApi(["@Received public let l: L"]), Self.root([])],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenOnlyLaterPathThroughSharedScopeDeclaresLabel() async {
		// `B` builds `W` again itself, a first path that declares nothing, and through `C`, which declares `l`. `A`, above
		// `B`, reads `B`'s paths once and reports the later one's `l`.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `l: L`, which `C` declares between where `Hub` instantiates `wBuilder: Instantiator<W>` and where `C` instantiates it again. Inline, the `W` built again receives `C`’s `l`, but SafeDI hands the builder for `W`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let l: L` on `W`, so each `W` receives the `l` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["C.swift"]):8:5: note: `C` declares `l: L` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: [
						"public protocol Api {}",
						seamFixtureType(named: "L", isFinalClass: true, declarations: []),
						seamFixtureType(named: "W", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let aBuilder: Instantiator<A>"]),
						seamFixtureType(named: "A", declarations: ["@Instantiated public let bBuilder: Instantiator<B>"]),
						seamFixtureType(named: "B", declarations: ["@Instantiated public let wBuilder: Instantiator<W>", "@Instantiated public let cBuilder: Instantiator<C>"]),
						seamFixtureType(named: "C", declarations: ["@Instantiated public let l: L", "@Instantiated public let wBuilder: Instantiator<W>"]),
						seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let l: L", "@Instantiated public let wBuilder: Instantiator<W>"]),
					],
					app: [Self.liveApi(["@Received public let l: L"]), Self.root([])],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenCycleNestedBetweenIsClosedThroughSendableInstantiators() async {
		// The graph of the test above with every type `Sendable` and every builder a `SendableInstantiator`, so the place
		// is in the `@Sendable` family: the read is rejected, and no receive on `W` is offered, since `V`'s `@Sendable` function hands
		// the place nothing `W`'s function binds.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: `LiveApi` receives `l: L`, which `U`’s builder function takes as a parameter between where `Hub` instantiates `wBuilder: SendableInstantiator<W>` and where `U` instantiates it again, because a cycle inside `U`’s tree passes it (`P` declares `l: L`). Inline, the `W` built again receives the `l` that parameter is passed, but SafeDI hands the builder for `V`’s `api: any Api` (`api` of `apiSendableBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["P.swift"]):8:5: note: `P` declares `l: L` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: Self.typeBuiltAgainThroughSecondCycle(w: [], instantiator: "SendableInstantiator", conformances: ", Sendable"),
					app: [Self.liveApi(["@Received public let l: L"], conformances: ", Sendable"), Self.root([])],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Accepted

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenTypeBuiltAgainThroughSecondCycleReceivesLabelTheFillReads() async throws {
		// The remedy of the error above: `W` receives `l`, so the functions of `W` and `U` take it, `W`'s level carries it,
		// and the `W` that the `U` beneath `P` builds again hands `LiveApi` `P`'s `l`.
		try await expectValuesEqualInlineBuild(
			feature: Self.typeBuiltAgainThroughSecondCycle(w: ["@Received public let l: L"]),
			fulfiller: Self.liveApi(["@Received public let l: L"]),
			root: Self.root([]),
			probe: DifferentialValueProbe(
				name: "whose l the api of each W holds",
				expression: """
				{ () -> [String] in
				    let hub = Root().hub
				    let w = hub.wBuilder.instantiate()
				    let p = w.uBuilder.instantiate().pBuilder.instantiate()
				    let wAgain = p.uBuilder.instantiate().wBuilder.instantiate()
				    func l(of w: W) -> L { (w.vBuilder.instantiate().api as! LiveApi).l }
				    return ["\\(l(of: w) === hub.l)", "\\(l(of: wAgain) === p.l)", "\\(l(of: wAgain) === hub.l)"]
				}()
				""",
			),
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenOnlyOneBuildOfTypeTakesTheCycleParameterTheFillReads() async throws {
		// The graph fuzzer's seed 605, reduced, by the ruling that a seam's tree hands a place the values inline does, never
		// the caller's. `Hub` builds `T` and `C`, each of which builds the other, a tangle no type always encloses. `T`'s
		// `reader` receives `mark`, so the function that builds `Hub`'s `T` takes it as a cycle parameter, while the `T` that
		// `Hub`'s `C` builds reads `C`'s from above. `T`'s level carries `mark` in the parameter's form: bound from the
		// parameter where the function takes it, and from `C`'s `mark` where it does not, as each `T`'s tree reads it inline.
		try await expectValuesEqualInlineBuild(
			feature: Self.tangle(t: ["@Instantiated public let reader: MarkReader"]) + [
				seamFixtureType(named: "MarkReader", declarations: ["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
			],
			fulfiller: Self.liveApi(["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
			root: Self.root([]),
			probe: DifferentialValueProbe(
				name: "T's api at each build",
				expression: """
				{ () -> [String] in
				    let hub = Root().hub
				    let t = hub.tBuilder.instantiate()
				    return [t.api, t.cBuilder.instantiate().tBuilder.instantiate().api, hub.cBuilder.instantiate().tBuilder.instantiate().api].map { "\\($0)" }
				}()
				""",
			),
			expectedFeatureFile: (name: "Feature.swift", contents: """
			extension Hub {
			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
			        public let tBuilder: (LazilyInstantiated<Mark?>) -> __safeDI_ApiCarrier_T<__safeDI_Built>
			        public let cBuilder: (LazilyInstantiated<Mark?>, Instantiator<T>) -> __safeDI_ApiCarrier_C<__safeDI_Built>

			        public init(tBuilder: @escaping (LazilyInstantiated<Mark?>) -> __safeDI_ApiCarrier_T<__safeDI_Built>, cBuilder: @escaping (LazilyInstantiated<Mark?>, Instantiator<T>) -> __safeDI_ApiCarrier_C<__safeDI_Built>) {
			            self.tBuilder = tBuilder
			            self.cBuilder = cBuilder
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier_T<__safeDI_Built> {
			        public let cBuilder: (Mark?, MarkReader) -> __safeDI_ApiCarrier_C<__safeDI_Built>
			        public let api: (Mark?, MarkReader, Instantiator<C>) -> __safeDI_Built

			        public init(cBuilder: @escaping (Mark?, MarkReader) -> __safeDI_ApiCarrier_C<__safeDI_Built>, api: @escaping (Mark?, MarkReader, Instantiator<C>) -> __safeDI_Built) {
			            self.cBuilder = cBuilder
			            self.api = api
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier_C<__safeDI_Built> {
			        public let tBuilder: (Mark) -> __safeDI_ApiCarrier_T<__safeDI_Built>

			        public init(tBuilder: @escaping (Mark) -> __safeDI_ApiCarrier_T<__safeDI_Built>) {
			            self.tBuilder = tBuilder
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_mark __safeDI_mark_: @autoclosure @escaping () -> Mark?, __safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
			        let mark = LazilyInstantiated<Mark?>(__safeDI_mark_)
			        let __safeDI_apiBuilder_tBuilder = __safeDI_apiBuilder.tBuilder(mark)
			        @inline(never) func __safeDI_tBuilder(mark: Mark?, __safeDI_apiBuilder_tBuilder: __safeDI_ApiCarrier_T<any Api>) -> T {
			            let reader = MarkReader(mark: mark)
			            let __safeDI_apiBuilder_tBuilder_make: (Mark) -> __safeDI_ApiCarrier_T<any Api> = { (_: Mark) in __safeDI_apiBuilder_tBuilder }
			            let cBuilder = Instantiator<C> {
			                __safeDI_cBuilder(__safeDI_apiBuilder_tBuilder_make: __safeDI_apiBuilder_tBuilder_make)
			            }
			            let api: any Api = __safeDI_apiBuilder_tBuilder.api(mark, reader, cBuilder)
			            return T(reader: reader, cBuilder: cBuilder, api: api)
			        }
			        @inline(never) func __safeDI_cBuilder(__safeDI_apiBuilder_tBuilder_make: @escaping (Mark) -> __safeDI_ApiCarrier_T<any Api>) -> C {
			            let mark = Mark()
			            let __safeDI_apiBuilder_tBuilder = __safeDI_apiBuilder_tBuilder_make(mark)
			            let tBuilder = Instantiator<T> {
			                __safeDI_tBuilder(mark: mark, __safeDI_apiBuilder_tBuilder: __safeDI_apiBuilder_tBuilder)
			            }
			            return C(mark: mark, tBuilder: tBuilder)
			        }
			        let tBuilder = Instantiator<T> {
			            __safeDI_tBuilder(mark: mark.instance, __safeDI_apiBuilder_tBuilder: __safeDI_apiBuilder_tBuilder)
			        }
			        let __safeDI_apiBuilder_cBuilder = __safeDI_apiBuilder.cBuilder(mark, tBuilder)
			        let __safeDI_apiBuilder_tBuilder_make: (Mark) -> __safeDI_ApiCarrier_T<any Api> = { (mark: Mark) in __safeDI_apiBuilder_cBuilder.tBuilder(mark) }
			        let cBuilder = Instantiator<C> {
			            __safeDI_cBuilder(__safeDI_apiBuilder_tBuilder_make: __safeDI_apiBuilder_tBuilder_make)
			        }
			        self.init(tBuilder: tBuilder, cBuilder: cBuilder)
			    }
			}

			extension Hub {
			    public enum __safeDI_Hub_FA5369582812EEA1 {}
			}
			"""),
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public init() {
			        func __safeDI_apiBuilder() -> Hub.__safeDI_ApiCarrier<any Api> {
			            .init(tBuilder: { values_mark in __safeDI_tBuilder() }, cBuilder: { values_mark, values_tBuilder in __safeDI_cBuilder() })
			        }
			        func __safeDI_tBuilder() -> Hub.__safeDI_ApiCarrier_T<any Api> {
			            .init(cBuilder: { values_mark, values_reader in __safeDI_cBuilder() }, api: { values_mark, values_reader, values_cBuilder in LiveApi(mark: values_mark) })
			        }
			        func __safeDI_cBuilder() -> Hub.__safeDI_ApiCarrier_C<any Api> {
			            .init(tBuilder: { values_mark in __safeDI_tBuilder() })
			        }
			        func __safeDI_hub() -> Hub {
			            _ = Hub.__safeDI_Hub_FA5369582812EEA1.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Hub(__safeDI_mark: nil, __safeDI_apiBuilder: __safeDI_apiBuilder())
			        }
			        let hub: Hub = __safeDI_hub()
			        self.init(hub: hub)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenBuildByValueBesideTangleReadsCycleParameterFromSeamsDeferredParameter() async throws {
		// Seed 605's tangle, where `Hub` also builds `T` by value and `Root` instantiates `mark`, which `Hub` defers. The
		// function that builds `Hub`'s `t` takes no parameter, so `T`'s level binds `mark` as `t`'s tree reads it there: the
		// instance of the deferred parameter, as `reader` reads it.
		try await expectValuesEqualInlineBuild(
			feature: Self.tangle(t: ["@Instantiated public let reader: MarkReader"], hub: ["@Instantiated public let t: T"], markIsFinalClass: true) + [
				seamFixtureType(named: "MarkReader", declarations: ["@Received public let mark: Mark"]),
			],
			fulfiller: Self.liveApi(["@Received public let mark: Mark"]),
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let mark: Mark", "@Instantiated public let hub: Hub"]),
			probe: DifferentialValueProbe(
				name: "T's api and reader at each build",
				expression: """
				{ () -> [Any] in
				    let root = Root()
				    let hub = root.hub
				    let c = hub.cBuilder.instantiate()
				    let tc = hub.t.cBuilder.instantiate()
				    return [root.mark, hub.t, tc, tc.tBuilder.instantiate(), hub.tBuilder.instantiate(), c, c.tBuilder.instantiate()]
				}()
				""",
			),
			expectedFeatureFile: (name: "Feature.swift", contents: """
			extension Hub {
			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
			        public let tBuilder: (LazilyInstantiated<Mark>) -> __safeDI_ApiCarrier_T<__safeDI_Built>
			        public let cBuilder: (LazilyInstantiated<Mark>, Instantiator<T>) -> __safeDI_ApiCarrier_C<__safeDI_Built>
			        public let t: (LazilyInstantiated<Mark>, Instantiator<T>, Instantiator<C>) -> __safeDI_ApiCarrier_T<__safeDI_Built>

			        public init(tBuilder: @escaping (LazilyInstantiated<Mark>) -> __safeDI_ApiCarrier_T<__safeDI_Built>, cBuilder: @escaping (LazilyInstantiated<Mark>, Instantiator<T>) -> __safeDI_ApiCarrier_C<__safeDI_Built>, t: @escaping (LazilyInstantiated<Mark>, Instantiator<T>, Instantiator<C>) -> __safeDI_ApiCarrier_T<__safeDI_Built>) {
			            self.tBuilder = tBuilder
			            self.cBuilder = cBuilder
			            self.t = t
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier_T<__safeDI_Built> {
			        public let cBuilder: (Mark, MarkReader) -> __safeDI_ApiCarrier_C<__safeDI_Built>
			        public let api: (Mark, MarkReader, Instantiator<C>) -> __safeDI_Built

			        public init(cBuilder: @escaping (Mark, MarkReader) -> __safeDI_ApiCarrier_C<__safeDI_Built>, api: @escaping (Mark, MarkReader, Instantiator<C>) -> __safeDI_Built) {
			            self.cBuilder = cBuilder
			            self.api = api
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier_C<__safeDI_Built> {
			        public let tBuilder: (Mark) -> __safeDI_ApiCarrier_T<__safeDI_Built>

			        public init(tBuilder: @escaping (Mark) -> __safeDI_ApiCarrier_T<__safeDI_Built>) {
			            self.tBuilder = tBuilder
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_mark __safeDI_mark_: @autoclosure @escaping () -> Mark, __safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
			        let mark = LazilyInstantiated<Mark>(__safeDI_mark_)
			        let __safeDI_apiBuilder_tBuilder = __safeDI_apiBuilder.tBuilder(mark)
			        @inline(never) func __safeDI_tBuilder(mark: LazilyInstantiated<Mark>, __safeDI_apiBuilder_tBuilder: __safeDI_ApiCarrier_T<any Api>) -> T {
			            let reader = MarkReader(mark: mark.instance)
			            let __safeDI_apiBuilder_tBuilder_make: (Mark) -> __safeDI_ApiCarrier_T<any Api> = { (_: Mark) in __safeDI_apiBuilder_tBuilder }
			            let cBuilder = Instantiator<C> {
			                __safeDI_cBuilder(__safeDI_apiBuilder_tBuilder_make: __safeDI_apiBuilder_tBuilder_make)
			            }
			            let api: any Api = __safeDI_apiBuilder_tBuilder.api(mark.instance, reader, cBuilder)
			            return T(reader: reader, cBuilder: cBuilder, api: api)
			        }
			        @inline(never) func __safeDI_cBuilder(__safeDI_apiBuilder_tBuilder_make: @escaping (Mark) -> __safeDI_ApiCarrier_T<any Api>) -> C {
			            let mark = Mark()
			            let __safeDI_apiBuilder_tBuilder = __safeDI_apiBuilder_tBuilder_make(mark)
			            let tBuilder = Instantiator<T> {
			                __safeDI_tBuilder(mark: LazilyInstantiated<Mark> { mark }, __safeDI_apiBuilder_tBuilder: __safeDI_apiBuilder_tBuilder)
			            }
			            return C(mark: mark, tBuilder: tBuilder)
			        }
			        let tBuilder = Instantiator<T> {
			            __safeDI_tBuilder(mark: mark, __safeDI_apiBuilder_tBuilder: __safeDI_apiBuilder_tBuilder)
			        }
			        let __safeDI_apiBuilder_cBuilder = __safeDI_apiBuilder.cBuilder(mark, tBuilder)
			        let __safeDI_apiBuilder_tBuilder_make: (Mark) -> __safeDI_ApiCarrier_T<any Api> = { (mark: Mark) in __safeDI_apiBuilder_cBuilder.tBuilder(mark) }
			        let cBuilder = Instantiator<C> {
			            __safeDI_cBuilder(__safeDI_apiBuilder_tBuilder_make: __safeDI_apiBuilder_tBuilder_make)
			        }
			        let __safeDI_apiBuilder_t = __safeDI_apiBuilder.t(mark, tBuilder, cBuilder)
			        @inline(never) func __safeDI_t() -> T {
			            let reader = MarkReader(mark: mark.instance)
			            let __safeDI_apiBuilder_cBuilder = __safeDI_apiBuilder_t.cBuilder(mark.instance, reader)
			            let __safeDI_apiBuilder_tBuilder_make: (Mark) -> __safeDI_ApiCarrier_T<any Api> = { (mark: Mark) in __safeDI_apiBuilder_cBuilder.tBuilder(mark) }
			            let cBuilder = Instantiator<C> {
			                __safeDI_cBuilder(__safeDI_apiBuilder_tBuilder_make: __safeDI_apiBuilder_tBuilder_make)
			            }
			            let api: any Api = __safeDI_apiBuilder_t.api(mark.instance, reader, cBuilder)
			            return T(reader: reader, cBuilder: cBuilder, api: api)
			        }
			        let t: T = __safeDI_t()
			        self.init(tBuilder: tBuilder, cBuilder: cBuilder, t: t)
			    }
			}

			extension Hub {
			    public enum __safeDI_Hub_5ADBAC71ED742FF9 {}
			}
			"""),
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public init() {
			        let mark = Mark()
			        func __safeDI_apiBuilder() -> Hub.__safeDI_ApiCarrier<any Api> {
			            .init(tBuilder: { values_mark in __safeDI_tBuilder() }, cBuilder: { values_mark, values_tBuilder in __safeDI_cBuilder() }, t: { values_mark, values_tBuilder, values_cBuilder in __safeDI_tBuilder() })
			        }
			        func __safeDI_tBuilder() -> Hub.__safeDI_ApiCarrier_T<any Api> {
			            .init(cBuilder: { values_mark, values_reader in __safeDI_cBuilder() }, api: { values_mark, values_reader, values_cBuilder in LiveApi(mark: values_mark) })
			        }
			        func __safeDI_cBuilder() -> Hub.__safeDI_ApiCarrier_C<any Api> {
			            .init(tBuilder: { values_mark in __safeDI_tBuilder() })
			        }
			        func __safeDI_hub() -> Hub {
			            _ = Hub.__safeDI_Hub_5ADBAC71ED742FF9.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Hub(__safeDI_mark: mark, __safeDI_apiBuilder: __safeDI_apiBuilder())
			        }
			        let hub: Hub = __safeDI_hub()
			        self.init(mark: mark, hub: hub)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenBuildByValueBesideTangleReadsCycleParameterFromLazilyInstantiatedDeclaration() async throws {
		// Seed 605's tangle, where `Hub` also builds `T` by value and declares `mark` lazily. The function that builds `Hub`'s
		// `t` takes no parameter, so `T`'s level binds `mark` as `t`'s tree reads it there: the instance of `Hub`'s
		// `LazilyInstantiated`, as `reader` reads it.
		try await expectValuesEqualInlineBuild(
			feature: Self.tangle(t: ["@Instantiated public let reader: MarkReader"], hub: ["@Instantiated public let mark: LazilyInstantiated<Mark>", "@Instantiated public let t: T"], markIsFinalClass: true) + [
				seamFixtureType(named: "MarkReader", declarations: ["@Received public let mark: Mark"]),
			],
			fulfiller: Self.liveApi(["@Received public let mark: Mark"]),
			root: Self.root([]),
			probe: DifferentialValueProbe(
				name: "T's api and reader at each build",
				expression: """
				{ () -> [Any] in
				    let hub = Root().hub
				    let c = hub.cBuilder.instantiate()
				    let tc = hub.t.cBuilder.instantiate()
				    return [hub.mark.instance, hub.t, tc, tc.tBuilder.instantiate(), hub.tBuilder.instantiate(), c, c.tBuilder.instantiate()]
				}()
				""",
			),
			expectedFeatureFile: (name: "Feature.swift", contents: """
			extension Hub {
			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
			        public let tBuilder: (LazilyInstantiated<Mark>) -> __safeDI_ApiCarrier_T<__safeDI_Built>
			        public let cBuilder: (LazilyInstantiated<Mark>, Instantiator<T>) -> __safeDI_ApiCarrier_C<__safeDI_Built>
			        public let t: (LazilyInstantiated<Mark>, Instantiator<T>, Instantiator<C>) -> __safeDI_ApiCarrier_T<__safeDI_Built>

			        public init(tBuilder: @escaping (LazilyInstantiated<Mark>) -> __safeDI_ApiCarrier_T<__safeDI_Built>, cBuilder: @escaping (LazilyInstantiated<Mark>, Instantiator<T>) -> __safeDI_ApiCarrier_C<__safeDI_Built>, t: @escaping (LazilyInstantiated<Mark>, Instantiator<T>, Instantiator<C>) -> __safeDI_ApiCarrier_T<__safeDI_Built>) {
			            self.tBuilder = tBuilder
			            self.cBuilder = cBuilder
			            self.t = t
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier_T<__safeDI_Built> {
			        public let cBuilder: (Mark, MarkReader) -> __safeDI_ApiCarrier_C<__safeDI_Built>
			        public let api: (Mark, MarkReader, Instantiator<C>) -> __safeDI_Built

			        public init(cBuilder: @escaping (Mark, MarkReader) -> __safeDI_ApiCarrier_C<__safeDI_Built>, api: @escaping (Mark, MarkReader, Instantiator<C>) -> __safeDI_Built) {
			            self.cBuilder = cBuilder
			            self.api = api
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier_C<__safeDI_Built> {
			        public let tBuilder: (Mark) -> __safeDI_ApiCarrier_T<__safeDI_Built>

			        public init(tBuilder: @escaping (Mark) -> __safeDI_ApiCarrier_T<__safeDI_Built>) {
			            self.tBuilder = tBuilder
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
			        @inline(never) func __safeDI_mark() -> Mark {
			            Mark()
			        }
			        let mark = LazilyInstantiated<Mark>(__safeDI_mark)
			        let __safeDI_apiBuilder_tBuilder = __safeDI_apiBuilder.tBuilder(mark)
			        @inline(never) func __safeDI_tBuilder(mark: LazilyInstantiated<Mark>, __safeDI_apiBuilder_tBuilder: __safeDI_ApiCarrier_T<any Api>) -> T {
			            let reader = MarkReader(mark: mark.instance)
			            let __safeDI_apiBuilder_tBuilder_make: (Mark) -> __safeDI_ApiCarrier_T<any Api> = { (_: Mark) in __safeDI_apiBuilder_tBuilder }
			            let cBuilder = Instantiator<C> {
			                __safeDI_cBuilder(__safeDI_apiBuilder_tBuilder_make: __safeDI_apiBuilder_tBuilder_make)
			            }
			            let api: any Api = __safeDI_apiBuilder_tBuilder.api(mark.instance, reader, cBuilder)
			            return T(reader: reader, cBuilder: cBuilder, api: api)
			        }
			        @inline(never) func __safeDI_cBuilder(__safeDI_apiBuilder_tBuilder_make: @escaping (Mark) -> __safeDI_ApiCarrier_T<any Api>) -> C {
			            let mark = Mark()
			            let __safeDI_apiBuilder_tBuilder = __safeDI_apiBuilder_tBuilder_make(mark)
			            let tBuilder = Instantiator<T> {
			                __safeDI_tBuilder(mark: LazilyInstantiated<Mark> { mark }, __safeDI_apiBuilder_tBuilder: __safeDI_apiBuilder_tBuilder)
			            }
			            return C(mark: mark, tBuilder: tBuilder)
			        }
			        let tBuilder = Instantiator<T> {
			            __safeDI_tBuilder(mark: mark, __safeDI_apiBuilder_tBuilder: __safeDI_apiBuilder_tBuilder)
			        }
			        let __safeDI_apiBuilder_cBuilder = __safeDI_apiBuilder.cBuilder(mark, tBuilder)
			        let __safeDI_apiBuilder_tBuilder_make: (Mark) -> __safeDI_ApiCarrier_T<any Api> = { (mark: Mark) in __safeDI_apiBuilder_cBuilder.tBuilder(mark) }
			        let cBuilder = Instantiator<C> {
			            __safeDI_cBuilder(__safeDI_apiBuilder_tBuilder_make: __safeDI_apiBuilder_tBuilder_make)
			        }
			        let __safeDI_apiBuilder_t = __safeDI_apiBuilder.t(mark, tBuilder, cBuilder)
			        @inline(never) func __safeDI_t() -> T {
			            let reader = MarkReader(mark: mark.instance)
			            let __safeDI_apiBuilder_cBuilder = __safeDI_apiBuilder_t.cBuilder(mark.instance, reader)
			            let __safeDI_apiBuilder_tBuilder_make: (Mark) -> __safeDI_ApiCarrier_T<any Api> = { (mark: Mark) in __safeDI_apiBuilder_cBuilder.tBuilder(mark) }
			            let cBuilder = Instantiator<C> {
			                __safeDI_cBuilder(__safeDI_apiBuilder_tBuilder_make: __safeDI_apiBuilder_tBuilder_make)
			            }
			            let api: any Api = __safeDI_apiBuilder_t.api(mark.instance, reader, cBuilder)
			            return T(reader: reader, cBuilder: cBuilder, api: api)
			        }
			        let t: T = __safeDI_t()
			        self.init(tBuilder: tBuilder, cBuilder: cBuilder, mark: mark, t: t)
			    }
			}

			extension Hub {
			    public enum __safeDI_Hub_8FFA03E540887149 {}
			}
			"""),
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public init() {
			        func __safeDI_apiBuilder() -> Hub.__safeDI_ApiCarrier<any Api> {
			            .init(tBuilder: { values_mark in __safeDI_tBuilder() }, cBuilder: { values_mark, values_tBuilder in __safeDI_cBuilder() }, t: { values_mark, values_tBuilder, values_cBuilder in __safeDI_tBuilder() })
			        }
			        func __safeDI_tBuilder() -> Hub.__safeDI_ApiCarrier_T<any Api> {
			            .init(cBuilder: { values_mark, values_reader in __safeDI_cBuilder() }, api: { values_mark, values_reader, values_cBuilder in LiveApi(mark: values_mark) })
			        }
			        func __safeDI_cBuilder() -> Hub.__safeDI_ApiCarrier_C<any Api> {
			            .init(tBuilder: { values_mark in __safeDI_tBuilder() })
			        }
			        func __safeDI_hub() -> Hub {
			            _ = Hub.__safeDI_Hub_8FFA03E540887149.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Hub(__safeDI_apiBuilder: __safeDI_apiBuilder())
			        }
			        let hub: Hub = __safeDI_hub()
			        self.init(hub: hub)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenFillReadsLabelDeclaredInsideFunctionTheCycleClosesOn() async throws {
		// The hole is `B`'s, inside the function `B`'s `aBuilder` closes on, and `B` forwards `count` at every level.
		let feature = [
			"public protocol Api {}",
			seamFixtureType(named: "A", declarations: ["@Forwarded public let name: String", "@Instantiated public let bBuilder: Instantiator<B>"]),
			seamFixtureType(named: "B", declarations: ["@Forwarded public let count: Int", "@Instantiated public let api: any Api", "@Instantiated public let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let aBuilder: Instantiator<A>"]),
		]
		let fulfiller = Self.liveApi(["@Received(onlyIfAvailable: true) public let name: String?", "@Received(onlyIfAvailable: true) public let count: Int?"])
		try await expectValuesEqualInlineBuild(
			feature: feature,
			fulfiller: fulfiller,
			root: Self.root([]),
			probe: DifferentialValueProbe(
				name: "B's api at each level",
				expression: """
				{ () -> [String] in
				    let a = Root().hub.aBuilder.instantiate("x")
				    let b = a.bBuilder.instantiate(2)
				    let b3 = b.aBuilder.instantiate("y").bBuilder.instantiate(3)
				    return [b.api, b3.api].map { "\\($0)" }
				}()
				""",
			),
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenFieldIsBoundFromParameterOfFunctionTheCycleClosesOn() async throws {
		// `A`'s `reader` requires `tag`, which `B` declares, so the function `A` is built with takes `tag`, and the field of
		// `A`'s `api` binds it from that parameter at every level.
		let feature = [
			"public protocol Api {}",
			Self.tag,
			seamFixtureType(named: "TagReader", declarations: ["@Received public let tag: Tag"]),
			seamFixtureType(named: "A", declarations: ["@Forwarded public let name: String", "@Instantiated public let reader: TagReader", "@Instantiated public let api: any Api", "@Instantiated public let bBuilder: Instantiator<B>"]),
			seamFixtureType(named: "B", declarations: ["@Forwarded public let tag: Tag", "@Instantiated public let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let aBuilder: Instantiator<A>"]),
		]
		try await expectValuesEqualInlineBuild(
			feature: feature,
			fulfiller: Self.liveApi(["@Received public let tag: Tag"]),
			root: Self.root([]),
			probe: Self.aApiAtEachLevel(forwarding: "Tag(value: \"two\")"),
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenFillRequiresLabelTheSeamTakesAsDeferredParameter() async throws {
		// `A`'s `reader` makes `tag` a parameter of the function the cycle closes on, which hides the `tag` `Hub` defers: the
		// field holds the parameter, `Root`'s at the first level and `B`'s where `B` builds `A` again, as inline hands it.
		let feature = [
			"public protocol Api {}",
			Self.tag,
			seamFixtureType(named: "TagReader", declarations: ["@Received public let tag: Tag"]),
			seamFixtureType(named: "A", declarations: ["@Forwarded public let name: String", "@Instantiated public let reader: TagReader", "@Instantiated public let api: any Api", "@Instantiated public let bBuilder: Instantiator<B>"]),
			seamFixtureType(named: "B", declarations: ["@Forwarded public let tag: Tag", "@Instantiated public let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let aBuilder: Instantiator<A>"]),
		]
		try await expectValuesEqualInlineBuild(
			feature: feature,
			fulfiller: Self.liveApi(["@Received public let tag: Tag"]),
			root: Self.root(["@Instantiated public let tag: Tag"]),
			probe: Self.aApiAtEachLevel(forwarding: "Tag(value: \"two\")"),
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenLabelIsParameterOfNestedCycleBetweenAndOfFunctionTheCycleClosesOn() async throws {
		// `C` builds `B` again, so `B`'s function takes `count`, which `C` forwards. `B` receives `count` from above `A`, so the
		// function `B`'s `aBuilder` closes on takes `count` too, and the field holds it: `nil` at the first level, and the
		// `count` `B`'s function was passed where `B` builds `A` again.
		let feature = [
			"public protocol Api {}",
			seamFixtureType(named: "A", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let bBuilder: Instantiator<B>"]),
			seamFixtureType(named: "B", declarations: ["@Received(onlyIfAvailable: true) public let count: Int?", "@Instantiated public let cBuilder: Instantiator<C>", "@Instantiated public let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: "C", declarations: ["@Forwarded public let count: Int", "@Instantiated public let bBuilder: Instantiator<B>"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let aBuilder: Instantiator<A>"]),
		]
		try await expectValuesEqualInlineBuild(
			feature: feature,
			fulfiller: Self.liveApi(["@Received(onlyIfAvailable: true) public let count: Int?"]),
			root: Self.root([]),
			probe: DifferentialValueProbe(
				name: "A's api at each level",
				expression: """
				{ () -> [String] in
				    let b = Root().hub.aBuilder.instantiate().bBuilder.instantiate()
				    let b2 = b.cBuilder.instantiate(2).bBuilder.instantiate()
				    return [b.aBuilder.instantiate().api, b2.aBuilder.instantiate().api, b2.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate(3).bBuilder.instantiate().aBuilder.instantiate().api].map { "\\($0)" }
				}()
				""",
			),
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenLabelIsParameterOfCycleNestedTwiceBetweenAndOfFunctionTheCycleClosesOn() async throws {
		// `D` builds `C` again and `C` builds `B` again, so both functions take `count`, which `D` forwards. `B` receives
		// `count` from above `A`, so the function `B`'s `aBuilder` closes on takes `count` too, and the field holds it.
		let feature = [
			"public protocol Api {}",
			seamFixtureType(named: "A", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let bBuilder: Instantiator<B>"]),
			seamFixtureType(named: "B", declarations: ["@Received(onlyIfAvailable: true) public let count: Int?", "@Instantiated public let cBuilder: Instantiator<C>", "@Instantiated public let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: "C", declarations: ["@Received(onlyIfAvailable: true) public let count: Int?", "@Instantiated public let dBuilder: Instantiator<D>", "@Instantiated public let bBuilder: Instantiator<B>"]),
			seamFixtureType(named: "D", declarations: ["@Forwarded public let count: Int", "@Instantiated public let cBuilder: Instantiator<C>"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let aBuilder: Instantiator<A>"]),
		]
		try await expectValuesEqualInlineBuild(
			feature: feature,
			fulfiller: Self.liveApi(["@Received(onlyIfAvailable: true) public let count: Int?"]),
			root: Self.root([]),
			probe: DifferentialValueProbe(
				name: "A's api at each level",
				expression: """
				{ () -> [String] in
				    let c = Root().hub.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()
				    let b2 = c.dBuilder.instantiate(3).cBuilder.instantiate().bBuilder.instantiate()
				    return [c.bBuilder.instantiate().aBuilder.instantiate().api, b2.aBuilder.instantiate().api].map { "\\($0)" }
				}()
				""",
			),
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenCycleInsideSendableInstantiatorClosesOnFunctionBuiltByValue() async throws {
		// `Hub` builds `A` by value, and `B`, built in `A`'s `SendableInstantiator`, builds `A` again, which calls the function
		// `Hub`'s tree builds `A` with from a `@Sendable` closure: that function is `@Sendable`, so the place of `B`'s `api` is a
		// case of the `@Sendable` family, `a_Sendable`, and the plain root enum holds only `B`'s nested enum.
		let feature = [
			"public protocol Api: Sendable {}",
			seamFixtureType(named: "A", declarations: ["@Instantiated public let bBuilder: SendableInstantiator<B>"], conformances: ", Sendable"),
			seamFixtureType(named: "B", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let a: A"], conformances: ", Sendable"),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let a: A"], conformances: ", Sendable"),
		]
		try await expectValuesEqualInlineBuild(
			feature: feature,
			fulfiller: Self.liveApi([]),
			root: Self.root([]),
			probe: DifferentialValueProbe(
				name: "B's api at each level",
				expression: """
				{ () -> [String] in
				    let b = Root().hub.a.bBuilder.instantiate()
				    return [b.api, b.a.bBuilder.instantiate().api].map { "\\($0)" }
				}()
				""",
			),
			expectedFeatureFile: (name: "Feature.swift", contents: """
			extension Hub {
			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier_B<__safeDI_Built> {
			        public let api: (A) -> __safeDI_Built

			        public init(api: @escaping (A) -> __safeDI_Built) {
			            self.api = api
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiSendableCarrier<__safeDI_Built>: Sendable {
			        public let a_Sendable: __safeDI_ApiSendableCarrier_A<__safeDI_Built>

			        public init(a_Sendable: __safeDI_ApiSendableCarrier_A<__safeDI_Built>) {
			            self.a_Sendable = a_Sendable
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiSendableCarrier_A<__safeDI_Built>: Sendable {
			        public let bBuilder: @Sendable () -> __safeDI_ApiCarrier_B<__safeDI_Built>

			        public init(bBuilder: @escaping @Sendable () -> __safeDI_ApiCarrier_B<__safeDI_Built>) {
			            self.bBuilder = bBuilder
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_apiSendableBuilder: __safeDI_ApiSendableCarrier<any Api>) {
			        @inline(never) @Sendable nonisolated func __safeDI_a() -> A {
			            let __safeDI_apiSendableBuilder_a_Sendable = __safeDI_apiSendableBuilder.a_Sendable
			            let bBuilder = SendableInstantiator<B> {
			                __safeDI_bBuilder(__safeDI_apiSendableBuilder_a_Sendable: __safeDI_apiSendableBuilder_a_Sendable)
			            }
			            return A(bBuilder: bBuilder)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_bBuilder(__safeDI_apiSendableBuilder_a_Sendable: __safeDI_ApiSendableCarrier_A<any Api>) -> B {
			            let __safeDI_apiSendableBuilder_bBuilder = __safeDI_apiSendableBuilder_a_Sendable.bBuilder()
			            let a: A = __safeDI_a()
			            let api: any Api = __safeDI_apiSendableBuilder_bBuilder.api(a)
			            return B(api: api, a: a)
			        }
			        let a: A = __safeDI_a()
			        self.init(a: a)
			    }
			}

			extension Hub {
			    public enum __safeDI_Hub_2987642971A9E8B1 {}
			}
			"""),
			expectedApp: """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public init() {
			        @Sendable nonisolated func __safeDI_apiSendableBuilder() -> Hub.__safeDI_ApiSendableCarrier<any Api> {
			            .init(a_Sendable: __safeDI_a_Sendable())
			        }
			        @Sendable nonisolated func __safeDI_a_Sendable() -> Hub.__safeDI_ApiSendableCarrier_A<any Api> {
			            .init(bBuilder: { __safeDI_bBuilder() })
			        }
			        @Sendable nonisolated func __safeDI_bBuilder() -> Hub.__safeDI_ApiCarrier_B<any Api> {
			            .init(api: { values_a in LiveApi() })
			        }
			        func __safeDI_hub() -> Hub {
			            _ = Hub.__safeDI_Hub_2987642971A9E8B1.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Hub(__safeDI_apiSendableBuilder: __safeDI_apiSendableBuilder())
			        }
			        let hub: Hub = __safeDI_hub()
			        self.init(hub: hub)
			    }
			}
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenBuilderCycleEnteredOnSecondPathReentersMemberTheFirstPathBuildsAgain() async throws {
		// The value harness's area C-35, reduced. `Hub` builds `n0` and then `n1`, each of which enters the cycle `N0`, `N2`,
		// `N1`, and `N0` holds the hole `api`. `N2`'s body is walked first beneath `n0`, where no `N0` builder is above it, so
		// its `N1` builds `N0` again; beneath `n1`'s `n0Builder`, the same body's `N1` re-enters that builder, as the tree
		// does, whose site is `[n1, n0Builder, api]`. Its place reads the payload of that site at every lap, as inline
		// reads each lap's `v2`.
		try await expectValuesEqualInlineBuild(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "V2", isFinalClass: true, declarations: []),
				seamFixtureType(named: "N2", isFinalClass: true, declarations: ["@Instantiated public let n1Builder: Instantiator<N1>", "@Instantiated public let v2: V2"]),
				seamFixtureType(named: "N1", declarations: ["@Instantiated public let n0Builder: Instantiator<N0>"]),
				seamFixtureType(named: "N0", declarations: ["@Instantiated public let n2: N2", "@Received(onlyIfAvailable: true) public let v2: V2?", "@Instantiated public let api: any Api"]),
				seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let n0: N0", "@Instantiated public let v2: LazilyInstantiated<V2>", "@Instantiated public let n1: N1"]),
			],
			fulfiller: Self.liveApi(["@Received(onlyIfAvailable: true) public let v2: V2?"]),
			root: Self.root([]),
			probe: DifferentialValueProbe(
				name: "which v2 the api of each N0 holds",
				expression: """
				{ () -> [String] in
				    let hub = Root().hub
				    let fromN1 = hub.n1.n0Builder.instantiate()
				    let lap = fromN1.n2.n1Builder.instantiate().n0Builder.instantiate()
				    let lapFromN0 = hub.n0.n2.n1Builder.instantiate().n0Builder.instantiate()
				    func v2(of n0: N0) -> V2? { (n0.api as! LiveApi).v2 }
				    return ["\\(v2(of: hub.n0) === hub.v2.instance)", "\\(v2(of: fromN1) === hub.v2.instance)", "\\(v2(of: lap) === fromN1.n2.v2)", "\\(lap.v2 === fromN1.n2.v2)", "\\(v2(of: lapFromN0) === hub.n0.n2.v2)"]
				}()
				""",
			),
			expectedFeatureFile: (name: "Feature.swift", contents: """
			extension Hub {
			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
			        public let n0: (LazilyInstantiated<V2>) -> __safeDI_ApiCarrier_N0<__safeDI_Built>
			        public let n1: (LazilyInstantiated<V2>, N0) -> __safeDI_ApiCarrier_N1<__safeDI_Built>

			        public init(n0: @escaping (LazilyInstantiated<V2>) -> __safeDI_ApiCarrier_N0<__safeDI_Built>, n1: @escaping (LazilyInstantiated<V2>, N0) -> __safeDI_ApiCarrier_N1<__safeDI_Built>) {
			            self.n0 = n0
			            self.n1 = n1
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier_N0<__safeDI_Built> {
			        public let n2: (V2?) -> __safeDI_ApiCarrier_N2<__safeDI_Built>
			        public let api: (V2?, N2) -> __safeDI_Built

			        public init(n2: @escaping (V2?) -> __safeDI_ApiCarrier_N2<__safeDI_Built>, api: @escaping (V2?, N2) -> __safeDI_Built) {
			            self.n2 = n2
			            self.api = api
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier_N1<__safeDI_Built> {
			        public let n0Builder: () -> __safeDI_ApiCarrier_N0<__safeDI_Built>

			        public init(n0Builder: @escaping () -> __safeDI_ApiCarrier_N0<__safeDI_Built>) {
			            self.n0Builder = n0Builder
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier_N2<__safeDI_Built> {
			        public let n1Builder: (V2) -> __safeDI_ApiCarrier_N1<__safeDI_Built>

			        public init(n1Builder: @escaping (V2) -> __safeDI_ApiCarrier_N1<__safeDI_Built>) {
			            self.n1Builder = n1Builder
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
			        @inline(never) func __safeDI_v2() -> V2 {
			            V2()
			        }
			        let v2 = LazilyInstantiated<V2>(__safeDI_v2)
			        let __safeDI_apiBuilder_n0 = __safeDI_apiBuilder.n0(v2)
			        @inline(never) func __safeDI_n2(__safeDI_apiBuilder_n2: __safeDI_ApiCarrier_N2<any Api>) -> N2 {
			            let v2 = V2()
			            let __safeDI_apiBuilder_n1Builder = __safeDI_apiBuilder_n2.n1Builder(v2)
			            let n1Builder = Instantiator<N1> {
			                __safeDI_n1Builder(__safeDI_apiBuilder_n1Builder: __safeDI_apiBuilder_n1Builder, v2: v2, __safeDI_apiBuilder_n2: __safeDI_apiBuilder_n2)
			            }
			            return N2(n1Builder: n1Builder, v2: v2)
			        }
			        @inline(never) func __safeDI_n1Builder(__safeDI_apiBuilder_n1Builder: __safeDI_ApiCarrier_N1<any Api>, v2: V2?, __safeDI_apiBuilder_n2: __safeDI_ApiCarrier_N2<any Api>) -> N1 {
			            let __safeDI_apiBuilder_n0Builder = __safeDI_apiBuilder_n1Builder.n0Builder()
			            let n0Builder = Instantiator<N0> {
			                __safeDI_n0Builder(v2: v2, __safeDI_apiBuilder_n2: __safeDI_apiBuilder_n2, __safeDI_apiBuilder_n0Builder: __safeDI_apiBuilder_n0Builder)
			            }
			            return N1(n0Builder: n0Builder)
			        }
			        @inline(never) func __safeDI_n0Builder(v2: V2?, __safeDI_apiBuilder_n2: __safeDI_ApiCarrier_N2<any Api>, __safeDI_apiBuilder_n0Builder: __safeDI_ApiCarrier_N0<any Api>) -> N0 {
			            let n2: N2 = __safeDI_n2(__safeDI_apiBuilder_n2: __safeDI_apiBuilder_n2)
			            let api: any Api = __safeDI_apiBuilder_n0Builder.api(v2, n2)
			            return N0(n2: n2, v2: v2, api: api)
			        }
			        @inline(never) func __safeDI_n0() -> N0 {
			            let __safeDI_apiBuilder_n2 = __safeDI_apiBuilder_n0.n2(v2.instance)
			            let n2: N2 = __safeDI_n2(__safeDI_apiBuilder_n2: __safeDI_apiBuilder_n2)
			            let api: any Api = __safeDI_apiBuilder_n0.api(v2.instance, n2)
			            return N0(n2: n2, v2: v2.instance, api: api)
			        }
			        let n0: N0 = __safeDI_n0()
			        let __safeDI_apiBuilder_n1 = __safeDI_apiBuilder.n1(v2, n0)
			        @inline(never) func __safeDI_n0Builder_(__safeDI_apiBuilder_n0Builder: __safeDI_ApiCarrier_N0<any Api>) -> N0 {
			            let n2: N2 = __safeDI_n2_(__safeDI_apiBuilder_n0Builder: __safeDI_apiBuilder_n0Builder)
			            let api: any Api = __safeDI_apiBuilder_n0Builder.api(v2.instance, n2)
			            return N0(n2: n2, v2: v2.instance, api: api)
			        }
			        @inline(never) func __safeDI_n2_(__safeDI_apiBuilder_n0Builder: __safeDI_ApiCarrier_N0<any Api>) -> N2 {
			            let v2 = V2()
			            let n1Builder = Instantiator<N1> {
			                __safeDI_n1Builder_(v2: v2, __safeDI_apiBuilder_n0Builder: __safeDI_apiBuilder_n0Builder)
			            }
			            return N2(n1Builder: n1Builder, v2: v2)
			        }
			        @inline(never) func __safeDI_n1Builder_(v2: V2?, __safeDI_apiBuilder_n0Builder: __safeDI_ApiCarrier_N0<any Api>) -> N1 {
			            let n0Builder = Instantiator<N0> {
			                __safeDI_n0Builder__(v2: v2, __safeDI_apiBuilder_n0Builder: __safeDI_apiBuilder_n0Builder)
			            }
			            return N1(n0Builder: n0Builder)
			        }
			        @inline(never) func __safeDI_n0Builder__(v2: V2?, __safeDI_apiBuilder_n0Builder: __safeDI_ApiCarrier_N0<any Api>) -> N0 {
			            let n2: N2 = __safeDI_n2_(__safeDI_apiBuilder_n0Builder: __safeDI_apiBuilder_n0Builder)
			            let api: any Api = __safeDI_apiBuilder_n0Builder.api(v2, n2)
			            return N0(n2: n2, v2: v2, api: api)
			        }
			        @inline(never) func __safeDI_n1() -> N1 {
			            let __safeDI_apiBuilder_n0Builder = __safeDI_apiBuilder_n1.n0Builder()
			            let n0Builder = Instantiator<N0> {
			                __safeDI_n0Builder_(__safeDI_apiBuilder_n0Builder: __safeDI_apiBuilder_n0Builder)
			            }
			            return N1(n0Builder: n0Builder)
			        }
			        let n1: N1 = __safeDI_n1()
			        self.init(n0: n0, v2: v2, n1: n1)
			    }
			}

			extension Hub {
			    public enum __safeDI_Hub_A76FE6E9885C1973 {}
			}
			"""),
			expectedValues: """
			probe which v2 the api of each N0 holds
			Array<String>
			  0: String "true"
			  1: String "true"
			  2: String "true"
			  3: String "true"
			  4: String "true"

			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_eachLapMakesItsOwnPayload_whenMemberOfBuilderCycleIsAlsoBuiltOutsideIt() async throws {
		// The value harness's area C-45, reduced. `Hub` builds `n3` outside its cycle and `n1Builder`, whose `N0` enters the
		// cycle `N0`, `N3`, `N0`. `N3`'s `api` is filled in `Mid` by `RemoteApi`, whose `session` `App` fills with a
		// `LiveSession` that receives `v1` where available. One function builds `N3` for `Hub`'s `n3` and for each lap of the
		// cycle, so the lap's call of `N0` again hands on the maker of `N3`'s payload its own caller has: `Hub`'s `n3` the
		// payload it was given, and a lap the one made from `n1Builder`'s payload, which each lap calls with its own `v1`.
		let modules = Self.memberOfBuilderCycleBuiltOutsideItToo(isReversed: false)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles["Feature.swift"] == generatedFileHeader + """
		extension Hub {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
		        public let n1Builder: __safeDI_ApiCarrier_N1<__safeDI_Built>
		        public let n3: (Instantiator<N1>) -> __safeDI_ApiCarrier_N3<__safeDI_Built>

		        public init(n1Builder: __safeDI_ApiCarrier_N1<__safeDI_Built>, n3: @escaping (Instantiator<N1>) -> __safeDI_ApiCarrier_N3<__safeDI_Built>) {
		            self.n1Builder = n1Builder
		            self.n3 = n3
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_N1<__safeDI_Built> {
		        public let n0Builder: __safeDI_ApiCarrier_N0<__safeDI_Built>

		        public init(n0Builder: __safeDI_ApiCarrier_N0<__safeDI_Built>) {
		            self.n0Builder = n0Builder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_N3<__safeDI_Built> {
		        public let api: () -> __safeDI_Built
		        public let n0Builder: (any Api) -> __safeDI_ApiCarrier_N0<__safeDI_Built>

		        public init(api: @escaping () -> __safeDI_Built, n0Builder: @escaping (any Api) -> __safeDI_ApiCarrier_N0<__safeDI_Built>) {
		            self.api = api
		            self.n0Builder = n0Builder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_N0<__safeDI_Built> {
		        public let n3: (V1) -> __safeDI_ApiCarrier_N3<__safeDI_Built>

		        public init(n3: @escaping (V1) -> __safeDI_ApiCarrier_N3<__safeDI_Built>) {
		            self.n3 = n3
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
		        let __safeDI_apiBuilder_n1Builder = __safeDI_apiBuilder.n1Builder
		        @inline(never) func __safeDI_n0Builder(__safeDI_apiBuilder_n3_make: @escaping (V1) -> __safeDI_ApiCarrier_N3<any Api>) -> N0 {
		            let v1 = V1()
		            let __safeDI_apiBuilder_n3 = __safeDI_apiBuilder_n3_make(v1)
		            let n3: N3 = __safeDI_n3(__safeDI_apiBuilder_n3: __safeDI_apiBuilder_n3, __safeDI_apiBuilder_n3_make: __safeDI_apiBuilder_n3_make)
		            return N0(v1: v1, n3: n3)
		        }
		        @inline(never) func __safeDI_n3(__safeDI_apiBuilder_n3: __safeDI_ApiCarrier_N3<any Api>, __safeDI_apiBuilder_n3_make: @escaping (V1) -> __safeDI_ApiCarrier_N3<any Api>) -> N3 {
		            let api: any Api = __safeDI_apiBuilder_n3.api()
		            let n0Builder = Instantiator<N0> {
		                __safeDI_n0Builder(__safeDI_apiBuilder_n3_make: __safeDI_apiBuilder_n3_make)
		            }
		            return N3(api: api, n0Builder: n0Builder)
		        }
		        @inline(never) func __safeDI_n1Builder() -> N1 {
		            let __safeDI_apiBuilder_n0Builder = __safeDI_apiBuilder_n1Builder.n0Builder
		            let __safeDI_apiBuilder_n3_make: (V1) -> __safeDI_ApiCarrier_N3<any Api> = { (v1: V1) in __safeDI_apiBuilder_n0Builder.n3(v1) }
		            let n0Builder = Instantiator<N0> {
		                __safeDI_n0Builder(__safeDI_apiBuilder_n3_make: __safeDI_apiBuilder_n3_make)
		            }
		            return N1(n0Builder: n0Builder)
		        }
		        let n1Builder = Instantiator<N1>(__safeDI_n1Builder)
		        let __safeDI_apiBuilder_n3 = __safeDI_apiBuilder.n3(n1Builder)
		        let __safeDI_apiBuilder_n3_make: (V1) -> __safeDI_ApiCarrier_N3<any Api> = { (_: V1) in __safeDI_apiBuilder_n3 }
		        let n3: N3 = __safeDI_n3(__safeDI_apiBuilder_n3: __safeDI_apiBuilder_n3, __safeDI_apiBuilder_n3_make: __safeDI_apiBuilder_n3_make)
		        self.init(n1Builder: n1Builder, n3: n3)
		    }
		}

		extension Hub {
		    public enum __safeDI_Hub_7261485EE4774CBF {}
		}
		""")
		guard compileVerificationIsEnabled else { return }
		try await expectEachN3HoldsTheV1OfItsN0(in: output, of: modules)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_eachLapMakesItsOwnPayload_whenMemberBuiltOutsideItsBuilderCycleTooIsDeclaredBeforeTheCycle() async throws {
		// The graph above with each type's properties declared the other way round. `N3`'s level reads the `v1` that the level of
		// the `N0` around it is handed, and hands it to the call of `App` that builds the session: a call left without it
		// passes `nil`, and nothing but the values shows that.
		guard compileVerificationIsEnabled else { return }
		let modules = Self.memberOfBuilderCycleBuiltOutsideItToo(isReversed: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		try await expectEachN3HoldsTheV1OfItsN0(in: output, of: modules)
	}

	// MARK: Fixtures

	/// `Hub`, which builds `N3` itself and beneath the `N0` of the cycle `N0`, `N3`, `N0`, `Shell`, which builds `Hub` in another
	/// module and fills `N3`'s hole, and `App`, whose fill reads the `v1` of the `N0` around the `N3` it is built in: each type
	/// declares its properties the other way round where `isReversed`.
	private static func memberOfBuilderCycleBuiltOutsideItToo(isReversed: Bool) -> [ModuleFixture] {
		func ordered(_ declarations: [String]) -> [String] {
			isReversed ? declarations.reversed() : declarations
		}
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				"public protocol Session {}",
				seamFixtureType(named: "V1", isFinalClass: true, declarations: []),
				seamFixtureType(named: "N3", declarations: ordered(["@Instantiated public let api: any Api", "@Instantiated public let n0Builder: Instantiator<N0>"])),
				seamFixtureType(named: "N1", declarations: ["@Instantiated public let n0Builder: Instantiator<N0>"]),
				seamFixtureType(named: "N0", declarations: ordered(["@Instantiated public let v1: V1", "@Instantiated public let n3: N3"])),
				seamFixtureType(named: "Hub", isSeam: true, declarations: ordered(["@Instantiated public let n1Builder: Instantiator<N1>", "@Instantiated public let n3: N3"])),
			]),
			ModuleFixture(name: "Mid", packageName: "Other", swiftFileContent: [
				"import Feature\n\n" + seamFixtureType(named: "RemoteApi", declarations: ["@Instantiated public let session: any Session"], conformances: ", Api")
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n"),
				"import Feature\n\n" + seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated public let hub: Hub"]),
			], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\nimport Mid\n\n" + seamFixtureType(named: "LiveSession", declarations: ["@Received(onlyIfAvailable: true) public let v1: V1?"], conformances: ", Session")
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Session.self])\n"),
				"import Feature\nimport Mid\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let shell: Shell"]),
			], dependencies: ["Feature", "Mid"]),
		]
	}

	/// Expects the session of each `N3` a cycle's `N0` builds to hold that `N0`'s `v1`, and of each `N3` outside it none.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectEachN3HoldsTheV1OfItsN0(in output: MultiModuleTestOutput, of modules: [ModuleFixture]) async throws {
		let probe = DifferentialValueProbe(
			name: "whether each N3's session holds the v1 its N0 holds",
			expression: """
			{ () -> [String] in
			    let hub = Root().shell.hub
			    func v1(of n3: N3) -> V1? { ((n3.api as! RemoteApi).session as! LiveSession).v1 }
			    let lap = hub.n1Builder.instantiate().n0Builder.instantiate()
			    let nextLap = lap.n3.n0Builder.instantiate()
			    let lapOfOwn = hub.n3.n0Builder.instantiate()
			    return ["\\(v1(of: lap.n3) === lap.v1)", "\\(v1(of: nextLap.n3) === nextLap.v1)", "\\(v1(of: hub.n3) == nil)", "\\(v1(of: lapOfOwn.n3) == nil)"]
			}()
			""",
		)
		let description = try await DifferentialValueOracle.describe(SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules), probes: [probe], filesToDelete: &filesToDelete)
		#expect(description == """
		probe whether each N3's session holds the v1 its N0 holds
		Array<String>
		  0: String "true"
		  1: String "true"
		  2: String "true"
		  3: String "true"

		""")
	}

	/// `Feature`'s types with `depth` cycles nested on the way down: `X` forwards `count` and builds `B1`, `B1` builds `B2`,
	/// and so on, each `B` past the first builds the one before it again, `B1` builds `A` again, and `D` forwards `count`
	/// and builds the last `B` again.
	private static func nestedCycles(depth: Int) -> [String] {
		var feature = [
			"public protocol Api {}",
			seamFixtureType(named: "A", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let xBuilder: Instantiator<X>"]),
			seamFixtureType(named: "X", declarations: ["@Forwarded public let count: Int", "@Instantiated public let b1Builder: Instantiator<B1>"]),
		]
		for index in 1...depth {
			let next = index < depth ? "@Instantiated public let b\(index + 1)Builder: Instantiator<B\(index + 1)>" : "@Instantiated public let dBuilder: Instantiator<D>"
			let again = index == 1 ? "@Instantiated public let aBuilder: Instantiator<A>" : "@Instantiated public let b\(index - 1)Builder: Instantiator<B\(index - 1)>"
			feature.append(seamFixtureType(named: "B\(index)", declarations: ["@Received(onlyIfAvailable: true) public let count: Int?", next, again]))
		}
		feature.append(seamFixtureType(named: "D", declarations: ["@Forwarded public let count: Int", "@Instantiated public let b\(depth)Builder: Instantiator<B\(depth)>"]))
		feature.append(seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let aBuilder: Instantiator<A>"]))
		return feature
	}

	/// `Api`, `A`, `B` and `Hub`:`B` declares `b`'s declarations before its `aBuilder`, and `Hub` declares `hub`'s before its
	/// own.
	private static func feature(b: [String], hub: [String] = []) -> [String] {
		[
			"public protocol Api {}",
			seamFixtureType(named: "A", declarations: ["@Forwarded public let name: String", "@Instantiated public let api: any Api", "@Instantiated public let bBuilder: Instantiator<B>"]),
			seamFixtureType(named: "B", declarations: b + ["@Instantiated public let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: hub + ["@Instantiated public let aBuilder: Instantiator<A>"]),
		]
	}

	/// `Api`, `Mark`, `T`, `C` and `Hub`, a tangle of cycles no type always encloses: `Hub` builds `T` and `C` through
	/// instantiators, then declares `hub`'s declarations, `T` declares `t`'s declarations, then builds `C` before its hole
	/// `api`, and `C` instantiates `mark` before it builds `T`. `Mark` is a final class where `markIsFinalClass`, so a probe
	/// tells its instances apart.
	private static func tangle(t: [String], hub: [String] = [], markIsFinalClass: Bool = false) -> [String] {
		[
			"public protocol Api {}",
			seamFixtureType(named: "Mark", isFinalClass: markIsFinalClass, declarations: []),
			seamFixtureType(named: "T", declarations: t + ["@Instantiated public let cBuilder: Instantiator<C>", "@Instantiated public let api: any Api"]),
			seamFixtureType(named: "C", declarations: ["@Instantiated public let mark: Mark", "@Instantiated public let tBuilder: Instantiator<T>"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let tBuilder: Instantiator<T>", "@Instantiated public let cBuilder: Instantiator<C>"] + hub),
		]
	}

	/// `Api`, `L`, `W`, `U`, `P`, `V` and `Hub`, two lazy cycles that share `U`: `Hub` instantiates `l` and `W`, `W` declares
	/// `w`'s declarations and builds `U` and `V`, which holds the hole `api`, `U` builds `P` and `W` again, and `P`
	/// instantiates its own `l` and builds `U` again.
	private static func typeBuiltAgainThroughSecondCycle(w: [String], instantiator: String = "Instantiator", conformances: String = "") -> [String] {
		[
			"public protocol Api\(conformances.isEmpty ? "" : ": Sendable") {}",
			seamFixtureType(named: "L", isFinalClass: true, declarations: [], conformances: conformances),
			seamFixtureType(named: "W", declarations: w + ["@Instantiated public let uBuilder: \(instantiator)<U>", "@Instantiated public let vBuilder: \(instantiator)<V>"], conformances: conformances),
			seamFixtureType(named: "U", declarations: ["@Instantiated public let pBuilder: \(instantiator)<P>", "@Instantiated public let wBuilder: \(instantiator)<W>"], conformances: conformances),
			seamFixtureType(named: "P", declarations: ["@Instantiated public let l: L", "@Instantiated public let uBuilder: \(instantiator)<U>"], conformances: conformances),
			seamFixtureType(named: "V", declarations: ["@Instantiated public let api: any Api"], conformances: conformances),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let l: L", "@Instantiated public let wBuilder: \(instantiator)<W>"], conformances: conformances),
		]
	}

	private static let tag = """
	@Instantiable
	public struct Tag: Instantiable, CustomStringConvertible {
	    public init() { value = "root" }
	    public init(value: String) { self.value = value }
	    public let value: String
	    public var description: String { value }
	}
	"""

	/// The members of the ring `ringOfThreeMarkingMembers` builds.
	private static let ringMembers = ["M0", "M1", "M2"]

	/// A ring of three members, each declaring a mark of its own, receiving the other two's and building the other two,
	/// whose `api` is `Hub`'s place: each lap reads the nearest declaration of each mark.
	private static var ringOfThreeMarkingMembers: [String] {
		var feature = ["public protocol Api {}"]
		for member in ringMembers {
			let others = ringMembers.filter { $0 != member }
			feature.append(seamFixtureType(named: "Mark\(member)", isFinalClass: true, declarations: []))
			feature.append(seamFixtureType(named: member, declarations: ["@Instantiated public let mark\(member): Mark\(member)"] + others.map { "@Received public let mark\($0): Mark\($0)" } + others.map { "@Instantiated public let \($0.lowercased())Builder: Instantiator<\($0)>" } + ["@Instantiated public let api: any Api"]))
		}
		feature.append(seamFixtureType(named: "Hub", isSeam: true, declarations: ringMembers.map { "@Instantiated public let mark\($0): Mark\($0)" } + ringMembers.map { "@Instantiated public let \($0.lowercased())Builder: Instantiator<\($0)>" }))
		return feature
	}

	private static func liveApi(_ declarations: [String], conformances: String = "") -> String {
		seamFixtureType(named: "LiveApi", declarations: declarations, conformances: ", Api" + conformances)
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n")
	}

	private static func root(_ declarations: [String]) -> String {
		seamFixtureType(named: "Root", isRoot: true, declarations: declarations + ["@Instantiated public let hub: Hub"])
	}

	/// The `api` of the `A` that `Hub` builds and of the one its `B`, forwarded `forwarded`, builds again.
	private static func aApiAtEachLevel(forwarding forwarded: String) -> DifferentialValueProbe {
		DifferentialValueProbe(
			name: "A's api at each level",
			expression: """
			{ () -> [String] in
			    let a = Root().hub.aBuilder.instantiate("x")
			    let again = a.bBuilder.instantiate(\(forwarded)).aBuilder.instantiate("y")
			    return [a.api, again.api].map { "\\($0)" }
			}()
			""",
		)
	}

	/// `Feature`'s declarations where `Shell` builds `W`, which calls `Hub` and whose cycle declares `l` again: `P` directly,
	/// or `P` in a second cycle through `U`. `Hub` holds a place of `Api`, which `Feature` cannot fill.
	private static func shellCallingHubInsideCycle(throughSecondCycle: Bool) -> [String] {
		[
			"public protocol Api {}",
			seamFixtureType(named: "L", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let api: any Api"]),
			seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated public let wBuilder: Instantiator<W>"]),
		] + (throughSecondCycle ? [
			seamFixtureType(named: "W", declarations: ["@Instantiated public let hub: Hub", "@Instantiated public let uBuilder: Instantiator<U>"]),
			seamFixtureType(named: "U", declarations: ["@Instantiated public let pBuilder: Instantiator<P>", "@Instantiated public let wBuilder: Instantiator<W>"]),
			seamFixtureType(named: "P", declarations: ["@Instantiated public let l: L", "@Instantiated public let uBuilder: Instantiator<U>"]),
		] : [
			seamFixtureType(named: "W", declarations: ["@Instantiated public let hub: Hub", "@Instantiated public let pBuilder: Instantiator<P>"]),
			seamFixtureType(named: "P", declarations: ["@Instantiated public let l: L", "@Instantiated public let wBuilder: Instantiator<W>"]),
		])
	}

	/// `Feature`, in package `Shop`, and `App`, in package `Other`, which imports it.
	private static func modules(feature: [String], app: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	/// Expects the build of `feature` and `App` holding `fulfiller` and `root` to compile and to construct the values the
	/// same graph builds with `fulfiller` in `Feature`, where no hole is left and the tree is built inline, for `probe`.
	/// Where `expectedFeatureFile` or `expectedApp` is given, also expects `Feature`'s generated file of that name, or
	/// `App`'s `App.swift`, to be exactly it.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectValuesEqualInlineBuild(
		feature: [String],
		fulfiller: String,
		root: String,
		probe: DifferentialValueProbe,
		expectedFeatureFile: (name: String, contents: String)? = nil,
		expectedApp: String? = nil,
		expectedValues: String? = nil,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let modules = Self.modules(feature: feature, app: [fulfiller, root])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		if let expectedFeatureFile {
			#expect(output.modules["Feature"]?.generatedFiles[expectedFeatureFile.name] == generatedFileHeader + expectedFeatureFile.contents, sourceLocation: sourceLocation)
		}
		if let expectedApp {
			#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + expectedApp, sourceLocation: sourceLocation)
		}
		guard compileVerificationIsEnabled else { return }
		let inlineModules = Self.modules(feature: feature + [fulfiller], app: [root])
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: inlineOutput, modules: inlineModules),
			probes: [probe],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
		if let expectedValues {
			let description = try await DifferentialValueOracle.describe(SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules), probes: [probe], filesToDelete: &filesToDelete)
			#expect(description == expectedValues, sourceLocation: sourceLocation)
		}
	}

	@Test(arguments: [(false, false), (true, false), (false, true)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenSeamBuildsBothMembersOfBuilderLoopWithHoleBeneathOne(throughMiddleMember: Bool, seamBindsWideLevel: Bool) async throws {
		// `Shell` builds a builder of each of `T` and `C`, which build each other, and `T` holds the hole. The `T` that `C`
		// builds takes its payload from `C`'s where `Shell` built `C`, and is `T`'s own again where `T` built `C`, so `C`'s
		// one function takes a closure that makes it, which each call makes from what it holds. Where `T` builds `C` through
		// `D`, `D` holds neither payload and takes the closure from `T`. Where `Shell` binds more values before the loop than a
		// carrier hands positionally and builds a `T` after it, each member's payload is made from a struct of the values
		// before it, which the next run consumes, so no function of the loop takes that struct.
		let tBuildsC = throughMiddleMember ? "@Instantiated public let dBuilder: Instantiator<D>" : "@Instantiated public let cBuilder: Instantiator<C>"
		let cOfT = throughMiddleMember ? "t.dBuilder.instantiate().cBuilder.instantiate()" : "t.cBuilder.instantiate()"
		try await expectValuesEqualInlineBuild(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Mark", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Pad", declarations: []),
				seamFixtureType(named: "Reader", declarations: ["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
				seamFixtureType(named: "Shell", isSeam: true, declarations: (seamBindsWideLevel ? ["@Instantiated public let mark: Mark"] + (1...8).map { "@Instantiated public let pad\($0): Pad" } : []) + ["@Instantiated public let tBuilder: Instantiator<T>", "@Instantiated public let cBuilder: Instantiator<C>"] + (seamBindsWideLevel ? ["@Instantiated public let tValue: T"] : [])),
				seamFixtureType(named: "T", declarations: ["@Instantiated public let reader: Reader", tBuildsC, "@Instantiated public let api: any Api"]),
				seamFixtureType(named: "D", declarations: ["@Instantiated public let cBuilder: Instantiator<C>"]),
				seamFixtureType(named: "C", declarations: ["@Instantiated public let mark: Mark", "@Instantiated public let tBuilder: Instantiator<T>"]),
			],
			fulfiller: Self.liveApi(["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let shell: Shell"]),
			probe: DifferentialValueProbe(
				name: "which mark the api of each T holds",
				expression: """
				{ () -> [String] in
				    let root = Root()
				    let t = root.shell.tBuilder.instantiate()
				    let c = \(cOfT)
				    let tAgain = c.tBuilder.instantiate()
				    let cFromShell = root.shell.cBuilder.instantiate()
				    let tFromC = cFromShell.tBuilder.instantiate()
				    func mark(of t: T) -> Mark? { (t.api as! LiveApi).mark }
				    return ["\\(mark(of: t) == nil)", "\\(mark(of: tAgain) === c.mark)", "\\(mark(of: tFromC) === cFromShell.mark)", "\\(tFromC.reader.mark === cFromShell.mark)"]
				}()
				""",
			),
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenTwoTypesBuildLoopMembersWhoseHolesTheyNameApart() async throws {
		// The seam builds `A` and `B`, which each build `M` and `N`; `M` and `N` build `A` again through a builder, and each
		// builds `L` and `K`, whose holes sit beneath them and which build `M` again. `M`'s one function is called from `A`'s
		// body and from `B`'s, which name `M`'s payload apart (beside `N`'s, under `A`), and reads it under one name, which
		// every call passes.
		try await expectValuesEqualInlineBuild(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Leaf", declarations: ["@Instantiated public let api: any Api"]),
				seamFixtureType(named: "A", declarations: ["@Instantiated public let next0: M", "@Instantiated public let next1: N"]),
				seamFixtureType(named: "B", declarations: ["@Instantiated public let next0: M", "@Instantiated public let next1: N"]),
				seamFixtureType(named: "M", isFinalClass: true, declarations: ["@Instantiated public let next0: L", "@Instantiated public let next1: K", "@Instantiated public let parentFlowBuilder: Instantiator<A>"]),
				seamFixtureType(named: "N", declarations: ["@Instantiated public let next0: L", "@Instantiated public let next1: K", "@Instantiated public let parentFlowBuilder: Instantiator<A>"]),
				seamFixtureType(named: "L", declarations: ["@Instantiated public let leaf: Leaf", "@Instantiated public let parentFlowBuilder: Instantiator<M>"]),
				seamFixtureType(named: "K", declarations: ["@Instantiated public let leaf: Leaf", "@Instantiated public let parentFlowBuilder: Instantiator<M>"]),
				seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let next0: A", "@Instantiated public let next1: B"]),
			],
			fulfiller: Self.liveApi([]),
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home"]),
			probe: DifferentialValueProbe(
				name: "every leaf the loops build has an api, and each build of a screen is new",
				expression: """
				{ () -> [String] in
				    let home = Root().home
				    let aAgain = home.next0.next0.parentFlowBuilder.instantiate()
				    let mAgain = home.next1.next1.next0.parentFlowBuilder.instantiate()
				    let ms = [home.next0.next0, home.next1.next0, aAgain.next0, mAgain, mAgain.next1.parentFlowBuilder.instantiate()]
				    let leaves = ms.flatMap { [$0.next0.leaf, $0.next1.leaf] } + [home.next0.next1.next0.leaf, home.next1.next1.next1.leaf]
				    return leaves.map { "\\($0.api is LiveApi)" } + ms.indices.flatMap { i in ms.indices.map { j in "\\(ms[i] === ms[j])" } }
				}()
				""",
			),
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenLoopMemberTakingValueOnlyIfAvailableCallsMemberBeneathDeclarationOfItsWrapper() async throws {
		// The seam declares `tag` lazily and builds `A`, whose builder of `B` closes a loop: `B` builds `C`, which declares
		// `tag` lazily again and builds `B` again, and `B`'s reader and hole read `tag` only if available. `A`'s function takes
		// `tag` as the optional instance, so `B`'s function, called from `A`'s and beneath `C`'s wrapper, takes the optional
		// instance too, which `C`'s call reads of its wrapper.
		try await expectValuesEqualInlineBuild(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Reader", declarations: ["@Received(onlyIfAvailable: true) public let tag: Tag?"]),
				seamFixtureType(named: "A", declarations: ["@Instantiated public let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "B", declarations: ["@Instantiated public let reader: Reader", "@Instantiated public let api: any Api", "@Instantiated public let cBuilder: SendableInstantiator<C>", "@Instantiated public let aBuilder: Instantiator<A>"]),
				seamFixtureType(named: "C", declarations: ["@Instantiated public let tag: SendableLazilyInstantiated<Tag>", "@Instantiated public let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let tag: SendableLazilyInstantiated<Tag>", "@Instantiated public let aBuilder: Instantiator<A>"]),
			],
			fulfiller: Self.liveApi(["@Received(onlyIfAvailable: true) public let tag: Tag?"]),
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home"]),
			probe: DifferentialValueProbe(
				name: "each reader and api reads the tag nearest its build",
				expression: """
				{ () -> [String] in
				    let home = Root().home
				    let b = home.aBuilder.instantiate().bBuilder.instantiate()
				    let c = b.cBuilder.instantiate()
				    let bAgain = c.bBuilder.instantiate()
				    let tags: [Tag?] = [b.reader.tag, (b.api as! LiveApi).tag, bAgain.reader.tag, (bAgain.api as! LiveApi).tag, bAgain.aBuilder.instantiate().bBuilder.instantiate().reader.tag]
				    let known: [Tag] = [home.tag.instance, c.tag.instance]
				    return tags.map { tag in tag.map { tag in "\\(known.firstIndex { $0 === tag } ?? -1)" } ?? "nil" }
				}()
				""",
			),
		)
	}

	// MARK: Laps around a ring

	// Each test builds a ring a seam's place is on, walks several laps through every call that closes it, and pins which
	// declaration each read gets, beside the inline build's. Every lap reads the declaration nearest on its run-time route,
	// which the fold over (function, binding) that answers a place's re-entries assumes: a label a ring declares again is a
	// parameter of each member's function that reads it, never a capture, and each closing call passes the labels its own
	// scope binds.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillReadsNearestMarkOnEveryLap_whenThreeRingMembersEachDeclareOneMarkAndReceiveTheOthers() async throws {
		try await expectValuesEqualInlineBuild(
			feature: Self.ringOfThreeMarkingMembers,
			fulfiller: Self.liveApi(Self.ringMembers.map { "@Received public let mark\($0): Mark\($0)" }),
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hub: Hub"]),
			probe: DifferentialValueProbe(name: "which member’s mark each lap’s api reads", expression: #"""
			{ () -> [String] in
			    let hub = Root().hub
			    var out = [String]()
			    func owner(_ mark: AnyObject, _ hubMark: AnyObject, _ path: [(String, AnyObject)]) -> String {
			        for (index, element) in path.enumerated().reversed() where element.1 === mark { return "\(element.0)@\(index)" }
			        return mark === hubMark ? "hub" : "other"
			    }
			    func report(_ api: any Api, _ path: [(String, AnyObject)]) {
			        let live = api as! LiveApi
			        out.append(path.map(\.0).joined(separator: ">") + ": " + owner(live.markM0, hub.markM0, path) + " " + owner(live.markM1, hub.markM1, path) + " " + owner(live.markM2, hub.markM2, path))
			    }
			    func visitM0(_ m: M0, _ path: [(String, AnyObject)]) {
			        let p = path + [("M0", m.markM0 as AnyObject)]
			        report(m.api, p)
			        guard p.count < 4 else { return }
			        visitM1(m.m1Builder.instantiate(), p)
			        visitM2(m.m2Builder.instantiate(), p)
			    }
			    func visitM1(_ m: M1, _ path: [(String, AnyObject)]) {
			        let p = path + [("M1", m.markM1 as AnyObject)]
			        report(m.api, p)
			        guard p.count < 4 else { return }
			        visitM0(m.m0Builder.instantiate(), p)
			        visitM2(m.m2Builder.instantiate(), p)
			    }
			    func visitM2(_ m: M2, _ path: [(String, AnyObject)]) {
			        let p = path + [("M2", m.markM2 as AnyObject)]
			        report(m.api, p)
			        guard p.count < 4 else { return }
			        visitM0(m.m0Builder.instantiate(), p)
			        visitM1(m.m1Builder.instantiate(), p)
			    }
			    visitM0(hub.m0Builder.instantiate(), [])
			    return out
			}()
			"""#),
			expectedValues: """
			probe which member’s mark each lap’s api reads
			Array<String>
			  0: String "M0: M0@0 hub hub"
			  1: String "M0>M1: M0@0 M1@1 hub"
			  2: String "M0>M1>M0: M0@2 M1@1 hub"
			  3: String "M0>M1>M0>M1: M0@2 M1@3 hub"
			  4: String "M0>M1>M0>M2: M0@2 M1@1 M2@3"
			  5: String "M0>M1>M2: M0@0 M1@1 M2@2"
			  6: String "M0>M1>M2>M0: M0@3 M1@1 M2@2"
			  7: String "M0>M1>M2>M1: M0@0 M1@3 M2@2"
			  8: String "M0>M2: M0@0 hub M2@1"
			  9: String "M0>M2>M0: M0@2 hub M2@1"
			  10: String "M0>M2>M0>M1: M0@2 M1@3 M2@1"
			  11: String "M0>M2>M0>M2: M0@2 hub M2@3"
			  12: String "M0>M2>M1: M0@0 M1@2 M2@1"
			  13: String "M0>M2>M1>M0: M0@3 M1@2 M2@1"
			  14: String "M0>M2>M1>M2: M0@0 M1@2 M2@3"

			""",
		)
	}

	@Test(arguments: [3, 4])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillFirstReadsRingsDeclarationOnLapAfterChainOfRenames_whenEachRingMemberRenamesTheLabelBeforeIt(renameCount: Int) async throws {
		// The ring is R<n> > … > R1 > D > R<n>, where R<i> receives l<i+1> renamed from l<i> and D declares l1; the fill
		// reads l<n+1>. Each lap moves the declaration one label along the chain, so the lap after `renameCount` laps is the
		// first to read D's l1: the number of laps the fold answers for grows with the chain.
		let renamers = (1...renameCount).reversed().map { "R\($0)" }
		var feature = ["public protocol Api {}", seamFixtureType(named: "L", isFinalClass: true, declarations: [])]
		feature.append(seamFixtureType(named: "Hub", isSeam: true, declarations: (1...renameCount).map { "@Instantiated public let l\($0): L" } + ["@Instantiated public let \(renamers[0].lowercased())Builder: Instantiator<\(renamers[0])>"]))
		for (index, renamer) in renamers.enumerated() {
			let label = renameCount - index
			let next = index + 1 < renamers.count ? renamers[index + 1] : "D"
			feature.append(seamFixtureType(named: renamer, declarations: ["@Received(fulfilledByDependencyNamed: \"l\(label)\", ofType: L.self) public let l\(label + 1): L"] + (index == 0 ? ["@Instantiated public let api: any Api"] : []) + ["@Instantiated public let \(next.lowercased())Builder: Instantiator<\(next)>"]))
		}
		feature.append(seamFixtureType(named: "D", declarations: ["@Instantiated public let l1: L", "@Instantiated public let \(renamers[0].lowercased())Builder: Instantiator<\(renamers[0])>"]))
		let first = renamers[0]
		let walkToD = renamers.dropFirst().map { "\($0.lowercased())Builder" } + ["dBuilder"]
		try await expectValuesEqualInlineBuild(
			feature: feature,
			fulfiller: Self.liveApi(["@Received public let l\(renameCount + 1): L"]),
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hub: Hub"]),
			probe: DifferentialValueProbe(name: "whose l each lap’s api reads", expression: """
			{ () -> [String] in
			    let hub = Root().hub
			    var named: [(String, L)] = [\((1...renameCount).map { "(\"hub.l\($0)\", hub.l\($0))" }.joined(separator: ", "))]
			    var out = [String]()
			    var member = hub.\(first.lowercased())Builder.instantiate()
			    for lap in 1 ... \(renameCount + 2) {
			        let read = (member.api as! LiveApi).l\(renameCount + 1)
			        out.append("lap \\(lap): " + (named.first { $0.1 === read }?.0 ?? "other"))
			        let d = member\(walkToD.map { ".\($0).instantiate()" }.joined())
			        named.append(("D of lap \\(lap)", d.l1))
			        member = d.\(first.lowercased())Builder.instantiate()
			    }
			    return out
			}()
			"""),
			expectedValues: renameCount == 3 ? """
			probe whose l each lap’s api reads
			Array<String>
			  0: String "lap 1: hub.l3"
			  1: String "lap 2: hub.l2"
			  2: String "lap 3: hub.l1"
			  3: String "lap 4: D of lap 1"
			  4: String "lap 5: D of lap 2"

			""" : """
			probe whose l each lap’s api reads
			Array<String>
			  0: String "lap 1: hub.l4"
			  1: String "lap 2: hub.l3"
			  2: String "lap 3: hub.l2"
			  3: String "lap 4: hub.l1"
			  4: String "lap 5: D of lap 1"
			  5: String "lap 6: D of lap 2"

			""",
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesLabelRingDeclaresAgainAsParameterOfReadersFunction_whenReaderIsBuiltInsideRingMembersBody(readerIsOnRing: Bool) async throws {
		// X reads `l`, which B, on the ring, declares again. Off the ring X is A's child; on it, X builds B. Either way X's
		// function takes `l` as a parameter, never a capture of the scope it is declared in, so each lap reads the `l` of
		// the lap before.
		try await expectValuesEqualInlineBuild(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "L", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let l: L", "@Instantiated public let aBuilder: Instantiator<A>"]),
				seamFixtureType(named: "A", declarations: ["@Instantiated public let xBuilder: Instantiator<X>"] + (readerIsOnRing ? [] : ["@Instantiated public let bBuilder: Instantiator<B>"])),
				seamFixtureType(named: "X", declarations: ["@Received public let l: L", "@Instantiated public let api: any Api"] + (readerIsOnRing ? ["@Instantiated public let bBuilder: Instantiator<B>"] : [])),
				seamFixtureType(named: "B", declarations: ["@Instantiated public let l: L", "@Instantiated public let aBuilder: Instantiator<A>"]),
			],
			fulfiller: Self.liveApi(["@Received public let l: L"]),
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hub: Hub"]),
			probe: DifferentialValueProbe(name: "whose l each lap’s X and its api read", expression: """
			{ () -> [String] in
			    let hub = Root().hub
			    var named: [(String, L)] = [("hub", hub.l)]
			    var out = [String]()
			    var a = hub.aBuilder.instantiate()
			    for lap in 1 ... 4 {
			        let x = a.xBuilder.instantiate()
			        func owner(_ l: L) -> String { named.first { $0.1 === l }?.0 ?? "other" }
			        out.append("lap \\(lap): \\(owner(x.l)) \\(owner((x.api as! LiveApi).l))")
			        let b = \(readerIsOnRing ? "x" : "a").bBuilder.instantiate()
			        named.append(("B of lap \\(lap)", b.l))
			        a = b.aBuilder.instantiate()
			    }
			    return out
			}()
			"""),
			expectedFeatureFile: ("Feature.swift", readerIsOnRing ? """
			extension Hub {
			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
			        public let aBuilder: (L) -> __safeDI_ApiCarrier_A<__safeDI_Built>

			        public init(aBuilder: @escaping (L) -> __safeDI_ApiCarrier_A<__safeDI_Built>) {
			            self.aBuilder = aBuilder
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier_A<__safeDI_Built> {
			        public let xBuilder: (L) -> __safeDI_ApiCarrier_X<__safeDI_Built>

			        public init(xBuilder: @escaping (L) -> __safeDI_ApiCarrier_X<__safeDI_Built>) {
			            self.xBuilder = xBuilder
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier_X<__safeDI_Built> {
			        public let api: (Instantiator<B>) -> __safeDI_Built

			        public init(api: @escaping (Instantiator<B>) -> __safeDI_Built) {
			            self.api = api
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
			        let l = L()
			        let __safeDI_apiBuilder_aBuilder = __safeDI_apiBuilder.aBuilder(l)
			        @inline(never) func __safeDI_aBuilder(l: L) -> A {
			            let __safeDI_apiBuilder_xBuilder = __safeDI_apiBuilder_aBuilder.xBuilder(l)
			            let xBuilder = Instantiator<X> {
			                __safeDI_xBuilder(l: l, __safeDI_apiBuilder_xBuilder: __safeDI_apiBuilder_xBuilder)
			            }
			            return A(xBuilder: xBuilder)
			        }
			        @inline(never) func __safeDI_xBuilder(l: L, __safeDI_apiBuilder_xBuilder: __safeDI_ApiCarrier_X<any Api>) -> X {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            let api: any Api = __safeDI_apiBuilder_xBuilder.api(bBuilder)
			            return X(l: l, api: api, bBuilder: bBuilder)
			        }
			        @inline(never) func __safeDI_bBuilder() -> B {
			            let l = L()
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(l: l)
			            }
			            return B(l: l, aBuilder: aBuilder)
			        }
			        let aBuilder = Instantiator<A> {
			            __safeDI_aBuilder(l: l)
			        }
			        self.init(l: l, aBuilder: aBuilder)
			    }
			}

			extension Hub {
			    public enum __safeDI_Hub_A81E82AF600D9E71 {}
			}
			""" : """
			extension Hub {
			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
			        public let aBuilder: (L) -> __safeDI_ApiCarrier_A<__safeDI_Built>

			        public init(aBuilder: @escaping (L) -> __safeDI_ApiCarrier_A<__safeDI_Built>) {
			            self.aBuilder = aBuilder
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier_A<__safeDI_Built> {
			        public let xBuilder: (L, Instantiator<B>) -> __safeDI_ApiCarrier_X<__safeDI_Built>

			        public init(xBuilder: @escaping (L, Instantiator<B>) -> __safeDI_ApiCarrier_X<__safeDI_Built>) {
			            self.xBuilder = xBuilder
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ApiCarrier_X<__safeDI_Built> {
			        public let api: () -> __safeDI_Built

			        public init(api: @escaping () -> __safeDI_Built) {
			            self.api = api
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
			        let l = L()
			        let __safeDI_apiBuilder_aBuilder = __safeDI_apiBuilder.aBuilder(l)
			        @inline(never) func __safeDI_aBuilder(l: L) -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            let __safeDI_apiBuilder_xBuilder = __safeDI_apiBuilder_aBuilder.xBuilder(l, bBuilder)
			            let xBuilder = Instantiator<X> {
			                __safeDI_xBuilder(l: l, __safeDI_apiBuilder_xBuilder: __safeDI_apiBuilder_xBuilder)
			            }
			            return A(xBuilder: xBuilder, bBuilder: bBuilder)
			        }
			        @inline(never) func __safeDI_bBuilder() -> B {
			            let l = L()
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(l: l)
			            }
			            return B(l: l, aBuilder: aBuilder)
			        }
			        @inline(never) func __safeDI_xBuilder(l: L, __safeDI_apiBuilder_xBuilder: __safeDI_ApiCarrier_X<any Api>) -> X {
			            let api: any Api = __safeDI_apiBuilder_xBuilder.api()
			            return X(l: l, api: api)
			        }
			        let aBuilder = Instantiator<A> {
			            __safeDI_aBuilder(l: l)
			        }
			        self.init(l: l, aBuilder: aBuilder)
			    }
			}

			extension Hub {
			    public enum __safeDI_Hub_B1DF1D25EC5280B1 {}
			}
			"""),
			expectedValues: """
			probe whose l each lap’s X and its api read
			Array<String>
			  0: String "lap 1: hub hub"
			  1: String "lap 2: B of lap 1 B of lap 1"
			  2: String "lap 3: B of lap 2 B of lap 2"
			  3: String "lap 4: B of lap 3 B of lap 3"

			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_closingCallPassesItsOwnSidesDeclaration_whenRingMemberIsBuiltBeneathValueAndBeneathLazilyInstantiatedWrapper() async throws {
		// Leaf receives `theme` only if available; First declares it as a value, Second as a `LazilyInstantiated`, and Mid,
		// between each Leaf and its closing call, declares it again as a wrapper. Each side's Leaf has a function of its own,
		// and each closing call hands it the `theme` of its own Mid.
		try await expectValuesEqualInlineBuild(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Theme", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let first: First", "@Instantiated public let second: Second"]),
				seamFixtureType(named: "First", declarations: ["@Instantiated public let theme: Theme", "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				seamFixtureType(named: "Second", declarations: ["@Instantiated public let theme: LazilyInstantiated<Theme>", "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				seamFixtureType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) public let theme: Theme?", "@Instantiated public let midBuilder: Instantiator<Mid>", "@Instantiated public let api: any Api"]),
				seamFixtureType(named: "Mid", declarations: ["@Instantiated public let theme: LazilyInstantiated<Theme>", "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
			],
			fulfiller: Self.liveApi(["@Received(onlyIfAvailable: true) public let theme: Theme?"]),
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hub: Hub"]),
			probe: DifferentialValueProbe(name: "whose theme each lap’s Leaf and its api read", expression: """
			{ () -> [String] in
			    let hub = Root().hub
			    var out = [String]()
			    for (side, start, sideTheme) in [("First", hub.first.leafBuilder, hub.first.theme), ("Second", hub.second.leafBuilder, hub.second.theme.instance)] {
			        var named: [(String, Theme)] = [(side, sideTheme)]
			        var leaf = start.instantiate()
			        for lap in 1 ... 3 {
			            func owner(_ theme: Theme?) -> String { theme.map { theme in named.last { $0.1 === theme }?.0 ?? "other" } ?? "nil" }
			            out.append("\\(side) lap \\(lap): \\(owner(leaf.theme)) \\(owner((leaf.api as! LiveApi).theme))")
			            let mid = leaf.midBuilder.instantiate()
			            named.append(("Mid of lap \\(lap)", mid.theme.instance))
			            leaf = mid.leafBuilder.instantiate()
			        }
			    }
			    return out
			}()
			"""),
			expectedValues: """
			probe whose theme each lap’s Leaf and its api read
			Array<String>
			  0: String "First lap 1: First First"
			  1: String "First lap 2: Mid of lap 1 Mid of lap 1"
			  2: String "First lap 3: Mid of lap 2 Mid of lap 2"
			  3: String "Second lap 1: Second Second"
			  4: String "Second lap 2: Mid of lap 1 Mid of lap 1"
			  5: String "Second lap 3: Mid of lap 2 Mid of lap 2"

			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillReadsBothLabelsFromOneDeclarer_whenTwoWaysRoundRingEachDeclareBothLabels() async throws {
		// R receives l1 and l2, and A and B, the two ways round the ring, each declare both: on every route the fill reads
		// both of the nearest declarer, never one label of one way and the other of the other.
		try await expectValuesEqualInlineBuild(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "L", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let l1: L", "@Instantiated public let l2: L", "@Instantiated public let rBuilder: Instantiator<R>"]),
				seamFixtureType(named: "R", declarations: ["@Received public let l1: L", "@Received public let l2: L", "@Instantiated public let aBuilder: Instantiator<A>", "@Instantiated public let bBuilder: Instantiator<B>", "@Instantiated public let api: any Api"]),
				seamFixtureType(named: "A", declarations: ["@Instantiated public let l1: L", "@Instantiated public let l2: L", "@Instantiated public let rBuilder: Instantiator<R>"]),
				seamFixtureType(named: "B", declarations: ["@Instantiated public let l1: L", "@Instantiated public let l2: L", "@Instantiated public let rBuilder: Instantiator<R>"]),
			],
			fulfiller: Self.liveApi(["@Received public let l1: L", "@Received public let l2: L"]),
			root: seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hub: Hub"]),
			probe: DifferentialValueProbe(name: "whose l1 and l2 each route’s api reads", expression: """
			{ () -> [String] in
			    let hub = Root().hub
			    var out = [String]()
			    func visit(_ r: R, _ path: String, _ named: [(String, L, L)]) {
			        let live = r.api as! LiveApi
			        out.append("\\(path): \\(named.last { $0.1 === live.l1 }?.0 ?? "other") \\(named.last { $0.2 === live.l2 }?.0 ?? "other")")
			        guard named.count < 4 else { return }
			        let a = r.aBuilder.instantiate()
			        visit(a.rBuilder.instantiate(), path + ">A>R", named + [("A of lap \\(named.count)", a.l1, a.l2)])
			        let b = r.bBuilder.instantiate()
			        visit(b.rBuilder.instantiate(), path + ">B>R", named + [("B of lap \\(named.count)", b.l1, b.l2)])
			    }
			    visit(hub.rBuilder.instantiate(), "R", [("hub", hub.l1, hub.l2)])
			    return out
			}()
			"""),
			expectedValues: """
			probe whose l1 and l2 each route’s api reads
			Array<String>
			  0: String "R: hub hub"
			  1: String "R>A>R: A of lap 1 A of lap 1"
			  2: String "R>A>R>A>R: A of lap 2 A of lap 2"
			  3: String "R>A>R>A>R>A>R: A of lap 3 A of lap 3"
			  4: String "R>A>R>A>R>B>R: B of lap 3 B of lap 3"
			  5: String "R>A>R>B>R: B of lap 2 B of lap 2"
			  6: String "R>A>R>B>R>A>R: A of lap 3 A of lap 3"
			  7: String "R>A>R>B>R>B>R: B of lap 3 B of lap 3"
			  8: String "R>B>R: B of lap 1 B of lap 1"
			  9: String "R>B>R>A>R: A of lap 2 A of lap 2"
			  10: String "R>B>R>A>R>A>R: A of lap 3 A of lap 3"
			  11: String "R>B>R>A>R>B>R: B of lap 3 B of lap 3"
			  12: String "R>B>R>B>R: B of lap 2 B of lap 2"
			  13: String "R>B>R>B>R>A>R: A of lap 3 A of lap 3"
			  14: String "R>B>R>B>R>B>R: B of lap 3 B of lap 3"

			""",
		)
	}

	private var filesToDelete: [URL]
}
