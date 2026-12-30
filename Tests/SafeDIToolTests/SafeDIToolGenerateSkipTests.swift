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

/// `generate` skips generation, as a build tool plugin runs it, when nothing it reads changed since the run that wrote its
/// record (`GenerateSkip`). Each test runs `scan` and then `generate` as the plugin does, and compares what a run leaves
/// with what a run in a fresh directory over the same files writes.
struct SafeDIToolGenerateSkipTests: ~Copyable {
	init() {
		filesToDelete = []
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Reruns

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_skipsGeneration_whenNothingChangedSinceRecordedRun() async throws {
		let project = try makeProject(files: Self.files)
		let first = try await project.scanAndGenerate()
		let firstOutputs = try project.outputs()
		let second = try await project.scanAndGenerate()

		#expect(!first.skippedGeneration)
		#expect(second.skippedGeneration)
		#expect(try project.outputs() == firstOutputs)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsRecordedWarnings_whenSkipping() async throws {
		let project = try makeProject(files: Self.filesWithWarning)
		let first = try await project.scanAndGenerate()
		let second = try await project.scanAndGenerate()

		#expect(second.skippedGeneration)
		#expect(!first.warnings.isEmpty)
		#expect(second.warnings == first.warnings)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_regeneratesAndRestoresOutput_whenOutputChangedAfterRecordedRun() async throws {
		let project = try makeProject(files: Self.files)
		_ = try await project.scanAndGenerate()
		let outputs = try project.outputs()
		let (editedName, _) = try #require(outputs.first { $0.key.hasSuffix(".swift") })
		try Data("// edited\n".utf8).write(to: project.outputDirectory.appendingPathComponent(editedName))
		let second = try await project.scanAndGenerate()

		#expect(!second.skippedGeneration)
		#expect(try project.outputs() == outputs)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_regenerates_whenOutputRemovedAfterRecordedRun() async throws {
		let project = try makeProject(files: Self.files)
		_ = try await project.scanAndGenerate()
		let outputs = try project.outputs()
		let (removedName, _) = try #require(outputs.first { $0.key.hasSuffix(".swift") })
		try FileManager.default.removeItem(at: project.outputDirectory.appendingPathComponent(removedName))
		let second = try await project.scanAndGenerate()

		#expect(!second.skippedGeneration)
		#expect(try project.outputs() == outputs)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_regenerates_whenRunByAnotherBuildOfTool() async throws {
		let project = try makeProject(files: Self.files)
		_ = try await project.scanAndGenerate()
		let second = try await project.scanAndGenerate(toolIdentity: "another build")

		#expect(!second.skippedGeneration)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesWithoutRecord_whenProcessDoesNotSkip() async throws {
		let project = try makeProject(files: Self.files)
		_ = try await project.scanAndGenerate(toolIdentity: nil)

		#expect(!FileManager.default.fileExists(atPath: project.recordPath))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_regenerates_whenRecordUnreadable() async throws {
		let project = try makeProject(files: Self.files)
		_ = try await project.scanAndGenerate()
		try Data("not a record".utf8).write(to: URL(fileURLWithPath: project.recordPath))
		let second = try await project.scanAndGenerate()

		#expect(!second.skippedGeneration)
	}

	// MARK: Changes against a clean run

	/// A change to the project's files, and whether the run after it may skip.
	struct Mutation: CustomTestStringConvertible, Sendable {
		let name: String
		let skips: Bool
		let files: [String: String]

		var testDescription: String {
			name
		}
	}

	static let mutations: [Mutation] = [
		Mutation(name: "a body edit that moves no line", skips: true, files: Self.files.merging([
			"Child.swift": Self.childSource(body: "2"),
		]) { $1 }),
		Mutation(name: "a file without SafeDI content edited", skips: true, files: Self.files.merging([
			"Plain.swift": "struct Plain {\n\tlet value = 2\n}\n",
		]) { $1 }),
		Mutation(name: "a line inserted above a declaration", skips: false, files: Self.files.merging([
			"Child.swift": "\n" + Self.childSource(body: "1"),
		]) { $1 }),
		Mutation(name: "a property renamed", skips: false, files: Self.files.merging([
			"Root.swift": Self.rootSource(childLabel: "renamedChild"),
		]) { $1 }),
		// No generated file gains an import for a fulfiller here, so `generate` reads no own file: the edit changes nothing.
		Mutation(name: "an import added to a file without SafeDI content", skips: true, files: Self.files.merging([
			"Plain.swift": "import Foundation\n\nstruct Plain {\n\tlet value = 1\n}\n",
		]) { $1 }),
		Mutation(name: "a file added", skips: false, files: Self.files.merging([
			"Other.swift": """
			import SafeDI

			@Instantiable(isRoot: true)
			public final class Other: Instantiable {
				public init() {}
			}
			""",
		]) { $1 }),
		Mutation(name: "the configuration changed", skips: false, files: Self.files.merging([
			"SafeDIConfiguration.swift": """
			import SafeDI

			#SafeDIConfiguration(additionalImportedModules: ["Foundation"])
			""",
		]) { $1 }),
	]

	@Test(arguments: mutations)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesWhatCleanRunWrites_whenFilesChangeAfterRecordedRun(mutation: Mutation) async throws {
		let project = try makeProject(files: Self.files)
		_ = try await project.scanAndGenerate()
		try project.write(files: mutation.files)
		let output = try await project.scanAndGenerate()
		let clean = try makeProject(files: mutation.files)
		_ = try await clean.scanAndGenerate()

		#expect(output.skippedGeneration == mutation.skips)
		#expect(try project.outputs() == clean.outputs())
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesWhatCleanRunWrites_whenConditionsChangeAfterRecordedRun() async throws {
		let files = Self.files.merging([
			"Child.swift": """
			import SafeDI

			@Instantiable(generateMock: true)
			public final class Child: Instantiable {
				public init() {}
				#if STAGING
				@Instantiated let grandchild: Grandchild
				#endif
			}

			@Instantiable
			public final class Grandchild: Instantiable {
				public init() {}
			}
			""",
		]) { $1 }
		let project = try makeProject(files: files)
		_ = try await project.scanAndGenerate()
		let output = try await project.scanAndGenerate(activeCompilationConditions: ["STAGING"])
		let clean = try makeProject(files: files)
		_ = try await clean.scanAndGenerate(activeCompilationConditions: ["STAGING"])

		#expect(!output.skippedGeneration)
		#expect(try project.outputs() == clean.outputs())
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesWhatCleanRunWrites_whenModuleNameChangesAfterRecordedRun() async throws {
		let project = try makeProject(files: Self.files, moduleName: "Feature")
		_ = try await project.scanAndGenerate()
		try project.writeTargetGraph(moduleName: "RenamedFeature")
		let output = try await project.scanAndGenerate()
		let clean = try makeProject(files: Self.files, moduleName: "RenamedFeature")
		_ = try await clean.scanAndGenerate()

		#expect(!output.skippedGeneration)
		#expect(try project.outputs() == clean.outputs())
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesWhatCleanRunWrites_whenOwnFileReadForFulfillerImportChangesAfterRecordedRun() async throws {
		let mutated = Self.filesBuildingFulfillerOfAnotherModule.merging([
			"Plain.swift": "@_implementationOnly import Impl\n\nstruct Plain {}\n",
		]) { $1 }
		let project = try makeProject(files: Self.filesBuildingFulfillerOfAnotherModule, moduleName: "App", dependencies: Self.contractsAndImpl)
		_ = try await project.scanAndGenerate()
		let outputsBefore = try project.outputs()
		try project.write(files: mutated)
		let output = try await project.scanAndGenerate()
		let clean = try makeProject(files: mutated, moduleName: "App", dependencies: Self.contractsAndImpl)
		_ = try await clean.scanAndGenerate()

		#expect(!output.skippedGeneration)
		#expect(try project.outputs() == clean.outputs())
		#expect(try project.outputs() != outputsBefore)
	}

	/// The library’s module learns of the protocol of its empty place from a file that holds nothing SafeDI reads. Once that
	/// file’s import goes, the app’s list can’t mean the place, whose type the app’s code then leaves out.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesWhatCleanRunWrites_whenImportThatTellsWhatPlaceMeansChangesAfterRecordedRun() async throws {
		let project = try makeProject(files: Self.filesListingTypeForSystemProtocol, moduleName: "App", dependencies: Self.libraryWithPlaceOfSystemProtocol(exporting: "Foundation"))
		_ = try await project.scanAndGenerate()
		let outputsBefore = try project.outputs()
		try "@_exported import Dispatch\n".write(to: project.dependencyDirectory(of: "Core").appendingPathComponent("Exports.swift"), atomically: true, encoding: .utf8)
		let output = try await project.scanAndGenerate()
		let clean = try makeProject(files: Self.filesListingTypeForSystemProtocol, moduleName: "App", dependencies: Self.libraryWithPlaceOfSystemProtocol(exporting: "Dispatch"))
		_ = try await clean.scanAndGenerate()

		#expect(!output.skippedGeneration)
		#expect(try project.outputs() == clean.outputs())
		#expect(try project.outputs() != outputsBefore)
	}

	// MARK: Overlapping runs

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesWhatCleanRunWrites_whenOlderRecordReplacesNewerOne() async throws {
		let project = try makeProject(files: Self.files)
		_ = try await project.scanAndGenerate()
		let olderRecord = try Data(contentsOf: URL(fileURLWithPath: project.recordPath))
		let mutated = Self.files.merging(["Root.swift": Self.rootSource(childLabel: "renamedChild")]) { $1 }
		try project.write(files: mutated)
		_ = try await project.scanAndGenerate()
		try olderRecord.write(to: URL(fileURLWithPath: project.recordPath))
		let third = try await project.scanAndGenerate()
		let clean = try makeProject(files: mutated)
		_ = try await clean.scanAndGenerate()

		#expect(!third.skippedGeneration)
		#expect(try project.outputs() == clean.outputs())
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesWhatCleanRunWrites_whenOlderOutputsAndRecordReplaceNewerOnes() async throws {
		let project = try makeProject(files: Self.files)
		_ = try await project.scanAndGenerate()
		let olderRecord = try Data(contentsOf: URL(fileURLWithPath: project.recordPath))
		let olderOutputs = try project.outputs()
		let mutated = Self.files.merging(["Root.swift": Self.rootSource(childLabel: "renamedChild")]) { $1 }
		try project.write(files: mutated)
		_ = try await project.scanAndGenerate()
		try olderRecord.write(to: URL(fileURLWithPath: project.recordPath))
		for (name, data) in olderOutputs {
			try data.write(to: project.outputDirectory.appendingPathComponent(name))
		}
		let third = try await project.scanAndGenerate()
		let clean = try makeProject(files: mutated)
		_ = try await clean.scanAndGenerate()

		#expect(!third.skippedGeneration)
		#expect(try project.outputs() == clean.outputs())
	}

	// MARK: Each entry of the digest

	/// A change only the entry it names covers, made between two runs.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	struct EntryMutation: CustomTestStringConvertible, Sendable {
		let entry: GenerateSkip.Digest.Entry
		/// Changes the project before `scan` runs.
		var mutate: @Sendable (SkipProject) throws -> Void = { _ in }
		/// Changes what `scan` wrote, before `generate` runs.
		var mutateAfterScan: (@Sendable (SkipProject) throws -> Void)?

		var testDescription: String {
			"\(entry)"
		}
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) static let entryMutations: [EntryMutation] = [
		EntryMutation(entry: .module, mutate: { project in
			try project.write(files: Self.files.merging(["Root.swift": Self.rootSource(childLabel: "renamedChild")]) { $1 })
		}),
		EntryMutation(entry: .manifest, mutateAfterScan: { project in
			try project.renameFirstOutputInManifest()
		}),
	]

	/// Leaving the entry out of the digest makes the run after the change skip and leave outputs a clean run would not:
	/// so the digest needs the entry.
	@Test(arguments: entryMutations)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesStaleOutputs_whenEntryLeftOutOfDigest(mutation: EntryMutation) async throws {
		let project = try makeProject(files: Self.files)
		try await GenerateSkip.$entryLeftOutOfDigest.withValue(mutation.entry) {
			_ = try await project.scanAndGenerate()
			try mutation.mutate(project)
			let output = try await project.scanAndGenerate(afterScan: mutation.mutateAfterScan)
			#expect(output.skippedGeneration)
		}
		let projectOutputs = try project.outputs()
		_ = try await project.scanAndGenerate(afterScan: mutation.mutateAfterScan)

		#expect(try projectOutputs != project.outputs())
	}

	// MARK: Settings of the executable

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func toolIdentity_isNil_whenExecutablePathIsNil() {
		#expect(GenerateSkip.toolIdentity(ofExecutableAt: nil) == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func toolIdentity_isNil_whenNoFileIsAtExecutablePath() {
		#expect(GenerateSkip.toolIdentity(ofExecutableAt: TestTemporaryDirectory.uniquePath().path) == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func toolIdentity_namesVersionPathAndSize_whenFileIsAtExecutablePath() throws {
		let path = TestTemporaryDirectory.uniquePath()
		filesToDelete.append(path)
		try Data("tool".utf8).write(to: path)
		let identity = try #require(GenerateSkip.toolIdentity(ofExecutableAt: path.path))

		#expect(identity.hasPrefix("\(SafeDITool.currentVersion) \(path.path) 4 "))
	}

	// MARK: The record

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func record_readsBackWarningsWithTheirFixIts_whenWrittenToFile() {
		let path = TestTemporaryDirectory.uniquePath(pathExtension: "safediGenerateRecord")
		filesToDelete.append(path)
		let warning = SourceDiagnostic(
			severity: .warning,
			location: nil,
			message: "A warning with a fix-it.",
			fixIts: [.init(range: .init(startLine: 1, startColumn: 2, endLine: 3, endColumn: 4), replacement: "replacement")],
		)
		GenerateSkip.Record(digest: .init(of: Data("digest".utf8)), outputs: [], warnings: [warning], ownFilesRead: nil).write(toPath: path.path)

		#expect(GenerateSkip.Record(atPath: path.path)?.warnings == [warning])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func record_readsBackDigestOutputsAndOwnFilesRead_whenWrittenToFile() {
		let path = TestTemporaryDirectory.uniquePath(pathExtension: "safediGenerateRecord")
		filesToDelete.append(path)
		let digest = GenerateSkip.Checksum(of: Data("digest".utf8))
		let outputs = [
			GenerateSkip.WrittenOutput(path: "First.swift", checksum: .init(of: Data("first".utf8))),
			GenerateSkip.WrittenOutput(path: "Second.swift", checksum: .init(of: Data("second".utf8))),
		]
		let ownFilesRead = GenerateSkip.OwnFilesRead(paths: ["B.swift", "A.swift"], contents: [Data("b".utf8), nil])
		GenerateSkip.Record(digest: digest, outputs: outputs, warnings: [], ownFilesRead: ownFilesRead).write(toPath: path.path)

		let record = GenerateSkip.Record(atPath: path.path)
		#expect(record?.digest == digest)
		#expect(record?.outputs == outputs)
		#expect(record?.warnings == [])
		#expect(record?.ownFilesRead == ownFilesRead)
	}

	@Test
	mutating func record_isUnreadable_whenFileHoldsAnotherKindOfBinaryFile() throws {
		let path = TestTemporaryDirectory.uniquePath(pathExtension: "safediGenerateRecord")
		filesToDelete.append(path)
		var writer = BinaryWriter()
		writer.writeString("safedi-another-kind-of-file")
		try Data(writer.encoded).write(to: path)

		#expect(GenerateSkip.Record(atPath: path.path) == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func ownFilesRead_isChanged_whenFileReadIsRemoved() throws {
		let path = TestTemporaryDirectory.uniquePath(pathExtension: "swift")
		filesToDelete.append(path)
		try Data().write(to: path)
		let read = GenerateSkip.OwnFilesRead(readingFilesAt: [path.path])
		try FileManager.default.removeItem(at: path)

		#expect(!read.isUnchanged)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func runningAsExecutable_endsProcessWithCommandAndSkips() async {
		await SafeDITool.runningAsExecutable {
			#expect(SafeDITool.processEndsWithCommand)
			#expect(GenerateSkip.settings?.toolIdentity?.hasPrefix("\(SafeDITool.currentVersion) ") == true)
		}
	}

	// MARK: What the digest covers

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func optionValuesDigested_labelsEveryStoredPropertyOfGenerate() throws {
		let command = try Generate.parse(["sources.csv"])
		let storedLabels = Mirror(reflecting: command).children.compactMap(\.label).map { $0.hasPrefix("_") ? String($0.dropFirst()) : $0 }
		let digestedLabels = command.optionValuesDigested.map(\.label)

		#expect(digestedLabels.sorted() == storedLabels.sorted())
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func optionValuesDigested_tellsValuesApart_whenOptionsDifferOnlyInHowTheirTextJoins() throws {
		let spellings = try [
			["sources.csv", "--include", "a b"],
			["sources.csv", "--include", "a", "b"],
			["sources.csv", "--module-name", "none"],
			["sources.csv"],
			["sources.csv", "--compiler-receives-input-paths-unchanged"],
		].map { try Generate.parse($0).optionValuesDigested.map { "\($0.label)=\($0.value)" } }

		#expect(Set(spellings).count == spellings.count)
	}

	// MARK: Fixtures

	private static func childSource(body: String) -> String {
		"""
		import SafeDI

		@Instantiable(generateMock: true)
		public final class Child: Instantiable {
			public init() {}

			func work() -> Int {
				\(body)
			}
		}
		"""
	}

	private static func rootSource(childLabel: String) -> String {
		"""
		import SafeDI

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(\(childLabel): Child) {
				self.\(childLabel) = \(childLabel)
			}

			@Instantiated let \(childLabel): Child
		}
		"""
	}

	private static let files: [String: String] = [
		"Root.swift": rootSource(childLabel: "child"),
		"Child.swift": childSource(body: "1"),
		"Plain.swift": "struct Plain {\n\tlet value = 1\n}\n",
	]

	private static let filesWithWarning: [String: String] = [
		"Root.swift": """
		import SafeDI

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(service: LazilyInstantiated<Service>, child: Child) {
				self.service = service
				self.child = child
			}

			@Instantiated let service: LazilyInstantiated<Service>
			@Instantiated let child: Child
		}
		""",
		"Child.swift": """
		import SafeDI

		@Instantiable
		public final class Child: Instantiable {
			public init(service: Service) {
				self.service = service
			}

			@Received let service: Service
		}
		""",
		"Service.swift": """
		import SafeDI

		@Instantiable
		public final class Service: Instantiable {
			public init() {}
		}
		""",
	]

	/// A root that builds another module's type for a property that does not name it, so its generated file imports
	/// that module at the level the module's own files read it at.
	private static let filesBuildingFulfillerOfAnotherModule: [String: String] = [
		"Root.swift": """
		import Contracts
		import SafeDI

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(thing: AnyThing) {
				self.thing = thing
			}

			@Instantiated(fulfilledByType: "DefaultThing", erasedToConcreteExistential: true) let thing: AnyThing
		}
		""",
		"Plain.swift": "struct Plain {}\n",
	]

	private static let filesListingTypeForSystemProtocol: [String: String] = [
		"Root.swift": """
		import Foundation
		import SafeDI
		import Social

		@Instantiable(fulfillingAdditionalTypes: [(any Foundation.NSLocking).self])
		public final class Medal: Instantiable, NSLocking {
			public init() {}

			public func lock() {}
			public func unlock() {}
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(page: Page, medal: Medal) {
				self.page = page
				self.medal = medal
			}

			@Instantiated let page: Page
			@Instantiated let medal: Medal
		}
		""",
	]

	private static func libraryWithPlaceOfSystemProtocol(exporting exportedModuleName: String) -> [(moduleName: String, files: [String: String])] {
		[
			(moduleName: "Core", files: ["Exports.swift": "@_exported import \(exportedModuleName)\n"]),
			(moduleName: "Social", files: ["Page.swift": """
			import Core
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			public final class Page: Instantiable {
				public init(place: (any NSLocking)?) {
					self.place = place
				}

				@Instantiated(onlyIfAvailable: true) let place: (any NSLocking)?
			}
			"""]),
		]
	}

	private static let contractsAndImpl: [(moduleName: String, files: [String: String])] = [
		(moduleName: "Contracts", files: ["Thing.swift": """
		public protocol Thing {}

		public struct AnyThing: Thing {
			public init(_ thing: some Thing) {
				self.thing = thing
			}

			let thing: any Thing
		}
		"""]),
		(moduleName: "Impl", files: ["DefaultThing.swift": """
		import Contracts
		import SafeDI

		@Instantiable
		public struct DefaultThing: Instantiable, Thing {
			public init() {}
		}
		"""]),
	]

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func makeProject(
		files: [String: String],
		moduleName: String? = nil,
		dependencies: [(moduleName: String, files: [String: String])] = [],
	) throws -> SkipProject {
		let project = SkipProject(
			directory: TestTemporaryDirectory.uniquePath(prefix: "GenerateSkip-"),
			moduleName: moduleName,
			dependencyModuleNames: dependencies.map(\.moduleName),
		)
		filesToDelete.append(project.directory)
		try FileManager.default.createDirectory(at: project.sourceDirectory, withIntermediateDirectories: true)
		try FileManager.default.createDirectory(at: project.outputDirectory, withIntermediateDirectories: true)
		for dependency in dependencies {
			let directory = project.dependencyDirectory(of: dependency.moduleName)
			try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
			for (name, content) in dependency.files {
				try content.write(to: directory.appendingPathComponent(name), atomically: true, encoding: .utf8)
			}
		}
		try project.write(files: files)
		return project
	}
}

/// A project a build tool plugin builds: its sources, the CSV naming them, the output directory and the manifest, all
/// under one directory.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
struct SkipProject: Sendable {
	let directory: URL
	let moduleName: String?
	/// The modules the project's target depends on, each depending on those before it.
	var dependencyModuleNames = [String]()

	func dependencyDirectory(of moduleName: String) -> URL {
		directory.appendingPathComponent("Dependencies").appendingPathComponent(moduleName)
	}

	var sourceDirectory: URL {
		directory.appendingPathComponent("Sources")
	}

	var outputDirectory: URL {
		directory.appendingPathComponent("Output")
	}

	var swiftFileCSV: URL {
		directory.appendingPathComponent("sources.csv")
	}

	var manifestFile: URL {
		directory.appendingPathComponent("manifest.json")
	}

	var recordPath: String {
		GenerateSkip.recordPath(forManifestPath: manifestFile.path)
	}

	/// Makes the project's sources exactly `files`, removing any other, and writes the CSV naming them, and the target
	/// graph where the project names its module.
	func write(files: [String: String]) throws {
		for existing in try FileManager.default.contentsOfDirectory(atPath: sourceDirectory.path) where files[existing] == nil {
			try FileManager.default.removeItem(at: sourceDirectory.appendingPathComponent(existing))
		}
		for (name, content) in files {
			let url = sourceDirectory.appendingPathComponent(name)
			guard (try? String(contentsOf: url, encoding: .utf8)) != content else { continue }
			try content.write(to: url, atomically: true, encoding: .utf8)
		}
		try (sourcePaths() + dependencyModuleNames.flatMap(dependencySourcePaths(of:))).joined(separator: ",").write(to: swiftFileCSV, atomically: true, encoding: .utf8)
		if let moduleName {
			try writeTargetGraph(moduleName: moduleName)
		}
	}

	func writeTargetGraph(moduleName: String) throws {
		let graph = PluginTargetGraph(
			target: .init(moduleName: moduleName, packageID: "package", sourceFilePaths: try sourcePaths().map(pathInsideProject(of:)), dependencyModuleNames: dependencyModuleNames.sorted()),
			dependencyTargets: try dependencyModuleNames.enumerated().map { index, dependencyModuleName in
				try .init(
					moduleName: dependencyModuleName,
					packageID: "package",
					sourceFilePaths: dependencySourcePaths(of: dependencyModuleName).map(pathInsideProject(of:)),
					dependencyModuleNames: dependencyModuleNames.prefix(index).sorted(),
				)
			},
		)
		// As the plugin writes it: with sorted keys, so that the bytes of one graph are the same on every write.
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
		try encoder.encode(graph).write(to: URL(fileURLWithPath: swiftFileCSV.path + PluginTargetGraph.fileNameSuffix))
	}

	/// The path of the file at `path` inside the project, as scan's cache names it, which the plugin's target graph spells
	/// as its CSV does.
	private func pathInsideProject(of path: String) -> String {
		String(path.dropFirst(directory.path.count + 1))
	}

	/// Points the manifest's first output at another file, as a plan that names its outputs otherwise would.
	func renameFirstOutputInManifest() throws {
		var manifest = try JSONDecoder().decode(SafeDIToolManifest.self, from: Data(contentsOf: manifestFile))
		let first = try #require(manifest.dependencyTreeGeneration.first)
		manifest.dependencyTreeGeneration[0] = .init(
			inputFilePath: first.inputFilePath,
			outputFilePath: first.outputFilePath.replacingOccurrences(of: ".swift", with: "Renamed.swift"),
		)
		try JSONEncoder().encode(manifest).write(to: manifestFile)
	}

	/// Runs `scan` and then `generate` as the plugin does, in a process that skips as the `SafeDITool` executable does,
	/// or in one that does not where `toolIdentity` is `nil`.
	func scanAndGenerate(
		toolIdentity: String? = "test",
		activeCompilationConditions: Set<String> = [],
		afterScan: (@Sendable (SkipProject) throws -> Void)? = nil,
	) async throws -> Generate.Output {
		let sourcePaths = try sourcePaths()
		_ = try await performScan(
			inputSourcesFile: swiftFileCSV.path,
			projectFilePaths: ProjectFilePaths(projectRoot: directory.path),
			outputDirectory: outputDirectory.path,
			manifestFile: manifestFile.path,
			mockScopedFiles: sourcePaths,
			activeCompilationConditions: activeCompilationConditions,
		)
		try afterScan?(self)
		var arguments = [swiftFileCSV.path, "--swift-manifest", manifestFile.path]
		if !activeCompilationConditions.isEmpty {
			arguments += ["--active-compilation-conditions", activeCompilationConditions.sorted().joined(separator: ",")]
		}
		let command = try Generate.parse(arguments)
		return try await GenerateSkip.$settings.withValue(toolIdentity.map(GenerateSkip.Settings.init(toolIdentity:))) {
			try await command.generate()
		}
	}

	/// Every file in the output directory, keyed by name.
	func outputs() throws -> [String: Data] {
		var outputs = [String: Data]()
		for name in try FileManager.default.contentsOfDirectory(atPath: outputDirectory.path) {
			outputs[name] = try Data(contentsOf: outputDirectory.appendingPathComponent(name))
		}
		return outputs
	}

	private func dependencySourcePaths(of moduleName: String) throws -> [String] {
		let directory = dependencyDirectory(of: moduleName)
		return try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted().map {
			directory.appendingPathComponent($0).path
		}
	}

	private func sourcePaths() throws -> [String] {
		try FileManager.default.contentsOfDirectory(atPath: sourceDirectory.path).sorted().map {
			sourceDirectory.appendingPathComponent($0).path
		}
	}
}
