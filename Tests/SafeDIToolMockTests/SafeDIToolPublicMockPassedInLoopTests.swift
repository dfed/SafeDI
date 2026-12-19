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

	// MARK: Tests – growth

	/// What the generator reads to say whether a loop holds the builders `mock()` was passed grows with the builders of the
	/// loop: one twice as long reads no more for each of its builders, though a type beneath the mock builds them all again.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLoopsBuildersInStepWithTheirNumber_whenLoopDoubles() async throws {
		let small = try await matesRead(inLoopOf: 6)
		let large = try await matesRead(inLoopOf: 12)
		#expect(small.elementCount > 0)
		#expect(large.elementCount * small.madeAgainCount <= small.elementCount * large.madeAgainCount, "\(small) \(large)")
		#expect((small.madeAgainCount, large.madeAgainCount) == (6, 12))
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// How many elements `GenerationWork.Step.findingMockLoopMembersReadFromMock` counts for a loop of `count` builders that
	/// a public mock receives and a type beneath it builds again, and how many of them the loop’s functions make again.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func matesRead(inLoopOf count: Int) async throws -> (elementCount: Int, madeAgainCount: Int) {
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
		let types = [
			type(named: "Panel", attribute: "@Instantiable(generateMock: .public)", holding: (0..<count).map { builder($0, attribute: "@Received") } + [("@Instantiated", "storeBuilder", "Instantiator<Store>")]),
			type(named: "Store", holding: (0..<count).map { builder($0, attribute: "@Instantiated") }),
		] + (0..<count).map { type(named: "Row\($0)", holding: [builder(($0 + 1) % count, attribute: "@Received")]) }
		let workTotals = GenerationWorkTotals()
		let output = try await GenerationWork.$observer.withValue(workTotals.observer) {
			try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		let mock = try #require(output.mockFiles["Panel+SafeDIMock.swift"])
		return (
			elementCount: workTotals.recorded.filter { $0.step == .findingMockLoopMembersReadFromMock }.reduce(0) { $0 + $1.elementCount },
			madeAgainCount: mock.components(separatedBy: "Builder, let row").count - 1,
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
		let modules = [ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: files.map { "import SafeDI\n\n" + $0 })]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let description = try await DifferentialValueOracle.describe(DifferentialValuePath(output: output, modules: modules), probes: [DifferentialValueProbe("probe()")], filesToDelete: &filesToDelete)
		if compileVerificationIsEnabled {
			#expect(description == "probe probe()\nString \"\(expected)\"\n", sourceLocation: sourceLocation)
		}
	}
}
