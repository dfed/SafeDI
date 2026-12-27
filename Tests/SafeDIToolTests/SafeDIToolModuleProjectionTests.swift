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

	@Test(arguments: [16, 32, 64])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_opensAsManyFilesAsWithoutProjections_whenEveryLibraryOfAChainPassesUpAPlace(libraryCount: Int) async throws {
		// The first library leaves a place open and each above it passes it up, so each from the third on needs the files beneath
		// it whole. It learns so from the library it lists, before it opens a projection of any: a run opened one per library
		// beneath it. The second lists the library that declares the place, and reads what is further down by its projection.
		let modules = Self.chain(ofLibraries: libraryCount, passingUpPlacesOf: { $0 == 0 })
		let fromFiles = try await pathsOpened(by: modules, writesModuleProjections: false)
		let fromProjections = try await pathsOpened(by: modules, writesModuleProjections: true)
		#expect(!fromFiles.isEmpty)
		#expect(fromProjections.count == fromFiles.count)
		#expect(fromProjections.filter { $0.hasSuffix(".safedi_projection") } == ["Base.safedi_projection"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceOpen_whenLibraryTwoAndThreeModulesFurtherDownDeclaresIt() async throws {
		// `Library2` and `Library3` list only the library right beneath them, whose own file says that it calls a library type
		// that takes a builder: each still passes `Library0`'s place up, and the app above fills it.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.chain(ofLibraries: 4, passingUpPlacesOf: { $0 == 0 }),
			integration: .moduleInfo,
			modulesBeneath: { $0 },
			viewsReferToModules: true,
			writesModuleTypes: true,
			writesModuleProjections: true,
			filesToDelete: &filesToDelete,
		)
		for moduleName in ["Library0", "Library1", "Library2", "Library3"] {
			let moduleInfoFile = try #require(try output.modules[moduleName]?.moduleInfoFile)
			let signatures = try moduleInfoFile.seamSignaturesReadBack
			#expect(signatures.map { $0.signature?.holes.map(\.instantiatedType.asSource) } == [["Gadget"]], "\(moduleName)")
		}
		#expect(try output.modules["Library0"]?.moduleInfoFile?.typesOfCalledSeamsTakingABuilder == [])
		#expect(try output.modules["Library3"]?.moduleInfoFile?.typesOfCalledSeamsTakingABuilder.map(\.asSource) == ["Screen2"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheSameFilesAboveTheLibraryItChanges_whenEverySecondLibraryOfAChainLeavesAPlaceOpen() async throws {
		// Each second library leaves a place open, which the one above it fills, so a run reaches no place further down and
		// reads each library it does not list by its projection, which an edit inside that library leaves as it was.
		let directoryName = UUID().uuidString
		var filesByRun = [[String: Data]]()
		var unusedInputs = [String]()
		for changedLibrary in [nil, 0, 1] {
			let output = try await executeSafeDIToolMultiModuleTest(
				modules: Self.chainFillingEachSecondLibrarysPlace(ofLibraries: 6, addingInternalTypeTo: changedLibrary),
				integration: .moduleInfo,
				modulesBeneath: { $0 },
				viewsReferToModules: true,
				writesModuleTypes: true,
				writesModuleProjections: true,
				fixtureDirectoryName: directoryName,
				filesToDelete: &filesToDelete,
			)
			filesByRun.append(try output.moduleNames.reduce(into: [:]) { files, moduleName in
				files[moduleName] = try Data(contentsOf: URL(fileURLWithPath: #require(output.modules[moduleName]?.moduleInfoOutputPath)))
			})
			unusedInputs = try #require(output.modules["Library5"]?.unusedInputs).map { URL(fileURLWithPath: $0).lastPathComponent }
		}
		#expect(filesByRun[0].filter { filesByRun[1][$0.key] != $0.value }.keys.sorted() == ["Library0"])
		#expect(filesByRun[0].filter { filesByRun[2][$0.key] != $0.value }.keys.sorted() == ["Library1"])
		// `Library5` opened no `.safedi` but that of `Library4`, which it lists.
		#expect(unusedInputs.filter { $0.hasSuffix(".safedi") } == ["Library0.safedi", "Library1.safedi", "Library2.safedi", "Library3.safedi"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheFilesAfterTheProjections_whenALibraryReachesASeamThatTakesABuilderThroughAPlainTypeOfAnotherModule() async throws {
		// `Middle`'s seam builds `Feature`'s `Shell` itself, which builds `Deep`'s seam: `Middle` names the seams its trees
		// call, and `App` finds that one only in `Feature`'s projection, so it opens the projections and then the files.
		let modules = [
			ModuleFixture(name: "Base", packageName: "Base", swiftFileContent: ["public struct Gadget {\n    public init() {}\n}\n"]),
			ModuleFixture(name: "Deep", packageName: "Deep", swiftFileContent: ["import Base\n\n" + seamFixtureType(named: "DeepFlow", isSeam: true, declarations: ["@Instantiated let gadget: Gadget"])], dependencies: ["Base"]),
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: ["import Deep\n\n" + seamFixtureType(named: "Shell", declarations: ["@Instantiated let deepFlow: DeepFlow"])], dependencies: ["Deep"]),
			ModuleFixture(name: "Middle", packageName: "Middle", swiftFileContent: ["import Deep\nimport Feature\n\n" + seamFixtureType(named: "MiddleFlow", isSeam: true, declarations: ["@Instantiated let shell: Shell"])], dependencies: ["Deep", "Feature"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
				"import Middle\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: Self.appDeclarations),
				Self.gadgetExtension,
			], dependencies: ["Middle", "Base"]),
		]
		let fromFiles = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, modulesBeneath: { $0 }, viewsReferToModules: true, writesModuleTypes: true, filesToDelete: &filesToDelete)
		let fromProjections = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, modulesBeneath: { $0 }, viewsReferToModules: true, writesModuleTypes: true, writesModuleProjections: true, filesToDelete: &filesToDelete)
		#expect(fromProjections.modules["App"]?.generatedFiles == fromFiles.modules["App"]?.generatedFiles)
		#expect(fromProjections.modules["App"]?.generateOutput?.followsDiscardedRunThatReadProjections == false)
		#expect(fromProjections.modules["App"]?.unusedInputs?.contains { $0.hasSuffix("Deep.safedi") } == false)
	}

	// MARK: Tests – What the choice of files costs

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksBackFromPlaceTheAppFillsAlone_whenListedLibrarysTreeBuildsTypesOfModuleItLists() async throws {
		// `App` lists `Library` alone. Whether it can read `Base` by its projection is decided before anything of `Base` is
		// read, so each type of the library's chain then builds a type that nothing declares. Only the library's one open
		// place, which `App` fills, is worth the way back to `App`'s root.
		var counts = [Int]()
		for typeCount in [4, 8, 16] {
			let work = GenerationWorkCount(of: [.walkingBackFromPlacesBeneath])
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(
					modules: Self.libraryThatBuildsTypesOfModuleItLists(typeCount: typeCount),
					integration: .moduleInfo,
					modulesBeneath: { $0 },
					viewsReferToModules: true,
					writesModuleTypes: true,
					writesModuleProjections: true,
					filesToDelete: &filesToDelete,
				)
			}
			counts.append(work.elementCount)
		}
		#expect(counts == [4, 4, 4])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Library`, whose screen builds a chain of `typeCount` types that each build a type of `Base`, and leaves its footer to
	/// the app. Its second library type calls one that takes a builder, so that a run above asks whether its trees reach that.
	private static func libraryThatBuildsTypesOfModuleItLists(typeCount: Int) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Base", packageName: "Base", swiftFileContent: (0 ..< typeCount).map { seamFixtureType(named: "Part\($0)", declarations: []) }),
			ModuleFixture(name: "Low", packageName: "Low", swiftFileContent: ["public protocol Row {}\n", seamFixtureType(named: "Table", isSeam: true, declarations: ["@Instantiated let row: any Row"])]),
			ModuleFixture(name: "Library", packageName: "Library", swiftFileContent: (0 ..< typeCount).map { index in
				let next = index + 1 < typeCount ? ["@Instantiated let link\(index + 1): Link\(index + 1)"] : []
				return "import Base\n\n" + seamFixtureType(named: "Link\(index)", declarations: ["@Instantiated let part\(index): Part\(index)"] + next)
			} + [
				"public protocol Footer {}\n",
				seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let link0: Link0", "@Instantiated let footer: any Footer"]),
				"import Low\n\n" + seamFixtureType(named: "TableScreen", isSeam: true, declarations: ["@Instantiated let table: Table"]),
			], dependencies: ["Base", "Low"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
				"import Library\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screen: Screen"]),
				"""
				import Library

				@Instantiable(fulfillingAdditionalTypes: [Footer.self])
				struct AppFooter: Footer, Instantiable {
				    init() {}
				}
				""",
			], dependencies: ["Library"]),
		]
	}

	/// The name of each file of another module that a run of `modules` opens, once for each time it does, sorted.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func pathsOpened(by modules: [ModuleFixture], writesModuleProjections: Bool) async throws -> [String] {
		let (paths, continuation) = AsyncStream<String>.makeStream()
		_ = try await ModuleInfoOpenObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(
				modules: modules,
				integration: .moduleInfo,
				compileVerification: .skipped,
				modulesBeneath: { $0 },
				viewsReferToModules: true,
				writesModuleTypes: true,
				writesModuleProjections: writesModuleProjections,
				filesToDelete: &filesToDelete,
			)
		}
		continuation.finish()
		var names = [String]()
		for await path in paths {
			names.append(URL(fileURLWithPath: path).lastPathComponent)
		}
		return names.sorted()
	}

	/// Libraries that each call the one beneath, listing it alone, and an app above that fills the place of each that
	/// `declaresPlace` names, whose type `Base` declares and no library makes `@Instantiable`.
	private static func chain(ofLibraries libraryCount: Int, passingUpPlacesOf declaresPlace: (Int) -> Bool) -> [ModuleFixture] {
		[ModuleFixture(name: "Base", packageName: "Base", swiftFileContent: ["public struct Gadget {\n    public init() {}\n}\n"])]
			+ (0..<libraryCount).map { index in
				let declarations = (index > 0 ? ["@Instantiated let screen\(index - 1): Screen\(index - 1)"] : []) + (declaresPlace(index) ? ["@Instantiated let gadget: Gadget"] : [])
				let importedModules = (index > 0 ? ["Library\(index - 1)"] : []) + (declaresPlace(index) ? ["Base"] : [])
				return ModuleFixture(name: "Library\(index)", packageName: "Library\(index)", swiftFileContent: [importedModules.map { "import \($0)\n" }.joined() + "\n" + seamFixtureType(named: "Screen\(index)", isSeam: true, declarations: declarations)], dependencies: importedModules)
			}
			+ [ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
				"import Library\(libraryCount - 1)\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screen\(libraryCount - 1): Screen\(libraryCount - 1)"]),
				gadgetExtension,
			], dependencies: ["Library\(libraryCount - 1)", "Base"])]
	}

	/// Libraries that each call the one beneath, listing it and the module of its place alone: each even one leaves a place of a
	/// type of its own open, and the one above it declares that type `@Instantiable`, so it fills the place.
	private static func chainFillingEachSecondLibrarysPlace(ofLibraries libraryCount: Int, addingInternalTypeTo changedLibrary: Int?) -> [ModuleFixture] {
		(0..<libraryCount).map { index in
			let isOpen = index.isMultiple(of: 2)
			let declarations = (index > 0 ? ["@Instantiated let screen\(index - 1): Screen\(index - 1)"] : []) + (isOpen ? ["@Instantiated let part\(index): Part\(index)"] : [])
			let imports = index > 0 ? "import Library\(index - 1)\n\n" : ""
			let extras = isOpen
				? ["public struct Part\(index) {\n    public init() {}\n}\n"]
				: ["\(imports)@Instantiable\nextension Part\(index - 1): Instantiable {\n    public static func instantiate() -> Part\(index - 1) {\n        Part\(index - 1)()\n    }\n}\n"]
			return ModuleFixture(
				name: "Library\(index)",
				packageName: "Library\(index)",
				swiftFileContent: [imports + seamFixtureType(named: "Screen\(index)", isSeam: true, declarations: declarations)] + extras + (index == changedLibrary ? [internalRow] : []),
				dependencies: index > 0 ? ["Library\(index - 1)"] : [],
			)
		}
	}

	private static let gadgetExtension = "import Base\n\n@Instantiable\nextension Gadget: Instantiable {\n    public static func instantiate() -> Gadget {\n        Gadget()\n    }\n}\n"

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
				gadgetExtension,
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
