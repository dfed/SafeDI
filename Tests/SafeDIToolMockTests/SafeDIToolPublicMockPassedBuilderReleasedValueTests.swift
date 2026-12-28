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
/// type’s own is read, and another type’s own where that type builds the label nearer. Every expected value is what
/// published SafeDI 2.4.6 gives for the same fixture, except where a test says otherwise. `reversed` reverses the order of the
/// fixture's files.
@Suite(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"))
struct SafeDIToolPublicMockPassedBuilderReleasedValueTests: ~Copyable {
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
		""", types: Self.receivedPlayerTypes, reversed: reversed)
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

	@Test(arguments: ["LazilyInstantiated", "SendableLazilyInstantiated"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsPassedLazyWrapperOrNil_whenRenameReadOnlyIfAvailableNamesWrapperThatIsNotOptional(wrapper: String, reversed: Bool) async throws {
		// `ofType` names the wrapper as a type above would declare it, without `?`, and the mock’s parameter defaults to `nil`.
		// The code that published SafeDI 2.4.6 generates for these types doesn’t compile.
		try await expect("mocked true, beneath true, not passed true, beneath true", from: """
		public func probe() -> String {
			let passed = \(wrapper)<Player> { Player() }
			return "mocked \\(Reader.mock(player: passed).current === passed), beneath \\(Page.mock(player: passed).readerBuilder.instantiate().current === passed), not passed \\(Reader.mock().current == nil), beneath \\(Page.mock().readerBuilder.instantiate().current == nil)"
		}
		""", types: [
			"""
			@Instantiable(generateMock: .public)
			public final class Page: Instantiable {
				public init(readerBuilder: Instantiator<Reader>) {
					self.readerBuilder = readerBuilder
				}

				@Instantiated let readerBuilder: Instantiator<Reader>
			}
			""",
			"""
			@Instantiable(generateMock: .public)
			public final class Reader: Instantiable {
				public init(current: \(wrapper)<Player>?) {
					self.current = current
				}

				@Received(fulfilledByDependencyNamed: "player", ofType: \(wrapper)<Player>.self, onlyIfAvailable: true) let current: \(wrapper)<Player>?
			}
			""",
			"""
			@Instantiable
			public final class Player: Instantiable, Sendable {
				public init() {}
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
		""", types: Self.receivedTwinTypes, reversed: reversed)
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
		""", types: Self.twoLoopsTypes, reversed: reversed)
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

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsPassedBuilderAndBuildsStoresOwnRow_whenOnlyStoreBuildsLoop(reversed: Bool) async throws {
		// `Panel` receives `rowBuilder` and builds no member of the loop: the whole loop is its `Store`’s.
		try await expect("panel’s true, store’s false, store’s cell’s false, store’s row’s cell’s false", from: """
		public func probe() -> String {
			let passed = Row(cellBuilder: Instantiator { fatalError() })
			let panel = Panel.mock(rowBuilder: Instantiator { passed })
			let storesRow = panel.store.rowBuilder.instantiate()
			return "panel’s \\(panel.rowBuilder.instantiate() === passed), store’s \\(storesRow === passed), store’s cell’s \\(panel.store.cellBuilder.instantiate().rowBuilder.instantiate() === passed), store’s row’s cell’s \\(storesRow.cellBuilder.instantiate().rowBuilder.instantiate() === passed)"
		}
		""", types: [
			"""
			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
				public init(rowBuilder: Instantiator<Row>, store: Store) {
					self.rowBuilder = rowBuilder
					self.store = store
				}

				@Received let rowBuilder: Instantiator<Row>
				@Instantiated let store: Store
			}
			""",
			"""
			@Instantiable
			public final class Store: Instantiable {
				public init(rowBuilder: Instantiator<Row>, cellBuilder: Instantiator<Cell>) {
					self.rowBuilder = rowBuilder
					self.cellBuilder = cellBuilder
				}

				@Instantiated let rowBuilder: Instantiator<Row>
				@Instantiated let cellBuilder: Instantiator<Cell>
			}
			""",
			"""
			@Instantiable
			public final class Row: Instantiable {
				public init(cellBuilder: Instantiator<Cell>) {
					self.cellBuilder = cellBuilder
				}

				@Received let cellBuilder: Instantiator<Cell>
			}
			""",
			"""
			@Instantiable
			public final class Cell: Instantiable {
				public init(rowBuilder: Instantiator<Row>) {
					self.rowBuilder = rowBuilder
				}

				@Received let rowBuilder: Instantiator<Row>
			}
			""",
		], reversed: reversed)
	}

	@Test(arguments: [(false, false, "Instantiator"), (false, true, "Instantiator"), (true, false, "Instantiator"), (true, true, "Instantiator"), (false, false, "SendableInstantiator"), (true, true, "SendableInstantiator")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPassedBuilderToPage_whenPageBuildsTypeThatBuildsLoopAgain(reversed: Bool, propertiesReversed: Bool, builder: String) async throws {
		// `Shelf`, which `Page` builds, builds both builders of the loop itself, so its page reads its row. 2.4.6 hands the
		// passed row to no page of this fixture; `Panel.mock()` took it and dropped it.
		func properties(_ first: String, _ second: String) -> String {
			(propertiesReversed ? [second, first] : [first, second]).joined(separator: "\n\t")
		}
		try await expect("passed true, shelf’s own true, shelf’s page’s own true, not passed false", from: """
		public func probe() -> String {
			let passed = Row(pageBuilder: \(builder) { fatalError() })
			let page = Panel.mock(rowBuilder: \(builder) { passed }).pageBuilder.instantiate()
			let shelf = page.shelfBuilder.instantiate()
			let own = Panel.mock().pageBuilder.instantiate().rowBuilder.instantiate()
			return "passed \\(page.rowBuilder.instantiate() === passed), shelf’s own \\(shelf.rowBuilder.instantiate() !== passed), shelf’s page’s own \\(shelf.pageBuilder.instantiate().rowBuilder.instantiate() !== passed), not passed \\(own === passed)"
		}
		""", types: [
			"""
			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable, @unchecked Sendable {
				public init(pageBuilder: \(builder)<Page>) {
					self.pageBuilder = pageBuilder
				}

				@Received let pageBuilder: \(builder)<Page>
			}
			""",
			"""
			@Instantiable
			public final class Page: Instantiable, @unchecked Sendable {
				public init(rowBuilder: \(builder)<Row>, shelfBuilder: \(builder)<Shelf>) {
					self.rowBuilder = rowBuilder
					self.shelfBuilder = shelfBuilder
				}

				\(properties("@Received let rowBuilder: \(builder)<Row>", "@Instantiated let shelfBuilder: \(builder)<Shelf>"))
			}
			""",
			"""
			@Instantiable
			public final class Row: Instantiable, @unchecked Sendable {
				public init(pageBuilder: \(builder)<Page>) {
					self.pageBuilder = pageBuilder
				}

				@Received let pageBuilder: \(builder)<Page>
			}
			""",
			"""
			@Instantiable
			public final class Shelf: Instantiable, @unchecked Sendable {
				public init(pageBuilder: \(builder)<Page>, rowBuilder: \(builder)<Row>) {
					self.pageBuilder = pageBuilder
					self.rowBuilder = rowBuilder
				}

				\(properties("@Instantiated let pageBuilder: \(builder)<Page>", "@Instantiated let rowBuilder: \(builder)<Row>"))
			}
			""",
		], reversed: reversed)
	}

	// MARK: Tests – a passed builder and an entry of its name

	@Test(arguments: [(false, "Instantiator"), (true, "Instantiator"), (false, "SendableInstantiator"), (true, "SendableInstantiator")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPassedBuilderToEveryReader_whenOverrideOfSameNameIsSetToo(propertiesReversed: Bool, builder: String) async throws {
		// No loop: `Panel` receives `rowBuilder`, and so does the `Desk` it builds.
		try await expect("nothing: own, own; passed: passed, passed; entry: entry, entry; both: passed, passed", from: """
		public func probe() -> String {
			let passed = \(builder) { Row(name: "passed") }
			let entry = Panel.SafeDIOverrides(rowBuilder: { Row(name: "entry") })
			func rows(_ panel: Panel) -> String {
				"\\(panel.rowBuilder.instantiate().name), \\(panel.desk.rowBuilder.instantiate().name)"
			}
			return "nothing: \\(rows(.mock())); passed: \\(rows(.mock(rowBuilder: passed))); entry: \\(rows(.mock(safeDIOverrides: entry))); both: \\(rows(.mock(rowBuilder: passed, safeDIOverrides: entry)))"
		}
		""", types: [
			"""
			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable, @unchecked Sendable {
				public init(rowBuilder: \(builder)<Row>, desk: Desk) {
					self.rowBuilder = rowBuilder
					self.desk = desk
				}

				\(Self.properties(["@Received let rowBuilder: \(builder)<Row>", "@Instantiated let desk: Desk"], reversed: propertiesReversed))
			}
			""",
			"""
			@Instantiable
			public final class Desk: Instantiable, @unchecked Sendable {
				public init(rowBuilder: \(builder)<Row>) {
					self.rowBuilder = rowBuilder
				}

				@Received let rowBuilder: \(builder)<Row>
			}
			""",
			"""
			@Instantiable
			public final class Row: Instantiable, @unchecked Sendable {
				public init() {
					name = "own"
				}

				init(name: String) {
					self.name = name
				}

				let name: String
			}
			""",
		], reversed: false)
	}

	@Test(arguments: [(false, "Instantiator"), (true, "Instantiator"), (false, "SendableInstantiator"), (true, "SendableInstantiator")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPassedBuilderToEveryRoundOfLoop_whenOverrideOfSameNameIsSetToo(propertiesReversed: Bool, builder: String) async throws {
		// `Page` is in a loop with `Row`, receives its own builder and a `noteBuilder` that its `Desk` builds. There 2.4.6
		// hands `Page` no passed row: with both set, `Panel` reads the passed row and `Page` the entry’s.
		try await expect("nothing: own, own, own; passed: passed, passed, passed; entry: entry, entry, entry; both: passed, passed, passed; entry’s next round: entry", from: """
		public func probe() -> String {
			let passed = \(builder) { Row(name: "passed", pageBuilder: \(builder) { fatalError() }) }
			let entry = Panel.SafeDIOverrides(rowBuilder: .init(pageBuilder: .init(), { Row(name: "entry", pageBuilder: $0) }))
			func rows(_ panel: Panel) -> String {
				let page = panel.pageBuilder.instantiate()
				return "\\(panel.rowBuilder.instantiate().name), \\(page.rowBuilder.instantiate().name), \\(page.pageBuilder.instantiate().rowBuilder.instantiate().name)"
			}
			let nextRound = Panel.mock(safeDIOverrides: entry).pageBuilder.instantiate().rowBuilder.instantiate().pageBuilder.instantiate()
			return "nothing: \\(rows(.mock())); passed: \\(rows(.mock(rowBuilder: passed))); entry: \\(rows(.mock(safeDIOverrides: entry))); both: \\(rows(.mock(rowBuilder: passed, safeDIOverrides: entry))); entry’s next round: \\(nextRound.rowBuilder.instantiate().name)"
		}
		""", types: [
			"""
			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable, @unchecked Sendable {
				public init(rowBuilder: \(builder)<Row>, pageBuilder: \(builder)<Page>) {
					self.rowBuilder = rowBuilder
					self.pageBuilder = pageBuilder
				}

				\(Self.properties(["@Received let rowBuilder: \(builder)<Row>", "@Instantiated let pageBuilder: \(builder)<Page>"], reversed: propertiesReversed))
			}
			""",
			"""
			@Instantiable
			public final class Row: Instantiable, @unchecked Sendable {
				public init(pageBuilder: \(builder)<Page>) {
					name = "own"
					self.pageBuilder = pageBuilder
				}

				init(name: String, pageBuilder: \(builder)<Page>) {
					self.name = name
					self.pageBuilder = pageBuilder
				}

				@Instantiated let pageBuilder: \(builder)<Page>

				let name: String
			}
			""",
			"""
			@Instantiable
			public final class Page: Instantiable, @unchecked Sendable {
				public init(rowBuilder: \(builder)<Row>, pageBuilder: \(builder)<Page>, noteBuilder: \(builder)<Note>?, deskBuilder: \(builder)<Desk>) {
					self.rowBuilder = rowBuilder
					self.pageBuilder = pageBuilder
					self.noteBuilder = noteBuilder
					self.deskBuilder = deskBuilder
				}

				\(Self.properties(["@Received let rowBuilder: \(builder)<Row>", "@Received let pageBuilder: \(builder)<Page>", "@Received(onlyIfAvailable: true) let noteBuilder: \(builder)<Note>?", "@Instantiated let deskBuilder: \(builder)<Desk>"], reversed: propertiesReversed))
			}
			""",
			"""
			@Instantiable
			public final class Desk: Instantiable, @unchecked Sendable {
				public init(noteBuilder: \(builder)<Note>) {
					self.noteBuilder = noteBuilder
				}

				@Instantiated let noteBuilder: \(builder)<Note>
			}
			""",
			"""
			@Instantiable
			public final class Note: Instantiable, @unchecked Sendable {
				public init(rowBuilder: \(builder)<Row>) {
					self.rowBuilder = rowBuilder
				}

				@Instantiated let rowBuilder: \(builder)<Row>
			}
			""",
		], reversed: false)
	}

	// MARK: Tests – a value another mock takes as a closure

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesLedgerOncePerTypeAndHandsPassedRowToLoop_whenOtherMockTakesLedgerAsClosure(reversed: Bool) async throws {
		// Nothing builds the `Ledger` that `Entry` and `Mark` instantiate, so `Screen.mock` takes it, as a `@Sendable`
		// autoclosure, since `Entry` is built in a `@Sendable` function. The module’s public mock builds the loop of `Row`,
		// `Cell`, `Pane` and `Hub`.
		try await expect("ledgers 1 2 3 4 of 4, passed true, cell’s true, hub’s own true", from: """
		private final class Counter: @unchecked Sendable {
			var count = 0

			func next() -> Int {
				count += 1
				return count
			}
		}

		public func probe() -> String {
			let counter = Counter()
			let screen = Screen.mock(ledger: Ledger(number: counter.next()))
			let first = screen.entryBuilder.instantiate()
			let second = screen.entryBuilder.instantiate()
			let passed = Row(hubBuilder: Instantiator { fatalError() })
			let panel = Panel.mock(rowBuilder: Instantiator { passed })
			let cell = panel.paneBuilder.instantiate().cellBuilder.instantiate()
			return "ledgers \\(first.ledger.number) \\(first.mark.ledger.number) \\(second.ledger.number) \\(second.mark.ledger.number) of \\(counter.count), passed \\(panel.rowBuilder.instantiate() === passed), cell’s \\(cell.rowBuilder.instantiate() === passed), hub’s own \\(cell.hubBuilder.instantiate().rowBuilder.instantiate() !== passed)"
		}
		""", types: [
			"""
			public final class Ledger {
				public init(number: Int) {
					self.number = number
				}

				public let number: Int
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
				public init(entryBuilder: SendableInstantiator<Entry>) {
					self.entryBuilder = entryBuilder
				}

				@Instantiated let entryBuilder: SendableInstantiator<Entry>
			}
			""",
			"""
			@Instantiable
			public final class Entry: Instantiable {
				public init(ledger: Ledger, mark: Mark) {
					self.ledger = ledger
					self.mark = mark
				}

				@Instantiated let ledger: Ledger
				@Instantiated let mark: Mark
			}
			""",
			"""
			@Instantiable
			public final class Mark: Instantiable {
				public init(ledger: Ledger) {
					self.ledger = ledger
				}

				@Instantiated let ledger: Ledger
			}
			""",
			"""
			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
				public init(rowBuilder: Instantiator<Row>, paneBuilder: Instantiator<Pane>) {
					self.rowBuilder = rowBuilder
					self.paneBuilder = paneBuilder
				}

				@Received let rowBuilder: Instantiator<Row>
				@Received let paneBuilder: Instantiator<Pane>
			}
			""",
			"""
			@Instantiable
			public final class Row: Instantiable {
				public init(hubBuilder: Instantiator<Hub>) {
					self.hubBuilder = hubBuilder
				}

				@Instantiated let hubBuilder: Instantiator<Hub>
			}
			""",
			"""
			@Instantiable
			public final class Cell: Instantiable {
				public init(hubBuilder: Instantiator<Hub>, rowBuilder: Instantiator<Row>, paneBuilder: Instantiator<Pane>) {
					self.hubBuilder = hubBuilder
					self.rowBuilder = rowBuilder
					self.paneBuilder = paneBuilder
				}

				@Instantiated let hubBuilder: Instantiator<Hub>
				@Received let rowBuilder: Instantiator<Row>
				@Received let paneBuilder: Instantiator<Pane>
			}
			""",
			"""
			@Instantiable
			public final class Pane: Instantiable {
				public init(cellBuilder: Instantiator<Cell>) {
					self.cellBuilder = cellBuilder
				}

				@Received let cellBuilder: Instantiator<Cell>
			}
			""",
			"""
			@Instantiable
			public final class Hub: Instantiable {
				public init(paneBuilder: Instantiator<Pane>, rowBuilder: Instantiator<Row>, cellBuilder: Instantiator<Cell>) {
					self.paneBuilder = paneBuilder
					self.rowBuilder = rowBuilder
					self.cellBuilder = cellBuilder
				}

				@Instantiated let paneBuilder: Instantiator<Pane>
				@Instantiated let rowBuilder: Instantiator<Row>
				@Instantiated let cellBuilder: Instantiator<Cell>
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

	// MARK: Private

	private var filesToDelete: [URL]

	/// The lines of `properties` in this order, or in the reversed one.
	private static func properties(_ properties: [String], reversed: Bool) -> String {
		(reversed ? properties.reversed() : properties).joined(separator: "\n\t")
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

	/// `Profile`, which receives a `player`, and the loop of `Login`, `Player` and `Queue` that builds one too.
	private static var receivedPlayerTypes: [String] {
		[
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
		]
	}

	/// `Home`, whose mock builds the `twinBuilder` that `Panel`, a member of a loop, receives.
	private static var receivedTwinTypes: [String] {
		[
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
		]
	}

	/// `Panel`, which receives the builders of two loops, and a `Store` that builds them all itself.
	private static var twoLoopsTypes: [String] {
		[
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
		#expect(description == "probe probe()\nString \"\(expected)\"\n", sourceLocation: sourceLocation)
	}
}
