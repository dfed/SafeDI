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

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsStoresOwnRow_whenStoreBuildsPassedSendableBuilderItself(reversed: Bool) async throws {
		// `Panel` receives a `rowBuilder` that its `Store` builds itself, whose function reads its overrides from locals the body
		// around it binds.
		try await expect("panel’s true, store’s false, store’s cell’s false", from: """
		public func probe() -> String {
			let passed = Row(cellBuilder: Instantiator { fatalError() })
			let panel = Panel.mock(rowBuilder: SendableInstantiator { passed })
			let storesRow = panel.store.rowBuilder.instantiate()
			return "panel’s \\(panel.rowBuilder.instantiate() === passed), store’s \\(storesRow === passed), store’s cell’s \\(storesRow.cellBuilder.instantiate().rowBuilder.instantiate() === passed)"
		}
		""", types: [
			"""
			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
				public init(rowBuilder: SendableInstantiator<Row>, store: Store) {
					self.rowBuilder = rowBuilder
					self.store = store
				}

				@Received let rowBuilder: SendableInstantiator<Row>
				@Instantiated let store: Store
			}
			""",
			"""
			@Instantiable
			public final class Store: Instantiable {
				public init(rowBuilder: SendableInstantiator<Row>) {
					self.rowBuilder = rowBuilder
				}

				@Instantiated let rowBuilder: SendableInstantiator<Row>
			}
			""",
			"""
			@Instantiable
			public final class Row: Instantiable, @unchecked Sendable {
				public init(cellBuilder: Instantiator<Cell>) {
					self.cellBuilder = cellBuilder
				}

				@Instantiated let cellBuilder: Instantiator<Cell>
			}
			""",
			"""
			@Instantiable
			public final class Cell: Instantiable {
				public init(rowBuilder: SendableInstantiator<Row>) {
					self.rowBuilder = rowBuilder
				}

				@Received let rowBuilder: SendableInstantiator<Row>
			}
			""",
		], reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPassedBuilderToCell_whenCellsStoreBuildsCellLazily(reversed: Bool) async throws {
		// `Panel` receives both builders of the loop. Its own `cellBuilder` calls a function that makes `rowBuilder` again, since
		// the `Store` a `Cell` builds holds the `Cell` lazily.
		try await expect("cell’s true, row’s cell’s true", from: """
		public func probe() -> String {
			let passedRow = Row(cellBuilder: Instantiator { fatalError() })
			let cellsRow = Panel.mock(rowBuilder: Instantiator { passedRow }).cellBuilder.instantiate().rowBuilder.instantiate()
			let passedCell = Cell(rowBuilder: Instantiator { fatalError() }, storeBuilder: Instantiator { fatalError() })
			let rowsCell = Panel.mock(cellBuilder: Instantiator { passedCell }).rowBuilder.instantiate().cellBuilder.instantiate()
			return "cell’s \\(cellsRow === passedRow), row’s cell’s \\(rowsCell === passedCell)"
		}
		""", types: [
			"""
			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
				public init(cellBuilder: Instantiator<Cell>, rowBuilder: Instantiator<Row>, store: Store) {
					self.cellBuilder = cellBuilder
					self.rowBuilder = rowBuilder
					self.store = store
				}

				@Received let cellBuilder: Instantiator<Cell>
				@Received let rowBuilder: Instantiator<Row>
				@Instantiated let store: Store
			}
			""",
			"""
			@Instantiable
			public final class Store: Instantiable {
				public init(lazyCell: LazilyInstantiated<Cell>) {
					self.lazyCell = lazyCell
				}

				@Instantiated let lazyCell: LazilyInstantiated<Cell>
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
				public init(rowBuilder: Instantiator<Row>, storeBuilder: Instantiator<Store>) {
					self.rowBuilder = rowBuilder
					self.storeBuilder = storeBuilder
				}

				@Received let rowBuilder: Instantiator<Row>
				@Instantiated let storeBuilder: Instantiator<Store>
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

	// MARK: Tests – the generated text

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsPassedInstanceBeforeLoopsFunction_whenLoopBuildsReceivedTypeToo() async throws {
		// The mocked type’s own statement reads `player` before it calls the loop’s function.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.receivedPlayerTypes, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Profile+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Profile {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            loginBuilder: __safeDI_Login_MockConfiguration = .init(),
		            player: __safeDI_Player_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                loginBuilder: loginBuilder,
		                player: player
		            )
		        }

		        public var loginBuilder: __safeDI_Login_MockConfiguration { __safeDI_storage.loginBuilder }
		        public var player: __safeDI_Player_MockConfiguration { __safeDI_storage.player }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                loginBuilder: __safeDI_Login_MockConfiguration,
		                player: __safeDI_Player_MockConfiguration
		            ) {
		                self.loginBuilder = loginBuilder
		                self.player = player
		            }

		            let loginBuilder: __safeDI_Login_MockConfiguration
		            let player: __safeDI_Player_MockConfiguration
		        }
		    }

		    public static func mock(
		        player: Player? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Profile {
		        Profile.__safeDI_mock(player: player, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        player: Player? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Profile {
		        final class __safeDI_Made<Configuration> {
		            init(_ make: @escaping () -> Configuration) {
		                self.make = make
		            }
		            lazy var configuration: Configuration = make()
		            let make: () -> Configuration
		        }
		        struct __safeDI_Configured<Configuration> {
		            let made: __safeDI_Made<Configuration>
		        }
		        final class __safeDI_Place {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: Any
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        struct __safeDI_Entered<Configuration> {
		            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		                self.init(made: __safeDI_Made(configuration), top: top)
		            }
		            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		                self.made = made
		                self.top = top
		            }
		            let made: __safeDI_Made<Configuration>
		            var configuration: Configuration { made.configuration }
		            let top: __safeDI_Place?
		            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.made
		            }
		            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(made: found.made, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		                }
		                let made = __safeDI_Made(handed)
		                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_loginBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_Login_MockConfiguration>) -> Login {
		            let player: Player = __safeDI_player(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.player))
		            return Login.__safeDI_init(player: player, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_player(__safeDI_entered: __safeDI_Entered<__safeDI_Player_MockConfiguration>) -> Player {
		            let queueBuilder = Instantiator<Queue> { __safeDI_queueBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.queueBuilder)) }
		            return Player.__safeDI_init(queueBuilder: queueBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_queueBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_Queue_MockConfiguration>) -> Queue {
		            let loginBuilder = Instantiator<Login> { __safeDI_loginBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Login_MockConfiguration())) }
		            return Queue.__safeDI_init(loginBuilder: loginBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let loginBuilder = Instantiator<Login> { __safeDI_loginBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.loginBuilder)) }
		        let player: Player = if let player { player } else { __safeDI_player(__safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.player)) }
		        return Profile(loginBuilder: loginBuilder, player: player)
		    }
		}

		extension Profile {
		    public enum __safeDI_Profile_mock_86557DCF7DBD7CFD {}
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsPassedBuilderBeforeReceivedFunction_whenLoopReceivesLabelNoMemberBuilds() async throws {
		// The root’s statement reads `twinBuilder` before it calls the function that makes the wrapper again.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.receivedTwinTypes, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Home+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Home {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            twinBuilder: __safeDI_Leaf_MockConfiguration = .init(),
		            shelf: __safeDI_Shelf_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                twinBuilder: twinBuilder,
		                shelf: shelf
		            )
		        }

		        public var twinBuilder: __safeDI_Leaf_MockConfiguration { __safeDI_storage.twinBuilder }
		        public var shelf: __safeDI_Shelf_MockConfiguration { __safeDI_storage.shelf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                twinBuilder: __safeDI_Leaf_MockConfiguration,
		                shelf: __safeDI_Shelf_MockConfiguration
		            ) {
		                self.twinBuilder = twinBuilder
		                self.shelf = shelf
		            }

		            let twinBuilder: __safeDI_Leaf_MockConfiguration
		            let shelf: __safeDI_Shelf_MockConfiguration
		        }
		    }

		    public static func mock(
		        twinBuilder: SendableInstantiator<Leaf>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Home {
		        Home.__safeDI_mock(twinBuilder: twinBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        twinBuilder: SendableInstantiator<Leaf>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Home {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_twinBuilder__overrides = safeDIOverrides.twinBuilder
		        @Sendable nonisolated func __safeDI_twinBuilder(twinBuilder: SendableInstantiator<Leaf>, __safeDI_entered: __safeDI_Entered<__safeDI_Leaf_MockConfiguration>) -> Leaf {
		            let shelfBuilder = Instantiator<Shelf> { __safeDI_shelfBuilder(twinBuilder: twinBuilder, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_Shelf_MockConfiguration(), nearestOfType: true)) }
		            return Leaf.__safeDI_init(shelfBuilder: shelfBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_shelfBuilder(twinBuilder: SendableInstantiator<Leaf>, __safeDI_entered: __safeDI_Entered<__safeDI_Shelf_MockConfiguration>) -> Shelf {
		            let panelBuilder = SendableErasedInstantiator<(), AnyPanel> { __safeDI_panelBuilder(twinBuilder: twinBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.panelBuilder)) }
		            return Shelf.__safeDI_init(panelBuilder: panelBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(twinBuilder: SendableInstantiator<Leaf>, __safeDI_entered: __safeDI_Entered<__safeDI_Panel_MockConfiguration>) -> AnyPanel {
		            let leafBuilder = SendableInstantiator<Leaf> {
		                __safeDI_twinBuilder(twinBuilder: twinBuilder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.leafBuilder, nearestOfType: true))
		            }
		            return AnyPanel(Panel.__safeDI_init(leafBuilder: leafBuilder, twinBuilder: twinBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder))
		        }
		        @Sendable nonisolated func __safeDI_twinBuilder_received(__safeDI_entered: __safeDI_Entered<__safeDI_Leaf_MockConfiguration>, __safeDI_entered_twinBuilder: __safeDI_Entered<__safeDI_Leaf_MockConfiguration>) -> Leaf {
		            let twinBuilder = SendableInstantiator<Leaf> {
		                __safeDI_twinBuilder_received(__safeDI_entered: __safeDI_entered_twinBuilder, __safeDI_entered_twinBuilder: __safeDI_entered_twinBuilder)
		            }
		            return __safeDI_twinBuilder(twinBuilder: twinBuilder, __safeDI_entered: __safeDI_entered)
		        }
		        let twinBuilder = if let twinBuilder { twinBuilder } else { SendableInstantiator<Leaf> {
		            __safeDI_twinBuilder_received(__safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_twinBuilder__overrides), __safeDI_entered_twinBuilder: __safeDI_entered.enteringNearest(__safeDI_twinBuilder__overrides))
		        } }
		        func __safeDI_shelf(__safeDI_entered: __safeDI_Entered<__safeDI_Shelf_MockConfiguration>) -> Shelf {
		            let panelBuilder = SendableErasedInstantiator<(), AnyPanel> { __safeDI_panelBuilder(twinBuilder: twinBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.panelBuilder)) }
		            return Shelf.__safeDI_init(panelBuilder: panelBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let shelf: Shelf = __safeDI_shelf(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.shelf))
		        return Home(shelf: shelf)
		    }
		}

		extension Home {
		    public enum __safeDI_Home_mock_C318A589AA69B5EC {}
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_saysWhereLoopWasEntered_whenStoreBuildsPassedBuildersLabelNearer() async throws {
		// The loop’s functions take a struct that says whether `mock()`’s body entered them: `true` there, `false` in `Store`’s.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.nearerStoreTypes(builder: "Instantiator", storeProperty: "storeBuilder: Instantiator<Store>"), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Panel+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Panel {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            storeBuilder: __safeDI_Store_MockConfiguration = .init(),
		            rowBuilder: ((Instantiator<Cell>) -> Row)? = nil,
		            cellBuilder: ((Instantiator<Row>) -> Cell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                storeBuilder: storeBuilder,
		                rowBuilder: rowBuilder,
		                cellBuilder: cellBuilder
		            )
		        }

		        public var storeBuilder: __safeDI_Store_MockConfiguration { __safeDI_storage.storeBuilder }
		        public var rowBuilder: ((Instantiator<Cell>) -> Row)? { __safeDI_storage.rowBuilder }
		        public var cellBuilder: ((Instantiator<Row>) -> Cell)? { __safeDI_storage.cellBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                storeBuilder: __safeDI_Store_MockConfiguration,
		                rowBuilder: ((Instantiator<Cell>) -> Row)?,
		                cellBuilder: ((Instantiator<Row>) -> Cell)?
		            ) {
		                self.storeBuilder = storeBuilder
		                self.rowBuilder = rowBuilder
		                self.cellBuilder = cellBuilder
		            }

		            let storeBuilder: __safeDI_Store_MockConfiguration
		            let rowBuilder: ((Instantiator<Cell>) -> Row)?
		            let cellBuilder: ((Instantiator<Row>) -> Cell)?
		        }
		    }

		    public static func mock(
		        cellBuilder: Instantiator<Cell>? = nil,
		        rowBuilder: Instantiator<Row>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        Panel.__safeDI_mock(cellBuilder: cellBuilder, rowBuilder: rowBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        cellBuilder: Instantiator<Cell>? = nil,
		        rowBuilder: Instantiator<Row>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        nonisolated struct __safeDI_Panel_LoopOverrides {
		            let rowBuilder: ((Instantiator<Cell>) -> Row)?
		            let cellBuilder: ((Instantiator<Row>) -> Cell)?
		            let __safeDI_entersFromMock_rowBuilder: Bool
		        }
		        func __safeDI_rowBuilder(safeDIOverrides: ((Instantiator<Cell>) -> Row)?, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides) -> Row {
		            let cellBuilder = if __safeDI_Panel_loopConfiguration.__safeDI_entersFromMock_rowBuilder, let cellBuilder { cellBuilder } else { Instantiator<Cell> {
		                __safeDI_cellBuilder(safeDIOverrides: __safeDI_Panel_loopConfiguration.cellBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_loopConfiguration)
		            } }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(cellBuilder) } else { Row(cellBuilder: cellBuilder) }
		        }
		        func __safeDI_cellBuilder(safeDIOverrides: ((Instantiator<Row>) -> Cell)?, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides) -> Cell {
		            let rowBuilder = if __safeDI_Panel_loopConfiguration.__safeDI_entersFromMock_rowBuilder, let rowBuilder { rowBuilder } else { Instantiator<Row> {
		                __safeDI_rowBuilder(safeDIOverrides: __safeDI_Panel_loopConfiguration.rowBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_loopConfiguration)
		            } }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(rowBuilder) } else { Cell(rowBuilder: rowBuilder) }
		        }
		        func __safeDI_storeBuilder(safeDIOverrides: __safeDI_Store_MockConfiguration) -> Store {
		            let rowBuilder = Instantiator<Row> {
		                __safeDI_rowBuilder(safeDIOverrides: safeDIOverrides.rowBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides(rowBuilder: safeDIOverrides.rowBuilder, cellBuilder: safeDIOverrides.cellBuilder, __safeDI_entersFromMock_rowBuilder: false))
		            }
		            let cellBuilder = Instantiator<Cell> {
		                __safeDI_cellBuilder(safeDIOverrides: safeDIOverrides.cellBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides(rowBuilder: safeDIOverrides.rowBuilder, cellBuilder: safeDIOverrides.cellBuilder, __safeDI_entersFromMock_rowBuilder: false))
		            }
		            return Store.__safeDI_init(rowBuilder: rowBuilder, cellBuilder: cellBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let storeBuilder = Instantiator<Store> {
		            __safeDI_storeBuilder(safeDIOverrides: safeDIOverrides.storeBuilder)
		        }
		        let rowBuilder = if let rowBuilder { rowBuilder } else { Instantiator<Row> {
		            __safeDI_rowBuilder(safeDIOverrides: safeDIOverrides.rowBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides(rowBuilder: safeDIOverrides.rowBuilder, cellBuilder: safeDIOverrides.cellBuilder, __safeDI_entersFromMock_rowBuilder: true))
		        } }
		        let cellBuilder = if let cellBuilder { cellBuilder } else { Instantiator<Cell> {
		            __safeDI_cellBuilder(safeDIOverrides: safeDIOverrides.cellBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides(rowBuilder: safeDIOverrides.rowBuilder, cellBuilder: safeDIOverrides.cellBuilder, __safeDI_entersFromMock_rowBuilder: true))
		        } }
		        return Panel(rowBuilder: rowBuilder, cellBuilder: cellBuilder, storeBuilder: storeBuilder)
		    }
		}

		extension Panel {
		    public enum __safeDI_Panel_mock_3AA4EF926016CB68 {}
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_saysWhereLoopWasEntered_whenStoreOfSendableLoopBuildsPassedBuildersLabelNearer() async throws {
		// The struct of a loop of `@Sendable` functions holds the same `Bool`.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.nearerStoreTypes(builder: "SendableInstantiator", storeProperty: "store: Store"), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Panel+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Panel {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            store: __safeDI_Store_MockConfiguration = .init(),
		            rowBuilder: (@Sendable (SendableInstantiator<Cell>) -> Row)? = nil,
		            cellBuilder: (@Sendable (SendableInstantiator<Row>) -> Cell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                store: store,
		                rowBuilder: rowBuilder,
		                cellBuilder: cellBuilder
		            )
		        }

		        public var store: __safeDI_Store_MockConfiguration { __safeDI_storage.store }
		        public var rowBuilder: (@Sendable (SendableInstantiator<Cell>) -> Row)? { __safeDI_storage.rowBuilder }
		        public var cellBuilder: (@Sendable (SendableInstantiator<Row>) -> Cell)? { __safeDI_storage.cellBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                store: __safeDI_Store_MockConfiguration,
		                rowBuilder: (@Sendable (SendableInstantiator<Cell>) -> Row)?,
		                cellBuilder: (@Sendable (SendableInstantiator<Row>) -> Cell)?
		            ) {
		                self.store = store
		                self.rowBuilder = rowBuilder
		                self.cellBuilder = cellBuilder
		            }

		            let store: __safeDI_Store_MockConfiguration
		            let rowBuilder: (@Sendable (SendableInstantiator<Cell>) -> Row)?
		            let cellBuilder: (@Sendable (SendableInstantiator<Row>) -> Cell)?
		        }
		    }

		    public static func mock(
		        cellBuilder: SendableInstantiator<Cell>? = nil,
		        rowBuilder: SendableInstantiator<Row>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        Panel.__safeDI_mock(cellBuilder: cellBuilder, rowBuilder: rowBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        cellBuilder: SendableInstantiator<Cell>? = nil,
		        rowBuilder: SendableInstantiator<Row>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        nonisolated struct __safeDI_Panel_LoopOverrides: Sendable {
		            let rowBuilder: (@Sendable (SendableInstantiator<Cell>) -> Row)?
		            let cellBuilder: (@Sendable (SendableInstantiator<Row>) -> Cell)?
		            let __safeDI_entersFromMock_rowBuilder: Bool
		        }
		        @Sendable nonisolated func __safeDI_rowBuilder(safeDIOverrides: (@Sendable (SendableInstantiator<Cell>) -> Row)?, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides) -> Row {
		            let cellBuilder = if __safeDI_Panel_loopConfiguration.__safeDI_entersFromMock_rowBuilder, let cellBuilder { cellBuilder } else { SendableInstantiator<Cell> {
		                __safeDI_cellBuilder(safeDIOverrides: __safeDI_Panel_loopConfiguration.cellBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_loopConfiguration)
		            } }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(cellBuilder) } else { Row(cellBuilder: cellBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_cellBuilder(safeDIOverrides: (@Sendable (SendableInstantiator<Row>) -> Cell)?, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides) -> Cell {
		            let rowBuilder = if __safeDI_Panel_loopConfiguration.__safeDI_entersFromMock_rowBuilder, let rowBuilder { rowBuilder } else { SendableInstantiator<Row> {
		                __safeDI_rowBuilder(safeDIOverrides: __safeDI_Panel_loopConfiguration.rowBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_loopConfiguration)
		            } }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(rowBuilder) } else { Cell(rowBuilder: rowBuilder) }
		        }
		        func __safeDI_store(safeDIOverrides: __safeDI_Store_MockConfiguration) -> Store {
		            let __safeDI_rowBuilder__safeDIBuilder = safeDIOverrides.rowBuilder
		            let __safeDI_cellBuilder__safeDIBuilder = safeDIOverrides.cellBuilder
		            let __safeDI_Panel_loopConfiguration = __safeDI_Panel_LoopOverrides(rowBuilder: __safeDI_rowBuilder__safeDIBuilder, cellBuilder: __safeDI_cellBuilder__safeDIBuilder, __safeDI_entersFromMock_rowBuilder: false)
		            let rowBuilder = SendableInstantiator<Row> {
		                __safeDI_rowBuilder(safeDIOverrides: __safeDI_rowBuilder__safeDIBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_loopConfiguration)
		            }
		            let cellBuilder = SendableInstantiator<Cell> {
		                __safeDI_cellBuilder(safeDIOverrides: __safeDI_cellBuilder__safeDIBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_loopConfiguration)
		            }
		            return Store.__safeDI_init(rowBuilder: rowBuilder, cellBuilder: cellBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
		        let __safeDI_rowBuilder__safeDIBuilder = safeDIOverrides.rowBuilder
		        let __safeDI_cellBuilder__safeDIBuilder = safeDIOverrides.cellBuilder
		        let __safeDI_Panel_loopConfiguration = __safeDI_Panel_LoopOverrides(rowBuilder: __safeDI_rowBuilder__safeDIBuilder, cellBuilder: __safeDI_cellBuilder__safeDIBuilder, __safeDI_entersFromMock_rowBuilder: true)
		        let rowBuilder = if let rowBuilder { rowBuilder } else { SendableInstantiator<Row> {
		            __safeDI_rowBuilder(safeDIOverrides: __safeDI_rowBuilder__safeDIBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_loopConfiguration)
		        } }
		        let cellBuilder = if let cellBuilder { cellBuilder } else { SendableInstantiator<Cell> {
		            __safeDI_cellBuilder(safeDIOverrides: __safeDI_cellBuilder__safeDIBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_loopConfiguration)
		        } }
		        return Panel(rowBuilder: rowBuilder, cellBuilder: cellBuilder, store: store)
		    }
		}

		extension Panel {
		    public enum __safeDI_Panel_mock_1A71FFEE6770D6D4 {}
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachLoopItsOwnFieldsOnly_whenStoreBuildsPassedBuildersOfTwoLoopsNearer() async throws {
		// Every field of the struct two loops share has a default, and each call names its own loop’s fields and `Bool` alone.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.twoLoopsTypes, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Panel+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Panel {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            storeBuilder: __safeDI_Store_MockConfiguration = .init(),
		            rowBuilder: __safeDI_Row_MockConfiguration = .init(),
		            cellBuilder: ((Instantiator<Row>) -> Cell)? = nil,
		            pageBuilder: __safeDI_Page_MockConfiguration = .init(),
		            tabBuilder: ((Instantiator<Page>) -> Tab)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                storeBuilder: storeBuilder,
		                rowBuilder: rowBuilder,
		                cellBuilder: cellBuilder,
		                pageBuilder: pageBuilder,
		                tabBuilder: tabBuilder
		            )
		        }

		        public var storeBuilder: __safeDI_Store_MockConfiguration { __safeDI_storage.storeBuilder }
		        public var rowBuilder: __safeDI_Row_MockConfiguration { __safeDI_storage.rowBuilder }
		        public var cellBuilder: ((Instantiator<Row>) -> Cell)? { __safeDI_storage.cellBuilder }
		        public var pageBuilder: __safeDI_Page_MockConfiguration { __safeDI_storage.pageBuilder }
		        public var tabBuilder: ((Instantiator<Page>) -> Tab)? { __safeDI_storage.tabBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                storeBuilder: __safeDI_Store_MockConfiguration,
		                rowBuilder: __safeDI_Row_MockConfiguration,
		                cellBuilder: ((Instantiator<Row>) -> Cell)?,
		                pageBuilder: __safeDI_Page_MockConfiguration,
		                tabBuilder: ((Instantiator<Page>) -> Tab)?
		            ) {
		                self.storeBuilder = storeBuilder
		                self.rowBuilder = rowBuilder
		                self.cellBuilder = cellBuilder
		                self.pageBuilder = pageBuilder
		                self.tabBuilder = tabBuilder
		            }

		            let storeBuilder: __safeDI_Store_MockConfiguration
		            let rowBuilder: __safeDI_Row_MockConfiguration
		            let cellBuilder: ((Instantiator<Row>) -> Cell)?
		            let pageBuilder: __safeDI_Page_MockConfiguration
		            let tabBuilder: ((Instantiator<Page>) -> Tab)?
		        }
		    }

		    public static func mock(
		        cellBuilder: Instantiator<Cell>? = nil,
		        pageBuilder: Instantiator<Page>? = nil,
		        rowBuilder: Instantiator<Row>? = nil,
		        tabBuilder: Instantiator<Tab>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        Panel.__safeDI_mock(cellBuilder: cellBuilder, pageBuilder: pageBuilder, rowBuilder: rowBuilder, tabBuilder: tabBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        cellBuilder: Instantiator<Cell>? = nil,
		        pageBuilder: Instantiator<Page>? = nil,
		        rowBuilder: Instantiator<Row>? = nil,
		        tabBuilder: Instantiator<Tab>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        nonisolated struct __safeDI_Panel_LoopOverrides {
		            var rowBuilder: __safeDI_Row_MockConfiguration? = nil
		            var cellBuilder: ((Instantiator<Row>) -> Cell)? = nil
		            var pageBuilder: __safeDI_Page_MockConfiguration? = nil
		            var tabBuilder: ((Instantiator<Page>) -> Tab)? = nil
		            var __safeDI_entersFromMock_rowBuilder: Bool = false
		            var __safeDI_entersFromMock_pageBuilder: Bool = false
		        }
		        func __safeDI_rowBuilder(safeDIOverrides: __safeDI_Row_MockConfiguration, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides) -> Row {
		            let cellBuilder = if __safeDI_Panel_loopConfiguration.__safeDI_entersFromMock_rowBuilder, let cellBuilder { cellBuilder } else { Instantiator<Cell> {
		                __safeDI_cellBuilder(safeDIOverrides: __safeDI_Panel_loopConfiguration.cellBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_loopConfiguration)
		            } }
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return Row.__safeDI_init(badge: badge, cellBuilder: cellBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        func __safeDI_cellBuilder(safeDIOverrides: ((Instantiator<Row>) -> Cell)?, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides) -> Cell {
		            let rowBuilder = if __safeDI_Panel_loopConfiguration.__safeDI_entersFromMock_rowBuilder, let rowBuilder { rowBuilder } else { Instantiator<Row> {
		                __safeDI_rowBuilder(safeDIOverrides: __safeDI_Panel_loopConfiguration.rowBuilder ?? .init(), __safeDI_Panel_loopConfiguration: __safeDI_Panel_loopConfiguration)
		            } }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(rowBuilder) } else { Cell(rowBuilder: rowBuilder) }
		        }
		        func __safeDI_badge(safeDIOverrides: __safeDI_Badge_MockConfiguration) -> Badge {
		            return Badge.__safeDI_init(name: safeDIOverrides.name, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        func __safeDI_pageBuilder(safeDIOverrides: __safeDI_Page_MockConfiguration, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides) -> Page {
		            let tabBuilder = if __safeDI_Panel_loopConfiguration.__safeDI_entersFromMock_pageBuilder, let tabBuilder { tabBuilder } else { Instantiator<Tab> {
		                __safeDI_tabBuilder(safeDIOverrides: __safeDI_Panel_loopConfiguration.tabBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_loopConfiguration)
		            } }
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return Page.__safeDI_init(badge: badge, tabBuilder: tabBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        func __safeDI_tabBuilder(safeDIOverrides: ((Instantiator<Page>) -> Tab)?, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides) -> Tab {
		            let pageBuilder = if __safeDI_Panel_loopConfiguration.__safeDI_entersFromMock_pageBuilder, let pageBuilder { pageBuilder } else { Instantiator<Page> {
		                __safeDI_pageBuilder(safeDIOverrides: __safeDI_Panel_loopConfiguration.pageBuilder ?? .init(), __safeDI_Panel_loopConfiguration: __safeDI_Panel_loopConfiguration)
		            } }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(pageBuilder) } else { Tab(pageBuilder: pageBuilder) }
		        }
		        func __safeDI_storeBuilder(safeDIOverrides: __safeDI_Store_MockConfiguration) -> Store {
		            let rowBuilder = Instantiator<Row> {
		                __safeDI_rowBuilder(safeDIOverrides: safeDIOverrides.rowBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides(rowBuilder: safeDIOverrides.rowBuilder, cellBuilder: safeDIOverrides.cellBuilder, __safeDI_entersFromMock_rowBuilder: false))
		            }
		            let cellBuilder = Instantiator<Cell> {
		                __safeDI_cellBuilder(safeDIOverrides: safeDIOverrides.cellBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides(rowBuilder: safeDIOverrides.rowBuilder, cellBuilder: safeDIOverrides.cellBuilder, __safeDI_entersFromMock_rowBuilder: false))
		            }
		            let pageBuilder = Instantiator<Page> {
		                __safeDI_pageBuilder(safeDIOverrides: safeDIOverrides.pageBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides(pageBuilder: safeDIOverrides.pageBuilder, tabBuilder: safeDIOverrides.tabBuilder, __safeDI_entersFromMock_pageBuilder: false))
		            }
		            let tabBuilder = Instantiator<Tab> {
		                __safeDI_tabBuilder(safeDIOverrides: safeDIOverrides.tabBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides(pageBuilder: safeDIOverrides.pageBuilder, tabBuilder: safeDIOverrides.tabBuilder, __safeDI_entersFromMock_pageBuilder: false))
		            }
		            return Store.__safeDI_init(rowBuilder: rowBuilder, cellBuilder: cellBuilder, pageBuilder: pageBuilder, tabBuilder: tabBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let storeBuilder = Instantiator<Store> {
		            __safeDI_storeBuilder(safeDIOverrides: safeDIOverrides.storeBuilder)
		        }
		        let rowBuilder = if let rowBuilder { rowBuilder } else { Instantiator<Row> {
		            __safeDI_rowBuilder(safeDIOverrides: safeDIOverrides.rowBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides(rowBuilder: safeDIOverrides.rowBuilder, cellBuilder: safeDIOverrides.cellBuilder, __safeDI_entersFromMock_rowBuilder: true))
		        } }
		        let cellBuilder = if let cellBuilder { cellBuilder } else { Instantiator<Cell> {
		            __safeDI_cellBuilder(safeDIOverrides: safeDIOverrides.cellBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides(rowBuilder: safeDIOverrides.rowBuilder, cellBuilder: safeDIOverrides.cellBuilder, __safeDI_entersFromMock_rowBuilder: true))
		        } }
		        let pageBuilder = if let pageBuilder { pageBuilder } else { Instantiator<Page> {
		            __safeDI_pageBuilder(safeDIOverrides: safeDIOverrides.pageBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides(pageBuilder: safeDIOverrides.pageBuilder, tabBuilder: safeDIOverrides.tabBuilder, __safeDI_entersFromMock_pageBuilder: true))
		        } }
		        let tabBuilder = if let tabBuilder { tabBuilder } else { Instantiator<Tab> {
		            __safeDI_tabBuilder(safeDIOverrides: safeDIOverrides.tabBuilder, __safeDI_Panel_loopConfiguration: __safeDI_Panel_LoopOverrides(pageBuilder: safeDIOverrides.pageBuilder, tabBuilder: safeDIOverrides.tabBuilder, __safeDI_entersFromMock_pageBuilder: true))
		        } }
		        return Panel(storeBuilder: storeBuilder, rowBuilder: rowBuilder, cellBuilder: cellBuilder, pageBuilder: pageBuilder, tabBuilder: tabBuilder)
		    }
		}

		extension Panel {
		    public enum __safeDI_Panel_mock_BB68D95294250B7A {}
		}
		#endif
		""")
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
		if compileVerificationIsEnabled {
			#expect(description == "probe probe()\nString \"\(expected)\"\n", sourceLocation: sourceLocation)
		}
	}
}
