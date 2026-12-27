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
/// loop through `Passage`. No function of the loop is `@Sendable`, and `Foyer` is handed the way to the `window` of the next
/// `Passage` on neither.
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

	/// SafeDI 2.4.6 writes code for the app that doesn’t compile. With the properties of every type in reverse, the test below
	/// builds it: that the order decides is a limit of this version.
	@Test
	mutating func generate_throwsUnreachableOpenPlace_whenTypeOnTheLoopIsBuiltOutsideItToo() async {
		await assertThrowsMultiModuleError(inModule: "Homes", diagnostics: { fixtures in
			"""
			\(fixtures["Homes"]!["Homes.swift"]):8:5: error: SafeDI cannot hand every `Passage` in `House`’s dependency tree what the caller of `House` builds for `window: any Window`: the tree builds `Passage` again where the types on the way to it are not handed it. To fix this, declare an @Instantiable type that fulfills `Window` in module `Homes` or a module it lists among its SafeDI dependencies, so `House`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(declaringPaneIn: .app).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsThePlaceInEveryRound_whenPropertiesOfAppThatIsRefusedAsWrittenAreReversed() async throws {
		try await compareWithOneModule(Self.app(declaringPaneIn: .app), reversed: true)
	}

	/// Follows the advice of the error above.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsThePlaceInEveryRound_whenTheLibrarysModuleDeclaresItsType(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(declaringPaneIn: .homes), reversed: reversed)
	}

	// MARK: Apps

	private enum ModuleOfPane {
		case homes
		case app
	}

	private static func app(declaringPaneIn pane: ModuleOfPane) -> LibraryOwnTreeApp {
		let paneDeclaration = """
		@Instantiable(fulfillingAdditionalTypes: [Window.self])
		public final class Pane: Instantiable, Window {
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
		@Instantiable
		public final class Passage: Instantiable {
		    public init(window: any Window, door: Instantiator<Door>) { self.window = window; self.door = door }
		    @Instantiated public let window: any Window
		    @Instantiated public let door: Instantiator<Door>
		}
		@Instantiable(fulfillingAdditionalTypes: [Hall.self])
		public final class Foyer: Instantiable, Hall {
		    public init(yard: Yard) { self.yard = yard }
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

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}
}
