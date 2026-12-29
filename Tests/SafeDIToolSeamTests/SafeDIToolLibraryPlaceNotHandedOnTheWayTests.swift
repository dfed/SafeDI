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

/// The library type `House` builds a `Foyer` itself, and the `Foyer` that fills the place of the library type `Door` on the
/// loop through `Passage`. No function of the loop is `@Sendable`, and the one `Foyer` is on the way to the `window` of the
/// next `Passage`, while the other isn’t.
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

	// MARK: Apps

	private enum ModuleOfPane {
		case homes
		case app
	}

	private static func app(declaringPaneIn pane: ModuleOfPane, foyerMakesMatThatPaneReads readsMat: Bool = false) -> LibraryOwnTreeApp {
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
		\(readsMat ? matDeclaration : "")
		@Instantiable
		public final class Passage: Instantiable {
		    public init(window: any Window, door: Instantiator<Door>) { self.window = window; self.door = door }
		    @Instantiated public let window: any Window
		    @Instantiated public let door: Instantiator<Door>
		}
		@Instantiable(fulfillingAdditionalTypes: [Hall.self])
		public final class Foyer: Instantiable, Hall {
		    \(readsMat ? "public init(mat: Mat, yard: Yard) { self.mat = mat; self.yard = yard }\n    @Instantiated public let mat: Mat" : "public init(yard: Yard) { self.yard = yard }")
		    @Instantiated public let yard: Yard
		}
		@Instantiable
		public final class Yard: Instantiable {
		    public init(passage: Instantiator<Passage>) { self.passage = passage }
		    @Instantiated public let passage: Instantiator<Passage>
		}
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable {
		    public init(yard: Yard, foyer: Foyer) { self.yard = yard; self.foyer = foyer }
		    @Instantiated public let yard: Yard
		    @Instantiated public let foyer: Foyer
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
