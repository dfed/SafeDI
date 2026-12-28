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

	/// Each `Foyer` makes a `Mat`, which the `Pane` of the next `Passage` reads. The `Foyer` that `House` builds itself is handed
	/// none of the ways to a `window` where `House` declares it last, so no code of the library could hand the `Mat` on.
	@Test
	mutating func generate_throwsUnreachableOpenPlace_whenPlacesTypeReadsWhatEachRoundMakes() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:5: error: `Pane` receives `mat: Mat?`, which `Foyer` declares between where `House` instantiates `yard: Yard` and where `Door` instantiates it again. Inline, the `Yard` built again receives `Foyer`’s `mat`, but SafeDI hands the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Homes` or a module it lists among its SafeDI dependencies.
			\(fixtures["Homes"]!["Homes.swift"]):18:5: note: `Foyer` declares `mat: Mat` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(declaringPaneIn: .app, foyerMakesMatThatPaneReads: true).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// With the properties of every type in reverse, `House` declares the `Foyer` first, and the loop hands each round’s `Mat` on.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundItsOwnValue_whenLibraryDeclaresTheTypeThatMakesItFirst() async throws {
		try await compareWithOneModule(Self.app(declaringPaneIn: .app, foyerMakesMatThatPaneReads: true), reversed: true)
	}

	/// The `Porch` between the `Foyer` that makes the `Mat` and the `Yard` that is built again has no way of its own from `House`, so
	/// only a level that `Foyer` hands on with its `Mat` leads there.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundItsOwnValue_whenAnotherTypeStandsBetweenItsMakerAndTheTypeBuiltAgain(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(declaringPaneIn: .app, foyerMakesMatThatPaneReads: true, foyerBuildsYardInPorch: true, houseDeclaresFoyerFirst: true), reversed: reversed)
	}

	/// What the error above advises.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundItsOwnValue_whenTheLibrarysModuleDeclaresTypeThatReadsWhatEachRoundMakes(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(declaringPaneIn: .homes, foyerMakesMatThatPaneReads: true), reversed: reversed)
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
		#expect(steps == Array(repeating: [324, 500, 852], count: 3))
	}

	// MARK: Apps

	private enum ModuleOfPane {
		case homes
		case app
	}

	private static func app(declaringPaneIn pane: ModuleOfPane, foyerMakesMatThatPaneReads readsMat: Bool = false, foyerBuildsYardInPorch buildsYardInPorch: Bool = false, houseDeclaresFoyerFirst declaresFoyerFirst: Bool = false, matsOfFoyer mats: Int = 0, corridors: Int = 0) -> LibraryOwnTreeApp {
		let paneDeclaration = """
		@Instantiable(fulfillingAdditionalTypes: [Window.self])
		public final class Pane: Instantiable, Window {
		    \(readsMat ? "public init(mat: Mat?) { self.mat = mat }\n    @Received(onlyIfAvailable: true) public let mat: Mat?" : "public init() {}")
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
		let labelsOfHouse = declaresFoyerFirst ? [("foyer", "Foyer"), ("yard", "Yard")] : [("yard", "Yard"), ("foyer", "Foyer")]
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

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}
}
