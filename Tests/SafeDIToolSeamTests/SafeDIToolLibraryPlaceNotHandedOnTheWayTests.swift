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

/// The library type `House` builds a `Foyer` itself, and the `Foyer` that fills the place of the library type `Door` on the
/// loop through `Passage`. No function of the loop is `@Sendable`, and none is handed the way from the first round’s `Yard` to
/// the `window` of the next `Passage`.
struct SafeDIToolLibraryPlaceNotHandedOnTheWayTests: ~Copyable {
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

	/// SafeDI 2.4.6 writes code for the app that doesn’t compile.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsThePlaceInEveryRound_whenTypeOnTheLoopIsBuiltOutsideItToo(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(declaringPaneIn: .app), reversed: reversed)
	}

	/// The same loop where the library’s own module declares what fills the place.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsThePlaceInEveryRound_whenTheLibrarysModuleDeclaresItsType(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(declaringPaneIn: .homes), reversed: reversed)
	}

	/// Each `Foyer` makes a `Mat`, which the `Pane` of the next `Passage` reads. No code of the library hands on the `Mat` of the
	/// `Foyer` that `House` builds itself where `House` declares it last, so the app is refused in either order of its properties.
	/// SafeDI 2.4.6 hands a later round the `Mat` of the round before, or none.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnreachableOpenPlace_whenPlacesTypeReadsWhatEachRoundMakes(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:5: error: `Pane` receives `mat: Mat?`, which `Foyer` declares between where `Foyer` instantiates `yard: Yard` and where `Door` instantiates it again. Inline, the `Yard` built again receives `Foyer`’s `mat`, but SafeDI hands the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Homes` or a module it lists among its SafeDI dependencies.
			\(fixtures["Homes"]!["Homes.swift"]):\(reversed ? 19 : 18):5: note: `Foyer` declares `mat: Mat` here.
			\(fixtures["App"]!["App.swift"]):7:5: error: `Pane` receives `mat: Mat?`, which `Foyer` declares between where `House` instantiates `yard: Yard` and where `Door` instantiates it again. Inline, the `Yard` built again receives `Foyer`’s `mat`, but SafeDI hands the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Homes` or a module it lists among its SafeDI dependencies.
			\(fixtures["Homes"]!["Homes.swift"]):\(reversed ? 19 : 18):5: note: `Foyer` declares `mat: Mat` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(declaringPaneIn: .app, foyerMakesMatThatPaneReads: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The `Porch` between the `Foyer` that makes the `Mat` and the `Yard` that is built again has no way of its own from `House`, so
	/// only a level that `Foyer` hands on with its `Mat` leads there.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundItsOwnValue_whenAnotherTypeStandsBetweenItsMakerAndTheTypeBuiltAgain(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(declaringPaneIn: .app, foyerMakesMatThatPaneReads: true, foyerBuildsYardInPorch: true, houseDeclaresFoyerFirst: true), reversed: reversed)
	}

	/// `House` makes a `Mat` too, so that the outer one of each later round’s two could be handed on without a word.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnreachableOpenPlace_whenPlacesTypeRequiresWhatEachRoundMakesAndTheLibraryMakesOneToo(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:5: error: `Pane` receives `mat: Mat`, which `Foyer` declares between where `Foyer` instantiates `yard: Yard` and where `Door` instantiates it again. Inline, the `Yard` built again receives `Foyer`’s `mat`, but SafeDI hands the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Homes` or a module it lists among its SafeDI dependencies.
			\(fixtures["Homes"]!["Homes.swift"]):\(reversed ? 19 : 18):5: note: `Foyer` declares `mat: Mat` here.
			\(fixtures["App"]!["App.swift"]):7:5: error: `Pane` receives `mat: Mat`, which `Foyer` declares between where `House` instantiates `yard: Yard` and where `Door` instantiates it again. Inline, the `Yard` built again receives `Foyer`’s `mat`, but SafeDI hands the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Homes` or a module it lists among its SafeDI dependencies.
			\(fixtures["Homes"]!["Homes.swift"]):\(reversed ? 19 : 18):5: note: `Foyer` declares `mat: Mat` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(declaringPaneIn: .app, foyerMakesMatThatPaneReads: true, houseMakesMatThatPaneRequires: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What the error above advises.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundItsOwnValue_whenTheLibrarysModuleDeclaresTypeThatReadsWhatEachRoundMakes(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(declaringPaneIn: .homes, foyerMakesMatThatPaneReads: true), reversed: reversed)
	}

	/// No function hands a later `Passage` a level for its `window` where `House` opens the second `Foyer` through a builder. A level
	/// that a type makes itself would leave out a `Mat`, so the types make one only in the last reading of the bodies, once no root
	/// has it either (`TypeBodies.levelsNotMade`). Without that reading the app built and every later `window` was `nil`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsOptionalPlaceInEveryRound_whenTypeOnTheLoopIsOpenedOutsideItToo(reversed: Bool) async throws {
		try await compareWithOneModule(Self.appWithOptionalPlace, reversed: reversed)
	}

	/// Neither a longer way round nor more values made on it makes any type be looked at again.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForTypesWithLevelInProportionToTypes_whenWayRoundIsLong() async throws {
		var steps = [[Int]]()
		for mats in [1, 4, 16] {
			var stepsOfMats = [Int]()
			for corridors in [4, 8, 16] {
				let work = GenerationWorkTotals()
				var files = [URL]()
				defer { filesToDelete += files }
				let modules = Self.app(declaringPaneIn: .app, matsOfFoyer: mats, corridors: corridors).modules(reversed: false)
				_ = try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
				stepsOfMats.append(work.recorded.reduce(0) { $1.step == .findingTypesWithLevel ? $0 + $1.elementCount : $0 })
			}
			steps.append(stepsOfMats)
		}
		#expect(steps == Array(repeating: [300, 412, 636], count: 3))
	}

	/// `House` builds many a `Foyer` itself, after the `Yard` that the loop comes back to, and each comes back to it. Whichever of them
	/// a way leads through, the loop is walked round once for all, and once more only without the types that it told something of.
	/// Walked for each set of them that a way leads through, it took 146 walks instead of 16 for eight.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksRoundTheLoopInProportionToTypes_whenTheLibraryBuildsManyTypesOfTheLoopItself() async throws {
		var steps = [[Int]]()
		for foyers in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.appWithManyFoyers(count: foyers).modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append([GenerationWork.Step.findingValuesMadeAnew, .findingTypesWithLevel].map { step in
				work.recorded.reduce(0) { $1.step == step ? $0 + $1.elementCount : $0 }
			})
		}
		// The `Door` in each `Passage` opens every `Foyer`, so twice as many have four times as many sites. The types with a level are
		// looked up a fixed number of times at each. What a loop binds is compared at each site with every label above it, and there
		// is one for each `Foyer`.
		#expect(steps == [[46_862, 15_524], [213_938, 57_664], [1_211_086, 228_148]])
	}

	// MARK: Apps

	private enum ModuleOfPane {
		case homes
		case app
	}

	private static func appWithManyFoyers(count: Int) -> LibraryOwnTreeApp {
		func initializer(_ properties: [(label: String, type: String)]) -> String {
			"public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) { \(properties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }"
		}
		func instantiated(_ properties: [(label: String, type: String)]) -> String {
			properties.map { "@Instantiated public let \($0.label): \($0.type)" }.joined(separator: "\n    ")
		}
		let halls = (0..<count).map { (label: "hall\($0)", type: "any Hall\($0)") }
		let propertiesOfHouse = [(label: "yard", type: "Yard")] + (0..<count).map { (label: "foyer\($0)", type: "Foyer\($0)") }
		let foyerDeclarations = (0..<count).map { foyer in
			"""
			@Instantiable(fulfillingAdditionalTypes: [Hall\(foyer).self])
			public final class Foyer\(foyer): Instantiable, Hall\(foyer) {
			    public init(yard: Yard) { self.yard = yard }
			    @Instantiated public let yard: Yard
			}
			"""
		}
		return LibraryOwnTreeApp(name: "many-foyers", text: """
		// module: Doors package: shop
		import SafeDI
		\((0..<count).map { "public protocol Hall\($0): AnyObject {}" }.joined(separator: "\n"))
		@Instantiable(generateDependencyTree: true)
		public final class Door: Instantiable {
		    \(initializer(halls))
		    \(instantiated(halls))
		}
		// module: Homes package: shop
		import Doors
		import SafeDI
		public protocol Window: AnyObject {}
		@Instantiable
		public final class Yard: Instantiable {
		    public init(passage: Instantiator<Passage>) { self.passage = passage }
		    @Instantiated public let passage: Instantiator<Passage>
		}
		@Instantiable
		public final class Passage: Instantiable {
		    public init(window: any Window, door: Instantiator<Door>) { self.window = window; self.door = door }
		    @Instantiated public let window: any Window
		    @Instantiated public let door: Instantiator<Door>
		}
		\(foyerDeclarations.joined(separator: "\n"))
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable {
		    \(initializer(propertiesOfHouse))
		    \(instantiated(propertiesOfHouse))
		}
		// module: App package: shop
		import Doors
		import Homes
		import SafeDI
		@Instantiable(fulfillingAdditionalTypes: [Window.self])
		public final class Pane: Instantiable, Window {
		    public init() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(house: House) { self.house = house }
		    @Instantiated public let house: House
		}
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func app(declaringPaneIn pane: ModuleOfPane, foyerMakesMatThatPaneReads readsMat: Bool = false, foyerBuildsYardInPorch buildsYardInPorch: Bool = false, houseDeclaresFoyerFirst declaresFoyerFirst: Bool = false, houseMakesMatThatPaneRequires requiresMat: Bool = false, matsOfFoyer mats: Int = 0, corridors: Int = 0) -> LibraryOwnTreeApp {
		let matOfPane = requiresMat ? "public init(mat: Mat) { self.mat = mat }\n    @Received public let mat: Mat" : "public init(mat: Mat?) { self.mat = mat }\n    @Received(onlyIfAvailable: true) public let mat: Mat?"
		let paneDeclaration = """
		@Instantiable(fulfillingAdditionalTypes: [Window.self])
		public final class Pane: Instantiable, Window {
		    \(readsMat ? matOfPane : "public init() {}")
		}
		"""
		let matDeclaration = """
		@Instantiable
		public final class Mat: Instantiable {
		    public init() {}
		}
		"""
		// Types that each only open the next one, between `Yard` and `Passage`, and values that `Foyer` makes and nothing reads.
		let opened = (0..<corridors).map { "Corridor\($0)" } + ["Passage"]
		let corridorDeclarations = zip(opened, opened.dropFirst()).map { corridor, next in
			"""
			@Instantiable
			public final class \(corridor): Instantiable {
			    public init(next: Instantiator<\(next)>) { self.next = next }
			    @Instantiated public let next: Instantiator<\(next)>
			}
			"""
		}
		let matDeclarations = (0..<mats).map { mat in
			"""
			@Instantiable
			public final class Mat\(mat): Instantiable {
			    public init() {}
			}
			"""
		}
		let labelsOfFoyer = (readsMat ? [("mat", "Mat")] : []) + (0..<mats).map { ("mat\($0)", "Mat\($0)") } + [buildsYardInPorch ? ("porch", "Porch") : ("yard", "Yard")]
		let labelsOfHouse = (requiresMat ? [("mat", "Mat")] : []) + (declaresFoyerFirst ? [("foyer", "Foyer"), ("yard", "Yard")] : [("yard", "Yard"), ("foyer", "Foyer")])
		let porchDeclaration = """
		@Instantiable
		public final class Porch: Instantiable {
		    public init(yard: Yard) { self.yard = yard }
		    @Instantiated public let yard: Yard
		}
		"""
		return LibraryOwnTreeApp(name: "foyer-built-twice", text: """
		// module: Doors package: shop
		import SafeDI
		public protocol Hall: AnyObject {}
		@Instantiable(generateDependencyTree: true)
		public final class Door: Instantiable {
		    public init(hall: any Hall) { self.hall = hall }
		    @Instantiated public let hall: any Hall
		}
		// module: Homes package: shop
		import Doors
		import SafeDI
		public protocol Window: AnyObject {}
		\(pane == .homes ? paneDeclaration : "")
		\(((readsMat ? [matDeclaration] : []) + matDeclarations + corridorDeclarations).joined(separator: "\n"))
		@Instantiable
		public final class Passage: Instantiable {
		    public init(window: any Window, door: Instantiator<Door>) { self.window = window; self.door = door }
		    @Instantiated public let window: any Window
		    @Instantiated public let door: Instantiator<Door>
		}
		@Instantiable(fulfillingAdditionalTypes: [Hall.self])
		public final class Foyer: Instantiable, Hall {
		    public init(\(labelsOfFoyer.map { "\($0): \($1)" }.joined(separator: ", "))) { \(labelsOfFoyer.map { "self.\($0.0) = \($0.0)" }.joined(separator: "; ")) }
		    \(labelsOfFoyer.map { "@Instantiated public let \($0): \($1)" }.joined(separator: "\n    "))
		}
		@Instantiable
		public final class Yard: Instantiable {
		    public init(passage: Instantiator<\(opened[0])>) { self.passage = passage }
		    @Instantiated public let passage: Instantiator<\(opened[0])>
		}
		\(buildsYardInPorch ? porchDeclaration : "")
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable {
		    public init(\(labelsOfHouse.map { "\($0): \($1)" }.joined(separator: ", "))) { \(labelsOfHouse.map { "self.\($0.0) = \($0.0)" }.joined(separator: "; ")) }
		    \(labelsOfHouse.map { "@Instantiated public let \($0): \($1)" }.joined(separator: "\n    "))
		}
		// module: App package: shop
		import Doors
		import Homes
		import SafeDI
		\(pane == .app ? paneDeclaration : "")
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(house: House) { self.house = house }
		    @Instantiated public let house: House
		}
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// Each `Foyer` makes a `Mat`, and so does each `Yard`, `Hatch` and `Passage` beneath it; the app’s `Pane` reads the nearest.
	private static let appWithOptionalPlace = LibraryOwnTreeApp(name: "foyer-opened-twice", text: """
	// module: Doors package: shop
	import SafeDI
	public protocol Hall: AnyObject {}
	@Instantiable(generateDependencyTree: true)
	public final class Door: Instantiable {
	    public init(hall: any Hall) { self.hall = hall }
	    @Instantiated public let hall: any Hall
	}
	// module: Homes package: shop
	import Doors
	import SafeDI
	public protocol Window: AnyObject {}
	@Instantiable
	public final class Mat: Instantiable {
	    public init() {}
	}
	@Instantiable
	public final class Passage: Instantiable {
	    public init(mat: Mat, window: (any Window)?, door: Instantiator<Door>) { self.mat = mat; self.window = window; self.door = door }
	    @Instantiated public let mat: Mat
	    @Instantiated(onlyIfAvailable: true) public let window: (any Window)?
	    @Instantiated public let door: Instantiator<Door>
	}
	@Instantiable(fulfillingAdditionalTypes: [Hall.self])
	public final class Foyer: Instantiable, Hall {
	    public init(mat: Mat, yard: Yard) { self.mat = mat; self.yard = yard }
	    @Instantiated public let mat: Mat
	    @Instantiated public let yard: Yard
	}
	@Instantiable
	public final class Yard: Instantiable {
	    public init(mat: Mat, hatch: Hatch) { self.mat = mat; self.hatch = hatch }
	    @Instantiated public let mat: Mat
	    @Instantiated public let hatch: Hatch
	}
	@Instantiable
	public final class Hatch: Instantiable {
	    public init(mat: Mat, passage: Instantiator<Passage>) { self.mat = mat; self.passage = passage }
	    @Instantiated public let mat: Mat
	    @Instantiated public let passage: Instantiator<Passage>
	}
	@Instantiable(generateDependencyTree: true)
	public final class House: Instantiable {
	    public init(mat: Mat, yard: Yard, foyerBuilder: Instantiator<Foyer>) { self.mat = mat; self.yard = yard; self.foyerBuilder = foyerBuilder }
	    @Instantiated public let mat: Mat
	    @Instantiated public let yard: Yard
	    @Instantiated public let foyerBuilder: Instantiator<Foyer>
	}
	// module: App package: shop
	import Doors
	import Homes
	import SafeDI
	@Instantiable(fulfillingAdditionalTypes: [Window.self])
	public final class Pane: Instantiable, Window {
	    public init(mat: Mat) { self.mat = mat }
	    @Received public let mat: Mat
	}
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(house: House) { self.house = house }
	    @Instantiated public let house: House
	}
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}
}
