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

/// Libraries an app's fills call again: the fill of one place builds a library type whose place the app fills with a type
/// that reads what the nearest call declares. Each library call has the functions that fill it, so the app builds what the
/// same types build in one module.
struct SafeDIToolSeamFillCallsLibraryAgainTests: ~Copyable {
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

	@Test(arguments: WhoDeclares.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenFillCallsLibraryWhoseOwnCallReadsAFartherDeclaration(whoDeclares: WhoDeclares, declaresCallsInReverse: Bool) async throws {
		// `Top` builds `SubA` and `SubB`, and `SubA`'s fill builds `SubB` again. `SubB`'s fill reads `value`, which the root
		// declares, and `SubA` or its fill nearer to the second `SubB`.
		let subBuilders = ["@Instantiated public let subA: SubA", "@Instantiated public let subB: SubB"]
		let modules = [
			Self.module("Feature", [
				Self.placeProtocol("First"),
				Self.placeProtocol("Second"),
				Self.type("Value"),
				Self.type("SubA", isSeam: true, (whoDeclares == .library ? ["@Instantiated public let value: Value"] : []) + ["@Instantiated public let first: any First"]),
				Self.type("SubB", isSeam: true, ["@Instantiated public let second: any Second"]),
				Self.type("Top", isSeam: true, declaresCallsInReverse ? subBuilders.reversed() : subBuilders),
			]),
			Self.module("App", [
				Self.fill("DefaultFirst", of: "First", (whoDeclares == .fill ? ["@Instantiated let value: Value"] : []) + ["@Instantiated let subB: SubB"]),
				Self.fill("DefaultSecond", of: "Second", ["@Received let value: Value"]),
				Self.root(["@Instantiated let value: Value", "@Instantiated let top: Top"]),
			], importing: ["Feature"]),
		]
		try await expectSeamBuildsInlineValues(modules, probes: [DifferentialValueProbe("Root()")])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenFillOfLibraryAFillCallsBuildsTypeTheOuterLibraryIsBuilding() async throws {
		// `Screen` builds `Panel`, whose place the app fills with `DefaultService`. That builds `Card`, whose fill builds
		// `Panel` again: a loop of `Card`'s fill alone, which the call of `Card` closes and the call of `Screen` never sees.
		try await expectSeamBuildsInlineValues(Self.screenAndCardModules(
			service: ["@Instantiated let card: Card"],
			helper: ["@Instantiated let panelBuilder: Instantiator<Panel>"],
		), probes: [DifferentialValueProbe("Root()")])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenFillBesideItsLibraryCallBuildsTypeTheOuterLibraryIsBuilding() async {
		// As above, but `DefaultService` itself builds `Panel` again, which only `Screen`'s own initializer can do.
		let modules = Self.screenAndCardModules(
			service: ["@Instantiated let card: Card", "@Instantiated let panelBuilder: Instantiator<Panel>"],
			helper: [],
		)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultService.swift"]):11:5: error: SafeDI cannot fill the builder for `Panel`’s `service: any Service` (`service` of `serviceBuilder`) in `Screen`’s dependency tree: `DefaultService`, which fills it, instantiates `panelBuilder: Instantiator<Panel>`, which `Screen`’s tree is building where it builds `service` (Screen -> panelBuilder -> Panel -> service -> DefaultService -> panelBuilder). Code generated outside module `Feature` cannot refer to the function `Screen`’s initializer builds `Panel` with, and building it again would hand it other values than `Screen`’s tree holds. Instantiate `Screen` where `DefaultService` builds `Panel` (`@Instantiated let screenBuilder: Instantiator<Screen>`), so the cycle re-enters through the initializer SafeDI generates for `Screen`; declare an @Instantiable type that fulfills `Service` in module `Feature` or a module it lists among its SafeDI dependencies; or give `panelBuilder` on `DefaultService` another label, so the cycle closes at `service` itself.
			\(fixtures["Feature"]!["Screen.swift"]):7:5: note: `Screen` instantiates `panelBuilder: Instantiator<Panel>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Relay` builds `Page` beneath `Shelf`, whose `token` no place of `Page` carries, and `FillC` reads `token` in the fills
	/// of both. Whichever other way leads to `Relay`, from another call of the same root or from another root, the call of
	/// `Page` that makes the fills is where the value is lost.
	@Test(arguments: WaysToRelay.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenFillInsideTwoFillsTheLibraryPassesOnReadsWhatItDeclaresAboveThem(ways: WaysToRelay, declaresInReverse: Bool) async {
		func inOrder(_ declarations: [String]) -> [String] {
			declaresInReverse ? declarations.reversed() : declarations
		}
		let modules = [
			Self.module("Feature", [
				Self.placeProtocol("A"), Self.placeProtocol("B"), Self.placeProtocol("C"), Self.placeProtocol("D"),
				Self.type("Token"),
				Self.type("Page", isSeam: true, inOrder(["@Instantiated public let a: any A", "@Instantiated public let b: any B"])),
				Self.type("Shelf", inOrder(["@Instantiated public let page: Page", "@Instantiated public let token: Token"])),
				Self.type("Relay", isSeam: true, inOrder(["@Instantiated public let shelf: Shelf", "@Instantiated public let c: any C"])),
				Self.type("Outer", isSeam: true, inOrder(["@Instantiated public let page: Page", "@Instantiated public let d: any D"])),
			]),
			Self.module("App", [
				Self.fill("FillA", of: "A", ["@Instantiated let relayBuilder: Instantiator<Relay>"]),
				Self.fill("FillB", of: "B", ["@Instantiated let relayBuilder: Instantiator<Relay>"]),
				Self.fill("FillC", of: "C", ["@Received let token: Token"]),
				Self.fill("FillD", of: "D", []),
			] + ways.librariesOfRoots.enumerated().map { index, libraries in
				seamFixtureType(named: "Root\(index)", isRoot: true, isFinalClass: true, declarations: inOrder(["@Instantiated let token: Token"] + libraries.map { "@Instantiated let \($0.lowercased()): \($0)" }))
			}, importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["FillC.swift"]):9:5: error: `FillC` receives `token: Token`, which `Shelf` builds above `Relay`’s call of `Page`, but `Relay` passes the builders for `Page`’s `a: any A` (`a` of `aBuilder`) and `Page`’s `b: any B` (`b` of `bBuilder`) on from its own caller, which cannot hand them that value. Declare `@Received let token: Token` on `Page`, so SafeDI hands it to the builders, or declare an @Instantiable type that fulfills `A` in module `Feature` or a module it lists among its SafeDI dependencies, so `Relay` fills the builders itself and declare an @Instantiable type that fulfills `B` in module `Feature` or a module it lists among its SafeDI dependencies, so `Relay` fills the builders itself.
			\(fixtures["Feature"]!["Shelf.swift"]):\(declaresInReverse ? 8 : 9):5: note: `Shelf` declares `token: Token` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsCaptureError_whenOnlyOneOfTwoWaysToAPlaceCrossesASendableBuilder() async {
		// `Leaf`, whose place `DefaultHelper` fills, stands beneath a `SendableInstantiator` on `First` and beneath a plain
		// property on `Second`, so `Card` keeps one place for both. Only the first way captures the root's plain wrapper.
		let modules = [
			Self.module("Feature", [
				Self.placeProtocol("Helper"),
				Self.type("Value"),
				Self.type("Card", isSeam: true, ["@Instantiated public let first: First", "@Instantiated public let second: Second"]),
				Self.type("First", ["@Instantiated public let leafBuilder: SendableInstantiator<Leaf>"]),
				Self.type("Second", ["@Instantiated public let leaf: Leaf"]),
				Self.type("Leaf", ["@Instantiated public let helper: any Helper"]),
			]),
			Self.module("App", [
				Self.fill("DefaultHelper", of: "Helper", ["@Received let value: Value"]),
				Self.root(["@Instantiated let value: LazilyInstantiated<Value>", "@Instantiated let card: Card"]),
			], importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultHelper.swift"]):9:5: error: @Received property `value: Value` cannot be received inside a `@Sendable` function in chain: Root -> Card -> DefaultHelper. `Card`’s tree builds `helper: any Helper` on `Leaf` inside a `@Sendable` function, so the function SafeDI generates to fill its builder is `@Sendable` too, and it cannot capture `value: LazilyInstantiated<Value>` on `Root`, because `LazilyInstantiated<Value>` is not `Sendable`. Declare `value` on `Root` as `SendableLazilyInstantiated<Value>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Value`, to be `Sendable`.
			\(fixtures["App"]!["Root.swift"]):10:5: note: `value: LazilyInstantiated<Value>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true], ["Value", "LazilyInstantiated<Value>"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenLibraryBeneathSendableBuilderHandsItsPlainWrapperToAFill(typeBetween: Bool, received: String) async throws {
		// `Root` builds `Card` in a `SendableInstantiator`, and `Card` declares `value: LazilyInstantiated<Value>`, which the
		// fill of its place, or of a type between, reads. The wrapper and its reader stand in one `@Sendable` function, so
		// none lies between them.
		let place = "@Instantiated public let helper: any Helper"
		let modules = [
			Self.module("Feature", [
				Self.placeProtocol("Helper"),
				Self.type("Value"),
				Self.type("Card", isSeam: true, ["@Instantiated public let value: LazilyInstantiated<Value>", typeBetween ? "@Instantiated public let middle: Middle" : place]),
				Self.type("Middle", typeBetween ? [place] : []),
			]),
			Self.module("App", [
				Self.fill("DefaultHelper", of: "Helper", ["@Received let value: \(received)"]),
				Self.root(["@Instantiated let cardBuilder: SendableInstantiator<Card>"]),
			], importing: ["Feature"]),
		]
		try await expectSeamBuildsInlineValues(modules, probes: [DifferentialValueProbe("Root()")])
	}

	@Test
	mutating func generate_throwsCaptureError_whenRootHandsItsPlainWrapperToALibraryThatReadsItInASendableFunction() async {
		// `Card` builds `Leaf`, which reads `value`, in a `SendableInstantiator`, so its initializer takes `value` as a
		// `@Sendable` closure, which can't capture the root's plain wrapper.
		let modules = [
			Self.module("Feature", [
				Self.type("Value"),
				Self.type("Card", isSeam: true, ["@Instantiated public let leafBuilder: SendableInstantiator<Leaf>"]),
				Self.type("Leaf", ["@Received public let value: Value"]),
			]),
			Self.module("App", [
				Self.root(["@Instantiated let value: LazilyInstantiated<Value>", "@Instantiated let card: Card"]),
			], importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Feature"]!["Card.swift"]):1:1: error: @Received property `value: Value` cannot be received inside a `@Sendable` function in chain: Root -> Card. `Card`’s generated initializer takes `value` as a `@Sendable` closure, because a `@Sendable` function inside `Card`’s tree reads it, and that closure cannot capture `value: LazilyInstantiated<Value>` on `Root`, because `LazilyInstantiated<Value>` is not `Sendable`. Declare `value` on `Root` as `SendableLazilyInstantiated<Value>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Value`, to be `Sendable`.
			\(fixtures["App"]!["Root.swift"]):10:5: note: `value: LazilyInstantiated<Value>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenOneFillTakesALibrarysPlainWrapperAndTheRootsSendableOneInItsSendableFunction() async throws {
		// `Inner` hands the fill of `service` the plain wrapper it made around `Middle`’s `value`, and `Other` hands it
		// nothing, so there the fill reads the root's `@Sendable` wrapper. `DefaultService` reads the value in a `@Sendable`
		// function, which can't capture the plain wrapper.
		let modules = [
			Self.module("Feature", [
				Self.placeProtocol("Service"),
				seamFixtureType(named: "Value", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				Self.type("Leaf", ["@Received public let value: Value"]),
				Self.type("Inner", isSeam: true, ["@Instantiated public let leafBuilder: Instantiator<Leaf>", "@Instantiated public let service: any Service"]),
				Self.type("Middle", isSeam: true, ["@Instantiated public let value: Value", "@Instantiated public let inner: Inner"]),
				Self.type("Other", isSeam: true, ["@Instantiated public let service: any Service"]),
			]),
			Self.module("App", [
				Self.type("Reader", ["@Received public let value: Value"]),
				Self.fill("DefaultService", of: "Service", ["@Instantiated let readerBuilder: SendableInstantiator<Reader>"]),
				Self.root(["@Instantiated let value: SendableLazilyInstantiated<Value>", "@Instantiated let middle: Middle", "@Instantiated let other: Other"]),
			], importing: ["Feature"]),
		]
		try await expectSeamBuildsInlineValues(modules, probes: [DifferentialValueProbe("Root()")])
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenFillBuildsLibraryTypeThatCallsItsLibraryAgainBeneathAValueTheFillDeclares(readsBeneathFill: Bool, readsOnlyIfAvailable: Bool) async throws {
		// `Loader` fills a place of `Planner` and builds `Echo`, a type of the library, which builds `Planner` again. The app
		// writes that call, so the fill of its other place, or a type beneath it, reads what `Loader` declares.
		let reads = readsOnlyIfAvailable ? "@Received(onlyIfAvailable: true) let value: Value?" : "@Received let value: Value"
		let modules = [
			Self.module("Feature", [
				Self.placeProtocol("Ember"),
				Self.placeProtocol("Iris"),
				Self.type("Value"),
				Self.type("Echo", ["@Instantiated public let plannerBuilder: Instantiator<Planner>"]),
				Self.type("Planner", isSeam: true, ["@Instantiated(fulfilledByType: \"Loader\") public let emberBuilder: ErasedInstantiator<(), any Ember>", "@Instantiated public let iris: any Iris"]),
			]),
			Self.module("App", [
				Self.fill("Loader", of: "Ember", ["@Instantiated let value: Value", "@Instantiated let echoBuilder: Instantiator<Echo>"]),
				Self.type("Reader", readsBeneathFill ? [reads] : []),
				Self.fill("DefaultIris", of: "Iris", readsBeneathFill ? ["@Instantiated let reader: Reader"] : [reads]),
				Self.root(["@Instantiated let value: Value", "@Instantiated let planner: Planner"]),
			], importing: ["Feature"]),
		]
		// The comparator opens no `ErasedInstantiator`, so the second probe opens the ones on the way to the second `Planner`.
		let reader = readsBeneathFill ? "iris.reader" : "iris"
		try await expectSeamBuildsInlineValues(modules, probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("""
		{ () -> [Bool] in
			let root = Root()
			let loader = root.planner.emberBuilder.instantiate() as! Loader
			let iris = loader.echoBuilder.instantiate().plannerBuilder.instantiate().iris as! DefaultIris
			return [\(reader).value === loader.value, \(reader).value === root.value]
		}()
		""")])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheForwardedValueOfItsOwnRound_whenFillBeneathASecondLibraryTypeBuildsTheFirstAgain(declaresInReverse: Bool) async throws {
		// `Session` forwards `title` and builds `Vault`, whose place `LiveCard` fills. `LiveCard` reads `title`, which `Vault`
		// doesn't, and builds `Session` again with another one.
		func inOrder(_ declarations: [String]) -> [String] {
			declaresInReverse ? declarations.reversed() : declarations
		}
		let modules = [
			Self.module("Feature", [
				Self.placeProtocol("Card"),
				Self.type("Session", isSeam: true, inOrder(["@Forwarded public let title: String", "@Instantiated public let vault: Vault"])),
				Self.type("Vault", isSeam: true, ["@Instantiated(fulfilledByType: \"LiveCard\") public let cardBuilder: ErasedInstantiator<(), any Card>"]),
			]),
			Self.module("App", [
				Self.fill("LiveCard", of: "Card", inOrder(["@Received let title: String", "@Instantiated let sessionBuilder: Instantiator<Session>"])),
				Self.root(["@Instantiated let sessionBuilder: Instantiator<Session>"]),
			], importing: ["Feature"]),
		]
		try await expectSeamBuildsInlineValues(modules, probes: [DifferentialValueProbe(#"""
		{ () -> [String] in
			let session = Root().sessionBuilder.instantiate("first")
			let card = session.vault.cardBuilder.instantiate() as! LiveCard
			let nextCard = card.sessionBuilder.instantiate("second").vault.cardBuilder.instantiate() as! LiveCard
			let lastCard = nextCard.sessionBuilder.instantiate("third").vault.cardBuilder.instantiate() as! LiveCard
			return [card.title, nextCard.title, lastCard.title]
		}()
		"""#)])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheForwardedValueOnTheFirstWay_whenFillOfASecondLibraryTypeBuildsTheTypeThatForwardsIt(declaresInReverse: Bool) async throws {
		// The root’s `Shelf` declares `title` and builds `Vault`, whose place `LiveCard` fills. `LiveCard` reads `title` and builds
		// `Session`, which forwards another one and builds `Vault`. So the first `Session` already changes what `LiveCard` reads.
		func inOrder(_ declarations: [String]) -> [String] {
			declaresInReverse ? declarations.reversed() : declarations
		}
		let modules = [
			Self.module("Feature", [
				Self.placeProtocol("Card"),
				Self.type("Session", isSeam: true, inOrder(["@Forwarded public let title: String", "@Instantiated public let vault: Vault"])),
				Self.type("Vault", isSeam: true, ["@Instantiated(fulfilledByType: \"LiveCard\") public let cardBuilder: ErasedInstantiator<(), any Card>"]),
			]),
			Self.module("App", [
				Self.fill("LiveCard", of: "Card", inOrder(["@Received let title: String", "@Instantiated let sessionBuilder: Instantiator<Session>"])),
				Self.type("Shelf", inOrder(["@Forwarded public let title: String", "@Instantiated public let vault: Vault"])),
				Self.root(["@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
			], importing: ["Feature"]),
		]
		try await expectSeamBuildsInlineValues(modules, probes: [DifferentialValueProbe(#"""
		{ () -> [String] in
			let card = Root().shelfBuilder.instantiate("shelf").vault.cardBuilder.instantiate() as! LiveCard
			let nextCard = card.sessionBuilder.instantiate("first").vault.cardBuilder.instantiate() as! LiveCard
			let lastCard = nextCard.sessionBuilder.instantiate("second").vault.cardBuilder.instantiate() as! LiveCard
			return [card.title, nextCard.title, lastCard.title]
		}()
		"""#)])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfTheApp_whenLibraryTypeCalledBesideItsOtherPlacesFillLeadsBackIntoThatFill(declaresInReverse: Bool) async throws {
		// `Lamp` and `Desk` build `Socket`, with the same two places. `House` calls `Lamp` and fills `cover` with `Lid`, which
		// calls `Desk`, whose own `cover` is `Lid` again: the call leads back into the fill of `Lamp`’s place. `Paper`, the app's
		// fill of `shade`, stands in every round.
		func inOrder(_ declarations: [String]) -> [String] {
			declaresInReverse ? declarations.reversed() : declarations
		}
		let modules = [
			Self.module("Kit", [
				Self.placeProtocol("Shade"),
				Self.placeProtocol("Cover"),
				Self.type("Socket", inOrder(["@Instantiated public let shade: any Shade", "@Instantiated public let cover: any Cover"])),
				Self.type("Lamp", isSeam: true, ["@Instantiated public let socketBuilder: Instantiator<Socket>"]),
				Self.type("Desk", isSeam: true, ["@Instantiated public let socketBuilder: Instantiator<Socket>"]),
			]),
			Self.module("Feature", [
				Self.type("House", isSeam: true, ["@Instantiated public let lamp: Lamp"]),
				Self.fill("Lid", of: "Cover", ["@Instantiated public let deskBuilder: Instantiator<Desk>"]),
			], importing: ["Kit"]),
			Self.module("App", [
				Self.type("Value"),
				Self.fill("Paper", of: "Shade", ["@Received let value: Value"]),
				Self.root(inOrder(["@Instantiated let value: Value", "@Instantiated let house: House"])),
			], importing: ["Kit", "Feature"]),
		]
		try await expectSeamBuildsInlineValues(modules, probes: [DifferentialValueProbe("""
		{ () -> [Bool] in
			let root = Root()
			let socket = root.house.lamp.socketBuilder.instantiate()
			let nextSocket = (socket.cover as! Lid).deskBuilder.instantiate().socketBuilder.instantiate()
			let lastSocket = (nextSocket.cover as! Lid).deskBuilder.instantiate().socketBuilder.instantiate()
			return [socket, nextSocket, lastSocket].map { ($0.shade as! Paper).value === root.value }
		}()
		""")])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesBothBuildersOfPlace_whenLoopLeadsBackThroughPlainAndSendableBuilder(declaresPlainBuilderFirst: Bool) async throws {
		// `Room`’s `back` leads to the place `window` through a plain builder, and to itself again through the `Sendable`
		// builder of `front`. So `Porch`’s function opens the plain way from inside a `@Sendable` function too.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.roomWithTwoDoorsModules(declaresPlainBuilderFirst: declaresPlainBuilderFirst), integration: .moduleInfo, filesToDelete: &filesToDelete)
		let initializers = output.modules["Feature"]?.generatedFiles.values.flatMap { $0.split(separator: "\n") }.filter { $0.contains("public convenience init(") }.map { $0.trimmingCharacters(in: .whitespaces) }
		#expect(initializers == ["public convenience init(__safeDI_windowOptionalBuilder: SafeDIScope_WindowOptional.__safeDI_Builder<(any Window)?>, __safeDI_windowOptionalSendableBuilder: SafeDISendableScope_WindowOptional.__safeDI_Builder<(any Window)?>) {"])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenLoopLeadsBackThroughPlainAndSendableBuilder(declaresPlainBuilderFirst: Bool) async throws {
		try await expectSeamBuildsInlineValues(Self.roomWithTwoDoorsModules(declaresPlainBuilderFirst: declaresPlainBuilderFirst), probes: [DifferentialValueProbe("""
		{ () -> [Bool] in
			func porch(of room: Room) -> Porch { room.back.instantiate().yard as! Porch }
			func roomBehindFront(of room: Room) -> Room { (room.front.instantiate().hall as! Hallway).room }
			let room = Root().house.room
			let next = porch(of: room).room
			return [porch(of: room), porch(of: next), porch(of: roomBehindFront(of: room)), porch(of: roomBehindFront(of: next))].map { $0.window is Pane }
		}()
		""")])
	}

	/// The library types each root of an app builds, of those that lead to `Relay`.
	enum WaysToRelay: CaseIterable {
		case page
		case pageAndRelay
		case pageAndRelayOfAnotherRoot
		case outer
		case pageAndOuter
		case pageAndOuterOfAnotherRoot

		var librariesOfRoots: [[String]] {
			switch self {
			case .page: [["Page"]]
			case .pageAndRelay: [["Page", "Relay"]]
			case .pageAndRelayOfAnotherRoot: [["Page"], ["Relay"]]
			case .outer: [["Outer"]]
			case .pageAndOuter: [["Page", "Outer"]]
			case .pageAndOuterOfAnotherRoot: [["Page"], ["Outer"]]
			}
		}
	}

	/// An app whose fill closes a loop with the library type it calls, joined with libraries that open one another at every
	/// place and lead back to the first. With `n` places on each library type the app has about `n * n` places, and the
	/// steps grow with those, not with the ways through them. The analysis this replaced didn't end within a minute at
	/// four.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithThePlaces_whenFillClosesLoopBesideLibrariesThatLeadBackToTheirCaller() async throws {
		var steps = [Int]()
		var joined = [Int]()
		var listed = [Int]()
		var fieldsOfEveryWay = [Int]()
		var scopesReadForLabels = [Int]()
		var wordsJoined = [Int]()
		var casesOfLevels = [Int]()
		var dominators = [Int]()
		var declarationsMade = [Int]()
		for places in [3, 4, 5, 6] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.loopBesideLibrariesLeadingBack(places: places), integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			steps.append(work.recorded.filter { $0.step != .joiningFieldsOfACase && $0.step != .listingPlacesInTrees && $0.step != .listingFieldsOfEveryWay && $0.step != .findingLabelsNoParameterCanPass && $0.step != .joiningWhatSeamSitesReach && $0.step != .lookingForFulfillersLevels && $0.step != .findingDominators && $0.step != .makingDeclarationsPlacesLack }.reduce(0) { $0 + $1.elementCount })
			joined.append(work.recorded.filter { $0.step == .joiningFieldsOfACase }.reduce(0) { $0 + $1.elementCount })
			fieldsOfEveryWay.append(work.recorded.filter { $0.step == .listingFieldsOfEveryWay }.reduce(0) { $0 + $1.elementCount })
			listed.append(work.recorded.filter { $0.step == .listingPlacesInTrees }.reduce(0) { $0 + $1.elementCount })
			scopesReadForLabels.append(work.recorded.filter { $0.step == .findingLabelsNoParameterCanPass }.reduce(0) { $0 + $1.elementCount })
			wordsJoined.append(work.recorded.filter { $0.step == .joiningWhatSeamSitesReach }.reduce(0) { $0 + $1.elementCount })
			casesOfLevels.append(work.recorded.filter { $0.step == .lookingForFulfillersLevels }.reduce(0) { $0 + $1.elementCount })
			dominators.append(work.recorded.filter { $0.step == .findingDominators }.reduce(0) { $0 + $1.elementCount })
			declarationsMade.append(work.recorded.filter { $0.step == .makingDeclarationsPlacesLack }.reduce(0) { $0 + $1.elementCount })
		}
		// Of these, 28, 70, 126 and 196 look up the struct of each case that hands on values, `7 * (n * n - n - 2)`. They came with
		// the structs that libraries share by the values they are handed. They grow with the square of the places on each library
		// type, so in line with the app’s places. So do the steps that list the types and the places beneath each library type and
		// that order siblings. 36, 53, 74 and 99 look for values of levels that no round of the loop opened, about two for each place.
		// 15, 23, 33 and 45 ask which levels give a value, one for each call of a level, `n * n + n + 3`, and twice as many count
		// the column that says when each child starts, one for each edge of a world of a library.
		// As many as those that ask which levels give a value look for the loops that SafeDI refused before (`findingLoopsRefusedBefore`).
		// 33, 49, 69 and 93, `2 * n * n + 2 * n + 9`, list the properties of the types that the libraries’ scopes build.
		#expect(steps == [5_087, 7_586, 10_760, 14_639])
		// Each scope in the trees of the library types that the app calls, read once for a label received in two forms. It’s counted by
		// itself since it got a name; before that, each called type’s tree was read apart and no step said so.
		#expect(scopesReadForLabels == [22, 31, 42, 55])
		// Which loops and fills come again beneath each type, joined along each call, counted by itself since it got a name.
		#expect(wordsJoined == [60, 92, 132, 180])
		// Each field that the places of one case hand their fill, a step counted by itself since it got a name.
		#expect(joined == [12, 30, 60, 105])
		// Each scope that a scope builds and each place that a list of the places in a tree is joined from, counted by itself for
		// the same reason.
		#expect(listed == [30, 46, 66, 90])
		// Each field that the ways to a place carry, once for each of its three readers, for the same reason.
		#expect(fieldsOfEveryWay == [36, 90, 180, 315])
		// Each case of a library type's levels, gone through once per call of the type for one that a fulfiller of a place has of
		// its own, counted by itself for the same reason.
		#expect(casesOfLevels == [15, 23, 33, 45])
		// Each node and edge of the graphs that tell what stands on every way to a declaration, counted by themselves for the same
		// reason.
		#expect(dominators == [16, 18, 20, 22])
		// Each value that a way tells its place it can’t be handed, once for all ways that tell of it, for the same reason.
		#expect(declarationsMade == [108, 212, 372, 600])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeThatCompiles_whenFillClosesLoopBesideLibrariesThatLeadBackToTheirCaller() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.loopBesideLibrariesLeadingBack(places: 3), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles.isEmpty == false)
	}

	// MARK: Fixtures

	enum WhoDeclares: CaseIterable {
		case library
		case fill
	}

	/// `Room` opens two library types, `Front` through a `Sendable` builder and `Back` through a plain one, whose places
	/// `Hallway` and `Porch` fill with a `Room` again. The app fills `Porch`’s `window`.
	private static func roomWithTwoDoorsModules(declaresPlainBuilderFirst: Bool) -> [ModuleFixture] {
		func inOrder(_ declarations: [String]) -> [String] {
			declaresPlainBuilderFirst ? declarations.reversed() : declarations
		}
		return [
			module("Kit", [
				placeProtocol("Hall"),
				placeProtocol("Yard"),
				type("Front", isSeam: true, ["@Instantiated public let hall: any Hall"]),
				type("Back", isSeam: true, ["@Instantiated public let yard: any Yard"]),
			]),
			module("Feature", [
				placeProtocol("Window"),
				fill("Hallway", of: "Hall", ["@Instantiated public let room: Room"]),
				fill("Porch", of: "Yard", inOrder(["@Instantiated public let room: Room", "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"])),
				type("Room", inOrder(["@Instantiated public let front: SendableInstantiator<Front>", "@Instantiated public let back: Instantiator<Back>"])),
				type("House", isSeam: true, ["@Instantiated public let room: Room"]),
			], importing: ["Kit"]),
			module("App", [
				fill("Pane", of: "Window", []),
				root(["@Instantiated let house: House"]),
			], importing: ["Kit", "Feature"]),
		]
	}

	private static func screenAndCardModules(service: [String], helper: [String]) -> [ModuleFixture] {
		[
			module("Feature", [
				placeProtocol("Service"),
				placeProtocol("Helper"),
				type("Card", isSeam: true, ["@Instantiated public let helper: any Helper"]),
				type("Screen", isSeam: true, ["@Instantiated public let panelBuilder: Instantiator<Panel>"]),
				type("Panel", ["@Instantiated public let service: any Service"]),
			]),
			module("App", [
				fill("DefaultService", of: "Service", service),
				fill("DefaultHelper", of: "Helper", helper),
				root(["@Instantiated let screen: Screen"]),
			], importing: ["Feature"]),
		]
	}

	/// `screenAndCardModules`, whose root also builds `Hall`, which builds a library type of `places` places. Each is filled
	/// with a type that builds a library type of its own, whose `places` places are each filled with a type that builds
	/// `Hall` again.
	private static func loopBesideLibrariesLeadingBack(places: Int) -> [ModuleFixture] {
		var library = [
			placeProtocol("Service"),
			placeProtocol("Helper"),
			type("Card", isSeam: true, ["@Instantiated public let helper: any Helper"]),
			type("Screen", isSeam: true, ["@Instantiated public let panelBuilder: Instantiator<Panel>"]),
			type("Panel", ["@Instantiated public let service: any Service"]),
			type("Page", isSeam: true, (0..<places).map { "@Instantiated public let part\($0): any Part\($0)" }),
		]
		var app = [
			fill("DefaultService", of: "Service", ["@Instantiated let card: Card"]),
			fill("DefaultHelper", of: "Helper", ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
			type("Hall", ["@Instantiated public let page: Page"]),
			root(["@Instantiated let screen: Screen", "@Instantiated let hallBuilder: Instantiator<Hall>"]),
		]
		for part in 0..<places {
			library.append(placeProtocol("Part\(part)"))
			library.append(type("Page\(part)", isSeam: true, (0..<places).map { "@Instantiated public let leaf\(part)of\($0): any Leaf\(part)of\($0)" }))
			app.append(fill("DefaultPart\(part)", of: "Part\(part)", ["@Instantiated let page\(part): Page\(part)"]))
			for leaf in 0..<places {
				library.append(placeProtocol("Leaf\(part)of\(leaf)"))
				app.append(fill("DefaultLeaf\(part)of\(leaf)", of: "Leaf\(part)of\(leaf)", ["@Instantiated let hallBuilder: Instantiator<Hall>"]))
			}
		}
		return [module("Feature", library), module("App", app, importing: ["Feature"])]
	}

	private static func placeProtocol(_ name: String) -> String {
		"public protocol \(name): AnyObject {}"
	}

	private static func type(_ name: String, isSeam: Bool = false, _ declarations: [String] = []) -> String {
		seamFixtureType(named: name, isSeam: isSeam, isFinalClass: true, declarations: declarations)
	}

	private static func root(_ declarations: [String]) -> String {
		seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: declarations)
	}

	private static func fill(_ name: String, of fulfilled: String, _ declarations: [String]) -> String {
		LibraryAppType(name, .fulfilling(fulfilled), declarations).source(reversed: false, isInOneModule: false, isSendable: false)
	}

	private static func module(_ name: String, _ types: [String], importing dependencies: [String] = []) -> ModuleFixture {
		let imports = dependencies.map { "import \($0)\n" }.joined()
		return ModuleFixture(name: name, packageName: "Shop", swiftFileContent: types.map { imports.isEmpty ? $0 : "\(imports)\n\($0)" }, dependencies: dependencies)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `modules` to generate and compile in every module, and their seam build to construct the values that `probes`
	/// describe as the same modules do with no type a seam, which their root builds inline.
	private mutating func expectSeamBuildsInlineValues(_ modules: [ModuleFixture], probes: [DifferentialValueProbe], sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		guard compileVerificationIsEnabled else { return }
		let inlineModules = modules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: inlineFixture($0.swiftFileContent), dependencies: $0.dependencies) }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
