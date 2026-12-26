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

/// How often a library type opens a level of the builders its caller hands it, when its own types build one another in a
/// loop. A library’s type opens the level of the type it builds next each time that type’s builder is called, with the
/// values it declares itself, since a type of the app that fills a place further down may read them. A level kept from an earlier round would
/// hand it the values of that round. So a round opens as many levels as it builds objects, and never more.
struct SafeDIToolLibraryLevelsOpenedPerRoundTests: ~Copyable {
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

	@Test(arguments: [(pages: 3, rounds: 4), (pages: 3, rounds: 8), (pages: 6, rounds: 4)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_opensOneLevelForEachObject_whenLibraryEntersLoopAtTwoTypes(pages: Int, rounds: Int) async throws {
		let modules = [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: Self.library(pages: pages))]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: Self.program(pages: pages, walk: """
		    var page0 = library.page0Builder.instantiate()
		    var built = 1
		    for _ in 0..<\(rounds) {
		\((1..<pages).map { "        let page\($0) = page\($0 - 1).page\($0)Builder.instantiate()" }.joined(separator: "\n"))
		        page0 = page\(pages - 1).page0Builder.instantiate()
		        built += \(pages)
		    }
		    print("levels opened: \\(opened.count), pages built: \\(built)")
		"""), filesToDelete: &filesToDelete)

		if let printed {
			// The library opens the level of `Page1` once for its own builder, and each round opens one for every page it
			// builds. The walk builds a `Page0` before the first round, whose level the program hands in.
			let built = 1 + pages * rounds
			#expect(printed == "levels opened: \(built), pages built: \(built)\n")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_opensLevelOncePerCallOfItsBuilder_whenLevelTakesNoValue() async throws {
		let modules = [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: Self.library(pages: 3))]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: Self.program(pages: 3, walk: """
		    print("levels opened for the library: \\(opened.count)")
		    let page0 = library.page0Builder.instantiate()
		    print("after building a page: \\(opened.count)")
		    for _ in 0..<3 { _ = page0.page1Builder.instantiate() }
		    print("after three calls of its builder: \\(opened.count)")
		"""), filesToDelete: &filesToDelete)

		if let printed {
			#expect(printed == """
			levels opened for the library: 1
			after building a page: 1
			after three calls of its builder: 4

			""")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_opensLevelOncePerCallOfItsBuilder_whenPublicMockHoldsPlaceBeneathIt() async throws {
		let modules = [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			"public final class Engine {\n    public init() {}\n}",
			seamFixtureType(named: "Desk", isFinalClass: true, declarations: ["@Instantiated public let engine: Engine"]),
			seamFixtureType(named: "Hall", isFinalClass: true, declarations: ["@Instantiated public let deskBuilder: Instantiator<Desk>"]),
			seamFixtureType(named: "House", isFinalClass: true, declarations: ["@Instantiated public let hallBuilder: Instantiator<Hall>"])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n"),
		])]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		final class Calls { var levels = 0; var engines = 0 }

		func walk() {
		    let calls = Calls()
		    func desk() -> House.SafeDIMockScope_Engine.Desk_Scope.__safeDI_Builder<Engine> {
		        .init(engine: { _ in calls.engines += 1; return Engine() })
		    }
		    func hall() -> House.SafeDIMockScope_Engine.Hall_Scope.__safeDI_Builder<Engine> {
		        .init(deskBuilder: { _ in calls.levels += 1; return desk() })
		    }
		    let house = House.__safeDI_mock(engineBuilder: .init(hallBuilder: { _ in hall() }))
		    let hallOfHouse = house.hallBuilder.instantiate()
		    print("levels opened before the first desk: \\(calls.levels)")
		    for _ in 0..<3 { _ = hallOfHouse.deskBuilder.instantiate() }
		    print("after three desks: \\(calls.levels), engines built: \\(calls.engines)")
		}
		walk()
		""", filesToDelete: &filesToDelete)

		// The levels are closures that SafeDI writes for the mock that calls this one, so none builds anything itself.
		if let printed {
			#expect(printed == """
			levels opened before the first desk: 0
			after three desks: 3, engines built: 3

			""")
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A library type that builds the first two of `pages` types that build one another in a loop, whose last holds a place.
	private static func library(pages: Int) -> [String] {
		["public protocol Engine: AnyObject {}"] + (0..<pages).map { page in
			let next = (page + 1) % pages
			return seamFixtureType(named: "Page\(page)", isFinalClass: true, declarations: ["@Instantiated public let page\(next)Builder: Instantiator<Page\(next)>"] + (page == pages - 1 ? ["@Instantiated public let engine: any Engine"] : []))
		} + [seamFixtureType(named: "Library", isSeam: true, isFinalClass: true, declarations: (0..<2).map { "@Instantiated public let page\($0)Builder: Instantiator<Page\($0)>" })]
	}

	/// A program that fills the library’s place by hand, as the code generated for an app does, counts the levels the library
	/// opens, and runs `walk`, which reads `library` and the count in `opened`.
	private static func program(pages: Int, walk: String) -> String {
		"""
		final class Motor: Engine {}
		final class Opened { var count = 0 }

		\((0..<pages).map { page in
			let next = (page + 1) % pages
			return """
			func level\(page)(_ opened: Opened) -> Library.__safeDI_EngineCarrier_Page\(page)<any Engine> {
			    .init(page\(next)Builder: { opened.count += 1; return level\(next)(opened) }\(page == pages - 1 ? ", engine: { _ in Motor() }" : ""))
			}
			"""
		}.joined(separator: "\n"))

		func walk() {
		    let opened = Opened()
		    let library = Library(__safeDI_engineBuilder: .init(page0Builder: level0(opened), page1Builder: { _ in opened.count += 1; return level1(opened) }))
		\(walk)
		}
		walk()
		"""
	}
}
