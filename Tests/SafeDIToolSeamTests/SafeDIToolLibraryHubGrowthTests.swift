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

/// How the work of `generate` grows with the screens that one screen opens and that lead back to it, where each screen is a
/// library type in a module of its own that declares the builders of the screens it opens, and one more library type declares
/// them all.
struct SafeDIToolLibraryHubGrowthTests: ~Copyable {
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

	/// A screen beneath the first one is opened by a builder of the first screen or of `Shell`, whichever stands nearer. What a
	/// builder builds doesn’t ask which one that is, so a screen has one variant, not one for each set of screens on the way.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_holdsFactsInProportionToTheScreens_whenEachScreenLeadsBackToTheFirst() async throws {
		try await expectFactsHeld([9: 9_278, 13: 13_934, 17: 18_782, 25: 29_054], declaresPropertiesInReverse: false)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_holdsFactsInProportionToTheScreens_whenEachScreenLeadsBackToTheFirstAndDeclaresItsBuildersFirst() async throws {
		try await expectFactsHeld([9: 9_086, 13: 13_646, 17: 18_398, 25: 28_478], declaresPropertiesInReverse: true)
	}

	/// A home screen of a library holds N cards, each card holds the builder of a detail page that another module fills, and each
	/// page opens the home screen again. What fills a place asks only whether it is built in another fill, so each type has at
	/// most two variants, not one for each set of the cards on the way to it. Each page’s place still tells of every other card’s
	/// builder, so twice the cards may be four times the work of a step, and a little more where a card doesn’t count itself.
	@Test(arguments: ["ErasedInstantiator", "SendableErasedInstantiator"], [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksNoFasterThanTheSquareOfTheCards_whenTheDetailPageOfEachCardLeadsBackToTheHomeScreen(builder: String, isMocked: Bool) async throws {
		var work = [[GenerationWork.Step: Int]]()
		for cards in [8, 16, 32, 64] {
			try await work.append(countedWork(of: Self.homeScreen(cards: cards, builder: builder, isMocked: isMocked)))
			// The larger ones would take hours if the variants doubled with each card again.
			try #require(work[work.count - 1][.holdingWorldFacts, default: 0] <= 600 * cards, "\(cards) cards")
		}
		for (fewer, more) in zip(work, work.dropFirst()) {
			let stepsThatGrowFaster = more.filter { step, count in count > 5 * fewer[step, default: 0] }
			#expect(stepsThatGrowFaster == [:])
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Base`, whose library type `Home` builds `cards` cards with a builder of a page each, and `Pages`, whose types fill them.
	private static func homeScreen(cards: Int, builder: String, isMocked: Bool) -> [ModuleFixture] {
		func mocked(_ source: String) -> String {
			isMocked ? source.replacingOccurrences(of: "generateDependencyTree: true", with: "generateDependencyTree: true, generateMock: .public") : source
		}
		let home = seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: (0..<cards).map { "@Instantiated let card\($0): Card\($0)" }, conformances: ", @unchecked Sendable")
		let base = ModuleFixture(
			name: "Base",
			packageName: "Shop",
			swiftFileContent: (0..<cards).map { "public protocol Page\($0): AnyObject, Sendable {}" }
				+ (0..<cards).map { seamFixtureType(named: "Card\($0)", isFinalClass: true, declarations: ["@Instantiated(fulfilledByType: \"Detail\($0)\") let page\($0)Builder: \(builder)<(), any Page\($0)>"], conformances: ", @unchecked Sendable") }
				+ [mocked(home)],
		)
		let details = (0..<cards).map { card in
			seamFixtureType(named: "Detail\(card)", isFinalClass: true, declarations: ["@Instantiated let home: Home"], conformances: ", Page\(card), @unchecked Sendable")
				.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [(any Page\(card)).self])")
		}
		let shell = seamFixtureType(named: "Shell", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let home: Home"])
		let pages = ModuleFixture(name: "Pages", packageName: "Shop", swiftFileContent: (details + [mocked(shell)]).map { "import Base\n\n" + $0 }, dependencies: ["Base"])
		return [base, pages]
	}

	/// Expects `countByScreens` of the step that holds the facts of a world. A smaller count of screens that differs ends the
	/// test, since the larger ones would take hours if the variants doubled with each screen again.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func expectFactsHeld(_ countByScreens: KeyValuePairs<Int, Int>, declaresPropertiesInReverse: Bool) async throws {
		for (screens, expected) in countByScreens {
			let work = try await countedWork(of: Self.screens(screens, declaresPropertiesInReverse: declaresPropertiesInReverse))
			try #require(work[.holdingWorldFacts] == expected, "\(screens) screens")
		}
	}

	/// `Base`, a module for each of `count` screens, and `Shared`, whose one library type opens them all. No app fills their
	/// places: what multiplied did so in `Shared` already.
	private static func screens(_ count: Int, declaresPropertiesInReverse: Bool) -> [ModuleFixture] {
		func ordered(_ declarations: [String]) -> [String] {
			declaresPropertiesInReverse ? declarations.reversed() : declarations
		}
		func builder(of screen: Int) -> String {
			"@Instantiated(fulfilledByType: \"Screen\(screen)\") let screen\(screen)Builder: ErasedInstantiator<(), any Screening>"
		}
		let session = "@Received let session: Session"
		let baseModule = ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: [
			"public protocol Screening: AnyObject {}",
			seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
		])
		let screenModules = (0..<count).map { screen -> ModuleFixture in
			let buildersOpened = (screen == 0 ? Array(1..<count) : [0]).map(builder)
			let declarations = ordered([session, "@Instantiated let content: any Content\(screen)"] + buildersOpened)
			return ModuleFixture(name: "Screens\(screen)", packageName: "Shop", swiftFileContent: [
				"import Base\n\npublic protocol Content\(screen): AnyObject {}",
				"import Base\n\n" + seamFixtureType(named: "Screen\(screen)", isSeam: true, isFinalClass: true, declarations: declarations, conformances: ", Screening"),
			], dependencies: ["Base"])
		}
		let modulesBeneath = ["Base"] + screenModules.map(\.name)
		let imports = modulesBeneath.map { "import \($0)\n" }.joined()
		let shell = seamFixtureType(named: "Shell", isSeam: true, isFinalClass: true, declarations: ordered([session] + (0..<count).map(builder)))
		let sharedModule = ModuleFixture(name: "Shared", packageName: "Shop", swiftFileContent: ["\(imports)\n\(shell)"], dependencies: modulesBeneath)
		return [baseModule] + screenModules + [sharedModule]
	}

	/// What each step of `generate` over the modules counts.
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
}
