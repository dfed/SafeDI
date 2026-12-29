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

	/// Each `Foyer` makes a `Mat`, which the `Pane` of the next `Passage` reads. Whether the later rounds could be handed it depends on
	/// the order of `House`’s properties, so SafeDI stops the app in both. SafeDI 2.4.6 writes code for it that doesn’t compile.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueBetweenRoundsOfCycle_whenPlacesTypeReadsWhatEachRoundMakes(reversed: Bool) async {
		let modules = Self.app(declaringPaneIn: .app, foyerMakesMatThatPaneReads: true).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let mat: Mat?", in: "App", of: modules)):5: error: `Pane` receives `mat: Mat?`, which `Foyer` declares between where `Foyer` instantiates `yard: Yard` and where `Foyer` instantiates it again. Inline, the `Yard` built again receives `Foyer`’s `mat`, but SafeDI hands the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Homes` or a module it lists among its SafeDI dependencies.
			\(fixtures["Homes"]!.compilerPath(of: "Homes.swift")):\(Self.line(of: "public let mat: Mat", in: "Homes", of: modules)):5: note: `Foyer` declares `mat: Mat` here.
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let mat: Mat?", in: "App", of: modules)):5: error: `Pane` receives `mat: Mat?`, which `Foyer` declares between where `House` instantiates `yard: Yard` and where `Foyer` instantiates it again. Inline, the `Yard` built again receives `Foyer`’s `mat`, but SafeDI hands the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Homes` or a module it lists among its SafeDI dependencies.
			\(fixtures["Homes"]!.compilerPath(of: "Homes.swift")):\(Self.line(of: "public let mat: Mat", in: "Homes", of: modules)):5: note: `Foyer` declares `mat: Mat` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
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
			\(fixtures["App"]!["App.swift"]):7:5: error: `Pane` receives `mat: Mat`, which `Foyer` declares between where `Foyer` instantiates `yard: Yard` and where `Foyer` instantiates it again. Inline, the `Yard` built again receives `Foyer`’s `mat`, but SafeDI hands the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Homes` or a module it lists among its SafeDI dependencies.
			\(fixtures["Homes"]!["Homes.swift"]):\(reversed ? 19 : 18):5: note: `Foyer` declares `mat: Mat` here.
			\(fixtures["App"]!["App.swift"]):7:5: error: `Pane` receives `mat: Mat`, which `Foyer` declares between where `House` instantiates `yard: Yard` and where `Foyer` instantiates it again. Inline, the `Yard` built again receives `Foyer`’s `mat`, but SafeDI hands the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Homes` or a module it lists among its SafeDI dependencies.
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
		#expect(steps == Array(repeating: [124, 172, 268], count: 3))
	}

	// MARK: Apps

	private enum ModuleOfPane {
		case homes
		case app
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

	/// The number of the first line of `moduleName`’s file that holds `declaration`.
	private static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}
}
