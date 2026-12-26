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
		#expect(fromProjections.modules["App"]?.generateOutput?.followsDiscardedRunThatReadProjections == true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_parsesAndReadsNothingAgainButTheReferences_whenTheRootsTreeReachesASeamOfAProjectionThatTakesABuilder() async throws {
		// `App` walks the tree of `Feature`’s seam, which `Feature`’s projection does not hold. In a chain of libraries whose
		// first leaves a place open, every library above does.
		let modules = Self.modulesFillingTheSeamsBuilder(appDeclarations: Self.appDeclarations)
		let fromFiles = try await executeSafeDIToolMultiModuleTest(
			modules: modules,
			integration: .moduleInfo,
			modulesBeneath: { $0 },
			viewsReferToModules: true,
			writesModuleTypes: true,
			filesToDelete: &filesToDelete,
		)
		let fromProjections = try await executeSafeDIToolMultiModuleTest(
			modules: modules,
			integration: .moduleInfo,
			modulesBeneath: { $0 },
			viewsReferToModules: true,
			writesModuleTypes: true,
			writesModuleProjections: true,
			filesToDelete: &filesToDelete,
		)
		let app = try #require(fromProjections.modules["App"])
		#expect(app.generateOutput?.followsDiscardedRunThatReadProjections == false)
		#expect(app.generatedFiles == fromFiles.modules["App"]?.generatedFiles)
		// Bazel runs `App` again after an edit of the files it opened alone: those the run that reads files whole opens, and
		// none of the projections, which `App` gave up.
		let unusedFromFiles = try #require(fromFiles.modules["App"]?.unusedInputs).map { URL(fileURLWithPath: $0).lastPathComponent }
		#expect(unusedFromFiles == ["Base.safedi_types", "Middle.safedi_types"])
		#expect(app.unusedInputs?.map { URL(fileURLWithPath: $0).lastPathComponent } == ["Base.safedi_projection", "Base.safedi_types", "Feature.safedi_projection", "Middle.safedi_projection", "Middle.safedi_types"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheSameModuleInfo_whenALibrarysTreeReachesASeamOfAProjectionThatTakesABuilder() async throws {
		// `Upper` is a library over `Middle`’s seam, which passes the place of `Feature`’s up, and passes it up once more.
		let modules = Self.modulesFillingTheSeamsBuilder(appDeclarations: Self.appDeclarations).filter { $0.name != "App" } + [
			ModuleFixture(name: "Upper", packageName: "Upper", swiftFileContent: ["import Middle\n\n" + seamFixtureType(named: "UpperFlow", isSeam: true, declarations: ["@Instantiated let middleFlow: MiddleFlow"])], dependencies: ["Middle"]),
		]
		let directoryName = UUID().uuidString
		var filesByRun = [[Data]]()
		var unusedInputs = [String]()
		for writesModuleProjections in [false, true] {
			let output = try await executeSafeDIToolMultiModuleTest(
				modules: modules,
				integration: .moduleInfo,
				modulesBeneath: { $0 },
				viewsReferToModules: true,
				writesModuleTypes: true,
				writesModuleProjections: writesModuleProjections,
				fixtureDirectoryName: directoryName,
				filesToDelete: &filesToDelete,
			)
			let upper = try #require(output.modules["Upper"])
			let moduleInfoPath = try #require(upper.moduleInfoOutputPath)
			let code = try #require(upper.generatedFiles["Upper.swift"])
			try filesByRun.append([Data(contentsOf: URL(fileURLWithPath: moduleInfoPath)), Data(contentsOf: URL(fileURLWithPath: moduleInfoPath + "_types")), Data(code.utf8)])
			unusedInputs = try #require(upper.unusedInputs).map { URL(fileURLWithPath: $0).lastPathComponent }
		}
		#expect(filesByRun[1] == filesByRun[0])
		// The second run gave the projections up.
		#expect(unusedInputs.contains("Feature.safedi_projection"))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsWhatTheRunReadingTheWholeFilesThrows_whenARunReadingAProjectionThrows() async {
		// `App`'s run reads `Feature`'s projection and then finds nothing that fulfills `Missing`: it runs again reading
		// the files whole, whose error can name a declaration the projection leaves out.
		let directoryName = UUID().uuidString
		let fromFiles = await thrownDescription(appDeclarations: Self.appDeclarations + ["@Instantiated let missing: Missing"], writesModuleProjections: false, directoryName: directoryName)
		let fromProjections = await thrownDescription(appDeclarations: Self.appDeclarations + ["@Instantiated let missing: Missing"], writesModuleProjections: true, directoryName: directoryName)
		#expect(fromFiles != nil)
		#expect(fromProjections == fromFiles)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsWhatTheRunReadingTheWholeFilesThrows_whenTheRunAfterAProjectionFellShortThrows() async {
		// `Feature`'s seam takes a builder for `Gadget`, which `Middle`'s seam passes up and `App` fills: `App`'s run walks
		// that seam's tree, which `Feature`'s projection does not hold, so it runs again reading the files, which finds
		// nothing that fulfills `Missing`, and runs once more without the stored signatures.
		let directoryName = UUID().uuidString
		let fromFiles = await thrownDescription(of: Self.modulesFillingTheSeamsBuilder(appDeclarations: Self.appDeclarations + ["@Instantiated let missing: Missing"]), writesModuleProjections: false, directoryName: directoryName)
		let fromProjections = await thrownDescription(of: Self.modulesFillingTheSeamsBuilder(appDeclarations: Self.appDeclarations + ["@Instantiated let missing: Missing"]), writesModuleProjections: true, directoryName: directoryName)
		#expect(fromFiles != nil)
		#expect(fromProjections == fromFiles)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsWhatTheRunReadingTheWholeFilesThrows_whenTheRunThatComputesAForeignSeamsSignatureThrows() async {
		// With no stored signature, `App`'s run computes `Middle`'s seam's, which `Feature`'s projection falls short of: it
		// runs again reading the files, which finds nothing that fulfills `Missing`.
		let directoryName = UUID().uuidString
		let modules = Self.modules(panelDeclarations: [], featureExtras: [], appDeclarations: Self.appDeclarations + ["@Instantiated let missing: Missing"])
		let fromFiles = await thrownDescription(of: modules, discardsStoredSeamSignatures: true, writesModuleProjections: false, directoryName: directoryName)
		let fromProjections = await thrownDescription(of: modules, discardsStoredSeamSignatures: true, writesModuleProjections: true, directoryName: directoryName)
		#expect(fromFiles != nil)
		#expect(fromProjections == fromFiles)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorNamingTheProjection_whenTheProjectionOfAModuleAViewRefersToCannotBeRead() async throws {
		let earlier = try await run(panelDeclarations: [], featureExtras: [])
		let earlierFeature = try #require(earlier.modules["Feature"]?.moduleInfoOutputPath)
		let override = TestTemporaryDirectory.uniquePath().appendingPathExtension("safedi")
		try FileManager.default.copyItem(atPath: earlierFeature, toPath: override.path)
		try FileManager.default.copyItem(atPath: earlierFeature + "_types", toPath: override.path + "_types")
		try Data("not a module projection file".utf8).write(to: URL(fileURLWithPath: override.path + "_projection"))
		filesToDelete += [override, URL(fileURLWithPath: override.path + "_types"), URL(fileURLWithPath: override.path + "_projection")]
		let directoryName = UUID().uuidString
		let projection = (TestFixtureLocation.parentDirectory ?? TestTemporaryDirectory.root).appendingPathComponent(directoryName, isDirectory: true).appendingPathComponent("ModuleInfo").appendingPathComponent("Feature.safedi_projection")
		await assertThrowsError("Could not read the SafeDI module info file at \(projection.path): The file is 28 bytes long, shorter than a module projection file’s header. \(BinaryFile.unreadableFileExplanation)") {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(panelDeclarations: [], featureExtras: []),
				integration: .moduleInfo,
				moduleInfoOverrides: ["Feature": override.path],
				modulesBeneath: { $0 },
				viewsReferToModules: true,
				writesModuleTypes: true,
				writesModuleProjections: true,
				fixtureDirectoryName: directoryName,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValidationError_whenModuleProjectionOutputIsGivenWithoutViewsThatReferToModules() async {
		await assertThrowsError(containing: "'--module-projection-output' requires '--module-info-output' and '--module-info-views-refer-to-modules'") {
			try await executeSafeDIToolTest(
				swiftFileContent: [seamFixtureType(named: "Screen", declarations: [])],
				buildCombinedOutput: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
				moduleMembershipArguments: ["--module-projection-output", "/nonexistent/App.safedi_projection"],
			)
		}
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

	/// The description of what the runs of `modules(panelDeclarations:featureExtras:middleDeclarations:appDeclarations:)`,
	/// with `App`'s root declaring `appDeclarations`, throw, or `nil`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func thrownDescription(appDeclarations: [String], writesModuleProjections: Bool, directoryName: String) async -> String? {
		await thrownDescription(of: Self.modules(panelDeclarations: [], featureExtras: [], appDeclarations: appDeclarations), writesModuleProjections: writesModuleProjections, directoryName: directoryName)
	}

	/// The description of what the runs of `modules` throw, or `nil`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func thrownDescription(of modules: [ModuleFixture], discardsStoredSeamSignatures: Bool = false, writesModuleProjections: Bool, directoryName: String) async -> String? {
		do {
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: modules,
				integration: .moduleInfo,
				compileVerification: .skipped,
				discardsStoredSeamSignatures: discardsStoredSeamSignatures,
				modulesBeneath: { $0 },
				viewsReferToModules: true,
				writesModuleTypes: true,
				writesModuleProjections: writesModuleProjections,
				fixtureDirectoryName: directoryName,
				filesToDelete: &filesToDelete,
			)
			return nil
		} catch {
			return "\(error)"
		}
	}

	/// `Feature`'s seam builds an `internal` panel; `Middle`'s seam calls it, and `App`, which lists only `Middle`, as a
	/// module whose trees reach `Feature` only through `Middle`'s seam may, calls `Middle`'s.
	private static func modules(panelDeclarations: [String], featureExtras: [String], middleDeclarations: [String] = middleDeclarations, appDeclarations: [String] = appDeclarations) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: [feedScreen, internalPanel(declarations: panelDeclarations)] + featureExtras),
			ModuleFixture(name: "Middle", packageName: "Middle", swiftFileContent: ["import Feature\n\n" + seamFixtureType(named: "MiddleFlow", isSeam: true, declarations: middleDeclarations)], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContent: ["import Middle\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: appDeclarations)], dependencies: ["Middle"]),
		]
	}

	private static let middleDeclarations = ["@Instantiated let feedScreen: FeedScreen"]
	private static let appDeclarations = ["@Instantiated let middleFlow: MiddleFlow"]

	/// `Feature`'s panel instantiates `Base`'s `Gadget`, which no module beneath `App` declares `@Instantiable`, so
	/// `Feature`'s seam and `Middle`'s take a builder for it, which `App`, whose root declares `appDeclarations`, fills.
	private static func modulesFillingTheSeamsBuilder(appDeclarations: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Base", packageName: "Base", swiftFileContent: ["public struct Gadget {\n    public init() {}\n}\n"]),
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: [feedScreen, "import Base\n\n" + internalPanel(declarations: ["@Instantiated let gadget: Gadget"])], dependencies: ["Base"]),
			ModuleFixture(name: "Middle", packageName: "Middle", swiftFileContent: ["import Feature\n\n" + seamFixtureType(named: "MiddleFlow", isSeam: true, declarations: middleDeclarations)], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
				"import Middle\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: appDeclarations),
				"import Base\n\n@Instantiable\nextension Gadget: Instantiable {\n    public static func instantiate() -> Gadget {\n        Gadget()\n    }\n}\n",
			], dependencies: ["Middle", "Base"]),
		]
	}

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
