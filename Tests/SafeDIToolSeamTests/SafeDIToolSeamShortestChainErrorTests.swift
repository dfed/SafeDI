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

	/// The type that closes the cycle stands several types beneath the fill, by a longer way and a shorter one.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesEveryTypeOnTheShortestWayFromTheFill_whenTheCycleClosesSeveralTypesBeneathIt(longerWayIsDeclaredFirst: Bool) async {
		await expectError(
			feature: Self.panelTypes(parents: ["Shell"]) + [Self.home(["@Instantiated let shell: Shell"])],
			app: [
				seamFixtureType(named: "Closer", declarations: ["@Instantiated let shell: Shell"]),
				seamFixtureType(named: "Near", declarations: ["@Instantiated let closerBuilder: Instantiator<Closer>"]),
				seamFixtureType(named: "Far", declarations: ["@Instantiated let near: Near"]),
				seamFixtureType(named: "Step", declarations: Self.ordered("@Instantiated let far: Far", "@Instantiated let near: Near", inOrder: longerWayIsDeclaredFirst)),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let step: Step"]),
			],
		) { fixtures in
			"""
			\(Self.closedCycle(byType: "Closer", chainToPlace: "Home -> shell -> Shell -> panel -> Panel", chainBeneathFill: "step -> Step -> near -> Near -> closerBuilder -> Closer", on: "shell", building: "Shell", in: fixtures))
			\(Self.noteOfDeclaration(on: "shell", building: "Shell", byType: "Home", in: fixtures))
			"""
		}
	}

	/// Each type beneath the fill builds another type of the one way to the place again, and the errors name the ways to the
	/// first 20 of them whole.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_saysThatTypesAreLeftOut_whenMoreTypesBeneathTheFillCloseCyclesThanAreSearched() async {
		// Of two digits each, so that the order of the files is the order declared.
		let numbers = 10...30
		await expectError(
			feature: Self.panelTypes(parents: []) + [Self.home(["@Instantiated let link10: Link10"])] + numbers.map { number in
				seamFixtureType(named: "Link\(number)", declarations: [number < 30 ? "@Instantiated let link\(number + 1): Link\(number + 1)" : "@Instantiated let panel: Panel"])
			},
			app: numbers.map { seamFixtureType(named: "Closer\($0)", declarations: ["@Instantiated let link\($0): Link\($0)"]) } + [
				seamFixtureType(named: "Step", declarations: numbers.map { "@Instantiated let closer\($0)Builder: Instantiator<Closer\($0)>" }),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let step: Step"]),
			],
		) { fixtures in
			let chainToPlace = "Home -> " + numbers.map { "link\($0) -> Link\($0)" }.joined(separator: " -> ") + " -> panel -> Panel"
			return numbers.map { number in
				let beneathFill = number < 30 ? "step -> Step" : "…"
				return """
				\(Self.closedCycle(byType: "Closer\(number)", chainToPlace: chainToPlace, chainBeneathFill: "\(beneathFill) -> closer\(number)Builder -> Closer\(number)", on: "link\(number)", building: "Link\(number)", in: fixtures))
				\(Self.noteOfDeclaration(on: "link\(number)", building: "Link\(number)", byType: number > 10 ? "Link\(number - 1)" : "Home", in: fixtures))
				"""
			}.joined(separator: "\n")
		}
	}

	/// Each of 22 fills closes a cycle two types beneath it, and the errors printed first name their ways whole, whether the
	/// fills' names sort like their closers' files or the other way round.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesTypesOutOnlyOfTheLastErrors_whenManyFillsCloseACycleBeneathThem(fillNamesAreReversed: Bool) async {
		let numbers = 10..<32
		func place(_ number: Int) -> String {
			"Api\(fillNamesAreReversed ? 41 - number : number)"
		}
		let shell = "@Instantiated let shell: Shell"
		await expectError(
			feature: numbers.map { "public protocol Api\($0) {}" } + [
				seamFixtureType(named: "Board", declarations: numbers.map { "@Instantiated let api\($0): any Api\($0)" }),
				seamFixtureType(named: "Shell", declarations: ["@Instantiated let board: Board"]),
				Self.home([shell]),
			],
			app: numbers.flatMap { number in
				[
					seamFixtureType(named: "Closer\(number)", declarations: [shell]),
					seamFixtureType(named: "Step\(number)", declarations: ["@Instantiated let closer\(number)Builder: Instantiator<Closer\(number)>"]),
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Live\(place(number))", fulfilling: place(number), declarations: ["@Instantiated let step\(number): Step\(number)"]),
				]
			},
		) { fixtures in
			numbers.map { number in
				let beneathFill = number < 30 ? "step\(number) -> Step\(number)" : "…"
				return """
				\(Self.closedCycle(byType: "Closer\(number)", at: "Board", ofPlaceFor: place(number), chainToPlace: "Home -> shell -> Shell -> board -> Board", chainBeneathFill: "\(beneathFill) -> closer\(number)Builder -> Closer\(number)", on: "shell", building: "Shell", in: fixtures))
				\(Self.noteOfDeclaration(on: "shell", building: "Shell", byType: "Home", in: fixtures))
				"""
			}.joined(separator: "\n")
		}
	}

	/// `Panel`’s place is one in each of the two scope enums, as `Plain` builds `Panel` outside a `@Sendable` function and
	/// `Handed` inside one. The error names the place of the enum that the way the cycle closes on leads through.
	@Test(arguments: [("Plain", "Instantiator", "apiBuilder"), ("Handed", "SendableInstantiator", "apiSendableBuilder")], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesThePlaceThatTheClosedWayLeadsTo_whenPlainAndSendableBuildersLeadToTheSameProperty(closed: (parent: String, instantiator: String, builderLabel: String), sendableWayIsDeclaredFirst: Bool) async {
		let (parent, label) = (closed.parent, closed.parent.lowercased())
		await expectError(
			feature: Self.panelTypes(parents: []) + [
				seamFixtureType(named: "Plain", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
				seamFixtureType(named: "Handed", declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"]),
				Self.home(Self.ordered("@Instantiated let handed: Handed", "@Instantiated let plain: Plain", inOrder: sendableWayIsDeclaredFirst)),
			],
			app: [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let \(label)Builder: Instantiator<\(parent)>"])],
		) { fixtures in
			let declaration = "\(fixtures["Feature"]!["\(parent).swift"]):7:5"
			return """
			\(declaration): error: SafeDI cannot fill the builder for `Panel`’s `api: any Api` (`api` of `\(closed.builderLabel)`) in `Home`’s dependency tree: `\(parent)`, beneath `LiveApi`, which fills it, instantiates `panelBuilder: \(closed.instantiator)<Panel>`, which `Home`’s tree is building where it builds `api` (Home -> \(label) -> \(parent) -> panelBuilder -> Panel -> api -> LiveApi -> \(label)Builder -> \(parent) -> panelBuilder, and other ways to the same place). Code generated outside module `Feature` cannot refer to the function `Home`’s initializer builds `Panel` with, and building it again would hand it other values than `Home`’s tree holds. Instantiate `Home` where `\(parent)` builds `Panel` (`@Instantiated let homeBuilder: Instantiator<Home>`), so the cycle re-enters through the initializer SafeDI generates for `Home`; declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies; or give `panelBuilder` on `\(parent)` another label, so the cycle closes at `api` itself.
			\(declaration): note: `\(parent)` instantiates `panelBuilder: \(closed.instantiator)<Panel>` here.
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

	/// The two properties build one type by one chain of types, and still are two ways.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_tellsOfOtherWaysToUnfilledPlace_whenOneTypeBuildsAnotherTwice() async {
		await expectError(
			feature: Self.panelTypes(parents: []) + [Self.home(["@Instantiated let first: Panel", "@Instantiated let second: Panel"])],
			app: [],
		) { fixtures in
			Self.unfilledPlace(chain: "Root -> Home -> Panel, and other ways to the same place", in: fixtures)
		}
	}

	/// `Panel`’s place has two ways and `Footer`’s one, in one library.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_tellsOfOtherWaysOnlyForThePlaceThatHasThem_whenLibraryLeavesTwoPlacesUnfilled(footerIsDeclaredFirst: Bool) async {
		let footer = "@Instantiated let footer: Footer"
		let panels = ["@Instantiated let a: A", "@Instantiated let b: B"]
		await expectError(
			feature: Self.panelTypes(parents: ["A", "B"]) + [
				seamFixtureType(named: "Footer", declarations: ["@Instantiated let api: any Api"]),
				Self.home(footerIsDeclaredFirst ? [footer] + panels : panels + [footer]),
			],
			app: [],
		) { fixtures in
			"""
			\(Self.unfilledPlace(chain: "Root -> Home -> A -> Panel, and other ways to the same place", in: fixtures))
			\(Self.unfilledPlace(ofType: "Footer", chain: "Root -> Home -> Footer", in: fixtures))
			"""
		}
	}

	/// Each way from `Extra` through `A` builds `a` again, so the one through `A`’s own `extraBuilder` goes on through `C`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_notesTheDeclarationOfEveryParent_whenOneParentsWayHasToLeaveTheShortestOne() async {
		await expectError(
			feature: Self.panelTypes(parents: ["D"]) + [
				seamFixtureType(named: "A", declarations: ["@Instantiated let panel: Panel", "@Instantiated let extraBuilder: Instantiator<Extra>"]),
				seamFixtureType(named: "B", declarations: ["@Instantiated let extraBuilder: Instantiator<Extra>"]),
				seamFixtureType(named: "C", declarations: ["@Instantiated let d: D"]),
				seamFixtureType(named: "Extra", declarations: ["@Instantiated let a: A", "@Instantiated let c: C"]),
				Self.home(["@Instantiated let b: B", "@Instantiated let a: A"]),
			],
			app: [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let extraBuilder: Instantiator<Extra>"])],
		) { fixtures in
			"""
			\(Self.closedCycle(on: "extraBuilder", building: "Extra", chain: "Home -> b -> B -> extraBuilder -> Extra -> a -> A -> panel -> Panel -> api -> LiveApi -> extraBuilder, and other ways to the same place", in: fixtures))
			\(fixtures["Feature"]!["B.swift"]):7:5: note: `B` instantiates `extraBuilder: Instantiator<Extra>` here.
			\(fixtures["Feature"]!["A.swift"]):9:5: note: `A` instantiates `extraBuilder: Instantiator<Extra>` here.
			"""
		}
	}

	/// The way through `Extra` builds `A` twice, by two labels, and `Panel` also stands beneath the first.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_tellsOfOtherWays_whenTheWayTheCycleClosesOnLeavesALoopThatAnotherWaySkips(reversed: Bool) async {
		await expectError(
			feature: Self.panelTypes(parents: []) + [
				seamFixtureType(named: "A", declarations: Self.ordered("@Instantiated let panel: Panel", "@Instantiated let extraBuilder: Instantiator<Extra>", inOrder: !reversed)),
				seamFixtureType(named: "Extra", declarations: ["@Instantiated let otherBuilder: Instantiator<A>"]),
				Self.home(["@Instantiated let a: A"]),
			],
			app: [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let extraBuilder: Instantiator<Extra>"])],
		) { fixtures in
			"""
			\(Self.closedCycle(on: "extraBuilder", building: "Extra", chain: "Home -> a -> A -> extraBuilder -> Extra -> otherBuilder -> A -> panel -> Panel -> api -> LiveApi -> extraBuilder, and other ways to the same place", in: fixtures))
			\(fixtures["Feature"]!["A.swift"]):\(reversed ? 8 : 9):5: note: `A` instantiates `extraBuilder: Instantiator<Extra>` here.
			"""
		}
	}

	/// The way builds `Panel`, whose place it is, twice, and nothing else leads there.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_tellsOfNoOtherWay_whenTheWayTheCycleClosesOnOnlyLeadsBackToThePlacesType() async {
		await expectError(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Panel", declarations: ["@Instantiated let api: any Api", "@Instantiated let extraBuilder: Instantiator<Extra>"]),
				seamFixtureType(named: "Extra", declarations: ["@Instantiated let otherBuilder: Instantiator<Panel>"]),
				Self.home(["@Instantiated let panel: Panel"]),
			],
			app: [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let extraBuilder: Instantiator<Extra>"])],
		) { fixtures in
			"""
			\(Self.closedCycle(on: "extraBuilder", building: "Extra", chain: "Home -> panel -> Panel -> extraBuilder -> Extra -> otherBuilder -> Panel -> api -> LiveApi -> extraBuilder", in: fixtures))
			\(fixtures["Feature"]!["Panel.swift"]):9:5: note: `Panel` instantiates `extraBuilder: Instantiator<Extra>` here.
			"""
		}
	}

	/// `Home` calls `Inner`, a library of its own, whose tree builds `Extra` by the same label.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_notesOnlyDeclarationsOfThePlacesOwnLibrary_whenLibraryItCallsDeclaresTheSame() async {
		await expectError(
			feature: Self.panelTypes(parents: ["Extra"]) + [
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated let extraBuilder: Instantiator<Extra>"]),
				Self.home(["@Instantiated let extraBuilder: Instantiator<Extra>", "@Instantiated let inner: Inner"]),
			],
			app: [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let extraBuilder: Instantiator<Extra>"])],
		) { fixtures in
			"""
			\(Self.closedCycle(on: "extraBuilder", building: "Extra", chain: "Home -> extraBuilder -> Extra -> panel -> Panel -> api -> LiveApi -> extraBuilder", in: fixtures))
			\(fixtures["Feature"]!["Home.swift"]):8:5: note: `Home` instantiates `extraBuilder: Instantiator<Extra>` here.
			\(Self.closedCycle(inTreeOf: "Inner", builderLabel: "apiBuilder_extraBuilder_panel_", on: "extraBuilder", building: "Extra", chain: "Inner -> extraBuilder -> Extra -> panel -> Panel -> api -> LiveApi -> extraBuilder", in: fixtures))
			\(fixtures["Feature"]!["Inner.swift"]):7:5: note: `Inner` instantiates `extraBuilder: Instantiator<Extra>` here.
			"""
		}
	}

	/// Each parent takes a note of its own up to twenty, the nearest first, and the last note counts the others.
	@Test(arguments: [(20, ""), (21, ", and 1 more place instantiates it"), (22, ", and 2 more places instantiate it")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_notesTwentyParentsAndCountsTheOthers_whenTheCycleClosesThroughManyParents(parentCount: Int, more: String) async {
		await expectError(
			feature: Self.panelTypes(parents: []) + [seamFixtureType(named: "Extra", declarations: ["@Instantiated let panel: Panel"])]
				+ (0..<parentCount).map { seamFixtureType(named: "Parent\($0)", declarations: ["@Instantiated let extraBuilder: Instantiator<Extra>"]) }
				+ [Self.home((0..<parentCount).map { "@Instantiated let parent\($0): Parent\($0)" })],
			app: [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let extraBuilder: Instantiator<Extra>"])],
		) { fixtures in
			let notes = (0..<20).map { index in
				"\(fixtures["Feature"]!["Parent\(index).swift"]):7:5: note: `Parent\(index)` instantiates `extraBuilder: Instantiator<Extra>` here\(index == 19 ? more : "")."
			}
			return ([Self.closedCycle(on: "extraBuilder", building: "Extra", chain: "Home -> parent0 -> Parent0 -> extraBuilder -> Extra -> panel -> Panel -> api -> LiveApi -> extraBuilder, and other ways to the same place", in: fixtures)] + notes).joined(separator: "\n")
		}
	}

	/// The parents of the loop stand nearer to the library than `Later`, and only `Panel`’s own loop leads to them.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_notesOnlyParentsAboveThePlace_whenItsOwnLoopLeadsToMoreThanAreAskedAbout() async {
		let parentCount = 50
		await expectError(
			feature: Self.panelTypes(parents: []) + [
				seamFixtureType(named: "Looping", declarations: ["@Instantiated let panel: Panel"] + (0..<parentCount).map { "@Instantiated let parent\($0): Parent\($0)" }),
				seamFixtureType(named: "Extra", declarations: ["@Instantiated let loopingBuilder: Instantiator<Looping>"]),
				seamFixtureType(named: "Early", declarations: ["@Instantiated let middle: Middling"]),
				seamFixtureType(named: "Middling", declarations: ["@Instantiated let later: Later"]),
				seamFixtureType(named: "Later", declarations: ["@Instantiated let extraBuilder: Instantiator<Extra>"]),
				Self.home(["@Instantiated let loopingBuilder: Instantiator<Looping>", "@Instantiated let extraBuilder: Instantiator<Extra>", "@Instantiated let early: Early"]),
			] + (0..<parentCount).map { seamFixtureType(named: "Parent\($0)", declarations: ["@Instantiated let extraBuilder: Instantiator<Extra>"]) },
			app: [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let extraBuilder: Instantiator<Extra>"])],
		) { fixtures in
			"""
			\(Self.closedCycle(on: "extraBuilder", building: "Extra", chain: "Home -> extraBuilder -> Extra -> loopingBuilder -> Looping -> panel -> Panel -> api -> LiveApi -> extraBuilder, and other ways to the same place", in: fixtures))
			\(fixtures["Feature"]!["Home.swift"]):10:5: note: `Home` instantiates `extraBuilder: Instantiator<Extra>` here.
			\(fixtures["Feature"]!["Later.swift"]):7:5: note: `Later` instantiates `extraBuilder: Instantiator<Extra>` here.
			"""
		}
	}

	/// The nearest way to the declaration and the shortest one on from it both lead through `b` or `a`, so neither can keep
	/// clear of the other, and the error names the way the library lists.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_tellsOfOtherWays_whenBothPartsOfTheClosedWayHaveToGiveWay() async {
		await expectError(
			feature: Self.panelTypes(parents: ["C2"]) + [
				seamFixtureType(named: "A", declarations: ["@Instantiated let dBuilder: Instantiator<D>", "@Instantiated let b: B", "@Instantiated let c1: C1"]),
				seamFixtureType(named: "B", declarations: ["@Instantiated let dBuilder: Instantiator<D>", "@Instantiated let panel: Panel"]),
				seamFixtureType(named: "C1", declarations: ["@Instantiated let c2: C2"]),
				seamFixtureType(named: "D", declarations: ["@Instantiated let a: A"]),
				seamFixtureType(named: "M", declarations: ["@Instantiated let b: B"]),
				Self.home(["@Instantiated let m: M", "@Instantiated let a: A"]),
			],
			app: [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let dBuilder: Instantiator<D>"])],
		) { fixtures in
			"""
			\(Self.closedCycle(on: "dBuilder", building: "D", chain: "Home -> m -> M -> b -> B -> dBuilder -> D -> a -> A -> c1 -> C1 -> c2 -> C2 -> panel -> Panel -> api -> LiveApi -> dBuilder, and other ways to the same place", in: fixtures))
			\(fixtures["Feature"]!["B.swift"]):8:5: note: `B` instantiates `dBuilder: Instantiator<D>` here.
			"""
		}
	}

	/// The error searches for the ways of the first twenty places in the order of their files, whatever order `Extra`
	/// declares them in, and names the two others by the way the library lists, which `Home`’s first property begins.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_searchesTheShortestChainOfTwentyPlaces_whenTheFillClosesACycleOnMore(longerWayIsDeclaredFirst: Bool, screensAreReversed: Bool) async {
		let numbers = 10..<32
		let extraBuilder = "@Instantiated let extraBuilder: Instantiator<Extra>"
		let screens = numbers.map { "@Instantiated let screen\($0): Screen\($0)" }
		await expectError(
			feature: ["public protocol Api {}"]
				+ numbers.map { seamFixtureType(named: "Screen\($0)", declarations: ["@Instantiated let api: any Api"]) }
				+ [
					seamFixtureType(named: "Extra", declarations: screensAreReversed ? screens.reversed() : screens),
					seamFixtureType(named: "Longer", declarations: [extraBuilder]),
					Self.home(Self.ordered("@Instantiated let longer: Longer", extraBuilder, inOrder: longerWayIsDeclaredFirst)),
				],
			app: [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: [extraBuilder])],
		) { fixtures in
			let homeNote = "\(fixtures["Feature"]!["Home.swift"]):\(longerWayIsDeclaredFirst ? 9 : 8):5: note: `Home` instantiates `extraBuilder: Instantiator<Extra>` here."
			let longerNote = "\(fixtures["Feature"]!["Longer.swift"]):7:5: note: `Longer` instantiates `extraBuilder: Instantiator<Extra>` here."
			return numbers.map { number in
				let isSearched = number < 30
				let start = isSearched || !longerWayIsDeclaredFirst ? "Home" : "Home -> longer -> Longer"
				let notes = isSearched ? [homeNote, longerNote] : [longerWayIsDeclaredFirst ? longerNote : homeNote]
				return ([Self.closedCycle(at: "Screen\(number)", on: "extraBuilder", building: "Extra", chain: "\(start) -> extraBuilder -> Extra -> screen\(number) -> Screen\(number) -> api -> LiveApi -> extraBuilder, and other ways to the same place", in: fixtures)] + notes).joined(separator: "\n")
			}.joined(separator: "\n")
		}
	}

	/// Two roots fill the same twelve places, which count once.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_searchesTheShortestChainOfEveryPlaceOnce_whenTwoRootsCloseTheSameCycles() async {
		let numbers = 10..<22
		let extraBuilder = "@Instantiated let extraBuilder: Instantiator<Extra>"
		await expectError(
			feature: ["public protocol Api {}"]
				+ numbers.map { seamFixtureType(named: "Screen\($0)", declarations: ["@Instantiated let api: any Api"]) }
				+ [
					seamFixtureType(named: "Extra", declarations: numbers.map { "@Instantiated let screen\($0): Screen\($0)" }),
					seamFixtureType(named: "Longer", declarations: [extraBuilder]),
					Self.home(["@Instantiated let longer: Longer", extraBuilder]),
				],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: [extraBuilder]),
				seamFixtureType(named: "OtherRoot", isRoot: true, declarations: ["@Instantiated let home: Home"]),
			],
		) { fixtures in
			numbers.map { number in
				"""
				\(Self.closedCycle(at: "Screen\(number)", on: "extraBuilder", building: "Extra", chain: "Home -> extraBuilder -> Extra -> screen\(number) -> Screen\(number) -> api -> LiveApi -> extraBuilder, and other ways to the same place", in: fixtures))
				\(fixtures["Feature"]!["Home.swift"]):9:5: note: `Home` instantiates `extraBuilder: Instantiator<Extra>` here.
				\(fixtures["Feature"]!["Longer.swift"]):7:5: note: `Longer` instantiates `extraBuilder: Instantiator<Extra>` here.
				"""
			}.joined(separator: "\n")
		}
	}

	/// Two roots each build a library whose fill closes a cycle on fifteen places. The error searches for the ways of
	/// the first twenty places in the order of their files, whichever root’s name sorts first.
	@Test(arguments: ["Alpha", "Zulu"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_searchesTheShortestChainOfTheFirstTwentyPlaces_whenTwoRootsCloseCyclesInTwoLibraries(rootName: String) async {
		let numbers = 10..<25
		let extraBuilder = "@Instantiated let extraBuilder: Instantiator<Extra>"
		let otherBuilder = "@Instantiated let otherBuilder: Instantiator<Other>"
		await expectError(
			feature: ["public protocol Api {}", "public protocol Tag {}"]
				+ numbers.flatMap { [
					seamFixtureType(named: "Screen\($0)", declarations: ["@Instantiated let api: any Api"]),
					seamFixtureType(named: "Sheet\($0)", declarations: ["@Instantiated let tag: any Tag"]),
				] }
				+ [
					seamFixtureType(named: "Extra", declarations: numbers.map { "@Instantiated let screen\($0): Screen\($0)" }),
					seamFixtureType(named: "Longer", declarations: [extraBuilder]),
					Self.home(["@Instantiated let longer: Longer", extraBuilder]),
					seamFixtureType(named: "Other", declarations: numbers.map { "@Instantiated let sheet\($0): Sheet\($0)" }),
					seamFixtureType(named: "Wider", declarations: [otherBuilder]),
					seamFixtureType(named: "Nook", isSeam: true, declarations: ["@Instantiated let wider: Wider", otherBuilder]),
				],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: [extraBuilder]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveTag", fulfilling: "Tag", declarations: [otherBuilder]),
				seamFixtureType(named: "Middle", isRoot: true, declarations: ["@Instantiated let nook: Nook"]),
			],
			rootName: rootName,
		) { fixtures in
			let feature = fixtures["Feature"]!
			return (numbers.map { number in
				"""
				\(Self.closedCycle(at: "Screen\(number)", on: "extraBuilder", building: "Extra", chain: "Home -> extraBuilder -> Extra -> screen\(number) -> Screen\(number) -> api -> LiveApi -> extraBuilder, and other ways to the same place", in: fixtures))
				\(feature["Home.swift"]):9:5: note: `Home` instantiates `extraBuilder: Instantiator<Extra>` here.
				\(feature["Longer.swift"]):7:5: note: `Longer` instantiates `extraBuilder: Instantiator<Extra>` here.
				"""
			} + numbers.map { number in
				let isSearched = number < 15
				return ([
					Self.closedCycle(at: "Sheet\(number)", inTreeOf: "Nook", on: "otherBuilder", building: "Other", ofPlaceFor: "Tag", chain: "Nook -> \(isSearched ? "" : "wider -> Wider -> ")otherBuilder -> Other -> sheet\(number) -> Sheet\(number) -> tag -> LiveTag -> otherBuilder, and other ways to the same place", in: fixtures),
				] + (isSearched ? ["\(feature["Nook.swift"]):9:5: note: `Nook` instantiates `otherBuilder: Instantiator<Other>` here."] : []) + [
					"\(feature["Wider.swift"]):7:5: note: `Wider` instantiates `otherBuilder: Instantiator<Other>` here.",
				]).joined(separator: "\n")
			}).joined(separator: "\n")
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

	/// The error for the app’s fill of `owner`’s place for a `protocolName`, which builds `type` again as `label`, a property on
	/// `chain`.
	private static func closedCycle(at owner: String = "Panel", inTreeOf library: String = "Home", builderLabel: String? = nil, on label: String, building type: String, ofPlaceFor protocolName: String = "Api", chain: String, in fixtures: [String: FixturePaths]) -> String {
		let place = protocolName.lowercased()
		return "\(fixtures["App"]!["Live\(protocolName).swift"]):9:5: error: SafeDI cannot fill the builder for `\(owner)`’s `\(place): any \(protocolName)` (`\(place)` of `\(builderLabel ?? "\(place)Builder")`) in `\(library)`’s dependency tree: `Live\(protocolName)`, which fills it, instantiates `\(label): Instantiator<\(type)>`, which `\(library)`’s tree is building where it builds `\(place)` (\(chain)). Code generated outside module `Feature` cannot refer to the function `\(library)`’s initializer builds `\(type)` with, and building it again would hand it other values than `\(library)`’s tree holds. Instantiate `\(library)` where `Live\(protocolName)` builds `\(type)` (`@Instantiated let \(library.lowercased())Builder: Instantiator<\(library)>`), so the cycle re-enters through the initializer SafeDI generates for `\(library)`, or declare an @Instantiable type that fulfills `\(protocolName)` in module `Feature` or a module it lists among its SafeDI dependencies."
	}

	/// The error for `closer`, which stands beneath the fill of `owner`’s place for a `protocolName`, by `chainBeneathFill` and builds
	/// `type` again as `label`, a property on `chainToPlace`.
	private static func closedCycle(byType closer: String, at owner: String = "Panel", ofPlaceFor protocolName: String = "Api", chainToPlace: String, chainBeneathFill: String, on label: String, building type: String, in fixtures: [String: FixturePaths]) -> String {
		let place = protocolName.lowercased()
		return "\(fixtures["App"]!["\(closer).swift"]):9:5: error: SafeDI cannot fill the builder for `\(owner)`’s `\(place): any \(protocolName)` (`\(place)` of `\(place)Builder`) in `Home`’s dependency tree: `\(closer)`, beneath `Live\(protocolName)`, which fills it, instantiates `\(label): \(type)`, which `Home`’s tree is building where it builds `\(place)` (\(chainToPlace) -> \(place) -> Live\(protocolName) -> \(chainBeneathFill) -> \(label)). Code generated outside module `Feature` cannot refer to the function `Home`’s initializer builds `\(type)` with, and building it again would hand it other values than `Home`’s tree holds. Instantiate `Home` where `\(closer)` builds `\(type)` (`@Instantiated let homeBuilder: Instantiator<Home>`), so the cycle re-enters through the initializer SafeDI generates for `Home`, or declare an @Instantiable type that fulfills `\(protocolName)` in module `Feature` or a module it lists among its SafeDI dependencies."
	}

	/// The note at `label`, which builds `type` and is all that `owner` declares.
	private static func noteOfDeclaration(on label: String, building type: String, byType owner: String, in fixtures: [String: FixturePaths]) -> String {
		"\(fixtures["Feature"]!["\(owner).swift"]):7:5: note: `\(owner)` instantiates `\(label): \(type)` here."
	}

	/// The error for a root that leaves the place of `type` unfilled, which names the place by `chain`.
	private static func unfilledPlace(ofType type: String = "Panel", chain: String, rootLine: Int = 9, placeLine: Int = 7, in fixtures: [String: FixturePaths]) -> String {
		"""
		\(fixtures["App"]!["Root.swift"]):\(rootLine):5: error: No @Instantiable type or extension that module `App` can see fulfills `Api`, which @Instantiated property `api: any Api` instantiates in chain: \(chain). `Home` generates its dependency tree in module `Feature`, which cannot see one either, so the initializer SafeDI generated for it takes `apiBuilder`, whose member `api` builds `api`, and the root `Root` must fill it. Decorate `Api`, or an extension of it, with @Instantiable; list `Api` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it; or, if such a declaration is in another module, make that module one SafeDI reads for this target: add its target to this target’s `dependencies` in `Package.swift`, declare that module with `safedi_swift_library` (or a `safedi_compile` rule) and list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, or give its target `SafeDI.preCompileScript` and list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist.
		\(fixtures["Feature"]!["\(type).swift"]):\(placeLine):5: note: `\(type)` instantiates `api: any Api` here.
		"""
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `App`, whose root named `rootName` builds the library type of `middle`, or of `feature` where there is none, to fail with
	/// `diagnostics`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectError(feature: [String], middle: [String] = [], app: [String], rootName: String = "Root", diagnostics: (_ fixtures: [String: FixturePaths]) -> String) async {
		let imports = middle.isEmpty ? "import Feature\n\n" : "import Feature\nimport Middle\n\n"
		let root = seamFixtureType(named: rootName, isRoot: true, declarations: [middle.isEmpty ? "@Instantiated let home: Home" : "@Instantiated let outer: Outer"])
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
