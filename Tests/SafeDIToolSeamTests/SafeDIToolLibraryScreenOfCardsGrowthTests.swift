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

/// How the work of `generate` grows with the cards of a library's screen, where the app fills each card with a type that opens
/// the screen again.
struct SafeDIToolLibraryScreenOfCardsGrowthTests: ~Copyable {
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

	/// The routes to the calls that hand a fill a level grow with the fourth power of the cards, since each way to a call through
	/// other cards is a route of its own. Nothing reads those routes, so no step follows them: each grows with the cube of the
	/// cards at most, as the code does.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithTheCubeOfTheCards_whenEachCardOpensTheScreenAgain() async throws {
		let few = try await countedWork(of: Self.modules(cards: 8))
		let many = try await countedWork(of: Self.modules(cards: 16))
		#expect(few[.walkingTreeForBuilders, default: 0] > 0)
		#expect(GenerationWork.Step.allCases.filter { many[$0, default: 0] > 8 * few[$0, default: 0] } == [])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The steps of generating every module of `modules`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func countedWork(of modules: [ModuleFixture]) async throws -> [GenerationWork.Step: Int] {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
		}
		return work.recorded.reduce(into: [:]) { $0[$1.step] = $1.elementCount }
	}

	/// `Base` declares the protocols, `Home` the screen with its optional cards, `News` the cards, each with a picture that `App`
	/// fills, and the library type that opens the screen first.
	private static func modules(cards: Int) -> [ModuleFixture] {
		let numbers = 0..<cards
		func type(_ name: String, _ declarations: [String], isLibraryType: Bool = false) -> String {
			seamFixtureType(named: name, isSeam: isLibraryType, isFinalClass: true, declarations: declarations, conformances: ", @unchecked Sendable")
		}
		func fill(_ name: String, of place: String, _ declarations: [String]) -> String {
			seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: ", \(place), @unchecked Sendable")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any \(place)).self])\n")
		}
		let screenBuilder = "@Instantiated let screenBuilder: Instantiator<Screen>"
		let protocols = numbers.flatMap { ["Showing\($0)", "Picturing\($0)"] }.map { "public protocol \($0): AnyObject, Sendable {}" }.joined(separator: "\n")
		let screen = type("Screen", numbers.map { "@Instantiated(onlyIfAvailable: true) let card\($0): (any Showing\($0))?" }, isLibraryType: true)
		let feedTypes = numbers.map { fill("Card\($0)", of: "Showing\($0)", ["@Instantiated let picture\($0): any Picturing\($0)", screenBuilder]) } + [type("Feed", [screenBuilder], isLibraryType: true)]
		let appTypes = numbers.map { fill("Picture\($0)", of: "Picturing\($0)", []) } + [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let feed: Feed"])]
		return [
			ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: [protocols]),
			ModuleFixture(name: "Home", packageName: "Shop", swiftFileContent: ["import Base\n\n" + screen], dependencies: ["Base"]),
			ModuleFixture(name: "News", packageName: "Shop", swiftFileContent: feedTypes.map { "import Base\nimport Home\n\n" + $0 }, dependencies: ["Base", "Home"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: appTypes.map { "import Base\nimport Home\nimport News\n\n" + $0 }, dependencies: ["Base", "Home", "News"]),
		]
	}
}
