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
@testable import SafeDIToolTestSupport

/// A library type that hands another its places reads some of them from the level it was handed, through the members that
/// other library types declare for their levels. These loops of library types in three modules lead it through members that it
/// can’t call as they are: one whose values’ initializer is `internal` to another module, and one read in a `@Sendable`
/// closure, which can’t capture a level that isn’t `Sendable`.
struct SafeDIToolLibraryReadsLevelsOfOtherModulesTests: ~Copyable {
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
	mutating func generate_leavesPlaceNilFromTheSecondRoundOn_whenOnlyAnotherModuleCanMakeTheValuesOfTheMemberThatLeadsToIt(reversed: Bool) async throws {
		// SafeDI 2.4.6’s code doesn’t compile for this app.
		try await compareWithOneModule(Self.appOfGate(isStreetInHouses: false), reversed: reversed, probe: "[true, true, false, false]", splitProbe: Self.windowsOfGate)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenTheMemberThatLeadsToItIsOfTheSameModule(reversed: Bool) async throws {
		try await compareWithOneModule(Self.appOfGate(isStreetInHouses: true), reversed: reversed, probe: Self.windowsOfGate, splitProbe: Self.windowsOfGate)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenSendableClosureReadsMemberOfLevelThatIsNotSendable(reversed: Bool) async throws {
		try await compareWithOneModule(Self.appOfYard, reversed: reversed, probe: Self.windowsOfYard, splitProbe: Self.windowsOfYard)
	}

	// MARK: Private

	/// Whether each `Room` of `appOfGate` has a window: the first of `House`, the one beneath `Gate`, and two later rounds.
	private static let windowsOfGate = """
	{
		let street = Root().street
		func hasWindow(_ house: House) -> Bool { (house.denBuilder.instantiate() as! Room).window != nil }
		let second = street.house.block.instance.houseBuilder.instantiate() as! House
		return [hasWindow(street.house), hasWindow(street.gate.block.houseBuilder.instantiate() as! House), hasWindow(second), hasWindow(second.block.instance.houseBuilder.instantiate() as! House)]
	}()
	"""

	/// Whether each `Room` of `appOfYard` has a window, along each way round the loop.
	private static let windowsOfYard = """
	{
		let block = Root().street.block
		func hasWindow(_ den: any Den) -> Bool { (den as! Room).window != nil }
		let house = block.houseBuilder.instantiate() as! House
		return [hasWindow(house.denBuilder.instantiate()), hasWindow(block.yard.denBuilder.instantiate()), hasWindow(house.yard.denBuilder.instantiate()), hasWindow((house.yard.blockBuilder.instantiate().houseBuilder.instantiate() as! House).denBuilder.instantiate()), hasWindow(block.yard.blockBuilder.instantiate().yard.denBuilder.instantiate())]
	}()
	"""

	/// `House` builds a `Block`, whose place `House` fills. `Street` reads the later rounds’ `Den` through `Gate`’s level.
	private static func appOfGate(isStreetInHouses: Bool) -> LibraryOwnTreeApp {
		app(named: "level-of-gate", text: """
		// module: Plans package: Town
		public protocol Home: Sendable {}
		public protocol Den: Sendable {}
		public protocol Window: Sendable {}
		@Instantiable(generateDependencyTree: true)
		public final class Block: Instantiable, @unchecked Sendable {
			public init(houseBuilder: ErasedInstantiator<(), any Home>) { self.houseBuilder = houseBuilder }
			@Instantiated(fulfilledByType: "House") public let houseBuilder: ErasedInstantiator<(), any Home>
		}
		// module: Houses package: Town
		import Plans
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Home).self])
		public final class House: Instantiable, Home, @unchecked Sendable {
			public init(block: SendableLazilyInstantiated<Block>, denBuilder: ErasedInstantiator<(), any Den>) { self.block = block; self.denBuilder = denBuilder }
			@Instantiated public let block: SendableLazilyInstantiated<Block>
			@Instantiated(fulfilledByType: "Room") public let denBuilder: ErasedInstantiator<(), any Den>
		}
		@Instantiable(generateDependencyTree: true)
		public final class Gate: Instantiable, @unchecked Sendable {
			public init(block: Block) { self.block = block }
			@Instantiated public let block: Block
		}
		\(isStreetInHouses ? "" : "// module: Streets package: Town\nimport Plans\nimport Houses")
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Den).self])
		public final class Room: Instantiable, Den, @unchecked Sendable {
			public init(window: (any Window)?) { self.window = window }
			@Instantiated(onlyIfAvailable: true) public let window: (any Window)?
		}
		@Instantiable(generateDependencyTree: true)
		public final class Street: Instantiable, @unchecked Sendable {
			public init(house: House, gate: Gate) { self.house = house; self.gate = gate }
			@Instantiated public let house: House
			@Instantiated public let gate: Gate
		}
		// module: App package: Town
		import Plans
		import Houses
		\(isStreetInHouses ? "" : "import Streets")
		@Instantiable(fulfillingAdditionalTypes: [(any Window).self])
		public final class Pane: Instantiable, Window, @unchecked Sendable {
			public init() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
			public init(street: Street) { self.street = street }
			@Instantiated public let street: Street
		}
		""")
	}

	/// `Block` builds `House` behind a `@Sendable` builder, and `Yard`, which both hold, builds `Block` again.
	private static var appOfYard: LibraryOwnTreeApp {
		app(named: "level-of-yard", text: """
		// module: Plans package: Town
		public protocol Home: Sendable {}
		public protocol Den: Sendable {}
		public protocol Window: Sendable {}
		@Instantiable(generateDependencyTree: true)
		public final class Block: Instantiable, @unchecked Sendable {
			public init(houseBuilder: SendableErasedInstantiator<(), any Home>, yard: Yard) { self.houseBuilder = houseBuilder; self.yard = yard }
			@Instantiated(fulfilledByType: "House") public let houseBuilder: SendableErasedInstantiator<(), any Home>
			@Instantiated public let yard: Yard
		}
		@Instantiable(generateDependencyTree: true)
		public final class Yard: Instantiable, @unchecked Sendable {
			public init(denBuilder: ErasedInstantiator<(), any Den>, blockBuilder: Instantiator<Block>) { self.denBuilder = denBuilder; self.blockBuilder = blockBuilder }
			@Instantiated(fulfilledByType: "Room") public let denBuilder: ErasedInstantiator<(), any Den>
			@Instantiated public let blockBuilder: Instantiator<Block>
		}
		// module: Houses package: Town
		import Plans
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Home).self])
		public final class House: Instantiable, Home, @unchecked Sendable {
			public init(denBuilder: ErasedInstantiator<(), any Den>, yard: Yard) { self.denBuilder = denBuilder; self.yard = yard }
			@Instantiated(fulfilledByType: "Room") public let denBuilder: ErasedInstantiator<(), any Den>
			@Instantiated public let yard: Yard
		}
		// module: Streets package: Town
		import Plans
		import Houses
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Den).self])
		public final class Room: Instantiable, Den, @unchecked Sendable {
			public init(window: (any Window)?) { self.window = window }
			@Instantiated(onlyIfAvailable: true) public let window: (any Window)?
		}
		@Instantiable(generateDependencyTree: true)
		public final class Street: Instantiable, @unchecked Sendable {
			public init(block: Block) { self.block = block }
			@Instantiated public let block: Block
		}
		// module: App package: Town
		import Plans
		import Houses
		import Streets
		@Instantiable(fulfillingAdditionalTypes: [(any Window).self])
		public final class Pane: Instantiable, Window, @unchecked Sendable {
			public init() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
			public init(street: Street) { self.street = street }
			@Instantiated public let street: Street
		}
		""")
	}

	private var filesToDelete: [URL]

	private static func app(named name: String, text: String) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool, probe: String, splitProbe: String) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: probe, splitProbe: splitProbe, filesToDelete: &files)
	}
}
