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

/// A public mock’s `mock()` takes the value or builder its type receives, and a dependency loop can read or build a value
/// under the same label. Each test passes one and says which object every reader holds: the passed one wherever the mocked
/// type’s own is read, and another type’s own where that type builds the label nearer.
struct SafeDIToolPublicMockPassedInLoopTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests – the mocked type’s own statement

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsPassedInstance_whenLoopBuildsReceivedTypeToo(reversed: Bool) async throws {
		// `Profile` receives a `player` that `Login`, a member of a loop of builders, builds too.
		try await expect("passed true, login’s own true, not passed false", from: """
		public func probe() -> String {
			let passed = Player(queueBuilder: Instantiator { fatalError() })
			let profile = Profile.mock(player: passed)
			return "passed \\(profile.player === passed), login’s own \\(profile.loginBuilder.instantiate().player !== passed), not passed \\(Profile.mock().player === passed)"
		}
		""", types: [
			"""
			@Instantiable(generateMock: .public)
			public final class Profile: Instantiable {
				public init(loginBuilder: Instantiator<Login>, player: Player) {
					self.loginBuilder = loginBuilder
					self.player = player
				}

				@Instantiated let loginBuilder: Instantiator<Login>
				@Received let player: Player
			}
			""",
			"""
			@Instantiable
			public final class Login: Instantiable {
				public init(player: Player) {
					self.player = player
				}

				@Instantiated let player: Player
			}
			""",
			"""
			@Instantiable
			public final class Player: Instantiable {
				public init(queueBuilder: Instantiator<Queue>) {
					self.queueBuilder = queueBuilder
				}

				@Instantiated let queueBuilder: Instantiator<Queue>
			}
			""",
			"""
			@Instantiable
			public final class Queue: Instantiable {
				public init(loginBuilder: Instantiator<Login>) {
					self.loginBuilder = loginBuilder
				}

				@Instantiated let loginBuilder: Instantiator<Login>
			}
			""",
		], reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPassedInstanceToChild_whenChildReceivesWhatLoopBuildsToo(reversed: Bool) async throws {
		// `Shelf`, a child of the mocked type, receives a `player` that the loop its own `loginBuilder` starts builds too.
		try await expect("passed true, login’s own true", from: """
		public func probe() -> String {
			let passed = Player(loginBuilder: Instantiator { fatalError() })
			let shelf = Profile.mock(player: passed).shelf
			return "passed \\(shelf.player === passed), login’s own \\(shelf.loginBuilder.instantiate().player !== passed)"
		}
		""", types: [
			"""
			@Instantiable(generateMock: .public)
			public final class Profile: Instantiable {
				public init(shelf: Shelf) {
					self.shelf = shelf
				}

				@Instantiated let shelf: Shelf
			}
			""",
			"""
			@Instantiable
			public final class Shelf: Instantiable {
				public init(player: Player, loginBuilder: Instantiator<Login>) {
					self.player = player
					self.loginBuilder = loginBuilder
				}

				@Received let player: Player
				@Instantiated let loginBuilder: Instantiator<Login>
			}
			""",
			"""
			@Instantiable
			public final class Login: Instantiable {
				public init(player: Player) {
					self.player = player
				}

				@Instantiated let player: Player
			}
			""",
			"""
			@Instantiable
			public final class Player: Instantiable {
				public init(loginBuilder: Instantiator<Login>) {
					self.loginBuilder = loginBuilder
				}

				@Instantiated let loginBuilder: Instantiator<Login>
			}
			""",
		], reversed: reversed)
	}

	@Test(arguments: [(false, "Instantiator"), (true, "Instantiator"), (false, "SendableInstantiator"), (true, "SendableInstantiator")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsPassedBuilder_whenLoopBuildsReceivedBuilderToo(reversed: Bool, builder: String) async throws {
		// `Reader` receives a `screenBuilder` that `Page`, which `Screen` builds, declares again.
		try await expect("passed true, page’s own true, not passed false", from: """
		public func probe() -> String {
			let passed = Screen(page: Page(screenBuilder: \(builder) { fatalError() }), readerBuilder: \(builder) { fatalError() })
			let reader = Reader.mock(screenBuilder: \(builder) { passed })
			let own = Reader.mock().screenBuilder.instantiate()
			return "passed \\(reader.screenBuilder.instantiate() === passed), page’s own \\(own.page.screenBuilder.instantiate() !== own), not passed \\(own === passed)"
		}
		""", types: [
			"""
			@Instantiable
			public final class Screen: Instantiable, @unchecked Sendable {
				public init(page: Page, readerBuilder: \(builder)<Reader>) {
					self.page = page
					self.readerBuilder = readerBuilder
				}

				@Instantiated let page: Page
				@Instantiated let readerBuilder: \(builder)<Reader>
			}
			""",
			"""
			@Instantiable
			public final class Page: Instantiable, @unchecked Sendable {
				public init(screenBuilder: \(builder)<Screen>) {
					self.screenBuilder = screenBuilder
				}

				@Instantiated let screenBuilder: \(builder)<Screen>
			}
			""",
			"""
			@Instantiable(generateMock: .public)
			public final class Reader: Instantiable, @unchecked Sendable {
				public init(screenBuilder: \(builder)<Screen>) {
					self.screenBuilder = screenBuilder
				}

				@Received let screenBuilder: \(builder)<Screen>
			}
			""",
		], reversed: reversed)
	}

	// MARK: Tests – a builder only the mocked type’s body makes

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPassedBuilderToLoop_whenLoopReceivesLabelNoMemberBuilds(reversed: Bool) async throws {
		// `Panel` receives `twinBuilder`, which nothing in its loop builds, so the mock builds it, of a type that is itself a
		// member of the loop: the wrapper is made again in a function of its own.
		try await expect("passed true, on the next lap true, not passed false", from: """
		public func probe() -> String {
			let passed = Leaf(shelfBuilder: Instantiator { fatalError() })
			func panel(of home: Home) -> Panel {
				home.shelf.panelBuilder.instantiate().value
			}
			let home = Home.mock(twinBuilder: SendableInstantiator { passed })
			let nextLap = panel(of: home).leafBuilder.instantiate().shelfBuilder.instantiate().panelBuilder.instantiate().value
			return "passed \\(panel(of: home).twinBuilder.instantiate() === passed), on the next lap \\(nextLap.twinBuilder.instantiate() === passed), not passed \\(panel(of: Home.mock()).twinBuilder.instantiate() === passed)"
		}
		""", types: [
			"""
			@Instantiable
			public final class Leaf: Instantiable, @unchecked Sendable {
				public init(shelfBuilder: Instantiator<Shelf>) {
					self.shelfBuilder = shelfBuilder
				}

				@Instantiated let shelfBuilder: Instantiator<Shelf>
			}
			""",
			"""
			public final class AnyPanel: Sendable {
				public init(_ value: Panel) {
					self.value = value
				}

				let value: Panel
			}
			""",
			"""
			@Instantiable
			public final class Shelf: Instantiable, @unchecked Sendable {
				public init(panelBuilder: SendableErasedInstantiator<(), AnyPanel>) {
					self.panelBuilder = panelBuilder
				}

				@Instantiated(fulfilledByType: "Panel", erasedToConcreteExistential: true) let panelBuilder: SendableErasedInstantiator<(), AnyPanel>
			}
			""",
			"""
			@Instantiable
			public final class Panel: Instantiable, @unchecked Sendable {
				public init(leafBuilder: SendableInstantiator<Leaf>, twinBuilder: SendableInstantiator<Leaf>) {
					self.leafBuilder = leafBuilder
					self.twinBuilder = twinBuilder
				}

				@Instantiated let leafBuilder: SendableInstantiator<Leaf>
				@Received let twinBuilder: SendableInstantiator<Leaf>
			}
			""",
			"""
			@Instantiable(generateMock: .public)
			public final class Home: Instantiable, @unchecked Sendable {
				public init(shelf: Shelf) {
					self.shelf = shelf
				}

				@Instantiated let shelf: Shelf
			}
			""",
		], reversed: reversed)
	}

	// MARK: Tests – a type that builds the label nearer

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsStoresOwnRow_whenStoreBuildsPassedBuildersLabelNearer(reversed: Bool) async throws {
		// `Store` builds both builders of the loop itself. The loop entered from the mocked type’s own `cellBuilder` holds the
		// passed row; entered from `Store`’s, it never does, on the first lap or the next.
		try await expect("panel’s true, store’s false, store’s next lap false", from: Self.probe(builder: "Instantiator", store: "panel.storeBuilder.instantiate()"), types: Self.nearerStoreTypes(
			builder: "Instantiator",
			storeProperty: "storeBuilder: Instantiator<Store>",
		), reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsStoresOwnRow_whenStoreOfSendableLoopBuildsPassedBuildersLabelNearer(reversed: Bool) async throws {
		// The same loop of `SendableInstantiator`s, whose members’ functions take a struct that is `Sendable`.
		try await expect("panel’s true, store’s false, store’s next lap false", from: Self.probe(builder: "SendableInstantiator", store: "panel.store"), types: Self.nearerStoreTypes(
			builder: "SendableInstantiator",
			storeProperty: "store: Store",
		), reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsStoresOwnRowAndPage_whenStoreBuildsPassedBuildersOfTwoLoopsNearer(reversed: Bool) async throws {
		// `Row` and `Cell` are one loop, `Page` and `Tab` another. Each call of a loop’s function says where that loop was
		// entered, and hands the badge `mock()` was told to give `Page`, whichever loop it is of.
		try await expect("row: panel’s true, store’s false; page: panel’s true, store’s false; badges: given, given, store’s", from: """
		public func probe() -> String {
			let passedRow = Row(badge: Badge(name: "passed"), cellBuilder: Instantiator { fatalError() })
			let passedPage = Page(badge: Badge(name: "passed"), tabBuilder: Instantiator { fatalError() })
			let panel = Panel.mock(pageBuilder: Instantiator { passedPage }, rowBuilder: Instantiator { passedRow })
			let storesCell = panel.storeBuilder.instantiate().cellBuilder.instantiate()
			let storesTab = panel.storeBuilder.instantiate().tabBuilder.instantiate()
			let configured = Panel.mock(safeDIOverrides: .init(
				storeBuilder: .init(pageBuilder: .init(badge: .init(name: "store’s"))),
				rowBuilder: .init(badge: .init(name: "given")),
				pageBuilder: .init(badge: .init(name: "given"))
			))
			let badges = [
				configured.cellBuilder.instantiate().rowBuilder.instantiate().badge.name,
				configured.tabBuilder.instantiate().pageBuilder.instantiate().badge.name,
				configured.storeBuilder.instantiate().tabBuilder.instantiate().pageBuilder.instantiate().badge.name,
			].joined(separator: ", ")
			return "row: panel’s \\(panel.cellBuilder.instantiate().rowBuilder.instantiate() === passedRow), store’s \\(storesCell.rowBuilder.instantiate() === passedRow); page: panel’s \\(panel.tabBuilder.instantiate().pageBuilder.instantiate() === passedPage), store’s \\(storesTab.pageBuilder.instantiate() === passedPage); badges: \\(badges)"
		}
		""", types: [
			"""
			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
				public init(storeBuilder: Instantiator<Store>, rowBuilder: Instantiator<Row>, cellBuilder: Instantiator<Cell>, pageBuilder: Instantiator<Page>, tabBuilder: Instantiator<Tab>) {
					self.storeBuilder = storeBuilder
					self.rowBuilder = rowBuilder
					self.cellBuilder = cellBuilder
					self.pageBuilder = pageBuilder
					self.tabBuilder = tabBuilder
				}

				@Instantiated let storeBuilder: Instantiator<Store>
				@Received let rowBuilder: Instantiator<Row>
				@Received let cellBuilder: Instantiator<Cell>
				@Received let pageBuilder: Instantiator<Page>
				@Received let tabBuilder: Instantiator<Tab>
			}
			""",
			"""
			@Instantiable
			public final class Store: Instantiable {
				public init(rowBuilder: Instantiator<Row>, cellBuilder: Instantiator<Cell>, pageBuilder: Instantiator<Page>, tabBuilder: Instantiator<Tab>) {
					self.rowBuilder = rowBuilder
					self.cellBuilder = cellBuilder
					self.pageBuilder = pageBuilder
					self.tabBuilder = tabBuilder
				}

				@Instantiated let rowBuilder: Instantiator<Row>
				@Instantiated let cellBuilder: Instantiator<Cell>
				@Instantiated let pageBuilder: Instantiator<Page>
				@Instantiated let tabBuilder: Instantiator<Tab>
			}
			""",
		] + [("Row", "row", "Cell", "cell"), ("Page", "page", "Tab", "tab")].flatMap { mate, mateLabel, other, otherLabel in
			[
				"""
				@Instantiable
				public final class \(mate): Instantiable {
					public init(badge: Badge, \(otherLabel)Builder: Instantiator<\(other)>) {
						self.badge = badge
						self.\(otherLabel)Builder = \(otherLabel)Builder
					}

					@Instantiated let badge: Badge
					@Received let \(otherLabel)Builder: Instantiator<\(other)>
				}
				""",
				"""
				@Instantiable
				public final class \(other): Instantiable {
					public init(\(mateLabel)Builder: Instantiator<\(mate)>) {
						self.\(mateLabel)Builder = \(mateLabel)Builder
					}

					@Received let \(mateLabel)Builder: Instantiator<\(mate)>
				}
				""",
			]
		} + [
			"""
			@Instantiable
			public final class Badge: Instantiable {
				public init(name: String = "built") {
					self.name = name
				}

				let name: String
			}
			""",
		], reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsStoresOwnRow_whenStoreReceivesOneBuilderOfLoop(reversed: Bool) async throws {
		// `Store` builds `rowBuilder` and `cellBuilder` itself and receives `tileBuilder`, so its loop has functions of its own,
		// which the mocked type’s body never enters and which never hold the passed row. The `Tile` it receives does.
		try await expect("panel’s true, store’s false, store’s tile’s true", from: """
		public func probe() -> String {
			let passed = Row(cellBuilder: Instantiator { fatalError() }, tileBuilder: Instantiator { fatalError() })
			let panel = Panel.mock(rowBuilder: Instantiator { passed })
			let storesCell = panel.store.cellBuilder.instantiate()
			return "panel’s \\(panel.cellBuilder.instantiate().rowBuilder.instantiate() === passed), store’s \\(storesCell.rowBuilder.instantiate() === passed), store’s tile’s \\(storesCell.tileBuilder.instantiate().rowBuilder.instantiate() === passed)"
		}
		""", types: [
			"""
			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
				public init(rowBuilder: Instantiator<Row>, cellBuilder: Instantiator<Cell>, tileBuilder: Instantiator<Tile>, store: Store) {
					self.rowBuilder = rowBuilder
					self.cellBuilder = cellBuilder
					self.tileBuilder = tileBuilder
					self.store = store
				}

				@Received let rowBuilder: Instantiator<Row>
				@Instantiated let cellBuilder: Instantiator<Cell>
				@Instantiated let tileBuilder: Instantiator<Tile>
				@Instantiated let store: Store
			}
			""",
			"""
			@Instantiable
			public final class Store: Instantiable {
				public init(rowBuilder: Instantiator<Row>, cellBuilder: Instantiator<Cell>, tileBuilder: Instantiator<Tile>) {
					self.rowBuilder = rowBuilder
					self.cellBuilder = cellBuilder
					self.tileBuilder = tileBuilder
				}

				@Instantiated let rowBuilder: Instantiator<Row>
				@Instantiated let cellBuilder: Instantiator<Cell>
				@Received let tileBuilder: Instantiator<Tile>
			}
			""",
			"""
			@Instantiable
			public final class Row: Instantiable {
				public init(cellBuilder: Instantiator<Cell>, tileBuilder: Instantiator<Tile>) {
					self.cellBuilder = cellBuilder
					self.tileBuilder = tileBuilder
				}

				@Received let cellBuilder: Instantiator<Cell>
				@Received let tileBuilder: Instantiator<Tile>
			}
			""",
			"""
			@Instantiable
			public final class Cell: Instantiable {
				public init(tileBuilder: Instantiator<Tile>, rowBuilder: Instantiator<Row>) {
					self.tileBuilder = tileBuilder
					self.rowBuilder = rowBuilder
				}

				@Received let tileBuilder: Instantiator<Tile>
				@Received let rowBuilder: Instantiator<Row>
			}
			""",
			"""
			@Instantiable
			public final class Tile: Instantiable {
				public init(rowBuilder: Instantiator<Row>) {
					self.rowBuilder = rowBuilder
				}

				@Received let rowBuilder: Instantiator<Row>
			}
			""",
		], reversed: reversed)
	}

	// MARK: Tests – another module’s types

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPassedBuilderToAnotherModulesType_whenItsLoopClosesOnMockedType(reversed: Bool) async throws {
		// `Engine`, a type of another module, receives a builder that nothing above it builds and builds the mocked `Screen`
		// again behind a protocol.
		let library = [
			"public protocol Page: Sendable {}",
			"""
			@Instantiable
			public final class Loader: Instantiable, Sendable {
				public init(engine: Engine) {
					self.engine = engine
				}

				@Instantiated public let engine: Engine
			}
			""",
			"""
			@Instantiable
			public final class Engine: Instantiable, Sendable {
				public init(screenBuilder: SendableErasedInstantiator<(), any Page>, otherLoaderBuilder: SendableInstantiator<Loader>) {
					self.screenBuilder = screenBuilder
					self.otherLoaderBuilder = otherLoaderBuilder
				}

				@Instantiated(fulfilledByType: "Screen") public let screenBuilder: SendableErasedInstantiator<(), any Page>
				@Received public let otherLoaderBuilder: SendableInstantiator<Loader>
			}
			""",
		]
		try await expect("passed true, on the next lap true, not passed false", modules: [
			ModuleFixture(name: "Library", packageName: "Library", swiftFileContent: (reversed ? library.reversed() : library).map { "import SafeDI\n\n" + $0 }),
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: [
				"""
				@Instantiable(fulfillingAdditionalTypes: [(any Page).self], generateMock: .public)
				public final class Screen: Instantiable, Page, Sendable {
					public init(loaderBuilder: SendableInstantiator<Loader>) {
						self.loaderBuilder = loaderBuilder
					}

					@Instantiated let loaderBuilder: SendableInstantiator<Loader>
				}
				""",
				"""
				public func probe() -> String {
					let passed = Loader(engine: Engine(screenBuilder: SendableErasedInstantiator { fatalError() }, otherLoaderBuilder: SendableInstantiator { fatalError() }))
					func holdsPassed(_ screen: Screen) -> Bool {
						screen.loaderBuilder.instantiate().engine.otherLoaderBuilder.instantiate() === passed
					}
					let screen = Screen.mock(otherLoaderBuilder: SendableInstantiator { passed })
					let nextScreen = screen.loaderBuilder.instantiate().engine.screenBuilder.instantiate() as! Screen
					return "passed \\(holdsPassed(screen)), on the next lap \\(holdsPassed(nextScreen)), not passed \\(holdsPassed(.mock()))"
				}
				""",
			].map { "import Library\nimport SafeDI\n\n" + $0 }, dependencies: ["Library"]),
		])
	}

	// MARK: Tests – growth

	/// What the generator reads to say whether a loop holds the builders `mock()` was passed grows with the builders of the
	/// loop: one twice as long reads no more for each of its builders, though a type beneath the mock builds them all again.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLoopsBuildersInStepWithTheirNumber_whenLoopDoubles() async throws {
		let small = try await loopWork(loopLength: 6)
		let large = try await loopWork(loopLength: 12)
		#expect(small.matesRead > 0)
		#expect(small.callsRead > 0)
		#expect(large.matesRead * small.madeAgainCount <= small.matesRead * large.madeAgainCount, "\(small) \(large)")
		#expect(large.callsRead * small.madeAgainCount <= small.callsRead * large.madeAgainCount, "\(small) \(large)")
		#expect((small.madeAgainCount, large.madeAgainCount) == (6, 12))
	}

	/// Twice as many public mocks of one loop read exactly twice as much, as each writes the loop’s functions once, and a
	/// loop that lies beneath twice as many types reads no more.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLoopsBuildersOncePerMock_whenMocksOrTypesAboveLoopDouble() async throws {
		let one = try await loopWork(loopLength: 6, mockCount: 4, layerCount: 4)
		let twiceTheMocks = try await loopWork(loopLength: 6, mockCount: 8, layerCount: 4)
		let twiceTheLayers = try await loopWork(loopLength: 6, mockCount: 4, layerCount: 8)
		#expect(one.matesRead > 0)
		#expect(one.callsRead > 0)
		#expect((twiceTheMocks.matesRead, twiceTheMocks.callsRead) == (2 * one.matesRead, 2 * one.callsRead))
		#expect((twiceTheLayers.matesRead, twiceTheLayers.callsRead) == (one.matesRead, one.callsRead))
	}

	/// Twice as many loops beneath one public mock read at most twice as much, though one type builds the builders of all of
	/// them, and so do twice as many types that each build them all. Each call names its own loop alone, so the mock says
	/// where a loop was entered exactly twice as often.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachLoopOnce_whenLoopsOrTypesThatBuildThemDouble() async throws {
		let one = try await loopWork(loopLength: 2, loopCount: 8, storeCount: 2)
		let twiceTheLoops = try await loopWork(loopLength: 2, loopCount: 16, storeCount: 2)
		let twiceTheStores = try await loopWork(loopLength: 2, loopCount: 8, storeCount: 4)
		#expect(one.matesRead > 0)
		#expect(one.callsRead > 0)
		#expect(twiceTheLoops.matesRead <= 2 * one.matesRead, "\(one) \(twiceTheLoops)")
		#expect(twiceTheLoops.callsRead <= 2 * one.callsRead, "\(one) \(twiceTheLoops)")
		#expect(one.entriesNamed > 0)
		#expect(twiceTheLoops.entriesNamed == 2 * one.entriesNamed, "\(one) \(twiceTheLoops)")
		#expect(twiceTheStores.matesRead <= 2 * one.matesRead, "\(one) \(twiceTheStores)")
		#expect(twiceTheStores.callsRead <= 2 * one.callsRead, "\(one) \(twiceTheStores)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// How many elements `GenerationWork.Step.findingMockLoopMembersReadFromMock` and `findingMockLoopVariantsEnteredFromMock`
	/// count for `loopCount` loops of `loopLength` builders each that `mockCount` public mocks receive and `storeCount` types,
	/// `layerCount` types beneath each mock, build again, how many of the builders the loops’ functions make again in the
	/// first mock, and how often it names what says where a loop was entered.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func loopWork(loopLength: Int, loopCount: Int = 1, mockCount: Int = 1, layerCount: Int = 0, storeCount: Int = 1) async throws -> (matesRead: Int, callsRead: Int, madeAgainCount: Int, entriesNamed: Int) {
		func type(named name: String, attribute: String = "@Instantiable", holding properties: [(attribute: String, label: String, type: String)]) -> String {
			"""
			\(attribute)
			public final class \(name): Instantiable {
				public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "\t\tself.\($0.label) = \($0.label)" }.joined(separator: "\n"))
				}

			\(properties.map { "\t\($0.attribute) let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}
			"""
		}
		func builder(_ index: Int, attribute: String) -> (attribute: String, label: String, type: String) {
			(attribute, "row\(index)Builder", "Instantiator<Row\(index)>")
		}
		let builderCount = loopCount * loopLength
		let received = (0..<builderCount).map { builder($0, attribute: "@Received") }
		let panels = (0..<mockCount).map { type(named: "Panel\($0)", attribute: "@Instantiable(generateMock: .public)", holding: received + [("@Instantiated", "layer0", "Layer0")]) }
		let layers = (0...layerCount).map { index in
			type(named: "Layer\(index)", holding: index < layerCount ? [("@Instantiated", "layer\(index + 1)", "Layer\(index + 1)")] : (0..<storeCount).map { ("@Instantiated", "store\($0)Builder", "Instantiator<Store\($0)>") })
		}
		let stores = (0..<storeCount).map { type(named: "Store\($0)", holding: (0..<builderCount).map { builder($0, attribute: "@Instantiated") }) }
		let types = panels + layers + stores + (0..<builderCount).map { type(named: "Row\($0)", holding: [builder($0 / loopLength * loopLength + ($0 + 1) % loopLength, attribute: "@Received")]) }
		let workTotals = GenerationWorkTotals()
		let output = try await GenerationWork.$observer.withValue(workTotals.observer) {
			try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		let mock = try #require(output.mockFiles["Panel0+SafeDIMock.swift"])
		return (
			matesRead: workTotals.recorded.filter { $0.step == .findingMockLoopMembersReadFromMock }.reduce(0) { $0 + $1.elementCount },
			callsRead: workTotals.recorded.filter { $0.step == .findingMockLoopVariantsEnteredFromMock }.reduce(0) { $0 + $1.elementCount },
			madeAgainCount: mock.components(separatedBy: "Builder, let row").count - 1,
			entriesNamed: mock.components(separatedBy: "__safeDI_entersFromMock_").count - 1,
		)
	}

	/// Which of `Panel`’s and `Store`’s loops hold the row builder passed to `Panel.mock(rowBuilder:)`.
	private static func probe(builder: String, store: String) -> String {
		"""
		public func probe() -> String {
			let passed = Row(cellBuilder: \(builder) { fatalError() })
			let panel = Panel.mock(rowBuilder: \(builder) { passed })
			let storesCell = \(store).rowBuilder.instantiate().cellBuilder.instantiate()
			let nextLap = storesCell.rowBuilder.instantiate().cellBuilder
			return "panel’s \\(panel.cellBuilder.instantiate().rowBuilder.instantiate() === passed), store’s \\(storesCell.rowBuilder.instantiate() === passed), store’s next lap \\(storesCell.rowBuilder.instantiate() !== passed && nextLap.instantiate().rowBuilder.instantiate() === passed)"
		}
		"""
	}

	/// `Panel`, which receives the two builders of a loop, `Row` and `Cell`, and holds a `Store`, which builds both itself.
	private static func nearerStoreTypes(builder: String, storeProperty: String) -> [String] {
		let storeLabel = storeProperty.prefix { $0 != ":" }
		return [
			"""
			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable, @unchecked Sendable {
				public init(rowBuilder: \(builder)<Row>, cellBuilder: \(builder)<Cell>, \(storeProperty)) {
					self.rowBuilder = rowBuilder
					self.cellBuilder = cellBuilder
					self.\(storeLabel) = \(storeLabel)
				}

				@Received let rowBuilder: \(builder)<Row>
				@Received let cellBuilder: \(builder)<Cell>
				@Instantiated let \(storeProperty)
			}
			""",
			"""
			@Instantiable
			public final class Store: Instantiable, @unchecked Sendable {
				public init(rowBuilder: \(builder)<Row>, cellBuilder: \(builder)<Cell>) {
					self.rowBuilder = rowBuilder
					self.cellBuilder = cellBuilder
				}

				@Instantiated let rowBuilder: \(builder)<Row>
				@Instantiated let cellBuilder: \(builder)<Cell>
			}
			""",
			"""
			@Instantiable
			public final class Row: Instantiable, @unchecked Sendable {
				public init(cellBuilder: \(builder)<Cell>) {
					self.cellBuilder = cellBuilder
				}

				@Received let cellBuilder: \(builder)<Cell>
			}
			""",
			"""
			@Instantiable
			public final class Cell: Instantiable, @unchecked Sendable {
				public init(rowBuilder: \(builder)<Row>) {
					self.rowBuilder = rowBuilder
				}

				@Received let rowBuilder: \(builder)<Row>
			}
			""",
		]
	}

	/// Generates code for `types`, runs `probe()` of `source` with it, and expects the string it returns.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expect(_ expected: String, from source: String, types: [String], reversed: Bool, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let files = (reversed ? types.reversed() : types) + [source]
		try await expect(expected, modules: [ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: files.map { "import SafeDI\n\n" + $0 })], sourceLocation: sourceLocation)
	}

	/// Generates code for `modules`, runs the last one’s `probe()` with it, and expects the string it returns.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expect(_ expected: String, modules: [ModuleFixture], sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let description = try await DifferentialValueOracle.describe(DifferentialValuePath(output: output, modules: modules), probes: [DifferentialValueProbe("probe()")], filesToDelete: &filesToDelete)
		if compileVerificationIsEnabled {
			#expect(description == "probe probe()\nString \"\(expected)\"\n", sourceLocation: sourceLocation)
		}
	}
}
