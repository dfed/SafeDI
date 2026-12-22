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
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// What a generated `mock()` builds when a test enters a dependency loop from each of the loop’s mocks, compared with what
/// published SafeDI 2.4.6 built from the same fixture, for the mock code of 2.4.7. Each test compiles the fixture and its
/// generated code with a program that goes round the loop and prints the values it meets, and compares the print with
/// 2.4.6's, which is written in the test: no test reads the generator's own text. A loop test is run in both orders of
/// each type's properties, because the dependency where a mock cuts a loop depends on the order. Under
/// `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and every test passes without judging.
struct SafeDIToolMockLoopReleasedValueTests: ~Copyable {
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

	/// A loop builds `Store` through two dependencies of `Presenter`, each handed its own configuration, and is entered from each
	/// of its three mocks and gone round three times, through either store. Each store keeps its own configuration in every
	/// round from every mock; from `Presenter.mock` that differs from 2.4.6 on purpose (`twoDependenciesPrint`).
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValuesFromEveryMock_whenLoopBuildsOneTypeThroughTwoDependencies(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.twoDependenciesFixture : Self.twoDependenciesReversedFixture,
			running: propertyOrder == .declared ? Self.twoDependenciesProgram : Self.twoDependenciesReversedProgram,
			printed: Self.twoDependenciesPrint,
		)
	}

	/// A loop of three mocked types, one on the main actor by its declaration and two by `mockAttributes`, with a type and a
	/// leaf beside it, entered from each mock with an override on each member’s field, each member’s custom builder, the leaf,
	/// and all together.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValuesFromEveryMock_whenPlainLoopOfThreeMockedTypesIsGoneRoundThreeTimes(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.plainFixture : Self.plainReversedFixture,
			running: propertyOrder == .declared ? Self.plainProgram : Self.plainReversedProgram,
			printed: #"""
			LoopScreen.mock, default: root title=root | round 1: limit=4 title=screen | round 2: limit=4 title=screen | round 3: limit=4 title=screen | then limit=4
			LoopScreen.mock, screen title T: root title=root | round 1: limit=4 title=T | round 2: limit=4 title=T | round 3: limit=4 title=T | then limit=4
			LoopScreen.mock, screen custom: root title=root | round 1: limit=4 title=custom U | round 2: limit=4 title=custom U | round 3: limit=4 title=custom U | then limit=4
			LoopScreen.mock, presenter custom: root title=root | round 1: limit=77 title=screen | round 2: limit=77 title=screen | round 3: limit=77 title=screen | then limit=77
			LoopScreen.mock, store custom: root title=root | round 1: limit=4 title=wrapped | round 2: limit=4 title=wrapped | round 3: limit=4 title=wrapped | then limit=4
			LoopScreen.mock, leaf limit 9: root title=root | round 1: limit=9 title=screen | round 2: limit=9 title=screen | round 3: limit=9 title=screen | then limit=9
			LoopScreen.mock, all three and the leaf: root title=root | round 1: limit=9 title=wrapped | round 2: limit=9 title=wrapped | round 3: limit=9 title=wrapped | then limit=9
			LoopPresenter.mock, default: | round 1: limit=4 title=screen | round 2: limit=4 title=screen | round 3: limit=4 title=screen | then limit=4
			LoopPresenter.mock, screen title T: | round 1: limit=4 title=T | round 2: limit=4 title=T | round 3: limit=4 title=T | then limit=4
			LoopPresenter.mock, screen custom: | round 1: limit=4 title=custom U | round 2: limit=4 title=custom U | round 3: limit=4 title=custom U | then limit=4
			LoopPresenter.mock, store custom: | round 1: limit=4 title=wrapped | round 2: limit=4 title=wrapped | round 3: limit=4 title=wrapped | then limit=4
			LoopPresenter.mock, leaf limit 9: | round 1: limit=9 title=screen | round 2: limit=4 title=screen | round 3: limit=4 title=screen | then limit=4
			LoopPresenter.mock, all: | round 1: limit=9 title=wrapped | round 2: limit=4 title=wrapped | round 3: limit=4 title=wrapped | then limit=4
			LoopStore.mock, default: | round 1: title=screen | round 2: limit=4 title=screen | round 3: limit=4 title=screen | then limit=4
			LoopStore.mock, screen title T: | round 1: title=T | round 2: limit=4 title=T | round 3: limit=4 title=T | then limit=4
			LoopStore.mock, screen custom: | round 1: title=custom U | round 2: limit=4 title=custom U | round 3: limit=4 title=custom U | then limit=4
			"""#,
		)
	}

	/// The same loop closed through a `SendableInstantiator`, entered from each of its mocks.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValuesFromEveryMock_whenLoopClosesThroughThreadSafeBuilder(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.sendableFixture : Self.sendableReversedFixture,
			running: propertyOrder == .declared ? Self.sendableProgram : Self.sendableReversedProgram,
			printed: #"""
			Screen.mock, default: root title=screen | 1 limit=4 store=store title=screen | 2 limit=4 store=store title=screen | 3 limit=4 store=store title=screen | then limit=4 store=store
			Screen.mock, title T: root title=root | 1 limit=4 store=store title=T | 2 limit=4 store=store title=T | 3 limit=4 store=store title=T | then limit=4 store=store
			Screen.mock, screen custom: root title=screen | 1 limit=4 store=store title=custom U | 2 limit=4 store=store title=custom U | 3 limit=4 store=store title=custom U | then limit=4 store=store
			Screen.mock, presenter custom: root title=screen | 1 limit=77 store=store title=screen | 2 limit=77 store=store title=screen | 3 limit=77 store=store title=screen | then limit=77 store=store
			Screen.mock, store custom: root title=screen | 1 limit=4 store=custom N title=wrapped | 2 limit=4 store=custom N title=wrapped | 3 limit=4 store=custom N title=wrapped | then limit=4 store=custom N
			Screen.mock, limit 9: root title=screen | 1 limit=9 store=store title=screen | 2 limit=9 store=store title=screen | 3 limit=9 store=store title=screen | then limit=9 store=store
			Presenter.mock, default: | 1 limit=4 store=store title=screen | 2 limit=4 store=store title=screen | 3 limit=4 store=store title=screen | then limit=4 store=store
			Presenter.mock, title T: | 1 limit=4 store=store title=T | 2 limit=4 store=store title=T | 3 limit=4 store=store title=T | then limit=4 store=store
			Presenter.mock, store custom: | 1 limit=4 store=custom N title=wrapped | 2 limit=4 store=custom N title=wrapped | 3 limit=4 store=custom N title=wrapped | then limit=4 store=custom N
			Presenter.mock, limit 9: | 1 limit=9 store=store title=screen | 2 limit=4 store=store title=screen | 3 limit=4 store=store title=screen | then limit=4 store=store
			Store.mock, default: | 1 store=store title=screen | 2 limit=4 store=store title=screen | 3 limit=4 store=store title=screen | then limit=4 store=store
			Store.mock, name R title T: | 1 store=R title=T | 2 limit=4 store=store title=T | 3 limit=4 store=store title=T | then limit=4 store=store
			Store.mock, screen custom: | 1 store=store title=custom U | 2 limit=4 store=store title=custom U | 3 limit=4 store=store title=custom U | then limit=4 store=store
			"""#,
		)
	}

	/// A loop whose middle member has no mock of its own, entered from both mocks.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValuesFromEveryMock_whenOneLoopMemberHasNoMock(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.withoutMockFixture : Self.withoutMockReversedFixture,
			running: propertyOrder == .declared ? Self.withoutMockProgram : Self.withoutMockReversedProgram,
			printed: #"""
			Screen.mock, default: root title=screen | 1 limit=4 store=store title=screen | 2 limit=4 store=store title=screen | 3 limit=4 store=store title=screen | then limit=4 store=store
			Screen.mock, title T: root title=root | 1 limit=4 store=store title=T | 2 limit=4 store=store title=T | 3 limit=4 store=store title=T | then limit=4 store=store
			Screen.mock, presenter custom: root title=screen | 1 limit=77 store=store title=screen | 2 limit=77 store=store title=screen | 3 limit=77 store=store title=screen | then limit=77 store=store
			Screen.mock, store custom: root title=screen | 1 limit=4 store=custom N title=wrapped | 2 limit=4 store=custom N title=wrapped | 3 limit=4 store=custom N title=wrapped | then limit=4 store=custom N
			Screen.mock, limit 9: root title=screen | 1 limit=9 store=store title=screen | 2 limit=9 store=store title=screen | 3 limit=9 store=store title=screen | then limit=9 store=store
			Store.mock, default: | 1 store=store title=screen | 2 limit=4 store=store title=screen | 3 limit=4 store=store title=screen | then limit=4 store=store
			Store.mock, name R title T: | 1 store=R title=T | 2 limit=4 store=store title=T | 3 limit=4 store=store title=T | then limit=4 store=store
			"""#,
		)
	}

	/// An inner loop (`Presenter`, `Detail`) inside an outer one (`Screen`, `Presenter`, `Store`), entered from each of the four
	/// mocks and walked round either loop in four orders.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValuesFromEveryMock_whenLoopRunsInsideAnotherLoop(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.loopInLoopFixture : Self.loopInLoopReversedFixture,
			running: propertyOrder == .declared ? Self.loopInLoopProgram : Self.loopInLoopReversedProgram,
			printed: #"""
			Screen.mock default ooo: | name=presenter o title=screen | name=presenter o title=screen | name=presenter o title=screen | name=presenter
			Screen.mock configured ooo: | name=N o title=T | name=N o title=T | name=N o title=T | name=N
			Presenter.mock default ooo: | name=presenter o title=screen | name=presenter o title=screen | name=presenter o title=screen | name=presenter
			Presenter.mock configured ooo: | name=R o title=T | name=presenter o title=T | name=presenter o title=T | name=presenter
			Detail.mock ooo: | name=N o title=T | name=N o title=T | name=N o title=T | name=N
			Store.mock ooo: | name=presenter o title=R | name=presenter o title=R | name=presenter o title=R | name=presenter
			Screen.mock default iii: | name=presenter i kind=detail | name=presenter i kind=detail | name=presenter i kind=detail | name=presenter
			Screen.mock configured iii: | name=N i kind=detail | name=N i kind=detail | name=N i kind=detail | name=N
			Presenter.mock default iii: | name=presenter i kind=detail | name=presenter i kind=detail | name=presenter i kind=detail | name=presenter
			Presenter.mock configured iii: | name=R i kind=K | name=presenter i kind=K | name=presenter i kind=K | name=presenter
			Detail.mock iii: | name=N i kind=detail | name=N i kind=detail | name=N i kind=detail | name=N
			Store.mock iii: | name=presenter i kind=detail | name=presenter i kind=detail | name=presenter i kind=detail | name=presenter
			Screen.mock default oio: | name=presenter o title=screen | name=presenter i kind=detail | name=presenter o title=screen | name=presenter
			Screen.mock configured oio: | name=N o title=T | name=N i kind=detail | name=N o title=T | name=N
			Presenter.mock default oio: | name=presenter o title=screen | name=presenter i kind=detail | name=presenter o title=screen | name=presenter
			Presenter.mock configured oio: | name=R o title=T | name=presenter i kind=detail | name=presenter o title=T | name=presenter
			Detail.mock oio: | name=N o title=T | name=N i kind=detail | name=N o title=T | name=N
			Store.mock oio: | name=presenter o title=R | name=presenter i kind=detail | name=presenter o title=R | name=presenter
			Screen.mock default ioi: | name=presenter i kind=detail | name=presenter o title=screen | name=presenter i kind=detail | name=presenter
			Screen.mock configured ioi: | name=N i kind=detail | name=N o title=T | name=N i kind=detail | name=N
			Presenter.mock default ioi: | name=presenter i kind=detail | name=presenter o title=screen | name=presenter i kind=detail | name=presenter
			Presenter.mock configured ioi: | name=R i kind=K | name=presenter o title=screen | name=presenter i kind=K | name=presenter
			Detail.mock ioi: | name=N i kind=detail | name=N o title=T | name=N i kind=detail | name=N
			Store.mock ioi: | name=presenter i kind=detail | name=presenter o title=R | name=presenter i kind=detail | name=presenter
			"""#,
		)
	}

	/// A public mock receives both builders of a loop, and a type its tree builds lazily makes the loop’s members again: a
	/// row builder passed to the mock is the one every cell along the loop holds, as in 2.4.6.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPassedBuilderToEveryRound_whenPublicMockReceivesBothBuildersOfLoop() async throws {
		try await expectReleasedPrint(
			of: Self.mateMadeAgainFixture,
			running: Self.mateMadeAgainProgram,
			printed: #"""
			Panel.mock, nothing passed: panel row=own | 1 cell row=own | 2 cell row=own | 3 cell row=own
			Panel.mock, row builder passed: panel row=passed | 1 cell row=passed | 2 cell row=passed | 3 cell row=passed
			"""#,
		)
	}

	/// A public mock receives a `SendableInstantiator<Row>` that a type of its tree also instantiates under the same label: that
	/// type keeps the builder it instantiates, and the cell its row builds receives that builder, as in 2.4.6; only the mocked
	/// type holds the passed one.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsOwnBuilderOfTypeThatInstantiatesIt_whenPublicMockReceivesThreadSafeBuilderItsTreeAlsoBuilds() async throws {
		try await expectReleasedPrint(
			of: Self.sendableBuilderReplacedFixture,
			running: Self.sendableBuilderReplacedProgram,
			printed: #"""
			Panel.mock, nothing passed: panel=own store=own cell=own
			Panel.mock, row builder passed: panel=passed store=own cell=own
			"""#,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	enum PropertyOrder: CaseIterable, CustomTestStringConvertible {
		/// Each type's properties in the order the fixture declares them.
		case declared
		/// Each type's properties in the other order.
		case reversed

		var testDescription: String {
			switch self {
			case .declared: "declared"
			case .reversed: "reversed"
			}
		}
	}

	/// Generates `fixture`'s code with this checkout's tool, compiles it with `program`, the body of a `main.swift`, runs
	/// it, and expects it to print `expected`, what it printed with published 2.4.6's code.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectReleasedPrint(of fixture: String, running program: String, printed expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let fixtureFiles = ["Types.swift": fixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles, sourceLocation: sourceLocation)),
			running: program,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == expected + "\n", sourceLocation: sourceLocation)
	}

	private static let twoDependenciesFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(presenter: Presenter, title: String = "screen") {
	        self.presenter = presenter
	        self.title = title
	    }
	    @Instantiated let presenter: Presenter
	    let title: String
	}

	@Instantiable(generateMock: true)
	public final class Presenter: Instantiable {
	    public init(firstStore: Store, secondStore: Store) {
	        self.firstStore = firstStore
	        self.secondStore = secondStore
	    }
	    @Instantiated let firstStore: Store
	    @Instantiated let secondStore: Store
	}

	@Instantiable(generateMock: true)
	public final class Store: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, name: String = "store") {
	        self.screenBuilder = screenBuilder
	        self.name = name
	    }
	    @Instantiated let screenBuilder: Instantiator<Screen>
	    let name: String
	}
	"""#

	private static let twoDependenciesProgram = #"""
	typealias P = Presenter.SafeDIMockConfiguration
	typealias S = Store.SafeDIMockConfiguration
	typealias C = Screen.SafeDIMockConfiguration
	// Goes round the loop three times, each time through the first or the second store as `route` says.
	func walk(_ name: String, screen: Screen? = nil, presenter: Presenter? = nil, store: Store? = nil, route: [Bool]) -> String {
	    var line = name + ":"
	    var presenter = presenter ?? screen?.presenter
	    var store = store
	    if let screen { line += " root title=\(screen.title)" }
	    for (round, viaSecond) in route.enumerated() {
	        line += " | \(round + 1)"
	        if let current = presenter {
	            line += " first=\(current.firstStore.name) second=\(current.secondStore.name)"
	            store = viaSecond ? current.secondStore : current.firstStore
	        }
	        let built = store!.screenBuilder.instantiate()
	        line += " via \(viaSecond ? "second" : "first") title=\(built.title)"
	        presenter = built.presenter
	    }
	    line += " | then first=\(presenter!.firstStore.name) second=\(presenter!.secondStore.name)"
	    return line
	}
	let both = P(firstStore: S(screenBuilder: C(title: "fromFirst"), name: "A"), secondStore: S(screenBuilder: C(title: "fromSecond"), name: "B"))
	let routes: [(String, [Bool])] = [("first first first", [false, false, false]), ("second second second", [true, true, true]), ("first second first", [false, true, false]), ("second first second", [true, false, true])]
	for (routeName, route) in routes {
	    print(walk("Screen.mock default, " + routeName, screen: Screen.mock(), route: route))
	    print(walk("Screen.mock A/B, " + routeName, screen: Screen.mock(title: "root", safeDIOverrides: .init(presenter: both)), route: route))
	    print(walk("Presenter.mock default, " + routeName, presenter: Presenter.mock(), route: route))
	    print(walk("Presenter.mock A/B, " + routeName, presenter: Presenter.mock(safeDIOverrides: .init(firstStore: both.firstStore, secondStore: both.secondStore)), route: route))
	}
	print(walk("Store.mock default", store: Store.mock(), route: [false, true, false]))
	print(walk("Store.mock name R title T", store: Store.mock(name: "R", safeDIOverrides: .init(screenBuilder: C(title: "T"))), route: [false, true, false]))
	print(walk("Store.mock name R title T, second route", store: Store.mock(name: "R", safeDIOverrides: .init(screenBuilder: C(title: "T"))), route: [true, false, true]))
	"""#

	private static let twoDependenciesReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(presenter: Presenter, title: String = "screen") {
	        self.presenter = presenter
	        self.title = title
	    }
	    let title: String
	    @Instantiated let presenter: Presenter
	}

	@Instantiable(generateMock: true)
	public final class Presenter: Instantiable {
	    public init(firstStore: Store, secondStore: Store) {
	        self.firstStore = firstStore
	        self.secondStore = secondStore
	    }
	    @Instantiated let secondStore: Store
	    @Instantiated let firstStore: Store
	}

	@Instantiable(generateMock: true)
	public final class Store: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, name: String = "store") {
	        self.screenBuilder = screenBuilder
	        self.name = name
	    }
	    let name: String
	    @Instantiated let screenBuilder: Instantiator<Screen>
	}
	"""#

	private static let twoDependenciesReversedProgram = #"""
	typealias P = Presenter.SafeDIMockConfiguration
	typealias S = Store.SafeDIMockConfiguration
	typealias C = Screen.SafeDIMockConfiguration
	// Goes round the loop three times, each time through the first or the second store as `route` says.
	func walk(_ name: String, screen: Screen? = nil, presenter: Presenter? = nil, store: Store? = nil, route: [Bool]) -> String {
	    var line = name + ":"
	    var presenter = presenter ?? screen?.presenter
	    var store = store
	    if let screen { line += " root title=\(screen.title)" }
	    for (round, viaSecond) in route.enumerated() {
	        line += " | \(round + 1)"
	        if let current = presenter {
	            line += " first=\(current.firstStore.name) second=\(current.secondStore.name)"
	            store = viaSecond ? current.secondStore : current.firstStore
	        }
	        let built = store!.screenBuilder.instantiate()
	        line += " via \(viaSecond ? "second" : "first") title=\(built.title)"
	        presenter = built.presenter
	    }
	    line += " | then first=\(presenter!.firstStore.name) second=\(presenter!.secondStore.name)"
	    return line
	}
	let both = P(secondStore: S(screenBuilder: C(title: "fromSecond"), name: "B"), firstStore: S(screenBuilder: C(title: "fromFirst"), name: "A"))
	let routes: [(String, [Bool])] = [("first first first", [false, false, false]), ("second second second", [true, true, true]), ("first second first", [false, true, false]), ("second first second", [true, false, true])]
	for (routeName, route) in routes {
	    print(walk("Screen.mock default, " + routeName, screen: Screen.mock(), route: route))
	    print(walk("Screen.mock A/B, " + routeName, screen: Screen.mock(title: "root", safeDIOverrides: .init(presenter: both)), route: route))
	    print(walk("Presenter.mock default, " + routeName, presenter: Presenter.mock(), route: route))
	    print(walk("Presenter.mock A/B, " + routeName, presenter: Presenter.mock(safeDIOverrides: .init(secondStore: both.secondStore, firstStore: both.firstStore)), route: route))
	}
	print(walk("Store.mock default", store: Store.mock(), route: [false, true, false]))
	print(walk("Store.mock name R title T", store: Store.mock(name: "R", safeDIOverrides: .init(screenBuilder: C(title: "T"))), route: [false, true, false]))
	print(walk("Store.mock name R title T, second route", store: Store.mock(name: "R", safeDIOverrides: .init(screenBuilder: C(title: "T"))), route: [true, false, true]))
	"""#

	private static let plainFixture = #"""
	@MainActor
	@Instantiable(generateMock: true)
	public final class LoopScreen: Instantiable {
	    public init(loopPresenter: LoopPresenter, title: String = "screen") {
	        self.loopPresenter = loopPresenter
	        self.title = title
	    }
	    @Instantiated let loopPresenter: LoopPresenter
	    let title: String
	}

	@Instantiable(mockAttributes: "@MainActor", generateMock: true)
	public final class LoopPresenter: Instantiable {
	    public init(loopStore: LoopStore, loopSide: LoopSide) {
	        self.loopStore = loopStore
	        self.loopSide = loopSide
	    }
	    @Instantiated let loopStore: LoopStore
	    @Instantiated let loopSide: LoopSide
	}

	@Instantiable(mockAttributes: "@MainActor", generateMock: true)
	public final class LoopStore: Instantiable {
	    public init(loopScreenBuilder: Instantiator<LoopScreen>) {
	        self.loopScreenBuilder = loopScreenBuilder
	    }
	    @Instantiated let loopScreenBuilder: Instantiator<LoopScreen>
	}

	@Instantiable
	public final class LoopSide: Instantiable {
	    public init(loopLeaf: LoopLeaf) {
	        self.loopLeaf = loopLeaf
	    }
	    @Instantiated let loopLeaf: LoopLeaf
	}

	@Instantiable
	public final class LoopLeaf: Instantiable {
	    public init(limit: Int = 4) {
	        self.limit = limit
	    }
	    let limit: Int
	}
	"""#

	private static let plainProgram = #"""
	@MainActor func walk(_ name: String, screen: LoopScreen? = nil, presenter: LoopPresenter? = nil, store: LoopStore? = nil) -> String {
	    var line = name + ":"
	    var screen = screen, presenter = presenter, store = store
	    if let screen { line += " root title=\(screen.title)"; presenter = screen.loopPresenter }
	    for round in 1...3 {
	        if let current = presenter { line += " | round \(round): limit=\(current.loopSide.loopLeaf.limit)"; store = current.loopStore; presenter = nil } else { line += " | round \(round):" }
	        let built = store!.loopScreenBuilder.instantiate()
	        line += " title=\(built.title)"
	        screen = built; presenter = built.loopPresenter
	    }
	    line += " | then limit=\(presenter!.loopSide.loopLeaf.limit)"
	    return line
	}
	typealias P = LoopPresenter.SafeDIMockConfiguration
	typealias S = LoopStore.SafeDIMockConfiguration
	typealias C = LoopScreen.SafeDIMockConfiguration
	@MainActor func all() -> [String] {
	    let customPresenter: (LoopStore, LoopSide) -> LoopPresenter = { store, _ in LoopPresenter(loopStore: store, loopSide: LoopSide(loopLeaf: LoopLeaf(limit: 77))) }
	    let customStore: (Instantiator<LoopScreen>) -> LoopStore = { builder in LoopStore(loopScreenBuilder: Instantiator { LoopScreen(loopPresenter: builder.instantiate().loopPresenter, title: "wrapped") }) }
	    let customScreen: (LoopPresenter, String) -> LoopScreen = { presenter, title in LoopScreen(loopPresenter: presenter, title: "custom " + title) }
	    let leaf9 = LoopSide.SafeDIMockConfiguration(loopLeaf: .init(limit: 9))
	    func fromScreen(_ name: String, _ overrides: LoopScreen.SafeDIOverrides) -> String {
	        walk("LoopScreen.mock, " + name, screen: LoopScreen.mock(title: "root", safeDIOverrides: overrides))
	    }
	    func fromPresenter(_ name: String, _ overrides: LoopPresenter.SafeDIOverrides) -> String {
	        walk("LoopPresenter.mock, " + name, presenter: LoopPresenter.mock(safeDIOverrides: overrides))
	    }
	    func fromStore(_ name: String, _ overrides: LoopStore.SafeDIOverrides) -> String {
	        walk("LoopStore.mock, " + name, store: LoopStore.mock(safeDIOverrides: overrides))
	    }
	    return [
	        fromScreen("default", .init()),
	        fromScreen("screen title T", .init(loopPresenter: P(loopStore: S(loopScreenBuilder: C(title: "T"))))),
	        fromScreen("screen custom", .init(loopPresenter: P(loopStore: S(loopScreenBuilder: C(title: "U", customScreen))))),
	        fromScreen("presenter custom", .init(loopPresenter: P(customPresenter))),
	        fromScreen("store custom", .init(loopPresenter: P(loopStore: S(customStore)))),
	        fromScreen("leaf limit 9", .init(loopPresenter: P(loopSide: leaf9))),
	        fromScreen("all three and the leaf", .init(loopPresenter: P(loopStore: S(loopScreenBuilder: C(title: "U", customScreen), customStore), loopSide: leaf9, { store, side in LoopPresenter(loopStore: store, loopSide: side) }))),
	        fromPresenter("default", .init()),
	        fromPresenter("screen title T", .init(loopStore: S(loopScreenBuilder: C(title: "T")))),
	        fromPresenter("screen custom", .init(loopStore: S(loopScreenBuilder: C(title: "U", customScreen)))),
	        fromPresenter("store custom", .init(loopStore: S(customStore))),
	        fromPresenter("leaf limit 9", .init(loopSide: leaf9)),
	        fromPresenter("all", .init(loopStore: S(loopScreenBuilder: C(title: "U", customScreen), customStore), loopSide: leaf9)),
	        fromStore("default", .init()),
	        fromStore("screen title T", .init(loopScreenBuilder: C(title: "T"))),
	        fromStore("screen custom", .init(loopScreenBuilder: C(title: "U", customScreen))),
	    ]
	}
	for line in all() {
	    print(line)
	}
	"""#

	private static let plainReversedFixture = #"""
	@MainActor
	@Instantiable(generateMock: true)
	public final class LoopScreen: Instantiable {
	    public init(loopPresenter: LoopPresenter, title: String = "screen") {
	        self.loopPresenter = loopPresenter
	        self.title = title
	    }
	    let title: String
	    @Instantiated let loopPresenter: LoopPresenter
	}

	@Instantiable(mockAttributes: "@MainActor", generateMock: true)
	public final class LoopPresenter: Instantiable {
	    public init(loopStore: LoopStore, loopSide: LoopSide) {
	        self.loopStore = loopStore
	        self.loopSide = loopSide
	    }
	    @Instantiated let loopSide: LoopSide
	    @Instantiated let loopStore: LoopStore
	}

	@Instantiable(mockAttributes: "@MainActor", generateMock: true)
	public final class LoopStore: Instantiable {
	    public init(loopScreenBuilder: Instantiator<LoopScreen>) {
	        self.loopScreenBuilder = loopScreenBuilder
	    }
	    @Instantiated let loopScreenBuilder: Instantiator<LoopScreen>
	}

	@Instantiable
	public final class LoopSide: Instantiable {
	    public init(loopLeaf: LoopLeaf) {
	        self.loopLeaf = loopLeaf
	    }
	    @Instantiated let loopLeaf: LoopLeaf
	}

	@Instantiable
	public final class LoopLeaf: Instantiable {
	    public init(limit: Int = 4) {
	        self.limit = limit
	    }
	    let limit: Int
	}
	"""#

	private static let plainReversedProgram = #"""
	@MainActor func walk(_ name: String, screen: LoopScreen? = nil, presenter: LoopPresenter? = nil, store: LoopStore? = nil) -> String {
	    var line = name + ":"
	    var screen = screen, presenter = presenter, store = store
	    if let screen { line += " root title=\(screen.title)"; presenter = screen.loopPresenter }
	    for round in 1...3 {
	        if let current = presenter { line += " | round \(round): limit=\(current.loopSide.loopLeaf.limit)"; store = current.loopStore; presenter = nil } else { line += " | round \(round):" }
	        let built = store!.loopScreenBuilder.instantiate()
	        line += " title=\(built.title)"
	        screen = built; presenter = built.loopPresenter
	    }
	    line += " | then limit=\(presenter!.loopSide.loopLeaf.limit)"
	    return line
	}
	typealias P = LoopPresenter.SafeDIMockConfiguration
	typealias S = LoopStore.SafeDIMockConfiguration
	typealias C = LoopScreen.SafeDIMockConfiguration
	@MainActor func all() -> [String] {
	    let customPresenter: (LoopStore, LoopSide) -> LoopPresenter = { store, _ in LoopPresenter(loopStore: store, loopSide: LoopSide(loopLeaf: LoopLeaf(limit: 77))) }
	    let customStore: (Instantiator<LoopScreen>) -> LoopStore = { builder in LoopStore(loopScreenBuilder: Instantiator { LoopScreen(loopPresenter: builder.instantiate().loopPresenter, title: "wrapped") }) }
	    let customScreen: (LoopPresenter, String) -> LoopScreen = { presenter, title in LoopScreen(loopPresenter: presenter, title: "custom " + title) }
	    let leaf9 = LoopSide.SafeDIMockConfiguration(loopLeaf: .init(limit: 9))
	    func fromScreen(_ name: String, _ overrides: LoopScreen.SafeDIOverrides) -> String {
	        walk("LoopScreen.mock, " + name, screen: LoopScreen.mock(title: "root", safeDIOverrides: overrides))
	    }
	    func fromPresenter(_ name: String, _ overrides: LoopPresenter.SafeDIOverrides) -> String {
	        walk("LoopPresenter.mock, " + name, presenter: LoopPresenter.mock(safeDIOverrides: overrides))
	    }
	    func fromStore(_ name: String, _ overrides: LoopStore.SafeDIOverrides) -> String {
	        walk("LoopStore.mock, " + name, store: LoopStore.mock(safeDIOverrides: overrides))
	    }
	    return [
	        fromScreen("default", .init()),
	        fromScreen("screen title T", .init(loopPresenter: P(loopStore: S(loopScreenBuilder: C(title: "T"))))),
	        fromScreen("screen custom", .init(loopPresenter: P(loopStore: S(loopScreenBuilder: C(title: "U", customScreen))))),
	        fromScreen("presenter custom", .init(loopPresenter: P(customPresenter))),
	        fromScreen("store custom", .init(loopPresenter: P(loopStore: S(customStore)))),
	        fromScreen("leaf limit 9", .init(loopPresenter: P(loopSide: leaf9))),
	        fromScreen("all three and the leaf", .init(loopPresenter: P(loopSide: leaf9, loopStore: S(loopScreenBuilder: C(title: "U", customScreen), customStore), { store, side in LoopPresenter(loopStore: store, loopSide: side) }))),
	        fromPresenter("default", .init()),
	        fromPresenter("screen title T", .init(loopStore: S(loopScreenBuilder: C(title: "T")))),
	        fromPresenter("screen custom", .init(loopStore: S(loopScreenBuilder: C(title: "U", customScreen)))),
	        fromPresenter("store custom", .init(loopStore: S(customStore))),
	        fromPresenter("leaf limit 9", .init(loopSide: leaf9)),
	        fromPresenter("all", .init(loopSide: leaf9, loopStore: S(loopScreenBuilder: C(title: "U", customScreen), customStore))),
	        fromStore("default", .init()),
	        fromStore("screen title T", .init(loopScreenBuilder: C(title: "T"))),
	        fromStore("screen custom", .init(loopScreenBuilder: C(title: "U", customScreen))),
	    ]
	}
	for line in all() {
	    print(line)
	}
	"""#

	private static let sendableFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable, Sendable {
	    public init(presenter: Presenter, title: String = "screen") {
	        self.presenter = presenter
	        self.title = title
	    }
	    @Instantiated let presenter: Presenter
	    let title: String
	}

	@Instantiable(generateMock: true)
	public final class Presenter: Instantiable, Sendable {
	    public init(store: Store, side: Side) {
	        self.store = store
	        self.side = side
	    }
	    @Instantiated let store: Store
	    @Instantiated let side: Side
	}

	@Instantiable(generateMock: true)
	public final class Store: Instantiable, Sendable {
	    public init(screenBuilder: SendableInstantiator<Screen>, name: String = "store") {
	        self.screenBuilder = screenBuilder
	        self.name = name
	    }
	    @Instantiated let screenBuilder: SendableInstantiator<Screen>
	    let name: String
	}

	@Instantiable
	public final class Side: Instantiable, Sendable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Instantiated let leaf: Leaf
	}

	@Instantiable
	public final class Leaf: Instantiable, Sendable {
	    public init(limit: Int = 4) {
	        self.limit = limit
	    }
	    let limit: Int
	}
	"""#

	private static let sendableProgram = #"""
	typealias P = Presenter.SafeDIMockConfiguration
	typealias S = Store.SafeDIMockConfiguration
	typealias C = Screen.SafeDIMockConfiguration
	// Goes round the loop three times and prints, each round, the leaf's limit, the store's name and the title of the screen it builds.
	func walk(_ name: String, screen: Screen? = nil, presenter: Presenter? = nil, store: Store? = nil) -> String {
	    var line = name + ":"
	    var presenter = presenter ?? screen?.presenter
	    var store = store
	    if let screen { line += " root title=\(screen.title)" }
	    for round in 1...3 {
	        line += " | \(round)"
	        if let current = presenter { line += " limit=\(current.side.leaf.limit)"; store = current.store }
	        line += " store=\(store!.name)"
	        let built = store!.screenBuilder.instantiate()
	        line += " title=\(built.title)"
	        presenter = built.presenter
	    }
	    return line + " | then limit=\(presenter!.side.leaf.limit) store=\(presenter!.store.name)"
	}
	let customPresenter: @Sendable (Store, Side) -> Presenter = { store, _ in Presenter(store: store, side: Side(leaf: Leaf(limit: 77))) }
	let customStore: @Sendable (SendableInstantiator<Screen>, String) -> Store = { builder, name in Store(screenBuilder: SendableInstantiator { Screen(presenter: builder.instantiate().presenter, title: "wrapped") }, name: "custom " + name) }
	let customScreen: @Sendable (Presenter, String) -> Screen = { presenter, title in Screen(presenter: presenter, title: "custom " + title) }
	let side9 = Side.SafeDIMockConfiguration(leaf: .init(limit: 9))
	print(walk("Screen.mock, default", screen: Screen.mock()))
	print(walk("Screen.mock, title T", screen: Screen.mock(title: "root", safeDIOverrides: .init(presenter: P(store: S(screenBuilder: C(title: "T")))))))
	print(walk("Screen.mock, screen custom", screen: Screen.mock(safeDIOverrides: .init(presenter: P(store: S(screenBuilder: C(title: "U", customScreen)))))))
	print(walk("Screen.mock, presenter custom", screen: Screen.mock(safeDIOverrides: .init(presenter: P(customPresenter)))))
	print(walk("Screen.mock, store custom", screen: Screen.mock(safeDIOverrides: .init(presenter: P(store: S(name: "N", customStore))))))
	print(walk("Screen.mock, limit 9", screen: Screen.mock(safeDIOverrides: .init(presenter: P(side: side9)))))
	print(walk("Presenter.mock, default", presenter: Presenter.mock()))
	print(walk("Presenter.mock, title T", presenter: Presenter.mock(safeDIOverrides: .init(store: S(screenBuilder: C(title: "T"))))))
	print(walk("Presenter.mock, store custom", presenter: Presenter.mock(safeDIOverrides: .init(store: S(name: "N", customStore)))))
	print(walk("Presenter.mock, limit 9", presenter: Presenter.mock(safeDIOverrides: .init(side: side9))))
	print(walk("Store.mock, default", store: Store.mock()))
	print(walk("Store.mock, name R title T", store: Store.mock(name: "R", safeDIOverrides: .init(screenBuilder: C(title: "T")))))
	print(walk("Store.mock, screen custom", store: Store.mock(safeDIOverrides: .init(screenBuilder: C(title: "U", customScreen)))))
	"""#

	private static let sendableReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable, Sendable {
	    public init(presenter: Presenter, title: String = "screen") {
	        self.presenter = presenter
	        self.title = title
	    }
	    let title: String
	    @Instantiated let presenter: Presenter
	}

	@Instantiable(generateMock: true)
	public final class Presenter: Instantiable, Sendable {
	    public init(store: Store, side: Side) {
	        self.store = store
	        self.side = side
	    }
	    @Instantiated let side: Side
	    @Instantiated let store: Store
	}

	@Instantiable(generateMock: true)
	public final class Store: Instantiable, Sendable {
	    public init(screenBuilder: SendableInstantiator<Screen>, name: String = "store") {
	        self.screenBuilder = screenBuilder
	        self.name = name
	    }
	    let name: String
	    @Instantiated let screenBuilder: SendableInstantiator<Screen>
	}

	@Instantiable
	public final class Side: Instantiable, Sendable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Instantiated let leaf: Leaf
	}

	@Instantiable
	public final class Leaf: Instantiable, Sendable {
	    public init(limit: Int = 4) {
	        self.limit = limit
	    }
	    let limit: Int
	}
	"""#

	private static let sendableReversedProgram = #"""
	typealias P = Presenter.SafeDIMockConfiguration
	typealias S = Store.SafeDIMockConfiguration
	typealias C = Screen.SafeDIMockConfiguration
	// Goes round the loop three times and prints, each round, the leaf's limit, the store's name and the title of the screen it builds.
	func walk(_ name: String, screen: Screen? = nil, presenter: Presenter? = nil, store: Store? = nil) -> String {
	    var line = name + ":"
	    var presenter = presenter ?? screen?.presenter
	    var store = store
	    if let screen { line += " root title=\(screen.title)" }
	    for round in 1...3 {
	        line += " | \(round)"
	        if let current = presenter { line += " limit=\(current.side.leaf.limit)"; store = current.store }
	        line += " store=\(store!.name)"
	        let built = store!.screenBuilder.instantiate()
	        line += " title=\(built.title)"
	        presenter = built.presenter
	    }
	    return line + " | then limit=\(presenter!.side.leaf.limit) store=\(presenter!.store.name)"
	}
	let customPresenter: @Sendable (Store, Side) -> Presenter = { store, _ in Presenter(store: store, side: Side(leaf: Leaf(limit: 77))) }
	let customStore: @Sendable (SendableInstantiator<Screen>, String) -> Store = { builder, name in Store(screenBuilder: SendableInstantiator { Screen(presenter: builder.instantiate().presenter, title: "wrapped") }, name: "custom " + name) }
	let customScreen: @Sendable (Presenter, String) -> Screen = { presenter, title in Screen(presenter: presenter, title: "custom " + title) }
	let side9 = Side.SafeDIMockConfiguration(leaf: .init(limit: 9))
	print(walk("Screen.mock, default", screen: Screen.mock()))
	print(walk("Screen.mock, title T", screen: Screen.mock(title: "root", safeDIOverrides: .init(presenter: P(store: S(screenBuilder: C(title: "T")))))))
	print(walk("Screen.mock, screen custom", screen: Screen.mock(safeDIOverrides: .init(presenter: P(store: S(screenBuilder: C(title: "U", customScreen)))))))
	print(walk("Screen.mock, presenter custom", screen: Screen.mock(safeDIOverrides: .init(presenter: P(customPresenter)))))
	print(walk("Screen.mock, store custom", screen: Screen.mock(safeDIOverrides: .init(presenter: P(store: S(name: "N", customStore))))))
	print(walk("Screen.mock, limit 9", screen: Screen.mock(safeDIOverrides: .init(presenter: P(side: side9)))))
	print(walk("Presenter.mock, default", presenter: Presenter.mock()))
	print(walk("Presenter.mock, title T", presenter: Presenter.mock(safeDIOverrides: .init(store: S(screenBuilder: C(title: "T"))))))
	print(walk("Presenter.mock, store custom", presenter: Presenter.mock(safeDIOverrides: .init(store: S(name: "N", customStore)))))
	print(walk("Presenter.mock, limit 9", presenter: Presenter.mock(safeDIOverrides: .init(side: side9))))
	print(walk("Store.mock, default", store: Store.mock()))
	print(walk("Store.mock, name R title T", store: Store.mock(name: "R", safeDIOverrides: .init(screenBuilder: C(title: "T")))))
	print(walk("Store.mock, screen custom", store: Store.mock(safeDIOverrides: .init(screenBuilder: C(title: "U", customScreen)))))
	"""#

	private static let withoutMockFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(presenter: Presenter, title: String = "screen") {
	        self.presenter = presenter
	        self.title = title
	    }
	    @Instantiated let presenter: Presenter
	    let title: String
	}

	@Instantiable
	public final class Presenter: Instantiable {
	    public init(store: Store, leaf: Leaf) {
	        self.store = store
	        self.leaf = leaf
	    }
	    @Instantiated let store: Store
	    @Instantiated let leaf: Leaf
	}

	@Instantiable(generateMock: true)
	public final class Store: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, name: String = "store") {
	        self.screenBuilder = screenBuilder
	        self.name = name
	    }
	    @Instantiated let screenBuilder: Instantiator<Screen>
	    let name: String
	}

	@Instantiable
	public final class Leaf: Instantiable {
	    public init(limit: Int = 4) {
	        self.limit = limit
	    }
	    let limit: Int
	}
	"""#

	private static let withoutMockProgram = #"""
	typealias P = Presenter.SafeDIMockConfiguration
	typealias S = Store.SafeDIMockConfiguration
	typealias C = Screen.SafeDIMockConfiguration
	// Goes round the loop three times and prints, each round, the leaf's limit, the store's name and the title of the screen it builds.
	func walk(_ name: String, screen: Screen? = nil, store: Store? = nil) -> String {
	    var line = name + ":"
	    var presenter = screen?.presenter
	    var store = store
	    if let screen { line += " root title=\(screen.title)" }
	    for round in 1...3 {
	        line += " | \(round)"
	        if let current = presenter { line += " limit=\(current.leaf.limit)"; store = current.store }
	        line += " store=\(store!.name)"
	        let built = store!.screenBuilder.instantiate()
	        line += " title=\(built.title)"
	        presenter = built.presenter
	    }
	    return line + " | then limit=\(presenter!.leaf.limit) store=\(presenter!.store.name)"
	}
	let customPresenter: (Store, Leaf) -> Presenter = { store, _ in Presenter(store: store, leaf: Leaf(limit: 77)) }
	let customStore: (Instantiator<Screen>, String) -> Store = { builder, name in Store(screenBuilder: Instantiator { Screen(presenter: builder.instantiate().presenter, title: "wrapped") }, name: "custom " + name) }
	print(walk("Screen.mock, default", screen: Screen.mock()))
	print(walk("Screen.mock, title T", screen: Screen.mock(title: "root", safeDIOverrides: .init(presenter: P(store: S(screenBuilder: C(title: "T")))))))
	print(walk("Screen.mock, presenter custom", screen: Screen.mock(safeDIOverrides: .init(presenter: P(customPresenter)))))
	print(walk("Screen.mock, store custom", screen: Screen.mock(safeDIOverrides: .init(presenter: P(store: S(name: "N", customStore))))))
	print(walk("Screen.mock, limit 9", screen: Screen.mock(safeDIOverrides: .init(presenter: P(leaf: .init(limit: 9))))))
	print(walk("Store.mock, default", store: Store.mock()))
	print(walk("Store.mock, name R title T", store: Store.mock(name: "R", safeDIOverrides: .init(screenBuilder: C(title: "T")))))
	"""#

	private static let withoutMockReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(presenter: Presenter, title: String = "screen") {
	        self.presenter = presenter
	        self.title = title
	    }
	    let title: String
	    @Instantiated let presenter: Presenter
	}

	@Instantiable
	public final class Presenter: Instantiable {
	    public init(store: Store, leaf: Leaf) {
	        self.store = store
	        self.leaf = leaf
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let store: Store
	}

	@Instantiable(generateMock: true)
	public final class Store: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, name: String = "store") {
	        self.screenBuilder = screenBuilder
	        self.name = name
	    }
	    let name: String
	    @Instantiated let screenBuilder: Instantiator<Screen>
	}

	@Instantiable
	public final class Leaf: Instantiable {
	    public init(limit: Int = 4) {
	        self.limit = limit
	    }
	    let limit: Int
	}
	"""#

	private static let withoutMockReversedProgram = #"""
	typealias P = Presenter.SafeDIMockConfiguration
	typealias S = Store.SafeDIMockConfiguration
	typealias C = Screen.SafeDIMockConfiguration
	// Goes round the loop three times and prints, each round, the leaf's limit, the store's name and the title of the screen it builds.
	func walk(_ name: String, screen: Screen? = nil, store: Store? = nil) -> String {
	    var line = name + ":"
	    var presenter = screen?.presenter
	    var store = store
	    if let screen { line += " root title=\(screen.title)" }
	    for round in 1...3 {
	        line += " | \(round)"
	        if let current = presenter { line += " limit=\(current.leaf.limit)"; store = current.store }
	        line += " store=\(store!.name)"
	        let built = store!.screenBuilder.instantiate()
	        line += " title=\(built.title)"
	        presenter = built.presenter
	    }
	    return line + " | then limit=\(presenter!.leaf.limit) store=\(presenter!.store.name)"
	}
	let customPresenter: (Store, Leaf) -> Presenter = { store, _ in Presenter(store: store, leaf: Leaf(limit: 77)) }
	let customStore: (Instantiator<Screen>, String) -> Store = { builder, name in Store(screenBuilder: Instantiator { Screen(presenter: builder.instantiate().presenter, title: "wrapped") }, name: "custom " + name) }
	print(walk("Screen.mock, default", screen: Screen.mock()))
	print(walk("Screen.mock, title T", screen: Screen.mock(title: "root", safeDIOverrides: .init(presenter: P(store: S(screenBuilder: C(title: "T")))))))
	print(walk("Screen.mock, presenter custom", screen: Screen.mock(safeDIOverrides: .init(presenter: P(customPresenter)))))
	print(walk("Screen.mock, store custom", screen: Screen.mock(safeDIOverrides: .init(presenter: P(store: S(name: "N", customStore))))))
	print(walk("Screen.mock, limit 9", screen: Screen.mock(safeDIOverrides: .init(presenter: P(leaf: .init(limit: 9))))))
	print(walk("Store.mock, default", store: Store.mock()))
	print(walk("Store.mock, name R title T", store: Store.mock(name: "R", safeDIOverrides: .init(screenBuilder: C(title: "T")))))
	"""#

	private static let loopInLoopFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(presenter: Presenter, title: String = "screen") {
	        self.presenter = presenter
	        self.title = title
	    }
	    @Instantiated let presenter: Presenter
	    let title: String
	}

	@Instantiable(generateMock: true)
	public final class Presenter: Instantiable {
	    public init(store: Store, detailBuilder: Instantiator<Detail>, name: String = "presenter") {
	        self.store = store
	        self.detailBuilder = detailBuilder
	        self.name = name
	    }
	    @Instantiated let store: Store
	    @Instantiated let detailBuilder: Instantiator<Detail>
	    let name: String
	}

	@Instantiable(generateMock: true)
	public final class Detail: Instantiable {
	    public init(presenterBuilder: Instantiator<Presenter>, kind: String = "detail") {
	        self.presenterBuilder = presenterBuilder
	        self.kind = kind
	    }
	    @Instantiated let presenterBuilder: Instantiator<Presenter>
	    let kind: String
	}

	@Instantiable(generateMock: true)
	public final class Store: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>) {
	        self.screenBuilder = screenBuilder
	    }
	    @Instantiated let screenBuilder: Instantiator<Screen>
	}
	"""#

	private static let loopInLoopProgram = #"""
	// Walks from a presenter along `route`: "o" goes round the outer loop (store, screen), "i" the inner one (detail, presenter).
	func walk(_ name: String, from start: Presenter, route: String) -> String {
	    var line = name + ":"
	    var presenter = start
	    for step in route {
	        line += " | name=\(presenter.name)"
	        if step == "o" {
	            let screen = presenter.store.screenBuilder.instantiate()
	            line += " o title=\(screen.title)"
	            presenter = screen.presenter
	        } else {
	            let detail = presenter.detailBuilder.instantiate()
	            line += " i kind=\(detail.kind)"
	            presenter = detail.presenterBuilder.instantiate()
	        }
	    }
	    return line + " | name=\(presenter.name)"
	}
	typealias P = Presenter.SafeDIMockConfiguration
	typealias D = Detail.SafeDIMockConfiguration
	typealias C = Screen.SafeDIMockConfiguration
	typealias S = Store.SafeDIMockConfiguration
	let configured = P(store: S(screenBuilder: C(title: "T")), name: "N")
	for route in ["ooo", "iii", "oio", "ioi"] {
	    print(walk("Screen.mock default " + route, from: Screen.mock().presenter, route: route))
	    print(walk("Screen.mock configured " + route, from: Screen.mock(safeDIOverrides: .init(presenter: configured)).presenter, route: route))
	    print(walk("Presenter.mock default " + route, from: Presenter.mock(), route: route))
	    print(walk("Presenter.mock configured " + route, from: Presenter.mock(name: "R", safeDIOverrides: .init(store: configured.store, detailBuilder: D(kind: "K"))), route: route))
	    print(walk("Detail.mock " + route, from: Detail.mock(kind: "R", safeDIOverrides: .init(presenterBuilder: configured)).presenterBuilder.instantiate(), route: route))
	    print(walk("Store.mock " + route, from: Store.mock(safeDIOverrides: .init(screenBuilder: C(title: "R"))).screenBuilder.instantiate().presenter, route: route))
	}
	"""#

	private static let loopInLoopReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(presenter: Presenter, title: String = "screen") {
	        self.presenter = presenter
	        self.title = title
	    }
	    let title: String
	    @Instantiated let presenter: Presenter
	}

	@Instantiable(generateMock: true)
	public final class Presenter: Instantiable {
	    public init(store: Store, detailBuilder: Instantiator<Detail>, name: String = "presenter") {
	        self.store = store
	        self.detailBuilder = detailBuilder
	        self.name = name
	    }
	    let name: String
	    @Instantiated let detailBuilder: Instantiator<Detail>
	    @Instantiated let store: Store
	}

	@Instantiable(generateMock: true)
	public final class Detail: Instantiable {
	    public init(presenterBuilder: Instantiator<Presenter>, kind: String = "detail") {
	        self.presenterBuilder = presenterBuilder
	        self.kind = kind
	    }
	    let kind: String
	    @Instantiated let presenterBuilder: Instantiator<Presenter>
	}

	@Instantiable(generateMock: true)
	public final class Store: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>) {
	        self.screenBuilder = screenBuilder
	    }
	    @Instantiated let screenBuilder: Instantiator<Screen>
	}
	"""#

	private static let loopInLoopReversedProgram = #"""
	// Walks from a presenter along `route`: "o" goes round the outer loop (store, screen), "i" the inner one (detail, presenter).
	func walk(_ name: String, from start: Presenter, route: String) -> String {
	    var line = name + ":"
	    var presenter = start
	    for step in route {
	        line += " | name=\(presenter.name)"
	        if step == "o" {
	            let screen = presenter.store.screenBuilder.instantiate()
	            line += " o title=\(screen.title)"
	            presenter = screen.presenter
	        } else {
	            let detail = presenter.detailBuilder.instantiate()
	            line += " i kind=\(detail.kind)"
	            presenter = detail.presenterBuilder.instantiate()
	        }
	    }
	    return line + " | name=\(presenter.name)"
	}
	typealias P = Presenter.SafeDIMockConfiguration
	typealias D = Detail.SafeDIMockConfiguration
	typealias C = Screen.SafeDIMockConfiguration
	typealias S = Store.SafeDIMockConfiguration
	let configured = P(store: S(screenBuilder: C(title: "T")), name: "N")
	for route in ["ooo", "iii", "oio", "ioi"] {
	    print(walk("Screen.mock default " + route, from: Screen.mock().presenter, route: route))
	    print(walk("Screen.mock configured " + route, from: Screen.mock(safeDIOverrides: .init(presenter: configured)).presenter, route: route))
	    print(walk("Presenter.mock default " + route, from: Presenter.mock(), route: route))
	    print(walk("Presenter.mock configured " + route, from: Presenter.mock(name: "R", safeDIOverrides: .init(detailBuilder: D(kind: "K"), store: configured.store)), route: route))
	    print(walk("Detail.mock " + route, from: Detail.mock(kind: "R", safeDIOverrides: .init(presenterBuilder: configured)).presenterBuilder.instantiate(), route: route))
	    print(walk("Store.mock " + route, from: Store.mock(safeDIOverrides: .init(screenBuilder: C(title: "R"))).screenBuilder.instantiate().presenter, route: route))
	}
	"""#

	private static let mateMadeAgainFixture = #"""
	@Instantiable(generateMock: .public)
	public final class Panel: Instantiable, @unchecked Sendable {
	    public init(cellBuilder: Instantiator<Cell>, rowBuilder: Instantiator<Row>, store: Store) {
	        self.cellBuilder = cellBuilder
	        self.rowBuilder = rowBuilder
	        self.store = store
	    }
	    @Received public let cellBuilder: Instantiator<Cell>
	    @Received public let rowBuilder: Instantiator<Row>
	    @Instantiated public let store: Store
	}

	@Instantiable
	public final class Store: Instantiable, @unchecked Sendable {
	    public init(lazyCell: LazilyInstantiated<Cell>) {
	        self.lazyCell = lazyCell
	    }
	    @Instantiated public let lazyCell: LazilyInstantiated<Cell>
	}

	@Instantiable
	public final class Row: Instantiable, @unchecked Sendable {
	    public init(cellBuilder: Instantiator<Cell>) {
	        self.cellBuilder = cellBuilder
	    }
	    @Received public let cellBuilder: Instantiator<Cell>
	}

	@Instantiable
	public final class Cell: Instantiable, @unchecked Sendable {
	    public init(rowBuilder: Instantiator<Row>, storeBuilder: Instantiator<Store>) {
	        self.rowBuilder = rowBuilder
	        self.storeBuilder = storeBuilder
	    }
	    @Received public let rowBuilder: Instantiator<Row>
	    @Instantiated public let storeBuilder: Instantiator<Store>
	}
	"""#

	private static let mateMadeAgainProgram = #"""
	// Keeps the rows the passed builder makes alive, and prints, along the loop, whether each row comes from it.
	nonisolated(unsafe) var passedRows = [Row]()
	func passed(_ row: Row) -> Row { passedRows.append(row); return row }
	func from(_ row: Row) -> String { passedRows.contains { $0 === row } ? "passed" : "own" }
	func walk(_ name: String, _ panel: Panel) -> String {
	    var line = name + ":"
	    line += " panel row=\(from(panel.rowBuilder.instantiate()))"
	    var cell = panel.store.lazyCell.instance
	    for round in 1...3 {
	        let row = cell.rowBuilder.instantiate()
	        line += " | \(round) cell row=\(from(row))"
	        cell = cell.storeBuilder.instantiate().lazyCell.instance
	    }
	    return line
	}
	let cellBuilder = Instantiator<Cell> { Cell(rowBuilder: Instantiator { Row(cellBuilder: Instantiator { fatalError() }) }, storeBuilder: Instantiator { fatalError() }) }
	func rowBuilder(_ cells: Instantiator<Cell>) -> Instantiator<Row> { Instantiator { passed(Row(cellBuilder: cells)) } }
	print(walk("Panel.mock, nothing passed", Panel.mock()))
	print(walk("Panel.mock, row builder passed", Panel.mock(rowBuilder: rowBuilder(Instantiator { fatalError() }))))
	"""#

	private static let sendableBuilderReplacedFixture = #"""
	@Instantiable(generateMock: .public)
	public final class Panel: Instantiable, @unchecked Sendable {
	    public init(store: Store, rowBuilder: SendableInstantiator<Row>) {
	        self.store = store
	        self.rowBuilder = rowBuilder
	    }
	    @Instantiated public let store: Store
	    @Received public let rowBuilder: SendableInstantiator<Row>
	}

	@Instantiable
	public final class Store: Instantiable, @unchecked Sendable {
	    public init(rowBuilder: SendableInstantiator<Row>) {
	        self.rowBuilder = rowBuilder
	    }
	    @Instantiated public let rowBuilder: SendableInstantiator<Row>
	}

	@Instantiable
	public final class Row: Instantiable, @unchecked Sendable {
	    public init(cellBuilder: Instantiator<Cell>) {
	        self.cellBuilder = cellBuilder
	    }
	    @Instantiated public let cellBuilder: Instantiator<Cell>
	}

	@Instantiable
	public final class Cell: Instantiable, @unchecked Sendable {
	    public init(rowBuilder: SendableInstantiator<Row>) {
	        self.rowBuilder = rowBuilder
	    }
	    @Received public let rowBuilder: SendableInstantiator<Row>
	}
	"""#

	private static let sendableBuilderReplacedProgram = #"""
	// Prints whether each row builder of the tree is the one passed to the mock, by the row it makes. The passed rows are kept
	// alive, so that a later row cannot take a freed one's identity.
	nonisolated(unsafe) var passedRows = [Row]()
	func from(_ row: Row) -> String { passedRows.contains { $0 === row } ? "passed" : "own" }
	let passedBuilder = SendableInstantiator<Row> { let row = Row(cellBuilder: Instantiator { fatalError() }); passedRows.append(row); return row }
	func walk(_ name: String, _ panel: Panel) -> String {
	    var line = name + ":"
	    line += " panel=\(from(panel.rowBuilder.instantiate()))"
	    let storeRow = panel.store.rowBuilder.instantiate()
	    line += " store=\(from(storeRow))"
	    if from(storeRow) == "own" { line += " cell=\(from(storeRow.cellBuilder.instantiate().rowBuilder.instantiate()))" }
	    return line
	}
	print(walk("Panel.mock, nothing passed", Panel.mock()))
	print(walk("Panel.mock, row builder passed", Panel.mock(rowBuilder: passedBuilder)))
	"""#

	/// What the two-store loop prints: 2.4.6's print but for the four lines of `Presenter.mock` with both stores overridden,
	/// where each store keeps its own override in every round, as it does from `Screen.mock`. This is a deliberate difference
	/// from 2.4.6: from round 2 on, 2.4.6 hands both stores the override of the store the
	/// test came through, which loses the other store’s override after one round. If the new mock code cannot keep each
	/// store's override within the loop's own size, 2.4.7 keeps 2.4.6's values: pass `twoDependenciesReleasedPrint` instead.
	private static let twoDependenciesPrint = #"""
	Screen.mock default, first first first: root title=screen | 1 first=store second=store via first title=screen | 2 first=store second=store via first title=screen | 3 first=store second=store via first title=screen | then first=store second=store
	Screen.mock A/B, first first first: root title=root | 1 first=A second=B via first title=fromFirst | 2 first=A second=B via first title=fromFirst | 3 first=A second=B via first title=fromFirst | then first=A second=B
	Presenter.mock default, first first first: | 1 first=store second=store via first title=screen | 2 first=store second=store via first title=screen | 3 first=store second=store via first title=screen | then first=store second=store
	Presenter.mock A/B, first first first: | 1 first=A second=B via first title=fromFirst | 2 first=A second=B via first title=fromFirst | 3 first=A second=B via first title=fromFirst | then first=A second=B
	Screen.mock default, second second second: root title=screen | 1 first=store second=store via second title=screen | 2 first=store second=store via second title=screen | 3 first=store second=store via second title=screen | then first=store second=store
	Screen.mock A/B, second second second: root title=root | 1 first=A second=B via second title=fromSecond | 2 first=A second=B via second title=fromSecond | 3 first=A second=B via second title=fromSecond | then first=A second=B
	Presenter.mock default, second second second: | 1 first=store second=store via second title=screen | 2 first=store second=store via second title=screen | 3 first=store second=store via second title=screen | then first=store second=store
	Presenter.mock A/B, second second second: | 1 first=A second=B via second title=fromSecond | 2 first=A second=B via second title=fromSecond | 3 first=A second=B via second title=fromSecond | then first=A second=B
	Screen.mock default, first second first: root title=screen | 1 first=store second=store via first title=screen | 2 first=store second=store via second title=screen | 3 first=store second=store via first title=screen | then first=store second=store
	Screen.mock A/B, first second first: root title=root | 1 first=A second=B via first title=fromFirst | 2 first=A second=B via second title=fromSecond | 3 first=A second=B via first title=fromFirst | then first=A second=B
	Presenter.mock default, first second first: | 1 first=store second=store via first title=screen | 2 first=store second=store via second title=screen | 3 first=store second=store via first title=screen | then first=store second=store
	Presenter.mock A/B, first second first: | 1 first=A second=B via first title=fromFirst | 2 first=A second=B via second title=fromSecond | 3 first=A second=B via first title=fromFirst | then first=A second=B
	Screen.mock default, second first second: root title=screen | 1 first=store second=store via second title=screen | 2 first=store second=store via first title=screen | 3 first=store second=store via second title=screen | then first=store second=store
	Screen.mock A/B, second first second: root title=root | 1 first=A second=B via second title=fromSecond | 2 first=A second=B via first title=fromFirst | 3 first=A second=B via second title=fromSecond | then first=A second=B
	Presenter.mock default, second first second: | 1 first=store second=store via second title=screen | 2 first=store second=store via first title=screen | 3 first=store second=store via second title=screen | then first=store second=store
	Presenter.mock A/B, second first second: | 1 first=A second=B via second title=fromSecond | 2 first=A second=B via first title=fromFirst | 3 first=A second=B via second title=fromSecond | then first=A second=B
	Store.mock default: | 1 via first title=screen | 2 first=store second=store via second title=screen | 3 first=store second=store via first title=screen | then first=store second=store
	Store.mock name R title T: | 1 via first title=T | 2 first=store second=store via second title=T | 3 first=store second=store via first title=T | then first=store second=store
	Store.mock name R title T, second route: | 1 via second title=T | 2 first=store second=store via first title=T | 3 first=store second=store via second title=T | then first=store second=store
	"""#

	/// What the two-store loop printed with published 2.4.6's code.
	private static let twoDependenciesReleasedPrint = #"""
	Screen.mock default, first first first: root title=screen | 1 first=store second=store via first title=screen | 2 first=store second=store via first title=screen | 3 first=store second=store via first title=screen | then first=store second=store
	Screen.mock A/B, first first first: root title=root | 1 first=A second=B via first title=fromFirst | 2 first=A second=B via first title=fromFirst | 3 first=A second=B via first title=fromFirst | then first=A second=B
	Presenter.mock default, first first first: | 1 first=store second=store via first title=screen | 2 first=store second=store via first title=screen | 3 first=store second=store via first title=screen | then first=store second=store
	Presenter.mock A/B, first first first: | 1 first=A second=B via first title=fromFirst | 2 first=A second=A via first title=fromFirst | 3 first=A second=A via first title=fromFirst | then first=A second=A
	Screen.mock default, second second second: root title=screen | 1 first=store second=store via second title=screen | 2 first=store second=store via second title=screen | 3 first=store second=store via second title=screen | then first=store second=store
	Screen.mock A/B, second second second: root title=root | 1 first=A second=B via second title=fromSecond | 2 first=A second=B via second title=fromSecond | 3 first=A second=B via second title=fromSecond | then first=A second=B
	Presenter.mock default, second second second: | 1 first=store second=store via second title=screen | 2 first=store second=store via second title=screen | 3 first=store second=store via second title=screen | then first=store second=store
	Presenter.mock A/B, second second second: | 1 first=A second=B via second title=fromSecond | 2 first=B second=B via second title=fromSecond | 3 first=B second=B via second title=fromSecond | then first=B second=B
	Screen.mock default, first second first: root title=screen | 1 first=store second=store via first title=screen | 2 first=store second=store via second title=screen | 3 first=store second=store via first title=screen | then first=store second=store
	Screen.mock A/B, first second first: root title=root | 1 first=A second=B via first title=fromFirst | 2 first=A second=B via second title=fromSecond | 3 first=A second=B via first title=fromFirst | then first=A second=B
	Presenter.mock default, first second first: | 1 first=store second=store via first title=screen | 2 first=store second=store via second title=screen | 3 first=store second=store via first title=screen | then first=store second=store
	Presenter.mock A/B, first second first: | 1 first=A second=B via first title=fromFirst | 2 first=A second=A via second title=fromFirst | 3 first=A second=A via first title=fromFirst | then first=A second=A
	Screen.mock default, second first second: root title=screen | 1 first=store second=store via second title=screen | 2 first=store second=store via first title=screen | 3 first=store second=store via second title=screen | then first=store second=store
	Screen.mock A/B, second first second: root title=root | 1 first=A second=B via second title=fromSecond | 2 first=A second=B via first title=fromFirst | 3 first=A second=B via second title=fromSecond | then first=A second=B
	Presenter.mock default, second first second: | 1 first=store second=store via second title=screen | 2 first=store second=store via first title=screen | 3 first=store second=store via second title=screen | then first=store second=store
	Presenter.mock A/B, second first second: | 1 first=A second=B via second title=fromSecond | 2 first=B second=B via first title=fromSecond | 3 first=B second=B via second title=fromSecond | then first=B second=B
	Store.mock default: | 1 via first title=screen | 2 first=store second=store via second title=screen | 3 first=store second=store via first title=screen | then first=store second=store
	Store.mock name R title T: | 1 via first title=T | 2 first=store second=store via second title=T | 3 first=store second=store via first title=T | then first=store second=store
	Store.mock name R title T, second route: | 1 via second title=T | 2 first=store second=store via first title=T | 3 first=store second=store via second title=T | then first=store second=store
	"""#
}
