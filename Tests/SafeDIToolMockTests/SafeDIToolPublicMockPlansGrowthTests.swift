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

/// How the work of the plans of a module's public mocks grows with the number of mocks, in the module that declares them,
/// in the check of what the modules that call them see, and in a module that computes them to call the mocks.
struct SafeDIToolPublicMockPlansGrowthTests: ~Copyable {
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

	/// 2, 4 and 8 public mocks of `Mid` each build the same chain of eight types, and `App`'s mock calls them all. `Mid` checks
	/// what its callers see, since its configuration adds a directory, and `App` computes the plans. Neither builds a world.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_buildsNoWorldForPlans_whenPublicMocksOpenNoPlace() async throws {
		var worlds = [Int]()
		for mockCount in [2, 4, 8] {
			try await worlds.append(work(at: .buildingMockRootWorld, mockCount: mockCount, chainLength: 8))
		}
		#expect(worlds == [0, 0, 0])
	}

	/// Two more public mocks add the facts of their own types' records in each run that reads them, and none of the chain
	/// that all of the mocks build, however long it is.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_makesAsManyFactsForOneMorePublicMock_whateverLengthOfChainTheyShare() async throws {
		var factsOfTwoMore = [Int]()
		for chainLength in [4, 16] {
			let ofTwo = try await work(at: .makingRecordFacts, mockCount: 2, chainLength: chainLength)
			let ofFour = try await work(at: .makingRecordFacts, mockCount: 4, chainLength: chainLength)
			factsOfTwoMore.append(ofFour - ofTwo)
		}
		#expect(factsOfTwoMore == [12, 12])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The elements `step` records while every module of `modules(mockCount:chainLength:)` is generated.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(at step: GenerationWork.Step, mockCount: Int, chainLength: Int) async throws -> Int {
		let workTotals = GenerationWorkTotals()
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await GenerationWork.$observer.withValue(workTotals.observer) {
			_ = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(mockCount: mockCount, chainLength: chainLength), integration: .swiftPackagePlugin, compileVerification: .skipped, filesToDelete: &filesMade)
		}
		return workTotals.recorded.filter { $0.step == step }.map(\.elementCount).reduce(0, +)
	}

	/// `Mid` with `mockCount` public mocks over one chain of `chainLength` types, whose configuration adds `Vendor`, and `App`,
	/// whose mock calls each.
	private static func modules(mockCount: Int, chainLength: Int) -> [ModuleFixture] {
		let numbers = Array(0..<mockCount)
		return [
			ModuleFixture(name: "Vendor", packageName: "vendor", swiftFileContent: [
				"""
				import SafeDI

				@Instantiable
				public final class Gizmo: Instantiable {
				    public init() {}
				}
				""",
			], isCheckoutPackage: true),
			ModuleFixture(
				name: "Mid",
				packageName: "mid",
				swiftFileContentByFilePath: [
					"Links.swift": "import SafeDI\n\n" + (0..<chainLength).map { number in
						number == chainLength - 1 ? """
						@Instantiable
						public final class Link\(number): Instantiable {
						    init() {}
						}
						""" : """
						@Instantiable
						public final class Link\(number): Instantiable {
						    init(link\(number + 1): Link\(number + 1)) { self.link\(number + 1) = link\(number + 1) }
						    @Instantiated let link\(number + 1): Link\(number + 1)
						}
						"""
					}.joined(separator: "\n\n"),
					"Screens.swift": "import SafeDI\n\n" + numbers.map { number in
						"""
						@Instantiable(generateMock: .public)
						public final class Screen\(number): Instantiable {
						    init(link0: Link0) { self.link0 = link0 }
						    @Instantiated let link0: Link0
						}
						"""
					}.joined(separator: "\n\n"),
					"SafeDIConfiguration.swift": "#SafeDIConfiguration(additionalDirectoriesToInclude: [\"$FIXTURE_ROOT/checkouts/vendor/Sources/Vendor\"])",
				],
				dependencies: ["Vendor"],
			),
			ModuleFixture(
				name: "App",
				packageName: "app",
				swiftFileContent: ["""
				import Mid
				import SafeDI

				@Instantiable(generateMock: true)
				public final class Home: Instantiable {
				    public init(\(numbers.map { "screen\($0): Screen\($0)" }.joined(separator: ", "))) {
				\(numbers.map { "        self.screen\($0) = screen\($0)" }.joined(separator: "\n"))
				    }
				\(numbers.map { "    @Instantiated let screen\($0): Screen\($0)" }.joined(separator: "\n"))
				}
				"""],
				dependencies: ["Mid"],
			),
		]
	}
}
