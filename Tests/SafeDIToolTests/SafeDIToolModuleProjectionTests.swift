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

/// The projection beside each `.safedi` (`--module-projection-output`), which a module above reads in place of the file
/// of a module its dependencies' views refer to (`--module-projections-beside-module-info`), as the Bazel rule runs.
struct SafeDIToolModuleProjectionTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests – What a declaration's edit changes above its module

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheSameFilesAboveTheModule_whenAnInternalDeclarationOfTheSeamsTreeChanges() async throws {
		let directoryName = UUID().uuidString
		let before = try await writtenFiles(panelDeclarations: [], featureExtras: [], directoryName: directoryName)
		let after = try await writtenFiles(panelDeclarations: ["@Instantiated let row: Row"], featureExtras: [Self.internalRow], directoryName: directoryName)
		#expect(before["Feature.safedi"] != after["Feature.safedi"])
		#expect(before["Feature.swift"] != after["Feature.swift"])
		for fileName in ["Feature.safedi_projection", "Middle.safedi", "Middle.safedi_projection", "Middle.swift", "App.safedi", "App.safedi_projection", "App.swift"] {
			#expect(before[fileName] != nil, "\(fileName)")
			#expect(before[fileName] == after[fileName], "\(fileName)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheSameProjection_whenAnInternalDeclarationMovesAReceiverOfTheSeamsPassThrough() async throws {
		// The seam's stored signature names where `Panel` receives `theme`, which the added property moves down a line.
		let directoryName = UUID().uuidString
		let middleDeclarations = ["@Instantiated let theme: Theme", "@Instantiated let feedScreen: FeedScreen"]
		let theme = seamFixtureType(named: "Theme", declarations: [])
		let before = try await writtenFiles(panelDeclarations: ["@Received let theme: Theme"], featureExtras: [theme], middleDeclarations: middleDeclarations, directoryName: directoryName)
		let after = try await writtenFiles(panelDeclarations: ["@Instantiated let row: Row", "@Received let theme: Theme"], featureExtras: [theme, Self.internalRow], middleDeclarations: middleDeclarations, directoryName: directoryName)
		#expect(before["Feature.safedi"] != after["Feature.safedi"])
		for fileName in ["Feature.safedi_projection", "Middle.safedi", "Middle.swift", "App.safedi", "App.swift"] {
			#expect(before[fileName] != nil, "\(fileName)")
			#expect(before[fileName] == after[fileName], "\(fileName)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesOtherFilesAboveTheModule_whenADeclarationAnotherModuleCanNameChanges() async throws {
		let directoryName = UUID().uuidString
		let before = try await writtenFiles(panelDeclarations: [], featureExtras: [], directoryName: directoryName)
		let after = try await writtenFiles(panelDeclarations: [], featureExtras: [seamFixtureType(named: "Banner", declarations: [])], directoryName: directoryName)
		#expect(before["Feature.safedi_projection"] != after["Feature.safedi_projection"])
		#expect(before["Middle.safedi"] != after["Middle.safedi"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_opensOnlyTheProjectionOfAModuleAViewRefersTo_whenTheRootsTreeReachesItsSeamThatTakesNoBuilderOnlyThroughAListedSeam() async throws {
		let output = try await run(panelDeclarations: [], featureExtras: [])
		let moduleInfoDirectory = output.fixtureRoot.appendingPathComponent("ModuleInfo")
		#expect(output.modules["App"]?.unusedInputs == [
			moduleInfoDirectory.appendingPathComponent("Feature.safedi").path,
			moduleInfoDirectory.appendingPathComponent("Feature.safedi_types").path,
			moduleInfoDirectory.appendingPathComponent("Middle.safedi_projection").path,
			moduleInfoDirectory.appendingPathComponent("Middle.safedi_types").path,
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesWhatTheWholeFilesGenerate_whenARunReadingAProjectionComputesAForeignSeamsSignature() async throws {
		// With no stored signature, `App` computes `Middle`'s seam's, which needs every declaration of `Feature`, which its
		// projection leaves out: the run reads `Feature`'s file whole, and generates what the run that read it whole generates.
		let fromFiles = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(panelDeclarations: [], featureExtras: []),
			integration: .moduleInfo,
			compileVerification: .skipped,
			discardsStoredSeamSignatures: true,
			modulesBeneath: { $0 },
			viewsReferToModules: true,
			writesModuleTypes: true,
			filesToDelete: &filesToDelete,
		)
		let fromProjections = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(panelDeclarations: [], featureExtras: []),
			integration: .moduleInfo,
			compileVerification: .skipped,
			discardsStoredSeamSignatures: true,
			modulesBeneath: { $0 },
			viewsReferToModules: true,
			writesModuleTypes: true,
			writesModuleProjections: true,
			filesToDelete: &filesToDelete,
		)
		#expect(fromProjections.modules["App"]?.generatedFiles == fromFiles.modules["App"]?.generatedFiles)
		let moduleInfoDirectory = fromProjections.fixtureRoot.appendingPathComponent("ModuleInfo")
		#expect(fromProjections.modules["App"]?.unusedInputs?.contains(moduleInfoDirectory.appendingPathComponent("Feature.safedi").path) == false)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The bytes of each module's `.safedi`, projection and generated file, by file name, from a run in the fixture
	/// directory named `directoryName`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func writtenFiles(panelDeclarations: [String], featureExtras: [String], middleDeclarations: [String] = Self.middleDeclarations, directoryName: String) async throws -> [String: Data] {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(panelDeclarations: panelDeclarations, featureExtras: featureExtras, middleDeclarations: middleDeclarations),
			integration: .moduleInfo,
			modulesBeneath: { $0 },
			viewsReferToModules: true,
			writesModuleTypes: true,
			writesModuleProjections: true,
			fixtureDirectoryName: directoryName,
			filesToDelete: &filesToDelete,
		)
		var files = [String: Data]()
		for moduleName in output.moduleNames {
			let moduleInfoPath = try #require(output.modules[moduleName]?.moduleInfoOutputPath)
			files["\(moduleName).safedi"] = try Data(contentsOf: URL(fileURLWithPath: moduleInfoPath))
			files["\(moduleName).safedi_projection"] = try Data(contentsOf: URL(fileURLWithPath: moduleInfoPath + "_projection"))
			files["\(moduleName).swift"] = try #require(output.modules[moduleName]?.generatedFiles["\(moduleName).swift"]).data(using: .utf8)
		}
		return files
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func run(panelDeclarations: [String], featureExtras: [String]) async throws -> MultiModuleTestOutput {
		try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(panelDeclarations: panelDeclarations, featureExtras: featureExtras),
			integration: .moduleInfo,
			modulesBeneath: { $0 },
			viewsReferToModules: true,
			writesModuleTypes: true,
			writesModuleProjections: true,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Feature`'s seam builds an `internal` panel; `Middle`'s seam calls it, and `App`, which lists only `Middle`, as a
	/// module whose trees reach `Feature` only through `Middle`'s seam may, calls `Middle`'s.
	private static func modules(panelDeclarations: [String], featureExtras: [String], middleDeclarations: [String] = middleDeclarations) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: [Self.feedScreen, Self.internalPanel(declarations: panelDeclarations)] + featureExtras),
			ModuleFixture(name: "Middle", packageName: "Middle", swiftFileContent: ["import Feature\n\n" + seamFixtureType(named: "MiddleFlow", isSeam: true, declarations: middleDeclarations)], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContent: ["import Middle\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let middleFlow: MiddleFlow"])], dependencies: ["Middle"]),
		]
	}

	private static let middleDeclarations = ["@Instantiated let feedScreen: FeedScreen"]

	/// A seam whose own initializer is `internal`, since it takes the `internal` panel.
	private static let feedScreen = """
	@Instantiable(generateDependencyTree: true)
	public struct FeedScreen: Instantiable {
	    init(panel: Panel) {
	        self.panel = panel
	    }

	    @Instantiated let panel: Panel
	}
	"""

	private static func internalPanel(declarations: [String]) -> String {
		let properties = declarations.map { $0.components(separatedBy: " let ").last ?? $0 }
		let parameters = properties.joined(separator: ", ")
		let assignments = properties.map { property -> String in
			let label = property.prefix { $0 != ":" }
			return "        self.\(label) = \(label)\n"
		}.joined()
		return """
		@Instantiable
		struct Panel: Instantiable {
		    init(\(parameters)) {
		\(assignments)    }
		\(declarations.map { "\n    \($0)" }.joined())
		}
		"""
	}

	private static let internalRow = """
	@Instantiable
	struct Row: Instantiable {
	    init() {}
	}
	"""
}
