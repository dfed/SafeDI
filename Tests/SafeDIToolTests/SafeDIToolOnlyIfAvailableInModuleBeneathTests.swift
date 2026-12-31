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

/// `App`’s root builds the `Shelf` of `Shelves`, which instantiates a `Lamp` only if available. `Lamp` is of `Models`, a module
/// that `App` never imports. A run that didn’t find it would leave the lamp `nil` without a word, since nothing requires it.
struct SafeDIToolOnlyIfAvailableInModuleBeneathTests: ~Copyable {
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

	@Test(arguments: BuildTool.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsDependencyOnlyIfAvailable_whenOnlyModuleBeneathDeclaresItsType(buildTool: BuildTool, reversed: Bool) async throws {
		let declarations = ["@Instantiated(onlyIfAvailable: true) let lamp: Lamp?", "@Instantiated let plank: Plank"]
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Models", packageName: "Shop", swiftFileContent: [seamFixtureType(named: "Lamp", declarations: [])]),
				ModuleFixture(name: "Shelves", packageName: "Shop", swiftFileContent: [
					"import Models\n\n" + seamFixtureType(named: "Shelf", declarations: reversed ? declarations.reversed() : declarations),
					seamFixtureType(named: "Plank", declarations: []),
				], dependencies: ["Models"]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					"import Shelves\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shelf: Shelf"]),
				], dependencies: buildTool.modulesListedByApp),
			],
			integration: buildTool.integration,
			modulesBeneath: buildTool == .bazel ? { $0 } : nil,
			viewsReferToModules: buildTool == .bazel,
			writesModuleTypes: buildTool == .bazel,
			writesModuleProjections: buildTool == .bazel,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles == [buildTool.generatedFileOfApp: reversed ? generatedFileHeader + """
		#if canImport(Models)
		import Models
		#endif
		#if canImport(Shelves)
		import Shelves
		#endif

		extension Root {
		    public init() {
		        func __safeDI_shelf() -> Shelf {
		            let plank = Plank()
		            let lamp: Lamp? = Lamp()
		            return Shelf(plank: plank, lamp: lamp)
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        self.init(shelf: shelf)
		    }
		}
		""" : generatedFileHeader + """
		#if canImport(Models)
		import Models
		#endif
		#if canImport(Shelves)
		import Shelves
		#endif

		extension Root {
		    public init() {
		        func __safeDI_shelf() -> Shelf {
		            let lamp: Lamp? = Lamp()
		            let plank = Plank()
		            return Shelf(lamp: lamp, plank: plank)
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        self.init(shelf: shelf)
		    }
		}
		"""])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// How a build tool tells `App`’s run of the modules beneath it.
	enum BuildTool: CaseIterable {
		/// `App` lists `Shelves` alone, and Bazel’s rule passes the files of every module beneath beside it, with the indices and the
		/// projections it writes for each.
		case bazel
		/// A module with a root lists every module beneath it.
		case tuist
		/// The plugin reads the sources of every module beneath.
		case swiftPackageManager

		var integration: MultiModuleIntegration {
			switch self {
			case .bazel, .tuist:
				.moduleInfo
			case .swiftPackageManager:
				.swiftPackagePlugin
			}
		}

		var modulesListedByApp: [String] {
			switch self {
			case .bazel, .swiftPackageManager:
				["Shelves"]
			case .tuist:
				["Models", "Shelves"]
			}
		}

		var generatedFileOfApp: String {
			switch self {
			case .bazel, .tuist:
				"App.swift"
			case .swiftPackageManager:
				"Root+SafeDI.swift"
			}
		}
	}
}
