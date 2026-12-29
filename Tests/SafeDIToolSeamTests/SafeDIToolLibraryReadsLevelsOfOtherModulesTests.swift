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

	/// In one module each round has its window, and SafeDI 2.4.6’s code doesn’t compile for these apps. A `Gate` that makes a
	/// value of its own hands it to the member in one property order only, where the member’s struct has a field.
	@Test(arguments: [(false, false), (false, true), (true, false), (true, true)], [false, true])
	mutating func generate_throwsUnreachableOpenPlace_whenOnlyAnotherModuleCanMakeTheValuesOfTheMemberThatLeadsToPlace(app: (isWindowRequired: Bool, hasGateBadge: Bool), reversed: Bool) async {
		let (isWindowRequired, hasGateBadge) = app
		let window = isWindowRequired ? "any Window" : "(any Window)?"
		await assertThrowsMultiModuleError(inModule: "Streets", diagnostics: { fixtures in
			"""
			\(fixtures["Streets"]!["Streets.swift"]):11:2: error: SafeDI cannot hand every `Room` in `Room`’s dependency tree what the caller of `Room` builds for `window: \(window)`: the tree builds `Room` again beneath a type of another module, and only that module’s code can read it there. To fix this, declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Room`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appOfGate(isStreetInHouses: false, isWindowRequired: isWindowRequired, hasGateBadge: hasGateBadge).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What the error of the test above advises.
	@Test(arguments: [(false, false), (false, true), (true, false), (true, true)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenTheModuleOfTheLibraryTypeFulfillsIt(app: (isWindowRequired: Bool, hasGateBadge: Bool), reversed: Bool) async throws {
		try await compareWithOneModule(Self.appOfGate(isStreetInHouses: false, isWindowRequired: app.isWindowRequired, hasGateBadge: app.hasGateBadge, isPaneInStreets: true), reversed: reversed, probe: Self.windowsOfGate, splitProbe: Self.windowsOfGate)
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

	/// `Middle` sees neither `Loft` nor what fills the window, so its library type hands both on. `Joined` then makes the levels of
	/// the loop’s later rounds inside `@Sendable` functions, from members whose empty structs `Middle` declares.
	@Test(arguments: [(isWindowRequired: false, hasShade: false), (isWindowRequired: true, hasShade: false), (isWindowRequired: false, hasShade: true)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenSendableFunctionReadsMemberThatAnotherModuleDeclares(app: (isWindowRequired: Bool, hasShade: Bool), reversed: Bool) async throws {
		try await compareWithOneModule(Self.appOfStudy(isWindowRequired: app.isWindowRequired, hasShade: app.hasShade), reversed: reversed, probe: Self.placesOfStudy(hasShade: app.hasShade), splitProbe: Self.placesOfStudy(hasShade: app.hasShade))
	}

	/// `Room` reaches its attic by a way of its own and by one through `Block`’s fill. Two ways to a level are equally long, and the one
	/// found last comes first in the order of the properties, or wells of three depths have ways of three lengths open at once.
	@Test(arguments: [(atticSteps: 2, wells: []), (atticSteps: 4, wells: [0, 2, 4])], [false, true])
	mutating func generate_throwsUnreachableOpenPlace_whenWaysOfSeveralLengthsLeadToItsLevels(app: (atticSteps: Int, wells: [Int]), reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Streets", diagnostics: { fixtures in
			"""
			\(fixtures["Streets"]!["Streets.swift"]):\(app.wells.isEmpty ? 27 : 56):2: error: SafeDI cannot hand every `Room` in `Room`’s dependency tree what the caller of `Room` builds for `window: (any Window)?`: the tree builds `Room` again beneath a type of another module, and only that module’s code can read it there. To fix this, declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Room`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appOfGate(isStreetInHouses: false, atticSteps: app.atticSteps, wells: app.wells).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Growth

	/// Each window is a place of its own type, whose levels are walked a set number of times. The walk counted leaves no member
	/// out, so the one beside it, through the members that the module can call, takes no more steps. The search for a place
	/// lost in some order of the properties adds a set number of steps for each window.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForReasonsInProportionToPlaces_whenOnlyAnotherModuleCanMakeTheValuesOnTheWayToThem() async {
		var steps = [Int]()
		for windows in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.appOfGate(isStreetInHouses: false, windows: windows).modules(reversed: false)
			await #expect(throws: (any Error).self) {
				_ = try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingPlacesAskedForBefore ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [2_187, 4_347, 8_667])
	}

	/// `Room` opens the last library of a chain, each of which fills two places of the one before it. A way that leads into the
	/// first library stands in one of twice as many lists of levels with each library, which the walk doesn’t tell apart.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForReasonsWithoutTellingWaysThroughFillsApart_whenEachLibraryOfChainFillsTwoPlaces() async {
		let countedSteps = [GenerationWork.Step.findingPlacesAskedForBefore, .answeringReadsFromAbove]
		var steps = [[Int]]()
		for libraries in [4, 6, 8, 10] {
			let modules = Self.appOfGate(isStreetInHouses: false, libraries: libraries).modules(reversed: false)
			// `Streets` is refused, and `App` is never reached. What the modules beneath take isn’t counted: the code of a library of
			// the chain itself has a function for each way.
			let modulesBeneath = Array(modules.dropLast(2))
			var stepsOfModules = [[Int]]()
			for modules in [modules, modulesBeneath] {
				let work = GenerationWorkTotals()
				var files = [URL]()
				defer { filesToDelete += files }
				do {
					_ = try await GenerationWork.$observer.withValue(work.observer) {
						try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
					}
					#expect(modules.count == modulesBeneath.count)
				} catch {
					#expect(modules.count > modulesBeneath.count)
				}
				stepsOfModules.append(countedSteps.map { step in work.recorded.reduce(0) { $1.step == step ? $0 + $1.elementCount : $0 } })
			}
			steps.append(zip(stepsOfModules[0], stepsOfModules[1]).map(-))
		}
		#expect(steps == [[2_028, 879], [2_970, 879], [3_912, 879], [4_854, 879]])
	}

	/// `Room` opens two chains of types, and at each rung both open one type with a window. The two ways to that window are
	/// equally long, and part at `Room` itself. Beneath a chain of `libraries` the work grows with the types alike.
	@Test(arguments: [0, 4])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForReasonsInProportionToTypes_whenTwoEquallyLongChainsOpenEachOfThem(libraries: Int) async {
		var steps = [Int]()
		for rungs in [8, 16, 32, 64] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.appOfGate(isStreetInHouses: false, libraries: libraries, rungs: rungs).modules(reversed: false)
			await #expect(throws: (any Error).self) {
				_ = try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingPlacesAskedForBefore ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == (libraries == 0 ? [1_578, 2_946, 5_874, 12_162] : [3_318, 4_686, 7_614, 13_902]))
	}

	// MARK: Private

	/// Whether each `Room` of `appOfGate` has a window: the first of `House`, the one beneath `Gate`, and two later rounds.
	private static let windowsOfGate = """
	{
		let street = Root().street
		func hasWindow(_ house: House) -> Bool { ((house.denBuilder.instantiate() as! Room).window as (any Window)?) != nil }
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

	/// Whether each `Study` of `appOfStudy` has its window, and each `Den` its shade, in three rounds of the loop.
	private static func placesOfStudy(hasShade: Bool) -> String {
		"""
		{
			var hasPlaces = [Bool]()
			var arch = Root().entry.entry.outside.instantiate()
			for _ in 0..<3 {
				let study = arch as! Study
				hasPlaces.append((study.window as (any Window)?) != nil)
				let den = study.ahead.instantiate() as! Den
				\(hasShade ? "hasPlaces.append(den.shade != nil)\n\t\t" : "")arch = (den.down.instantiate() as! Loft).outside.instantiate()
			}
			return hasPlaces
		}()
		"""
	}

	/// `Study`, `Den` and `Loft` open one another, each in a module of its own that sees none of the others.
	private static func appOfStudy(isWindowRequired: Bool, hasShade: Bool) -> LibraryOwnTreeApp {
		var app = app(named: "level-of-study\(isWindowRequired ? "-required" : "")\(hasShade ? "-shade" : "")", text: """
		// module: Base package: Town
		public protocol Arch: Sendable {}
		public protocol Latch: Sendable {}
		public protocol Door: Sendable {}
		public protocol Window: Sendable {}
		public protocol Shade: Sendable {}
		// module: Studies package: Town
		import Base
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Arch).self])
		public final class Study: Instantiable, Arch, @unchecked Sendable {
			public init(ahead: SendableErasedInstantiator<(), any Latch>, window: \(isWindowRequired ? "any Window" : "(any Window)?")) { self.ahead = ahead; self.window = window }
			@Instantiated(fulfilledByType: "Den") public let ahead: SendableErasedInstantiator<(), any Latch>
			@Instantiated\(isWindowRequired ? " public let window: any Window" : "(onlyIfAvailable: true) public let window: (any Window)?")
		}
		// module: Dens package: Town
		import Base
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Latch).self])
		public final class Den: Instantiable, Latch, @unchecked Sendable {
			public init(down: ErasedInstantiator<(), any Door>\(hasShade ? ", shade: (any Shade)?" : "")) { self.down = down\(hasShade ? "; self.shade = shade" : "") }
			@Instantiated(fulfilledByType: "Loft") public let down: ErasedInstantiator<(), any Door>
			\(hasShade ? "@Instantiated(onlyIfAvailable: true) public let shade: (any Shade)?" : "")
		}
		// module: Lofts package: Town
		import Base
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Door).self])
		public final class Loft: Instantiable, Door, @unchecked Sendable {
			public init(outside: ErasedInstantiator<(), any Arch>) { self.outside = outside }
			@Instantiated(fulfilledByType: "Study") public let outside: ErasedInstantiator<(), any Arch>
		}
		// module: Middle package: Town
		import Base
		import Studies
		import Dens
		@Instantiable(generateDependencyTree: true)
		public final class Lobby: Instantiable, @unchecked Sendable {
			public init(outside: ErasedInstantiator<(), any Arch>) { self.outside = outside }
			@Instantiated(fulfilledByType: "Study") public let outside: ErasedInstantiator<(), any Arch>
		}
		// module: Joined package: Town
		import Base
		import Studies
		import Dens
		import Lofts
		import Middle
		@Instantiable(generateDependencyTree: true)
		public final class Hut: Instantiable, @unchecked Sendable {
			public init(entry: Lobby) { self.entry = entry }
			@Instantiated public let entry: Lobby
		}
		// module: App package: Town
		import Base
		import Studies
		import Dens
		import Lofts
		import Middle
		import Joined
		@Instantiable(fulfillingAdditionalTypes: [(any Window).self, (any Shade).self])
		public final class Pane: Instantiable, Window, Shade, @unchecked Sendable {
			public init() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
			public init(entry: Hut) { self.entry = entry }
			@Instantiated public let entry: Hut
		}
		""")
		app.dependsOnlyOnImports = true
		return app
	}

	/// `House` builds a `Block`, whose place `House` fills. `Street` reads the later rounds’ `Den` through `Gate`’s level. With
	/// `hasGateBadge`, `Gate` makes a `Badge` that nothing beneath it reads. `Room` builds the last of `libraries`, a chain of library
	/// types in modules of their own that each hold the one before it, and fill both its places with types that have two places.
	/// It also opens the first of `rungs` `Left`s and of as many `Right`s, each of which opens the next one of its kind and the
	/// `Rung` of its number, which has a window. Its first of `atticSteps` steps leads to the last, which holds an `Attic` with a window
	/// and, for each of `wells`, a `Well` whose place is as many pipes away. `Street` then holds `Gate` alone.
	private static func appOfGate(isStreetInHouses: Bool, isWindowRequired: Bool = false, hasGateBadge: Bool = false, isPaneInStreets: Bool = false, windows: Int = 1, libraries: Int = 0, rungs: Int = 0, atticSteps: Int = 0, wells: [Int] = []) -> LibraryOwnTreeApp {
		let numbers = [""] + (1..<windows).map(String.init)
		func window(_ number: String) -> String {
			isWindowRequired ? "any Window\(number)" : "(any Window\(number))?"
		}
		let pane = """
		@Instantiable(fulfillingAdditionalTypes: [\(numbers.map { "(any Window\($0)).self" }.joined(separator: ", "))])
		public final class Pane: Instantiable, \(numbers.map { "Window\($0)" }.joined(separator: ", ")), @unchecked Sendable {
			public init() {}
		}
		"""
		let importsOfChain = (0..<libraries).map { "import Chain\($0)" }.joined(separator: "\n")
		func places(ofLibrary library: Int) -> String {
			"""
				public init(first: any First\(library), second: any Second\(library)) { self.first = first; self.second = second }
				@Instantiated public let first: any First\(library)
				@Instantiated public let second: any Second\(library)
			"""
		}
		let chain = (0..<libraries).map { library in
			"""
			// module: Chain\(library) package: Town
			\((0..<library).map { "import Chain\($0)" }.joined(separator: "\n"))
			public protocol First\(library): Sendable {}
			public protocol Second\(library): Sendable {}
			@Instantiable(generateDependencyTree: true)
			public final class Library\(library): Instantiable, @unchecked Sendable {
			\(library == 0 ? places(ofLibrary: 0) : """
				public init(library: Library\(library - 1)) { self.library = library }
				@Instantiated public let library: Library\(library - 1)
			""")
			}
			\(library == 0 ? "" : ["First", "Second"].map { place in
				"""
				@Instantiable(fulfillingAdditionalTypes: [(any \(place)\(library - 1)).self])
				public final class \(place)Of\(library): Instantiable, \(place)\(library - 1), @unchecked Sendable {
				\(places(ofLibrary: library))
				}
				"""
			}.joined(separator: "\n"))


			"""
		}.joined()
		let fillsOfChain = libraries == 0 ? "" : ["First", "Second"].map { place in
			"""
			@Instantiable(fulfillingAdditionalTypes: [(any \(place)\(libraries - 1)).self])
			public final class \(place)OfApp: Instantiable, \(place)\(libraries - 1), @unchecked Sendable {
				public init() {}
			}
			"""
		}.joined(separator: "\n")
		let sides = stride(from: 1, through: rungs, by: 1).map { rung in
			let isLast = rung == rungs
			return ["Left", "Right"].map { side in
				"""
				@Instantiable
				public final class \(side)\(rung): Instantiable, @unchecked Sendable {
					public init(\(isLast ? "" : "next: SendableInstantiator<\(side)\(rung + 1)>, ")rung: SendableInstantiator<Rung\(rung)>) { \(isLast ? "" : "self.next = next; ")self.rung = rung }
					\(isLast ? "" : "@Instantiated public let next: SendableInstantiator<\(side)\(rung + 1)>\n\t")@Instantiated public let rung: SendableInstantiator<Rung\(rung)>
				}

				"""
			}.joined() + """
			@Instantiable
			public final class Rung\(rung): Instantiable, @unchecked Sendable {
				public init(window: (any Window)?) { self.window = window }
				@Instantiated(onlyIfAvailable: true) public let window: (any Window)?
			}

			"""
		}.joined()
		let wellModule = wells.isEmpty ? "" : "// module: Wells package: Town\n" + wells.enumerated().map { well, pipes in
			let types = (0...pipes).map { pipe in
				let next = pipe == pipes ? "any Water\(well)" : "SendableInstantiator<Pipe\(well)x\(pipe + 1)>"
				return """
				@Instantiable\(pipe == 0 ? "(generateDependencyTree: true)" : "")
				public final class \(pipe == 0 ? "Well\(well)" : "Pipe\(well)x\(pipe)"): Instantiable, @unchecked Sendable {
					public init(next: \(next)) { self.next = next }
					@Instantiated public let next: \(next)
				}

				"""
			}.joined()
			return "public protocol Water\(well): Sendable {}\n\(types)"
		}.joined()
		let steps = (0..<atticSteps).map { step in
			let isLast = step + 1 == atticSteps
			let properties = isLast ? [(name: "attic", type: "Attic")] + wells.indices.map { (name: "well\($0)", type: "SendableInstantiator<Well\($0)>") } : [(name: "next", type: "SendableLazilyInstantiated<Step\(step + 1)>")]
			return """
			@Instantiable
			public final class Step\(step): Instantiable, @unchecked Sendable {
				public init(\(properties.map { "\($0.name): \($0.type)" }.joined(separator: ", "))) { \(properties.map { "self.\($0.name) = \($0.name)" }.joined(separator: "; ")) }
				\(properties.map { "@Instantiated public let \($0.name): \($0.type)" }.joined(separator: "\n\t"))
			}

			"""
		}.joined() + (atticSteps == 0 ? "" : """
		@Instantiable
		public final class Attic: Instantiable, @unchecked Sendable {
			public init(window: (any Window)?) { self.window = window }
			@Instantiated(onlyIfAvailable: true) public let window: (any Window)?
		}

		""") + wells.indices.map { well in
			"""
			@Instantiable(fulfillingAdditionalTypes: [(any Water\(well)).self])
			public final class Bucket\(well): Instantiable, Water\(well), @unchecked Sendable {
				public init(attic: Attic) { self.attic = attic }
				@Instantiated public let attic: Attic
			}

			"""
		}.joined()
		return app(named: "level-of-gate", text: """
		\(chain)\(wellModule)// module: Plans package: Town
		public protocol Home: Sendable {}
		public protocol Den: Sendable {}
		\(numbers.map { "public protocol Window\($0): Sendable {}" }.joined(separator: "\n"))
		@Instantiable(generateDependencyTree: true)
		public final class Block: Instantiable, @unchecked Sendable {
			public init(houseBuilder: ErasedInstantiator<(), any Home>) { self.houseBuilder = houseBuilder }
			@Instantiated(fulfilledByType: "House") public let houseBuilder: ErasedInstantiator<(), any Home>
		}
		@Instantiable
		public final class Badge: Instantiable, @unchecked Sendable {
			public init() {}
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
			public init(\(hasGateBadge ? "badge: Badge, " : "")block: Block) { \(hasGateBadge ? "self.badge = badge; " : "")self.block = block }
			\(hasGateBadge ? "@Instantiated public let badge: Badge\n\t" : "")@Instantiated public let block: Block
		}
		\(isStreetInHouses ? "" : "// module: Streets package: Town\nimport Plans\nimport Houses")\(libraries == 0 ? "" : "\n" + importsOfChain)\(wells.isEmpty ? "" : "\nimport Wells")
		\(sides)\(steps)@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Den).self])
		public final class Room: Instantiable, Den, @unchecked Sendable {
			public init(\(rungs == 0 ? "" : "left: SendableInstantiator<Left1>, right: SendableInstantiator<Right1>, ")\(libraries == 0 ? "" : "library: Library\(libraries - 1), ")\(numbers.map { "window\($0): \(window($0))" }.joined(separator: ", "))\(atticSteps == 0 ? "" : ", step: Step0")) { \(rungs == 0 ? "" : "self.left = left; self.right = right; ")\(libraries == 0 ? "" : "self.library = library; ")\(numbers.map { "self.window\($0) = window\($0)" }.joined(separator: "; "))\(atticSteps == 0 ? "" : "; self.step = step") }
			\(rungs == 0 ? "" : "@Instantiated public let left: SendableInstantiator<Left1>\n\t@Instantiated public let right: SendableInstantiator<Right1>\n\t")\(libraries == 0 ? "" : "@Instantiated public let library: Library\(libraries - 1)\n\t")\(numbers.map { "@Instantiated\(isWindowRequired ? "" : "(onlyIfAvailable: true)") public let window\($0): \(window($0))" }.joined(separator: "\n\t"))\(atticSteps == 0 ? "" : "\n\t@Instantiated public let step: Step0")
		}
		@Instantiable(generateDependencyTree: true)
		public final class Street: Instantiable, @unchecked Sendable {
			public init(\(atticSteps == 0 ? "house: House, " : "")gate: Gate) { \(atticSteps == 0 ? "self.house = house; " : "")self.gate = gate }
			\(atticSteps == 0 ? "@Instantiated public let house: House\n\t" : "")@Instantiated public let gate: Gate
		}
		\(isPaneInStreets ? pane : "")
		// module: App package: Town
		import Plans
		import Houses
		\(isStreetInHouses ? "" : "import Streets")
		\(importsOfChain)
		\(isPaneInStreets ? "" : pane)
		\(fillsOfChain)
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
