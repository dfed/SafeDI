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

/// How the work of `generate` grows with the screens of an app where each screen is a library type in a module of its own,
/// holds a place that the app fills, and declares the builders of the screens it opens.
struct SafeDIToolLibraryScreenModulesGrowthTests: ~Copyable {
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

	/// Each screen opens the next two, so the orders in which screens can stand above one multiply with each screen. No screen
	/// is entered again beneath itself, so none of those orders tells of anything, and the ways grow with the pairs of a
	/// screen and one above it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsWaysInProportionToTheSquareOfTheScreens_whenEachScreenOpensTheNextTwo() async throws {
		try await expectWork(declaresPropertiesInReverse: false, waysAndForms: [12: [584, 19_312], 24: [2_336, 143_688], 48: [9_296, 1_094_008]])
	}

	/// The builders stand before the values here, so a way hands on more than one form of a label.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsWaysInProportionToTheSquareOfTheScreens_whenEachScreenDeclaresItsBuildersFirst() async throws {
		try await expectWork(declaresPropertiesInReverse: true, waysAndForms: [12: [1_296, 46_812], 24: [6_312, 421_220], 48: [26_796, 3_370_582]])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects no more than `waysAndForms`, today’s counts by the count of screens, of the steps that find the ways to the places
	/// and compare the forms that labels take on them. Every way holds a form for each builder that `Shell` declares, so the
	/// comparisons grow by one further factor, which goes once only the labels that differ between two ways are compared. A
	/// smaller count beyond its limit ends the test, since the larger ones would take hours if the ways multiplied again.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func expectWork(declaresPropertiesInReverse: Bool, waysAndForms: KeyValuePairs<Int, [Int]>) async throws {
		for (screens, limits) in waysAndForms {
			let work = try await countedWork(of: Self.screens(screens, declaresPropertiesInReverse: declaresPropertiesInReverse))
			let counts = [work[.findingSeamWays, default: 0], work[.comparingFormsOfSeamWays, default: 0]]
			try #require(zip(counts, limits).allSatisfy { $0 > 0 && $0 <= $1 }, "\(screens) screens: \(counts)")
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
			let buildersOpened = [screen + 1, screen + 2].filter { $0 < count }.map(builder)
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
