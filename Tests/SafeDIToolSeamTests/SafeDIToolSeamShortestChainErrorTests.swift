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

/// How an error names a place of a library that several ways lead to: with the shortest chain, among equally short ones the
/// first in declaration order, and a remark that other ways exist. A library’s file lists each place once, so the
/// chain is read from the types when there is an error.
struct SafeDIToolSeamShortestChainErrorTests: ~Copyable {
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

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesShortestChainToUnfilledPlace_whenLongerWayLeadsThereToo(longerWayIsDeclaredFirst: Bool) async {
		await expectError(
			feature: Self.panelTypes(parents: ["A"]) + [Self.home(Self.ordered("@Instantiated let a: A", "@Instantiated let panel: Panel", inOrder: longerWayIsDeclaredFirst))],
			app: [],
		) { fixtures in
			Self.unfilledPlace(chain: "Root -> Home -> Panel, and other ways to the same place", in: fixtures)
		}
	}

	@Test(arguments: [["A", "B", "C", "D", "E", "F"], ["F", "E", "D", "C", "B", "A"], ["C", "F", "A", "E", "B", "D"], ["D", "B", "E", "A", "F", "C"]])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesFirstDeclaredChainToUnfilledPlace_whenSixWaysAreEquallyShort(typeNamesInDeclarationOrder: [String]) async {
		await expectError(
			feature: Self.panelTypes(parents: typeNamesInDeclarationOrder.sorted()) + [Self.home(typeNamesInDeclarationOrder.map { "@Instantiated let \($0.lowercased()): \($0)" })],
			app: [],
		) { fixtures in
			Self.unfilledPlace(chain: "Root -> Home -> \(typeNamesInDeclarationOrder[0]) -> Panel, and other ways to the same place", in: fixtures)
		}
	}

