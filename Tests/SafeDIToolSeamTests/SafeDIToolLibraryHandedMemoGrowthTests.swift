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

/// How what a call works out of the places that a library type passes up grows. Every fill of a call asks the same
/// dispatchers which lazy values they hand on, and every way to a place holds what the first way does but for a few labels,
/// so both lists could be made again for each fill and for each way.
struct SafeDIToolLibraryHandedMemoGrowthTests: ~Copyable {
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

	/// Each place is handed the values bound before it, so the values that the call’s cases carry grow with the pairs of
	/// places. Listing them again for each fill would grow with the cube.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsValuesOfPlacesOnceForAllFills_whenLibraryHandsLazyValueToEach() async throws {
		var values = [Int]()
		for places in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let output = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.appThatFills(places: places), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			let code = try #require(output.modules["App"]?.generatedFiles["App.swift"])
			#expect(code.matches(of: /Service\d+\(token: values\.(?:previous\.)*token\.instance\)/).count == places)
			values.append(work.recorded.reduce(0) { $1.step == .findingMemosHandedToFills ? $0 + $1.elementCount : $0 })
		}
		#expect(values == [264, 912, 3_360])
	}

	/// Each hall leads to the window under a title of its own. A way tells of what differs from the first, so twice the halls
	/// and twice the lamps are twice the work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_listsLabelsOfWaysInProportionToWhatTheyTell_whenWaysAndValuesDouble() async throws {
		var labels = [Int]()
		for size in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.libraryWithWays(size, lamps: size), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			labels.append(work.recorded.reduce(0) { $1.step == .listingLabelsOfPresentedWays ? $0 + $1.elementCount : $0 })
		}
		#expect(labels == [88, 184, 376])
	}

	// MARK: Shapes

	/// A library whose `House` makes `lamps` lamps and `ways` halls, each of which makes a title and opens the same `Room`
	/// with an open place, beneath a second library that opens `House` and passes the place up.
	private static func libraryWithWays(_ ways: Int, lamps: Int) -> [ModuleFixture] {
		let lampTypes = (0..<lamps).map { seamFixtureType(named: "Lamp\($0)", isFinalClass: true, declarations: []) }
		let halls = (0..<ways).map { seamFixtureType(named: "Hall\($0)", isFinalClass: true, declarations: ["@Instantiated let title: Title", "@Instantiated let room: Room"]) }
		return [
			ModuleFixture(name: "Houses", packageName: "Shop", swiftFileContent: [
				"public protocol Window: AnyObject {}",
				seamFixtureType(named: "Title", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Room", isFinalClass: true, declarations: [#"@Instantiated(fulfilledByType: "Pane") let window: any Window"#]),
				seamFixtureType(
					named: "House",
					isSeam: true,
					isFinalClass: true,
					declarations: (0..<lamps).map { "@Instantiated let lamp\($0): Lamp\($0)" } + (0..<ways).map { "@Instantiated let hall\($0): Hall\($0)" },
				),
			] + lampTypes + halls),
			ModuleFixture(name: "Streets", packageName: "Shop", swiftFileContent: [
				"import Houses\n\n" + seamFixtureType(named: "Street", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let house: House"]),
			], dependencies: ["Houses"]),
		]
	}

	/// An app that fills `places` places of a library type which is passed `token` lazily, each with a type that reads it.
	private static func appThatFills(places: Int) -> [ModuleFixture] {
		let services = (0..<places).map { index in
			seamFixtureType(named: "Service\(index)", isFinalClass: true, declarations: ["@Received let token: Token"], conformances: ", Service")
		}
		return [
			ModuleFixture(name: "Shapes", packageName: "Shop", swiftFileContent: [
				"public protocol Service: AnyObject {}",
				seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
			]),
			ModuleFixture(name: "Screens", packageName: "Shop", swiftFileContent: [
				"import Shapes\n\n" + seamFixtureType(named: "Reader", isFinalClass: true, declarations: ["@Received let token: Token"]),
				"import Shapes\n\n" + seamFixtureType(
					named: "Screen",
					isSeam: true,
					isFinalClass: true,
					declarations: ["@Instantiated let reader: Reader"] + (0..<places).map { #"@Instantiated(fulfilledByType: "Service\#($0)") let service\#($0): any Service"# },
				),
				"import Shapes\n\n" + seamFixtureType(named: "Frame", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let screen: Screen"]),
			], dependencies: ["Shapes"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: services.map { "import Shapes\n\n" + $0 } + [
				"import Screens\nimport Shapes\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let token: Token", "@Instantiated let frame: Frame"]),
			], dependencies: ["Shapes", "Screens"]),
		]
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