	/// A loop that leads from the place’s type back up the chain isn’t another way to the place.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesOnlyTheChainToUnfilledPlace_whenLoopLeadsBackUpTheOneWay() async {
		await expectError(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Panel", declarations: ["@Instantiated let api: any Api", "@Instantiated let aBuilder: Instantiator<A>"]),
				seamFixtureType(named: "A", declarations: ["@Instantiated let panel: Panel"]),
				Self.home(["@Instantiated let a: A"]),
			],
			app: [],
		) { fixtures in
			Self.unfilledPlace(chain: "Root -> Home -> A -> Panel", placeLine: 8, in: fixtures)
		}
	}

	/// `Middle`’s library type builds `Home` and passes its place up, so the chain crosses two libraries’ files.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesShortestChainToUnfilledPlace_whenMiddleLibraryPassesThePlaceUp(longerWayIsDeclaredFirst: Bool) async {
		await expectError(
			feature: Self.panelTypes(parents: ["A"]) + [Self.home(Self.ordered("@Instantiated let a: A", "@Instantiated let panel: Panel", inOrder: longerWayIsDeclaredFirst))],
			middle: [seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated let home: Home"])],
			app: [],
		) { fixtures in
			Self.unfilledPlace(chain: "Root -> Outer -> Home -> Panel, and other ways to the same place", rootLine: 10, in: fixtures)
		}
	}

	/// The two ways part in the middle library and `Home` has one way to the place.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesShortestChainToUnfilledPlace_whenMiddleLibraryBuildsTheLibraryTwice(longerWayIsDeclaredFirst: Bool) async {
		await expectError(
			feature: Self.panelTypes(parents: ["A"]) + [Self.home(["@Instantiated let a: A"])],
			middle: [
				seamFixtureType(named: "Left", declarations: ["@Instantiated let home: Home"]),
				seamFixtureType(named: "Outer", isSeam: true, declarations: Self.ordered("@Instantiated let left: Left", "@Instantiated let home: Home", inOrder: longerWayIsDeclaredFirst)),
			],
			app: [],
		) { fixtures in
			Self.unfilledPlace(chain: "Root -> Outer -> Home -> A -> Panel, and other ways to the same place", rootLine: 10, in: fixtures)
		}
	}

	/// The two places stand at different depths beneath `shellBuilder` and need the same repair, so they give one error.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesShortestChainOfClosedCycleOnce_whenPlacesReachTheDeclarationAtTwoDepths(longerWayIsDeclaredFirst: Bool) async {
		await expectError(
			feature: Self.panelTypes(parents: ["A"]) + [
				seamFixtureType(named: "Shell", declarations: Self.ordered("@Instantiated let a: A", "@Instantiated let panel: Panel", inOrder: longerWayIsDeclaredFirst)),
				Self.home(["@Instantiated let shellBuilder: Instantiator<Shell>"]),
			],
			app: [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let shellBuilder: Instantiator<Shell>"])],
		) { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: SafeDI cannot fill the builder for `Panel`’s `api: any Api` (`api` of `apiBuilder`) in `Home`’s dependency tree: `LiveApi`, which fills it, instantiates `shellBuilder: Instantiator<Shell>`, which `Home`’s tree is building where it builds `api` (Home -> shellBuilder -> Shell -> panel -> Panel -> api -> LiveApi -> shellBuilder, and other ways to the same place). Code generated outside module `Feature` cannot refer to the function `Home`’s initializer builds `Shell` with, and building it again would hand it other values than `Home`’s tree holds. Instantiate `Home` where `LiveApi` builds `Shell` (`@Instantiated let homeBuilder: Instantiator<Home>`), so the cycle re-enters through the initializer SafeDI generates for `Home`, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Home.swift"]):7:5: note: `Home` instantiates `shellBuilder: Instantiator<Shell>` here.
			"""
		}
	}

	/// The cycle closes on `panelBuilder` of either parent, so each parent’s declaration gets a note.
	@Test(arguments: [["A", "B"], ["B", "A"]])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_notesTheDeclarationOfEveryParent_whenCycleClosesThroughTwoParents(typeNamesInDeclarationOrder: [String]) async {
		let (first, second) = (typeNamesInDeclarationOrder[0], typeNamesInDeclarationOrder[1])
		await expectError(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Panel", declarations: ["@Instantiated let api: any Api"]),
				seamFixtureType(named: "A", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
				seamFixtureType(named: "B", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
				Self.home(typeNamesInDeclarationOrder.map { "@Instantiated let \($0.lowercased()): \($0)" }),
			],
			app: [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"])],
		) { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: SafeDI cannot fill the builder for `Panel`’s `api: any Api` (`api` of `apiBuilder`) in `Home`’s dependency tree: `LiveApi`, which fills it, instantiates `panelBuilder: Instantiator<Panel>`, which `Home`’s tree is building where it builds `api` (Home -> \(first.lowercased()) -> \(first) -> panelBuilder -> Panel -> api -> LiveApi -> panelBuilder, and other ways to the same place). Code generated outside module `Feature` cannot refer to the function `Home`’s initializer builds `Panel` with, and building it again would hand it other values than `Home`’s tree holds. Instantiate `Home` where `LiveApi` builds `Panel` (`@Instantiated let homeBuilder: Instantiator<Home>`), so the cycle re-enters through the initializer SafeDI generates for `Home`; declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies; or give `panelBuilder` on `LiveApi` another label, so the cycle closes at `api` itself.
			\(fixtures["Feature"]!["\(first).swift"]):7:5: note: `\(first)` instantiates `panelBuilder: Instantiator<Panel>` here.
			\(fixtures["Feature"]!["\(second).swift"]):7:5: note: `\(second)` instantiates `panelBuilder: Instantiator<Panel>` here.
			"""
		}
	}

	/// The library’s file tells of the way that comes first, and the fill closes a cycle on the other alone.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesTheWayTheCycleClosesOn_whenOnlyOneOfTwoWaysLeadsThroughTheDeclaration(closingWayIsDeclaredFirst: Bool) async {
		await expectError(
			feature: Self.panelTypes(parents: ["Shell"]) + [
				Self.home(Self.ordered("@Instantiated let shellBuilder: Instantiator<Shell>", "@Instantiated let panel: Panel", inOrder: closingWayIsDeclaredFirst)),
			],
			app: [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let shellBuilder: Instantiator<Shell>"])],
		) { fixtures in
			"""
			\(Self.closedCycle(on: "shellBuilder", building: "Shell", chain: "Home -> shellBuilder -> Shell -> panel -> Panel -> api -> LiveApi -> shellBuilder, and other ways to the same place", in: fixtures))
			\(fixtures["Feature"]!["Home.swift"]):\(closingWayIsDeclaredFirst ? 8 : 9):5: note: `Home` instantiates `shellBuilder: Instantiator<Shell>` here.
			"""
		}
	}

	/// Two places of one type, whose fills close a cycle on the same declaration, on the way the library’s file doesn’t list.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesTheWayTheCycleClosesOnForEachPlace_whenTwoFillsBuildTheDeclarationAgain(closingWayIsDeclaredFirst: Bool) async {
		let shellBuilder = "@Instantiated let shellBuilder: Instantiator<Shell>"
		await expectError(
			feature: [
				"public protocol Api {}",
				"public protocol Log {}",
				seamFixtureType(named: "Panel", declarations: ["@Instantiated let api: any Api", "@Instantiated let log: any Log"]),
				seamFixtureType(named: "Shell", declarations: ["@Instantiated let panel: Panel"]),
				Self.home(Self.ordered(shellBuilder, "@Instantiated let panel: Panel", inOrder: closingWayIsDeclaredFirst)),
			],
			app: ["Api", "Log"].map { SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Live\($0)", fulfilling: $0, declarations: [shellBuilder]) },
		) { fixtures in
			["Api", "Log"].map { protocolName in
				"""
				\(Self.closedCycle(on: "shellBuilder", building: "Shell", ofPlaceFor: protocolName, chain: "Home -> shellBuilder -> Shell -> panel -> Panel -> \(protocolName.lowercased()) -> Live\(protocolName) -> shellBuilder, and other ways to the same place", in: fixtures))
				\(fixtures["Feature"]!["Home.swift"]):\(closingWayIsDeclaredFirst ? 8 : 9):5: note: `Home` instantiates `shellBuilder: Instantiator<Shell>` here.
				"""
			}.joined(separator: "\n")
		}
	}

	/// The fill builds again what stands above the place on one way alone, a lazily instantiated property.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesTheWayTheCycleClosesOn_whenOnlyOneOfTwoWaysLeadsThroughTheDeclarationTheFillBuildsLazily(closingWayIsDeclaredFirst: Bool) async {
		await expectError(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Panel", declarations: ["@Instantiated let api: any Api"]),
				seamFixtureType(named: "Shell", declarations: ["@Instantiated let lazyPanel: LazilyInstantiated<Panel>"]),
				Self.home(Self.ordered("@Instantiated let shell: Shell", "@Instantiated let panel: Panel", inOrder: closingWayIsDeclaredFirst)),
			],
			app: [
				seamFixtureType(named: "Step", declarations: ["@Instantiated let lazyPanel: LazilyInstantiated<Panel>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let stepBuilder: Instantiator<Step>"]),
			],
		) { fixtures in
			"""
			\(fixtures["App"]!["Step.swift"]):9:5: error: SafeDI cannot fill the builder for `Panel`’s `api: any Api` (`api` of `apiBuilder`) in `Home`’s dependency tree: `Step`, beneath `LiveApi`, which fills it, instantiates `lazyPanel: LazilyInstantiated<Panel>`, which `Home`’s tree is building where it builds `api` (Home -> shell -> Shell -> lazyPanel -> Panel -> api -> LiveApi -> stepBuilder -> Step -> lazyPanel, and other ways to the same place). Code generated outside module `Feature` cannot refer to the function `Home`’s initializer builds `Panel` with, and building it again would hand it other values than `Home`’s tree holds. Instantiate `Home` where `Step` builds `Panel` (`@Instantiated let homeBuilder: Instantiator<Home>`), so the cycle re-enters through the initializer SafeDI generates for `Home`; declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies; or give `lazyPanel` on `Step` another label, so the cycle closes at `api` itself.
			\(fixtures["Feature"]!["Shell.swift"]):7:5: note: `Shell` instantiates `lazyPanel: LazilyInstantiated<Panel>` here.
			"""
		}
	}

	/// `Home` reaches `Extra` first through `A`, which `Extra` builds again on the way to the place, so the chain goes through `B`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesWayThatBuildsNothingTwice_whenTheNearestWayToTheDeclarationLeadsBackOnItself() async {
		await expectError(
			feature: Self.panelTypes(parents: []) + [
				seamFixtureType(named: "A", declarations: ["@Instantiated let panel: Panel", "@Instantiated let extraBuilder: Instantiator<Extra>"]),
				seamFixtureType(named: "B", declarations: ["@Instantiated let extraBuilder: Instantiator<Extra>"]),
				seamFixtureType(named: "Extra", declarations: ["@Instantiated let a: A"]),
				Self.home(["@Instantiated let a: A", "@Instantiated let b: B"]),
			],
			app: [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let extraBuilder: Instantiator<Extra>"])],
		) { fixtures in
			"""
			\(Self.closedCycle(on: "extraBuilder", building: "Extra", chain: "Home -> b -> B -> extraBuilder -> Extra -> a -> A -> panel -> Panel -> api -> LiveApi -> extraBuilder, and other ways to the same place", in: fixtures))
			\(fixtures["Feature"]!["B.swift"]):7:5: note: `B` instantiates `extraBuilder: Instantiator<Extra>` here.
			"""
		}
	}

	/// `Panel` itself builds `Extra`, which stands above the place on no way: only the `panel` that `Extra` builds does.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesOnlyTheDeclarationAboveThePlace_whenTheFillBuildsWhatThePlacesTypeBuildsToo() async {
		await expectError(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Panel", declarations: ["@Instantiated let api: any Api", "@Instantiated let extraBuilder: Instantiator<Extra>"]),
				seamFixtureType(named: "Extra", declarations: ["@Instantiated let panel: Panel"]),
				Self.home(["@Instantiated let panel: Panel"]),
			],
			app: [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let extraBuilder: Instantiator<Extra>"])],
		) { fixtures in
			"""
			\(fixtures["Feature"]!["Extra.swift"]):7:5: error: SafeDI cannot fill the builder for `Panel`’s `api: any Api` (`api` of `apiBuilder`) in `Home`’s dependency tree: `Extra`, beneath `LiveApi`, which fills it, instantiates `panel: Panel`, which `Home`’s tree is building where it builds `api` (Home -> panel -> Panel -> api -> LiveApi -> extraBuilder -> Extra -> panel). Code generated outside module `Feature` cannot refer to the function `Home`’s initializer builds `Panel` with, and building it again would hand it other values than `Home`’s tree holds. Instantiate `Home` where `Extra` builds `Panel` (`@Instantiated let homeBuilder: Instantiator<Home>`), so the cycle re-enters through the initializer SafeDI generates for `Home`; declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies; or give `panel` on `Extra` another label, so the cycle closes at `api` itself.
			\(fixtures["Feature"]!["Home.swift"]):7:5: note: `Home` instantiates `panel: Panel` here.
			"""
		}
	}

	/// `Middle` fills `Home`’s place with a type that has a place of its own, so the ways to that place part inside `Home`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesShortestChainToUnfilledPlace_whenItStandsInWhatAMiddleLibraryFillsAPlaceWith(longerWayIsDeclaredFirst: Bool) async {
		await expectError(
			feature: Self.panelTypes(parents: ["A"]) + [Self.home(Self.ordered("@Instantiated let a: A", "@Instantiated let panel: Panel", inOrder: longerWayIsDeclaredFirst))],
			middle: [
				"public protocol Deep {}",
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let deep: any Deep"]),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated let home: Home"]),
			],
			app: [],
		) { fixtures in
			"""
			\(fixtures["App"]!["Root.swift"]):10:5: error: No @Instantiable type or extension that module `App` can see fulfills `Deep`, which @Instantiated property `deep: any Deep` instantiates in chain: Root -> Outer -> Home -> Panel -> LiveApi, and other ways to the same place. `Outer` generates its dependency tree in module `Middle`, which cannot see one either, so the initializer SafeDI generated for it takes `deepBuilder`, whose member `deep` builds `deep`, and the root `Root` must fill it. Decorate `Deep`, or an extension of it, with @Instantiable; list `Deep` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it; or, if such a declaration is in another module, make that module one SafeDI reads for this target: add its target to this target’s `dependencies` in `Package.swift`, declare that module with `safedi_swift_library` (or a `safedi_compile` rule) and list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, or give its target `SafeDI.preCompileScript` and list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist.
			\(fixtures["Middle"]!["LiveApi.swift"]):9:5: note: `LiveApi` instantiates `deep: any Deep` here.
			"""
		}
	}

	// MARK: Shapes

	/// `Panel`, whose place for an `Api` no type of the library fulfills, and `parents`, which each build it.
	private static func panelTypes(parents: [String]) -> [String] {
		[
			"public protocol Api {}",
			seamFixtureType(named: "Panel", declarations: ["@Instantiated let api: any Api"]),
		] + parents.map { seamFixtureType(named: $0, declarations: ["@Instantiated let panel: Panel"]) }
	}

	private static func home(_ declarations: [String]) -> String {
		seamFixtureType(named: "Home", isSeam: true, declarations: declarations)
	}

	private static func ordered(_ first: String, _ second: String, inOrder: Bool) -> [String] {
		inOrder ? [first, second] : [second, first]
	}

	/// The error for the app's fill of `Panel`’s place for a `protocolName`, which builds `type` again as `label`, a property on
	/// `chain`.
	private static func closedCycle(on label: String, building type: String, ofPlaceFor protocolName: String = "Api", chain: String, in fixtures: [String: FixturePaths]) -> String {
		let place = protocolName.lowercased()
		return "\(fixtures["App"]!["Live\(protocolName).swift"]):9:5: error: SafeDI cannot fill the builder for `Panel`’s `\(place): any \(protocolName)` (`\(place)` of `\(place)Builder`) in `Home`’s dependency tree: `Live\(protocolName)`, which fills it, instantiates `\(label): Instantiator<\(type)>`, which `Home`’s tree is building where it builds `\(place)` (\(chain)). Code generated outside module `Feature` cannot refer to the function `Home`’s initializer builds `\(type)` with, and building it again would hand it other values than `Home`’s tree holds. Instantiate `Home` where `Live\(protocolName)` builds `\(type)` (`@Instantiated let homeBuilder: Instantiator<Home>`), so the cycle re-enters through the initializer SafeDI generates for `Home`, or declare an @Instantiable type that fulfills `\(protocolName)` in module `Feature` or a module it lists among its SafeDI dependencies."
	}

	/// The error for a root that leaves `Panel`’s place unfilled, which names the place by `chain`.
	private static func unfilledPlace(chain: String, rootLine: Int = 9, placeLine: Int = 7, in fixtures: [String: FixturePaths]) -> String {
		"""
		\(fixtures["App"]!["Root.swift"]):\(rootLine):5: error: No @Instantiable type or extension that module `App` can see fulfills `Api`, which @Instantiated property `api: any Api` instantiates in chain: \(chain). `Home` generates its dependency tree in module `Feature`, which cannot see one either, so the initializer SafeDI generated for it takes `apiBuilder`, whose member `api` builds `api`, and the root `Root` must fill it. Decorate `Api`, or an extension of it, with @Instantiable; list `Api` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it; or, if such a declaration is in another module, make that module one SafeDI reads for this target: add its target to this target’s `dependencies` in `Package.swift`, declare that module with `safedi_swift_library` (or a `safedi_compile` rule) and list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, or give its target `SafeDI.preCompileScript` and list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist.
		\(fixtures["Feature"]!["Panel.swift"]):\(placeLine):5: note: `Panel` instantiates `api: any Api` here.
		"""
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `App`, whose `Root` builds the library type of `middle`, or of `feature` where there is none, to fail with
	/// `diagnostics`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectError(feature: [String], middle: [String] = [], app: [String], diagnostics: (_ fixtures: [String: FixturePaths]) -> String) async {
		let imports = middle.isEmpty ? "import Feature\n\n" : "import Feature\nimport Middle\n\n"
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: [middle.isEmpty ? "@Instantiated let home: Home" : "@Instantiated let outer: Outer"])
		let modules = [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature)]
			+ (middle.isEmpty ? [] : [ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: middle.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"])])
			+ [ModuleFixture(name: "App", packageName: "Other", swiftFileContent: (app + [root]).map { imports + $0 }, dependencies: middle.isEmpty ? ["Feature"] : ["Feature", "Middle"])]
		var files = [URL]()
		defer { filesToDelete += files }
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: diagnostics) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &files)
		}
	}
}
