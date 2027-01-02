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

import ArgumentParser
import Foundation
import SafeDICore

@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
public struct Generate: AsyncParsableCommand {
	public init() {}

	public static let configuration = CommandConfiguration(
		// Spelled, since deriving the name from the type's prints the type, which costs each run of any command.
		commandName: "generate",
		abstract: "Generate SafeDI dependency tree and mock code.",
	)

	// MARK: Arguments

	@Argument(help: "A path to a CSV file containing paths of Swift files to parse.") var swiftSourcesFilePath: String?

	@Option(parsing: .upToNextOption, help: "Directories containing Swift files to include, relative to the executing directory.") var include: [String] = []

	@Option(parsing: .upToNextOption, help: "Deprecated, and removed in SafeDI 3.0: list these modules in the module’s `#SafeDIConfiguration(additionalImportedModules:)` instead. The names of modules to import in the generated code, in addition to the import statements found in files that declare @Instantiable types.") var additionalImportedModules: [String] = []

	@Option(help: "Where to write this module’s `.safedi` module info file, which the modules that list this one read through '--dependent-module-info-file-path' or '--transitive-module-info-file-path'. Pass it in every module’s run, a module that declares a root included, as SafeDI’s Bazel rule and Tuist plugin do. Name the file with the `.safedi` extension. Requires '--module-name': a module info file names the module it describes, and `query --module-info` names the module that name, whatever the file is called. Written only when the run succeeds, and only when its bytes change.") var moduleInfoOutput: String?

	@Option(help: "A path to a CSV file containing paths of SafeDI representations of other modules to parse: the `.safedi` file of each module this module depends on – each module whose types this module or the code SafeDI generates for its roots and mocks uses, so a module that declares a root lists every module beneath it, except those '--transitive-module-info-file-path' names that its dependency trees need. Each carries what a type of a module it depends on declared with `generateDependencyTree: true` or `generateMock: .public` needs, so a module is never listed only for such a type of another module.") var dependentModuleInfoFilePath: String?

	@Option(help: "A path to a CSV file containing paths of the `.safedi` file of every module beneath this one, directly or through another, as SafeDI’s Bazel rule collects them. A file '--dependent-module-info-file-path' lists too is read once. Dependency trees alone ask for these modules: when this module declares a root (`isRoot: true`) or a type with `generateDependencyTree: true`, every module one of these files describes that declares a type its dependency trees need, and that nothing read declares, is read as though listed, and the generated code imports it. A generated mock asks for none of them: it builds a deeper type only when a dependency tree of this module uses that type’s module or the module is listed, and otherwise takes the type as a parameter. In a module that declares neither, this run opens none of the files it lists, so a module with no dependency tree generates what the modules it lists give it.") var transitiveModuleInfoFilePath: String?

	@Option(help: "Where to write, one per line, each path '--transitive-module-info-file-path' lists, and '--dependent-module-info-file-path' does not, whose file this run did not open, for Bazel’s `unused_inputs_list`: what it wrote cannot depend on those files. Under '--module-types-beside-module-info' it also names the index beside each such file that the run did not open. The run opens them only when the module declares a root or a type with `generateDependencyTree: true` whose trees reach a type that the module and the files it lists do not declare. It then opens every index under '--module-types-beside-module-info', and otherwise every file, to choose what to read, and the file of each module whose declarations the choice needs. It also opens the file of each module a listed file’s view refers to that no listed file describes. Written only when the run succeeds.") var unusedInputsListOutput: String?

	@Option(help: "Where to write the index of the types this module’s `@Instantiable` declarations fulfill, which a run above reads, under '--module-types-beside-module-info', in place of this module’s `.safedi` to choose which modules beneath it to read. Write it beside the `.safedi`, at its path followed by `_types`, as SafeDI’s Bazel rule does. Written only when the run succeeds, and only when its bytes change, which most edits that change the `.safedi` leave alone.") var moduleTypesOutput: String?

	@Flag(help: "Every `.safedi` '--transitive-module-info-file-path' lists has the index '--module-types-output' writes beside it, at its path followed by `_types`. The run then reads those indices to choose which modules beneath to read, and opens the `.safedi` only of a module whose declarations it needs, so '--unused-inputs-list-output' names the rest.") var moduleTypesBesideModuleInfo = false

	@Option(help: "Where to write this module’s projection: what a module above reads of it through a view’s reference, under '--module-projections-beside-module-info', in place of this module’s `.safedi`. It holds the module’s imports, its declarations other modules can name (`package` or wider), and its seam signatures and public mock plans, so an edit of the module’s internal declarations leaves it byte-identical. Write it beside the `.safedi`, at its path followed by `_projection`, as SafeDI’s Bazel rule does. Requires '--module-info-views-refer-to-modules', whose references then hold the projection’s checksum. Written only when the run succeeds, and only when its bytes change.") var moduleProjectionOutput: String?

	@Flag(help: "Every `.safedi` '--transitive-module-info-file-path' lists has the projection '--module-projection-output' writes beside it, at its path followed by `_projection`. A reference to a module no '--dependent-module-info-file-path' file describes then resolves to the module’s projection, and '--unused-inputs-list-output' names the module’s `.safedi`. A run that needs more of such a module (to compute a signature its file does not store, to walk the tree of a seam of it that takes a builder, or to report an error) runs again reading the modules’ files. A run that names no module, or whose own files spell the access level of an import, reads the files.") var moduleProjectionsBesideModuleInfo = false

	@Option(help: "A path to the JSON manifest `scan` writes, describing the desired Swift output files. A manifest written by hand is deprecated, and SafeDI 3.0 rejects one: pass `--output-directory`, which runs `scan` for you, or `--combined-output`, which writes every output to one file.") var swiftManifest: String?

	@Option(help: "An existing directory where generated output files will be written. When provided without --swift-manifest, the tool scans for roots and mocks, generates a manifest internally, and writes all output files.") var outputDirectory: String?

	@Option(parsing: .upToNextOption, help: "Swift file paths scoped to the current target for mock generation. Only used when --output-directory is provided without --swift-manifest.") var mockScopedFiles: [String] = []

	@Option(help: "The root directory of the project as the build system reports it, which the input CSV’s relative paths are relative to and under which '--mock-scoped-files' names the target’s files. Defaults to the working directory. Only used when --output-directory is provided without --swift-manifest.") var projectRoot: String?

	@Option(parsing: .upToNextOption, help: "The compilation conditions that are active for this build, matching the compiler’s -D flags, in addition to any recorded in the manifest by `scan`, unless the build-setting options arrive expanded. SafeDI declarations in `#if` blocks are scanned only when the block’s condition evaluates to true, and the generated code asserts each such evaluation at compile time.") var activeCompilationConditions: [String] = []

	@Option(name: .customLong(BuildSettingCompilationConditions.activeCompilationConditionsOptionName), help: "The target’s `SWIFT_ACTIVE_COMPILATION_CONDITIONS` build setting wrapped in square brackets, written as the literal `[${SWIFT_ACTIVE_COMPILATION_CONDITIONS}]` for the build system to expand when it runs the command. When both build-setting options arrive expanded, their conditions replace those from `--active-compilation-conditions` and the manifest. When either arrives unexpanded, as SwiftPM’s native build system passes them, both are ignored.") var buildSettingActiveCompilationConditions: String?

	@Option(name: .customLong(BuildSettingCompilationConditions.otherSwiftFlagsOptionName), help: "The target’s `OTHER_SWIFT_FLAGS` build setting wrapped in square brackets, written as the literal `[${OTHER_SWIFT_FLAGS}]`. Its `-D` flags are active conditions. Used only together with `--build-setting-active-compilation-conditions`.") var buildSettingOtherSwiftFlags: String?

	@Option(help: "When set, SafeDITool concatenates every generated Swift file (dependency trees + mocks + mock configuration) into this one path — one header, bodies joined in source-file order, deterministic for stable inputs. Intended for build systems that need rule outputs statically declared at analysis time (Bazel). Requires 'swift-sources-file-path' or '--include'. Cannot be combined with '--output-directory' or '--swift-manifest' — those are per-file emission modes. May be combined with '--module-info-output'. The combined file is written only when its bytes change, so a build that compares modification times recompiles only what changed.") var combinedOutput: String?

	@Flag(help: "Requires '--combined-output'. When set, the '--combined-output' file holds only the dependency trees, and the generated mocks and mock configuration are spread over 32 more files beside it, named as '--combined-output' is with `_Mocks1` … `_Mocks32` before its `.swift` extension, so that the compiler can compile them in parallel and an edit recompiles only the files whose mocks it changed. Each mock goes whole into the file a hash of its type’s name picks, and the mock configuration into the first, so the same inputs give the same files on every run and an edit that changes one mock rewrites only that mock’s file. Every file is written, holding only its header when no mock lands in it, and only when its bytes change.") var splitCombinedOutputMocks = false

	@Option(help: "The desired output location of the DOT file expressing the dependency trees of the roots and the types with `generateDependencyTree: true` this module declares. A module that declares neither writes an empty graph.") var dotFileOutput: String?

	@Option(help: "The name of the module this run generates code for: the module that compiles the files the input CSV and '--include' name. Each of those files’ declarations, and the '--module-info-output' file, record it, so a module that reads the file knows which module declares each type. Files reached through a #SafeDIConfiguration’s additionalDirectoriesToInclude belong to another module. Without this option and '--package-name', a run with '--swift-manifest' or '--output-directory' reads the module of each file from the target graph the SafeDIGenerator plugin writes beside its input CSV. Either way, the '--module-info-output' file also records, as modules this one depends on, the module each '--dependent-module-info-file-path' file, and each '--transitive-module-info-file-path' file this run reads, records.") var moduleName: String?

	@Option(help: "The package of the module this run generates code for, as the compiler’s '-package-name' names it, recorded as '--module-name' is. Omit it when the compiler receives no '-package-name'.") var packageName: String?

	@Flag(help: "Accepted for compatibility, and changes nothing: a '--module-info-output' file holds no line or column.") var moduleInfoPositionsInOwnFile = false

	@Flag(help: "Bazel passes this: a cached action replays its warnings, so a warning about another module’s declaration prints its file and message without a line.") var warningsMayBeReplayedFromCache = false

	@Flag(help: "Writes the view of '--module-info-output' as references to the modules it carries, each found in that module’s own module info file among those '--transitive-module-info-file-path' lists, instead of copies of their declarations.") var moduleInfoViewsReferToModules = false

	@Flag(help: "States that the compiler is handed every input Swift file, including the files behind dependent module info, at exactly the path this tool is handed. Without a build tool plugin’s manifest, this tool then prints each error and warning at the path it was handed, as the compiler prints its own. Without this flag, and without a build tool plugin’s manifest, errors and warnings name each file by its absolute path.") var compilerReceivesInputPathsUnchanged = false

	// MARK: Internal

	/// The value of every option, labeled, which the digest of a run the skip admits covers (`GenerateSkip.Digest`). A
	/// test fails while a stored property of the command is missing here.
	var optionValuesDigested: [(label: String, value: String)] {
		[
			("swiftSourcesFilePath", Self.digested(swiftSourcesFilePath)),
			("include", Self.digested(include)),
			("additionalImportedModules", Self.digested(additionalImportedModules)),
			("moduleInfoOutput", Self.digested(moduleInfoOutput)),
			("dependentModuleInfoFilePath", Self.digested(dependentModuleInfoFilePath)),
			("transitiveModuleInfoFilePath", Self.digested(transitiveModuleInfoFilePath)),
			("unusedInputsListOutput", Self.digested(unusedInputsListOutput)),
			("moduleTypesOutput", Self.digested(moduleTypesOutput)),
			("moduleTypesBesideModuleInfo", Self.digested(moduleTypesBesideModuleInfo)),
			("moduleProjectionOutput", Self.digested(moduleProjectionOutput)),
			("moduleProjectionsBesideModuleInfo", Self.digested(moduleProjectionsBesideModuleInfo)),
			("swiftManifest", Self.digested(swiftManifest)),
			("outputDirectory", Self.digested(outputDirectory)),
			("mockScopedFiles", Self.digested(mockScopedFiles)),
			("projectRoot", Self.digested(projectRoot)),
			("activeCompilationConditions", Self.digested(activeCompilationConditions)),
			("buildSettingActiveCompilationConditions", Self.digested(buildSettingActiveCompilationConditions)),
			("buildSettingOtherSwiftFlags", Self.digested(buildSettingOtherSwiftFlags)),
			("combinedOutput", Self.digested(combinedOutput)),
			("splitCombinedOutputMocks", Self.digested(splitCombinedOutputMocks)),
			("dotFileOutput", Self.digested(dotFileOutput)),
			("moduleName", Self.digested(moduleName)),
			("packageName", Self.digested(packageName)),
			("moduleInfoPositionsInOwnFile", Self.digested(moduleInfoPositionsInOwnFile)),
			("warningsMayBeReplayedFromCache", Self.digested(warningsMayBeReplayedFromCache)),
			("moduleInfoViewsReferToModules", Self.digested(moduleInfoViewsReferToModules)),
			("compilerReceivesInputPathsUnchanged", Self.digested(compilerReceivesInputPathsUnchanged)),
		]
	}

	/// An option's value as `optionValuesDigested` spells it: each spelling tells every value of its type apart, and
	/// none reads a value through reflection, whose first uses of each type cost a run more than the rest of the digest.
	private static func digested(_ value: String?) -> String {
		value.map { "some \($0.utf8.count) \($0)" } ?? "none"
	}

	private static func digested(_ value: [String]) -> String {
		var spelling = "\(value.count)"
		for element in value {
			spelling += " \(element.utf8.count) \(element)"
		}
		return spelling
	}

	private static func digested(_ value: Bool) -> String {
		value ? "true" : "false"
	}

	public func run() async throws {
		let buildLog = BuildLog()
		do {
			let output = try await generate(buildLog: buildLog)
			if !output.warnings.isEmpty {
				// safedi-source-rule: allow outsideRead — prints warnings and reaches no generated byte.
				FileHandle.standardError.write(Data("\(buildLog.formatted(output.warnings))\n".utf8))
			}
			if SafeDITool.processEndsWithCommand {
				// The process is about to end, and its end frees everything at once, while releasing what the run built,
				// one object after another, took a few milliseconds of every module's run under Bazel and Tuist.
				_ = Unmanaged.passRetained(HeldUntilProcessEnds(output))
			}
		} catch let error as any SourceLocatedError {
			// Print located errors ourselves. ArgumentParser would print `Error: ` ahead of the first line,
			// which stops Xcode and SwiftPM from recognizing the `<path>:<line>:<column>: error:` format.
			// Throwing an `ExitCode` makes ArgumentParser exit non-zero without printing anything further.
			// safedi-source-rule: allow outsideRead — prints an error and reaches no generated byte.
			FileHandle.standardError.write(Data("\(buildLog.formatted(error.sourceDiagnostics))\n".utf8))
			throw ExitCode.failure
		}
	}

	/// How `run()` prints diagnostics, which `generate` tells it as soon as it knows how the build system spells its files.
	public final class BuildLog {
		public init() {}

		/// `diagnostics` formatted for the build log, each file named as the build system spells it, so an IDE maps
		/// the diagnostic to the file it has open and a reader finds it wherever the log is read. The compiler prints
		/// each path as it was handed, so when the build system hands the compiler every path unchanged, so does this.
		/// Otherwise build systems hand the tool paths relative to its working directory, so a relative path is made
		/// absolute against it first.
		func formatted(_ diagnostics: [SourceDiagnostic]) -> String {
			// safedi-source-rule: allow outsideRead — respells the paths diagnostics print and reaches no generated byte.
			let workingDirectory = FileManager.default.currentDirectoryPath
			return diagnostics
				.map { diagnostic in
					diagnostic.respellingFilePath { [buildSystemFilePaths] filePath in
						switch buildSystemFilePaths {
						case let .underProjectRoot(projectFilePaths):
							projectFilePaths.buildSystemPath(of: projectFilePaths.projectFilePath(of: NormalizedFilePath(filePath, relativeTo: workingDirectory)))
						case .unchanged:
							filePath
						case nil:
							NormalizedFilePath(filePath, relativeTo: workingDirectory).path
						}
					}.formatted
				}
				.joined(separator: "\n")
		}

		/// How the build system spells the files `generate` runs for, or `nil` before `generate` knows or when it does not.
		fileprivate(set) var buildSystemFilePaths: BuildSystemFilePaths?
	}

	/// How the build system spells the files a run of `generate` was handed, which is how the compiler and an IDE
	/// name them.
	enum BuildSystemFilePaths {
		/// A build tool plugin's manifest records the project root, under which the build system spells each file
		/// inside the project as it reported the root.
		case underProjectRoot(ProjectFilePaths)
		/// The integration passed `--compiler-receives-input-paths-unchanged`: it hands the compiler every input path,
		/// including those behind dependent module info, exactly as it handed this tool.
		case unchanged

		/// The spelling a run with these options knows, or `nil` when it does not.
		init?(projectFilePaths: ProjectFilePaths?, compilerReceivesInputPathsUnchanged: Bool) {
			if let projectFilePaths {
				self = .underProjectRoot(projectFilePaths)
			} else if compilerReceivesInputPathsUnchanged {
				self = .unchanged
			} else {
				return nil
			}
		}
	}

	/// What a run of `generate` read and reported.
	public struct Output: Sendable {
		/// Warnings about the module, which do not stop generation. `run()` prints them.
		public internal(set) var warnings: [SourceDiagnostic]
		/// The module this run generated code for, with the module that declares each of its declarations.
		public let module: ModuleInfo
		/// The signatures of its module’s seams as the run computed them and wrote them into its module info, or `nil` for a
		/// run that wrote no module info. The tests read it, never the tool: the multi-module harness compares the place
		/// graph the file holds of each seam, read back, with the graph computed.
		public let seamSignaturesWrittenToModuleInfo: [StoredSeamSignature]?
		/// The plans of its module’s public mocks as the run computed them and handed them to its module info, or `nil` for
		/// a run that wrote no module info. The tests read it, never the tool, as they read the signatures above.
		public let publicMockPlansWrittenToModuleInfo: [StoredPublicMockPlan]?
		/// Whether the run read its module from scan's cache rather than parsing its files afresh. The tests read it, never
		/// the tool: the two give the same module, so nothing else shows which one a run took.
		public let readsScanCache: Bool
		/// The modules whose info this run read, in the order it combined their declarations.
		let dependentModuleNames: [String?]
		/// What the run built on its way to its outputs, which nothing reads: held here so that `run()` can keep it from
		/// being released when the process ends with the run.
		let builtValues: [any Sendable]
		/// What the run that read stored seam signatures and public mock plans threw, when the run that computed
		/// everything after it did not: the stored blocks then made a run fail that computing them does not, which no
		/// generated file and no error shows. The tests read it, never the tool.
		public var errorOfDiscardedRunThatReadStoredBlocks: (any Error)?
		/// Whether an earlier run, which read projections, fell short of what the module needs and was discarded, with all it
		/// parsed and read, for this one. The tests read it, never the tool: the outputs are the same either way.
		public internal(set) var followsDiscardedRunThatReadProjections = false
		/// Whether the run returned the warnings of the run that wrote its record in place of generating, because nothing it
		/// reads changed since (`GenerateSkip`). The tests read it, never the tool: a skip writes nothing.
		public internal(set) var skippedGeneration = false
		/// Every file the run wrote, or would have written had its bytes changed, with a checksum of those bytes, for the
		/// record a run the skip admits writes; `nil` for a run that wrote another kind of output.
		var writtenOutputs: [GenerateSkip.WrittenOutput]?
	}

	/// An output `run()` keeps until the process ends.
	private final class HeldUntilProcessEnds: Sendable {
		init(_ output: Output) {
			self.output = output
		}

		let output: Output
	}

	/// Parses, validates, and writes the configured outputs.
	/// Throws `SourceLocatedError`s as-is so tests can inspect their diagnostics; `run()` formats them for the build log.
	/// - Parameter buildLog: Learns how the project spells its files, which decides how `run()` prints diagnostics.
	/// - Returns: Warnings about the module, which do not stop generation, and the modules this run read.
	@discardableResult
	public func generate(buildLog: BuildLog = BuildLog()) async throws -> Output {
		var errorOfDiscardedRunThatReadStoredBlocks: (any Error)?
		// Locating diagnostics. Every diagnostic the run reports passes through here: its warnings, and the error it throws,
		// with their notes and fix-its. A `.safedi` file stores each location as its file and rank, never its line or
		// column, so a diagnostic about another module's declaration is located by reading that declaration's file again
		// (`DiagnosticLocator`), and prints its file without a line where the file cannot be read or has changed. Under
		// `--warnings-may-be-replayed-from-cache` no warning is located: Bazel replays a cached action's warnings, which
		// would print the lines of a file that has changed since.
		var locatorInputs: DiagnosticLocator.Inputs?
		do {
			var output = try await generateReadingStoredBlocksFirst(buildLog: buildLog, errorOfDiscardedRunThatReadStoredBlocks: &errorOfDiscardedRunThatReadStoredBlocks, locatorInputs: &locatorInputs)
			var locator = DiagnosticLocator(inputs: locatorInputs)
			output.warnings = warningsMayBeReplayedFromCache ? output.warnings : locator.locating(output.warnings)
			return output
		} catch {
			var locator = DiagnosticLocator(inputs: locatorInputs)
			throw locator.locating(error)
		}
	}

	/// See `generate(buildLog:)`: runs until one run returns or nothing is left to read another way. Each run that throws says what the next
	/// one reads (`RunReading`), for a reason that it takes from `ReasonToReadAnotherWay`, so a module runs at most once more than there are
	/// reasons, and once where its first run returns.
	/// What the last run that read a stored block threw goes to `errorOfDiscardedRunThatReadStoredBlocks`, which the output carries.
	private func generateReadingStoredBlocksFirst(buildLog: BuildLog, errorOfDiscardedRunThatReadStoredBlocks: inout (any Error)?, locatorInputs: inout DiagnosticLocator.Inputs?) async throws -> Output {
		// A module info carries the signatures of its module's seams without positions, which the code a run generates
		// never reads. An error can: one about a declaration inside another module's seam is located only where this run
		// reads that declaration from its module's own file. So a run that read a stored signature and then throws runs
		// again computing every signature, and throws what that run throws: a failing build pays for two runs, and every
		// other build reads the signatures. Warnings come from the inlined trees, which read no signature.
		// A run that read a module's projection in place of its file, which holds only the declarations other modules can
		// name, runs again reading the files where it needs more of such a module (`ModuleProjectionInsufficiency`), still
		// reading the stored blocks, and, like a run that read a stored block, where it or that second run throws anything
		// else, since an error can name a declaration only the file holds. Where the selection of the modules beneath needs more, the run
		// goes on with the files itself, with all it parsed and read (`moduleInfoFilesIncludingThoseBeneath`).
		// A run that can't fill a library's place only because its list lacks modules on the way runs again and reads those modules from the
		// copies that the listed files carry, as if the list named them. So the code is the one that a list of every module gives. Where that
		// run throws too, such a list doesn't help, and the error is the one of the app's own list.
		var reading = RunReading(storedBlocks: true, moduleProjections: moduleProjectionsBesideModuleInfo, modulesNotListed: false)
		var followsDiscardedRunThatReadProjections = false
		var gap: (error: any Error, moduleNamesToList: [String], readStoredBlocks: Bool)?
		var reasonsLeft = Set(ReasonToReadAnotherWay.allCases)
		// Every turn but the last takes a reason out of `reasonsLeft`, and nothing puts one back.
		while true {
			var readStoredSeamSignatures = false
			var readModuleProjections = false
			do {
				var output = try await generate(buildLog: buildLog, reading: reading, readStoredSeamSignatures: &readStoredSeamSignatures, readModuleProjections: &readModuleProjections, locatorInputs: &locatorInputs)
				output.errorOfDiscardedRunThatReadStoredBlocks = errorOfDiscardedRunThatReadStoredBlocks
				output.followsDiscardedRunThatReadProjections = followsDiscardedRunThatReadProjections
				if reading.modulesNotListed, let gap {
					output.warnings.insert(warning(ofModulesReadWithoutBeingListed: gap.moduleNamesToList), at: 0)
				}
				return output
			} catch {
				let readStoredBlocks = readStoredSeamSignatures || readModuleProjections
				let moduleNamesToList = (error as? any ErrorAtPlacesOfModulesNotListed)?.moduleNamesToListToFillPlaces ?? []
				if error is ModuleProjectionInsufficiency, reasonsLeft.remove(.projectionHoldsTooLittle) != nil {
					reading.moduleProjections = false
					followsDiscardedRunThatReadProjections = true
				} else if !moduleNamesToList.isEmpty, reasonsLeft.remove(.listLacksModules) != nil {
					gap = (error, moduleNamesToList, readStoredBlocks)
					reading.modulesNotListed = true
				} else if readStoredBlocks, reasonsLeft.remove(.errorAfterReadingStoredBlocks) != nil {
					errorOfDiscardedRunThatReadStoredBlocks = error
					GenerationWork.record(1, by: .generatingAgainWithoutStoredBlocks)
					reading.storedBlocks = false
					reading.moduleProjections = false
				} else if let gap, gap.readStoredBlocks, reasonsLeft.remove(.fullListDoesNotHelp) != nil {
					errorOfDiscardedRunThatReadStoredBlocks = gap.error
					GenerationWork.record(1, by: .generatingAgainWithoutStoredBlocks)
					reading = RunReading(storedBlocks: false, moduleProjections: false, modulesNotListed: false)
				} else if reading.modulesNotListed, let gap {
					throw gap.error
				} else {
					throw error
				}
			}
		}
	}

	/// Why `generate` runs again and reads the modules beneath its own another way. Each reason counts once.
	private enum ReasonToReadAnotherWay: CaseIterable {
		/// The run read a projection that holds less of its module than the run needs, so the next one reads the files.
		case projectionHoldsTooLittle
		/// The run can't fill a library's place only because its list lacks modules, so the next one reads those modules too.
		case listLacksModules
		/// The run read a stored block and threw, so the next one computes each block, and its error can name every declaration.
		case errorAfterReadingStoredBlocks
		/// The run that read the modules not listed threw as well, so the last one reads the app's own list and computes each block.
		case fullListDoesNotHelp
	}

	/// What a run of `generate` reads of the modules beneath its own.
	private struct RunReading {
		/// Whether it reads the seam signatures and public mock plans that module infos carry, which a run that doesn't computes.
		var storedBlocks: Bool
		/// Whether it reads the projections beside the files beneath, in place of the files.
		var moduleProjections: Bool
		/// Whether it reads the modules that its list lacks and that the listed files carry copies of, as if the list named them.
		var modulesNotListed: Bool
	}

	/// The warning of a run that read `moduleNames`, which its module doesn't list, to fill a library's place. It says why the module
	/// generates its code twice, and it's the only word of such a list: a library takes a second type that fits its place from a module that
	/// isn't listed, where a list of every module stops with an error that names both. It names its own module where the run knows the name,
	/// since it has no location, and Xcode shows it without the target it comes from.
	private func warning(ofModulesReadWithoutBeingListed moduleNames: [String]) -> SourceDiagnostic {
		let modules = "\(moduleNames.count == 1 ? "module" : "modules") \(moduleNames.map { "`\($0)`" }.joined(separator: ", "))"
		return SourceDiagnostic(
			severity: .warning,
			location: nil,
			message: "\(moduleName.map { "Module `\($0)`" } ?? "This module") doesn’t list \(modules), so SafeDI ran twice to fill a place on the way through \(moduleNames.count == 1 ? "it" : "them"). List every module beneath \(moduleName.map { "`\($0)`" } ?? "this one") among its SafeDI dependencies, as a module that declares a root does under Tuist and in a custom build.",
		)
	}

	/// See `generate(buildLog:)`. Reads what `reading` says; sets `readStoredSeamSignatures` once it reads a seam signature that a
	/// module info carries, and `readModuleProjections` once it reads a projection; and sets `locatorInputs` once it has
	/// read the module info files whose declarations its diagnostics can name.
	private func generate(buildLog: BuildLog, reading: RunReading, readStoredSeamSignatures: inout Bool, readModuleProjections: inout Bool, locatorInputs: inout DiagnosticLocator.Inputs?) async throws -> Output {
		if swiftSourcesFilePath == nil, include.isEmpty {
			throw ValidationError("Must provide 'swift-sources-file-path' or '--include'.")
		}
		let moduleInfoDestination = try moduleInfoDestination()
		if moduleTypesOutput != nil, moduleInfoDestination == nil {
			throw ValidationError("'--module-types-output' requires '--module-info-output': the index describes the module info file beside it.")
		}
		if moduleProjectionOutput != nil, moduleInfoDestination == nil || !moduleInfoViewsReferToModules {
			throw ValidationError("'--module-projection-output' requires '--module-info-output' and '--module-info-views-refer-to-modules': the projection describes the module info file beside it, whose stored checksum a reference to the module holds.")
		}

		// --combined-output is a single-file emission mode. The other
		// emission flags (--output-directory, --swift-manifest) are
		// per-file modes, and the manifest-per-file-paths aren't
		// needed (or meaningful) when the whole output is one file.
		if combinedOutput != nil, outputDirectory != nil || swiftManifest != nil {
			throw ValidationError("--combined-output is mutually exclusive with --output-directory and --swift-manifest. Use --combined-output alone for a single output file, or one of the others for per-file outputs.")
		}

		if splitCombinedOutputMocks {
			guard let combinedOutput else {
				throw ValidationError("--split-combined-output-mocks requires --combined-output.")
			}
			guard combinedOutput.hasSuffix(".swift") else {
				throw ValidationError("--split-combined-output-mocks requires a '--combined-output' path that ends in `.swift`, which the mock files’ names are made from.")
			}
		}

		// The conditions the compiler receives, when the build system expanded them into this command's
		// arguments. They replace rather than add to the conditions supplied on the command line and
		// through the manifest, which a build tool plugin collects before the build and which can name
		// conditions the compiler does not define: Xcode hands plugins a package's debug-configuration
		// defines in Release too.
		let buildSettingConditions = try BuildSettingCompilationConditions.conditions(
			activeCompilationConditions: buildSettingActiveCompilationConditions,
			otherSwiftFlags: buildSettingOtherSwiftFlags,
		)

		// When --output-directory is provided without --swift-manifest, run an
		// inline scan to discover roots/mocks and build the manifest automatically.
		var resolvedSwiftManifest = swiftManifest
		// How the project spells its files, resolved once per run.
		var scannedProjectFilePaths: ProjectFilePaths?
		if resolvedSwiftManifest == nil, let outputDirectory {
			guard let swiftSourcesFilePath else {
				throw ValidationError("--output-directory requires 'swift-sources-file-path'.")
			}
			let manifestPath = (outputDirectory as NSString).appendingPathComponent("SafeDIManifest.json")
			// safedi-source-rule: allow outsideRead — the working directory as a fallback project root, before the module is assembled, which every run makes again, one the generate skip admits included; the digest covers the working directory and the project root (`GenerateSkip.Digest.Entry.workingDirectory`, `projectRoot`).
			let projectFilePaths = ProjectFilePaths(projectRoot: projectRoot ?? FileManager.default.currentDirectoryPath)
			scannedProjectFilePaths = projectFilePaths
			try await performScan(
				inputSourcesFile: swiftSourcesFilePath,
				projectFilePaths: projectFilePaths,
				outputDirectory: outputDirectory,
				manifestFile: manifestPath,
				mockScopedFiles: mockScopedFiles,
				activeCompilationConditions: buildSettingConditions ?? Set(activeCompilationConditions),
				keepsTypeDeclarationsOtherModulesCanName: writesModuleInfoWithoutTargetGraph,
			)
			resolvedSwiftManifest = manifestPath
		}
		// safedi-source-rule: allow outsideRead — the manifest, before the module is assembled, which every run makes again, one the generate skip admits included; the digest covers these bytes (`GenerateSkip.Digest.Entry.manifest`).
		let manifestBytes = try resolvedSwiftManifest.map { try Data(contentsOf: $0.asFileURL) }
		let manifest: SafeDIToolManifest? = try manifestBytes.map { try JSONDecoder().decode(SafeDIToolManifest.self, from: $0) }
		if let manifest {
			try Self.validateEachOutputIsWrittenOnce(by: manifest)
		}
		// Uses SafeDI 3.0 removes, which still work. Reported first, since they concern the command rather than a file.
		var deprecationWarnings = [SourceDiagnostic]()
		if !additionalImportedModules.isEmpty {
			deprecationWarnings.append(Self.additionalImportedModulesDeprecationWarning(modules: additionalImportedModules))
		}
		if let swiftManifest, manifest?.lacksFieldsScanAlwaysWrites == true {
			deprecationWarnings.append(Self.handWrittenManifestDeprecationWarning(manifestPath: swiftManifest))
		}

		// A manifest without a project root, which only a hand-written manifest lacks, names files as written.
		let projectFilePaths = scannedProjectFilePaths ?? manifest?.projectRoot.map(ProjectFilePaths.init(projectRoot:))
		let buildSystemFilePaths = BuildSystemFilePaths(
			projectFilePaths: projectFilePaths,
			compilerReceivesInputPathsUnchanged: compilerReceivesInputPathsUnchanged,
		)
		buildLog.buildSystemFilePaths = buildSystemFilePaths
		let inputFiles = try await findGenerateSwiftFiles()
		let inputFilePaths = inputFiles.filePaths
		let suppliedCompilationConditions = buildSettingConditions
			?? Set(activeCompilationConditions).union(manifest?.activeCompilationConditions ?? [])

		// Paths are compared as scan compared them: inputs relative to the manifest's project root, or else to the
		// working directory. Without a project root, paths compare as the working directory spells them.
		// safedi-source-rule: allow outsideRead — the working directory as a fallback project root, before the module is assembled, which every run makes again, one the generate skip admits included; the digest covers the working directory and the project root (`GenerateSkip.Digest.Entry.workingDirectory`, `projectRoot`).
		let comparisonFilePaths = projectFilePaths ?? ProjectFilePaths(projectRoot: FileManager.default.currentDirectoryPath)
		// Each set is spelled at most once per run, since spelling a path for comparison costs far more than comparing it,
		// and the inputs only when a reader needs them.
		lazy var inputProjectFilePaths = inputFiles.projectFilePaths(comparedBy: comparisonFilePaths)
		let ownProjectFilePaths = Self.ownProjectFilePaths(manifest: manifest, inputProjectFilePaths: inputProjectFilePaths, comparisonFilePaths: comparisonFilePaths)

		let listedModuleInfoPaths = try moduleInfoPaths(listedIn: dependentModuleInfoFilePath)
		let (unresolvedListedModuleInfoFiles, parsed) = try await (
			loadSafeDIModuleInfo(at: listedModuleInfoPaths),
			parsedModule(
				inputFilePaths: inputFilePaths,
				manifestPath: resolvedSwiftManifest,
				manifest: manifest,
				projectFilePaths: projectFilePaths,
				ownProjectFilePaths: ownProjectFilePaths,
				comparisonFilePaths: comparisonFilePaths,
				activeCompilationConditions: suppliedCompilationConditions,
			),
		)
		let listedModuleInfoFiles = unresolvedListedModuleInfoFiles
		// A projection holds only what other modules can name, which is all a run of another module reads, but for two
		// readers decided here: a run that names no module counts every declaration a view carries as one a bare name can
		// mean (`DependencyTreeGenerator.declaredTypeNames`), and a module whose own files spell an import's level spells
		// each generated import's level from every module that declares a type it names (`GeneratedImportAccess`).
		let referenceResolver = ModuleReferenceResolver(
			transitiveModuleInfoListPath: transitiveModuleInfoFilePath,
			readsProjections: reading.moduleProjections
				&& moduleName != nil
				&& !(parsed.module.moduleInfo.imports + parsed.module.moduleInfo.mockImports).contains { $0.accessLevel != nil }
				// Every library above one that leaves a place open would open each projection beneath it and then each file, so a
				// run that a listed file tells it needs the files opens no projection.
				&& !ModulesBeneathSelection.reachesSeamBeneathThatTakesABuilder(ownModule: parsed.module.moduleInfo, listedFiles: listedModuleInfoFiles.map(\.file)),
		)
		let listedReferences = try await referenceResolver.resolvingReferences(in: listedModuleInfoFiles)
		readModuleProjections = listedReferences.readsProjection
		// A reserved name is a mistake in the module's own files whatever its trees hold, so it is reported before any is
		// built. A module that depends on this one never reads these declarations, so only this run reports them.
		let reservedTypeNameDeclarations = parsed.module.reservedTypeNameDeclarations
		guard reservedTypeNameDeclarations.isEmpty else {
			throw ReservedTypeNameError(sourceDiagnostics: SourceDiagnostic.joiningInSourceOrder(reservedTypeNameDeclarations.map { declaration in
				[SourceDiagnostic(
					severity: .error,
					location: declaration.location,
					message: ReservedName.reservedTypeNameMessage(typeName: declaration.typeName, prefix: declaration.prefix),
				)]
			}))
		}
		let initialModule = parsed.module.moduleInfo
		let initialModuleIsFromCache = parsed.isFromCache
		let sourceConfiguration = parsed.module.configuration
		let evaluator = parsed.module.conditionalCompilationEvaluator
		// Derived from the configuration rather than from how this run parsed, so a module loaded from
		// scan's cache warns too. Only `generate` warns, so a build that runs `scan` first warns once.
		let warnings = deprecationWarnings
			+ [sourceConfiguration?.placementWarning].compactMap(\.self)
			// Judged at the paths the module's additional files were found at: as scan resolved them when the module
			// comes from scan's cache, and as this run resolved them otherwise.
			+ (sourceConfiguration?.unreadableAdditionalDirectoryWarnings(for: parsed.module.additionalDirectories) ?? [])

		let resolvedAdditionalImportedModules: [String] = if let sourceConfiguration {
			additionalImportedModules + sourceConfiguration.additionalImportedModules
		} else {
			additionalImportedModules
		}

		// If the source configuration specifies additional directories to include,
		// find and parse swift files in those directories and merge with initial
		// results. Skipped when the initial module came from scan's cache —
		// scan already merged the additional directories into the cached
		// ModuleInfo, so re-parsing would be wasted work.
		let parsedModuleInfo: ModuleInfo
		if !initialModuleIsFromCache,
		   let sourceConfiguration,
		   !sourceConfiguration.additionalDirectoriesToInclude.isEmpty
		{
			// Each additional file is named as scan names it in the manifest, so the manifest lists the roots it
			// declares; without a project root, files are named as found.
			let additionalFileScans = try await parseAdditionalDirectoryFiles(
				Set(findSwiftFiles(inDirectories: sourceConfiguration.additionalDirectoriesToInclude).map(comparisonFilePaths.projectFilePath(of:))),
				excludingInputFilesAt: inputProjectFilePaths,
				namedBy: projectFilePaths,
				conditionalCompilation: evaluator,
				// The proof reads a declaration of another module's file only where a mention names it.
				keepingDeclarationsOfTypesNamed: KeptPlainTypeNames(mentioning: mentionedTypeNames(of: initialModule.instantiables)),
			)
			parsedModuleInfo = initialModule.including(ModuleInfo(additionalFileScans.map(\.fileScan)))
		} else {
			parsedModuleInfo = initialModule
		}
		var dependentModuleInfoFiles: [(file: ModuleInfoFile, path: String)]
		let references: ResolvedModuleReferences
		let pathsBeneathOpened: [String]
		do {
			(dependentModuleInfoFiles, references, pathsBeneathOpened) = try await moduleInfoFilesIncludingThoseBeneath(
				listedFiles: listedModuleInfoFiles,
				listedReferences: listedReferences,
				listedPaths: listedModuleInfoPaths,
				ownModule: parsedModuleInfo,
				referenceResolver: referenceResolver,
			)
			readModuleProjections = readModuleProjections || references.readsProjection
		} catch is ModuleProjectionInsufficiency {
			// Only the references are resolved again: the module’s sources, the listed files and the heads of the files beneath
			// stay as they were read.
			// Whatever the run throws from here on is what a run that reads the files throws.
			readModuleProjections = false
			await referenceResolver.readFilesWhole()
			(dependentModuleInfoFiles, references, pathsBeneathOpened) = try await moduleInfoFilesIncludingThoseBeneath(
				listedFiles: listedModuleInfoFiles,
				listedReferences: referenceResolver.resolvingReferences(in: listedModuleInfoFiles),
				listedPaths: listedModuleInfoPaths,
				ownModule: parsedModuleInfo,
				referenceResolver: referenceResolver,
			)
		}
		let filesOfModulesNotListed = if reading.modulesNotListed {
			try MergedModuleInfoView(
				directModules: dependentModuleInfoFiles,
				ownModuleDeclaresSeamOrPublicMock: false,
				references: references,
			).filesOfModulesNotListed
		} else {
			[(file: ModuleInfoFile, path: String)]()
		}
		dependentModuleInfoFiles += filesOfModulesNotListed
		locatorInputs = DiagnosticLocator.Inputs(moduleInfoFiles: dependentModuleInfoFiles.map(\.file), evaluator: evaluator, inputFilePaths: inputFilePaths)
		// Each declaration with the module that declares its file, as the build system tells this run, if it does. The
		// modules whose module info this run reads are ones this module depends on, directly as the build system lists
		// them or beneath those for what its trees need, named as each file records its module, however this run learns
		// which module its own files belong to.
		let membership = try moduleMembership(
			// Only a run with a manifest, which each of the SafeDIGenerator plugin's runs is, reads a target graph.
			targetGraphInputSourcesFilePath: resolvedSwiftManifest != nil ? swiftSourcesFilePath : nil,
			inputProjectFilePaths: inputProjectFilePaths,
			comparisonFilePaths: comparisonFilePaths,
		)
		// A module given twice, at two paths, is read once: the merged view below rejects two files of one module whose
		// declarations differ.
		var readModuleNames = Set<String>()
		let dependentModuleInfo = dependentModuleInfoFiles
			.filter { readModuleNames.insert($0.file.moduleName).inserted }
			.map(\.file.module)
		let module = parsedModuleInfo.declared(
			by: membership,
			dependingOn: dependentModuleInfoFiles.map(\.file.moduleName),
		)
		let inputs = GenerationInputs(
			module: module,
			dependentModuleInfoFiles: dependentModuleInfoFiles,
			dependentModuleInfo: dependentModuleInfo,
			references: references,
			pathsBeneathOpened: pathsBeneathOpened,
			listedModuleInfoFiles: listedModuleInfoFiles + filesOfModulesNotListed,
			listedModuleInfoPaths: listedModuleInfoPaths,
			referenceResolver: referenceResolver,
			membership: membership,
			manifest: manifest,
			manifestBytes: manifestBytes,
			moduleInfoDestination: moduleInfoDestination,
			projectFilePaths: projectFilePaths,
			comparisonFilePaths: comparisonFilePaths,
			inputFilePaths: inputFilePaths,
			ownProjectFilePaths: ownProjectFilePaths,
			sourceConfiguration: sourceConfiguration,
			evaluator: evaluator,
			resolvedAdditionalImportedModules: resolvedAdditionalImportedModules,
			warnings: warnings,
			readsScanCache: initialModuleIsFromCache,
		)
		guard let resolvedSwiftManifest, GenerateSkip.isAdmitted(by: self, manifest: manifest), let toolIdentity = GenerateSkip.settings?.toolIdentity else {
			return try await generate(from: inputs, ownFilesReadLog: nil, readsStoredSeamSignatures: reading.storedBlocks, readStoredSeamSignatures: &readStoredSeamSignatures)
		}
		let recordPath = GenerateSkip.recordPath(forManifestPath: resolvedSwiftManifest)
		let digest = GenerateSkip.Digest(of: inputs, command: self, toolIdentity: toolIdentity)
		if let record = GenerateSkip.Record(atPath: recordPath), record.describesOutputsOfRun(withDigest: digest) {
			var output = Output(
				warnings: inputs.warnings + record.warnings,
				module: inputs.module,
				seamSignaturesWrittenToModuleInfo: nil,
				publicMockPlansWrittenToModuleInfo: nil,
				readsScanCache: inputs.readsScanCache,
				dependentModuleNames: [],
				builtValues: [],
			)
			output.skippedGeneration = true
			return output
		}
		// A run that fails, or is stopped, from here on leaves no record, so the run after it generates.
		GenerateSkip.Record.remove(atPath: recordPath)
		let ownFilesReadLog = GenerateSkip.OwnFilesReadLog()
		let output = try await generate(from: inputs, ownFilesReadLog: ownFilesReadLog, readsStoredSeamSignatures: reading.storedBlocks, readStoredSeamSignatures: &readStoredSeamSignatures)
		if let writtenOutputs = output.writtenOutputs {
			// Written last, once every output is.
			await GenerateSkip.Record(
				digest: digest.checksum,
				outputs: writtenOutputs,
				warnings: Array(output.warnings.dropFirst(inputs.warnings.count)),
				ownFilesRead: ownFilesReadLog.read,
			).write(toPath: recordPath)
		}
		return output
	}

	/// See `generate(buildLog:)`: every step after the module is assembled, which reads of the run before it only `inputs`,
	/// beside the command’s options.
	/// - Parameter ownFilesReadLog: Learns what the run reads of its module's own files, for a run the skip admits.
	private func generate(from inputs: GenerationInputs, ownFilesReadLog: GenerateSkip.OwnFilesReadLog?, readsStoredSeamSignatures: Bool, readStoredSeamSignatures: inout Bool) async throws -> Output {
		let module = inputs.module
		let dependentModuleInfoFiles = inputs.dependentModuleInfoFiles
		let dependentModuleInfo = inputs.dependentModuleInfo
		let references = inputs.references
		let pathsBeneathOpened = inputs.pathsBeneathOpened
		let listedModuleInfoFiles = inputs.listedModuleInfoFiles
		let listedModuleInfoPaths = inputs.listedModuleInfoPaths
		let referenceResolver = inputs.referenceResolver
		let membership = inputs.membership
		let manifest = inputs.manifest
		let moduleInfoDestination = inputs.moduleInfoDestination
		let projectFilePaths = inputs.projectFilePaths
		let comparisonFilePaths = inputs.comparisonFilePaths
		let inputFilePaths = inputs.inputFilePaths
		let ownProjectFilePaths = inputs.ownProjectFilePaths
		let sourceConfiguration = inputs.sourceConfiguration
		let evaluator = inputs.evaluator
		let resolvedAdditionalImportedModules = inputs.resolvedAdditionalImportedModules
		var warnings = inputs.warnings
		let initialModuleIsFromCache = inputs.readsScanCache
		// The modules the given module info files describe, and the modules their views carry, each once.
		let moduleInfoView = try MergedModuleInfoView(
			directModules: dependentModuleInfoFiles,
			ownModuleDeclaresSeamOrPublicMock: module.instantiables.contains { $0.generatesDependencyTree || $0.generateMock == .public },
			viewsReferToModules: moduleInfoViewsReferToModules,
			references: references,
		)

		// The modules each module of the module infos this run reads depends on directly, which that module's run read:
		// the module graph the views carry, which names every module of the closure once.
		let dependencyModuleNamesByModuleName = moduleInfoView.identitiesByModuleName.mapValues(\.dependencyModuleNames)

		// Each module's instantiables are already ordered by `parseSwiftFiles`, so the
		// combined order depends only on the caller's dependent-module list.
		let plainTypeDeclarationsReadByThisRun = dependentModuleInfo.flatMap(\.plainTypeDeclarations) + module.plainTypeDeclarations
		let unnormalizedInstantiablesReadByThisRun = dependentModuleInfo.flatMap(\.instantiables) + module.instantiables
		let ownModuleIdentity = ModuleIdentity(moduleName: module.moduleName, packageName: module.packageName)
		func modulesRead(byRunOfModuleNamed moduleName: String) -> TypeAccessProof.ModuleReach.ModulesRead {
			Self.modulesRead(byRunOfModuleNamed: moduleName, dependencyModuleNamesByModuleName: dependencyModuleNamesByModuleName, membership: membership)
		}
		let normalizedInstantiables = distinguishingTypesUnnameable(
			from: ownModuleIdentity,
			among: normalizingInstantiableTypes(
				of: unnormalizedInstantiablesReadByThisRun,
				plainTypeDeclarations: plainTypeDeclarationsReadByThisRun,
				reach: TypeAccessProof.ModuleReach(
					viewer: ownModuleIdentity,
					instantiables: unnormalizedInstantiablesReadByThisRun,
					plainTypeDeclarations: plainTypeDeclarationsReadByThisRun,
					modulesReadByRunOfModule: modulesRead(byRunOfModuleNamed:),
				),
			),
			plainTypeDeclarations: plainTypeDeclarationsReadByThisRun,
			modulesRead: modulesRead(byRunOfModuleNamed:),
		)
		let additionalImportStatements = resolvedAdditionalImportedModules.map { ImportStatement(moduleName: $0) }
		let listedModuleNames = Set(listedModuleInfoFiles.map(\.file.moduleName))
		let moduleNamesReadFromBeneath = dependentModuleInfoFiles.map(\.file.moduleName).filter { !listedModuleNames.contains($0) }
		// Generated code names the types of a module read from beneath, and the files that import that module can be in a
		// module no tree needs, which this run does not read. Where a file the run reads imports the module, the import
		// stays that file's, as for a listed module: a plain import beside it would replace an `@_spi` import in the header.
		func importingModulesReadFromBeneath(_ importStatements: [ImportStatement]) -> [ImportStatement] {
			let importedModuleNames = Set(importStatements.map(\.moduleName))
			return importStatements + moduleNamesReadFromBeneath
				.filter { !importedModuleNames.contains($0) }
				.map { ImportStatement(moduleName: $0) }
		}
		let typeDescriptionToFulfillingInstantiableMap = try resolveSafeDIFulfilledTypes(instantiables: normalizedInstantiables)
		// Generated code never imports the module it compiles in, which the compiler warns at: a file read from a module
		// above this one, through `additionalDirectoriesToInclude`, can import it. The `.safedi` keeps every import,
		// since a module that reads it imports this one rightly. A run that names no module keeps the import, so a target
		// the Xcode project plugin builds that reads such a file gets the compiler's "ignoring import" warning in generated
		// code, as in 2.2.0: a warning SafeDI could foresee, accepted by ruling for a shape no adopter has, and stated in
		// the Manual's "Limits of the Xcode project plugin".
		func importingOtherModules(_ importStatements: [ImportStatement]) -> [ImportStatement] {
			importStatements.filter { $0.moduleName != module.moduleName }
		}
		// The seams this run generates are those its own files declare; a seam another module declares is called
		// with the signature that module computed, from the declarations it saw. Which files are the module's own is
		// found only when a seam or a public mock exists, since a public mock another module declares is called with
		// the signature that module computed too: without the build system's word, finding them normalizes the path of
		// every declaration, which a project without either must not pay for, and nothing consults the set for any other
		// declaration.
		let ownFilePaths: Set<String> = if normalizedInstantiables.contains(where: { $0.generatesDependencyTree || $0.generateMock == .public }) {
			Set(ownFilePaths(of: module, membership: membership, ownProjectFilePaths: ownProjectFilePaths, comparisonFilePaths: comparisonFilePaths))
		} else {
			[]
		}
		let seamResolution = try seamResolution(
			normalizedInstantiables: normalizedInstantiables,
			ownFilePaths: ownFilePaths,
			module: module,
			configuration: sourceConfiguration,
			dependentModuleInfo: dependentModuleInfo,
			moduleInfoView: moduleInfoView,
			membership: membership,
			readsStoredSeamSignatures: readsStoredSeamSignatures,
		)
		readStoredSeamSignatures = seamResolution.readsStoredSignature
		// A module's generated code names the types the seams and public mocks it calls name, which the modules the views
		// carry declare: it imports what their files import, as it imports what the files of the modules it was given do.
		let viewOnlyDeclarations = moduleInfoView.viewOnlyDeclarations
		// What the rest of the run needs of the module info it read, taken here, so that no later use keeps the decoded
		// files, their merged view or the dependent modules' declarations as read alive while the trees are validated,
		// which holds the run's peak memory: about 5 KB per type read. The generator keeps what it needs of them.
		let moduleInfoViewToWrite = moduleInfoView.view
		let dependentModuleNames = dependentModuleInfo.map(\.moduleName)
		let filesWithUnexpectedNodes = dependentModuleInfo.compactMap(\.filesWithUnexpectedNodes).flatMap(\.self) + (module.filesWithUnexpectedNodes ?? [])
		let instantiableTypeNamesInAnyClause = Set(dependentModuleInfo.flatMap(\.instantiableTypeNamesInAnyClause) + module.instantiableTypeNamesInAnyClause)
		// The files the run's declarations record, whose answers the run's trees ask for once per construction.
		let isOwnFile = Self.isOwnFile(
			ownProjectFilePaths: ownProjectFilePaths,
			comparisonFilePaths: comparisonFilePaths,
			answeringOnceEach: typeDescriptionToFulfillingInstantiableMap.values.flatMap { [$0.sourceFilePath, $0.mockDeclarationLocation?.filePath] }.compactMap(\.self),
		)
		// Under the target graph a module’s dependencies tell of every module that it can import, and the files the run reads
		// belong to several modules. Otherwise only the imports tell of a module that doesn’t run SafeDI.
		let importStatementsOfModule: (@Sendable (_ moduleName: String) -> [ImportStatement])?
		if let moduleName = module.moduleName, membership?.dependencyModuleNames(ofModuleNamed: moduleName) == nil {
			var importStatementsByModuleName = [moduleName: module.imports + module.mockImports]
			for moduleInfo in dependentModuleInfo {
				if let moduleName = moduleInfo.moduleName {
					importStatementsByModuleName[moduleName] = moduleInfo.imports + moduleInfo.mockImports
				}
			}
			for viewed in viewOnlyDeclarations {
				importStatementsByModuleName[viewed.moduleName] = viewed.imports + viewed.mockImports
			}
			importStatementsOfModule = { [importStatementsByModuleName] moduleName in
				importStatementsByModuleName[moduleName, default: []]
			}
		} else {
			importStatementsOfModule = nil
		}
		func makeGenerator(seams: SeamResolution) -> DependencyTreeGenerator {
			DependencyTreeGenerator(
				importStatements: importingOtherModules(importingModulesReadFromBeneath(dependentModuleInfo.flatMap(\.imports) + viewOnlyDeclarations.flatMap(\.imports) + additionalImportStatements + module.imports)),
				// A dependent module's mock-only declarations reach this module's mocks, so its mock imports do too.
				mockImportStatements: importingOtherModules(importingModulesReadFromBeneath(dependentModuleInfo.flatMap(\.mockImports) + viewOnlyDeclarations.flatMap(\.mockImports) + additionalImportStatements + module.mockImports)),
				typeDescriptionToFulfillingInstantiableMap: typeDescriptionToFulfillingInstantiableMap,
				compilesGeneratedMocks: evaluator.compilesGeneratedMocks,
				emittingModule: DependencyTreeGenerator.EmittingModule(
					identity: ModuleIdentity(moduleName: module.moduleName, packageName: module.packageName),
					isOwnFile: isOwnFile,
					// A declaration records its file as this run named it: relative to the project root, or else to the
					// working directory, or absolute. Another module's file can also be read where `DiagnosticLocator` reads it,
					// under the directory this run's inputs resolve under, as in a sandboxed Bazel action.
					isReadableFile: { [inputFilePaths] filePath in
						// safedi-source-rule: allow outsideRead — decides only where an error points, for a declaration in a file another module owns; a run that throws leaves no generate record.
						FileManager.default.isReadableFile(atPath: comparisonFilePaths.projectFilePath(of: filePath).path)
							|| DiagnosticLocator.isReadable(underResolvedRootOfAnyOf: inputFilePaths, recordedPath: filePath)
					},
					additionalMocksToGenerateLocation: sourceConfiguration?.declarationLocation,
					modulesReadByRunOfModule: { [membership] moduleName in
						Self.modulesRead(byRunOfModuleNamed: moduleName, dependencyModuleNamesByModuleName: dependencyModuleNamesByModuleName, membership: membership)
					},
					importStatementsOfModule: importStatementsOfModule,
				),
				seams: seams,
				plainTypeDeclarations: dependentModuleInfo.flatMap(\.plainTypeDeclarations) + module.plainTypeDeclarations,
				// The levels the module's own files spell apart from those of its dependencies' files: under the SwiftPM plugin,
				// the module's files include those of the modules it depends on, whose levels say nothing of its own imports.
				writtenImportAccessLevels: GeneratedImportAccess.WrittenLevels(
					ownImportStatements: module.imports + module.mockImports,
					importStatements: dependentModuleInfo.map { (moduleName: $0.moduleName, importStatements: $0.imports + $0.mockImports) }
						+ viewOnlyDeclarations.map { (moduleName: $0.moduleName, importStatements: $0.imports + $0.mockImports) }
						// Under the plugin's target graph the module's files include its dependencies', of several modules.
						+ [(moduleName: nil, importStatements: module.imports + module.mockImports)],
					isOwnFile: isOwnFile,
				),
				unreadImports: unreadImports(
					membership: membership,
					dependentModuleInfo: dependentModuleInfo,
					isOwnFile: isOwnFile,
					comparisonFilePaths: comparisonFilePaths,
					conditionalCompilation: evaluator,
				),
				readOwnFiles: Self.ownFilesReader(ownProjectFilePaths: ownProjectFilePaths, conditionalCompilation: evaluator, log: ownFilesReadLog),
				viewInstantiablesByModuleName: Dictionary(grouping: viewOnlyDeclarations, by: \.moduleName).mapValues { $0.flatMap(\.instantiables) },
				viewPlainTypeDeclarations: viewOnlyDeclarations.flatMap(\.plainTypeDeclarations),
				viewDeclaringModules: Self.viewDeclaringModules(of: viewOnlyDeclarations, in: moduleInfoView),
			)
		}
		let generator = makeGenerator(seams: seamResolution)

		// The DOT graph, drawn by the call of `generate(_:)` that generates the module's code when the run asks for one.
		var dotGraph: String?
		// Every file the run writes one per output, with a checksum of its bytes, where the skip admits the run.
		var writtenOutputs: [GenerateSkip.WrittenOutput]?
		// The signatures of the seams the module generates, from that same call, which its module info carries.
		var storedSeamSignatures = [StoredSeamSignature]()
		var storedBodySteps: StoredBodySteps?
		var typesOfCalledSeamsTakingABuilder = [TypeDescription]()
		var storedPublicMockPlans = [StoredPublicMockPlan]()
		if manifest != nil || combinedOutput != nil {
			if !filesWithUnexpectedNodes.isEmpty {
				// Write `#error(…)` instead of generated Swift so the
				// build surfaces the parse failure at the compile step.
				let errorContent = """
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				#error(\"""
				SafeDI could not generate code because these files have syntax errors. Fix them and build again:
					\(filesWithUnexpectedNodes.joined(separator: "\n\t"))
				\""")
				"""
				if let combinedOutput {
					// Every combined output, so that none keeps the code of an earlier build.
					for outputPath in [combinedOutput] + combinedOutputMockFilePaths(combinedOutput: combinedOutput) {
						try errorContent.write(toPath: outputPath)
					}
				} else if let manifest {
					// Every planned output, so that none is missing or keeps the code of an earlier build.
					for outputFilePath in (manifest.dependencyTreeGeneration + manifest.mockGeneration).map(\.outputFilePath) + [manifest.mockConfigurationOutputFilePath].compactMap(\.self) {
						try errorContent.write(toPath: outputFilePath)
					}
				}
			} else {
				// Every generated file asserts how `#if` conditions were evaluated, so a build
				// whose compiler disagrees fails here with a message naming the condition.
				let compileTimeAssertions = ConditionalCompilationDecision.compileTimeAssertions(for: module.conditionalCompilationDecisions)

				// The additional mocks that get a file. `scan` lists those of every configuration in every
				// clause, and this run generates the ones the configuration these conditions select lists.
				let listedAdditionalMocksToGenerate = manifest?.additionalMocksToGenerate ?? sourceConfiguration?.additionalMocksToGenerate ?? []
				// The checks of what the manifest and the configuration list, which read no tree: run before the trees are
				// built, so that the mocks are generated with the list they settle, and reported only once the trees are
				// known to generate, as an error in a tree comes first.
				let listChecks = Result { () throws -> (additionalMocksToGenerate: [String], dependencyTreeDestinationsBySource: [String: URL]) in
					var additionalMocksToGenerate = listedAdditionalMocksToGenerate

					// `scan` lists a file for every root and mock that any clause of any `#if` block declares, so
					// every declaration found here has its file unless its source changed since `scan` ran or a
					// hand-written manifest omits it. Validate before writing any output (manifest mode only).
					// Combined mode has no manifest to validate against.
					if let manifest {
						let manifestInputPaths = Set(manifest.dependencyTreeGeneration.map(\.inputFilePath))
						if let sourceFilePath = Set(module.instantiables.filter(\.isRoot).compactMap(\.sourceFilePath)).subtracting(manifestInputPaths).min() {
							throw ManifestError.rootNotInManifest(sourceFilePath: sourceFilePath)
						}
						// A seam gets a file in the module that declares it, as `scan` plans one for the module's own files.
						// The first in declaration order, as the mock check chooses, never by type name.
						if let seam = module.instantiables
							.first(where: { $0.generatesDependencyTree && $0.sourceFilePath.map { ownFilePaths.contains($0) && !manifestInputPaths.contains($0) } == true }),
							let sourceFilePath = seam.sourceFilePath
						{
							throw ManifestError.dependencyTreeTypeNotInManifest(typeName: seam.concreteInstantiable.asSource, sourceFilePath: sourceFilePath)
						}
						if let mockScopedFilePaths = manifest.mockScopedFilePaths {
							// Paths are compared as scan wrote them, since this parse may name files as the CSV does.
							// Normalizing a path is far costlier than the comparisons, and this runs over every
							// mock-generating type in every module the target depends on, so a path is normalized
							// only when it could matter: normalizing never changes a file name, and naming a path
							// already written as scan writes it returns it unchanged.
							let manifestMockInputPaths = Set(manifest.mockGeneration.map(\.inputFilePath))
							// Only a module file sharing its name with a configuration's file, or with a mock-generating
							// declaration's file the manifest does not list by this parse's name, needs matching.
							let matchedSourceFilePaths = module.instantiables.filter(\.generatesMock).compactMap(\.sourceFilePath).filter { !manifestMockInputPaths.contains($0) }
								+ module.configurations.compactMap(\.sourceFilePath)
							let matchedFileNames = Set(matchedSourceFilePaths.map { ($0 as NSString).lastPathComponent })
							let candidateMockScopedFilePaths = mockScopedFilePaths.filter { matchedFileNames.contains(($0 as NSString).lastPathComponent) }
							let candidateFileNames = Set(candidateMockScopedFilePaths.map { ($0 as NSString).lastPathComponent })
							// The manifest's name for a module file, matched by its comparable path, or for a manifest
							// without a project root, as written.
							let mockScopedManifestPath: (String) -> String?
							if let projectFilePaths {
								// The name found here is compared as written with configurationFilePaths and mockGeneration,
								// so a file listed under two spellings has no one name to compare.
								let mockScopedManifestPathsByFilePath = try Dictionary(
									candidateMockScopedFilePaths.map { (projectFilePaths.projectFilePath(of: $0), $0) },
									uniquingKeysWith: { firstSpelling, secondSpelling in
										guard firstSpelling == secondSpelling else {
											throw ManifestError.mockScopedFileListedUnderTwoSpellings(firstSpelling: min(firstSpelling, secondSpelling), secondSpelling: max(firstSpelling, secondSpelling))
										}
										return firstSpelling
									},
								)
								mockScopedManifestPath = { sourceFilePath in
									mockScopedManifestPathsByFilePath[projectFilePaths.projectFilePath(of: sourceFilePath)]
								}
							} else {
								let mockScopedFilePathSet = Set(candidateMockScopedFilePaths)
								mockScopedManifestPath = { sourceFilePath in
									mockScopedFilePathSet.contains(sourceFilePath) ? sourceFilePath : nil
								}
							}
							func mockScopedFilePath(resolving sourceFilePath: String) -> String? {
								guard candidateFileNames.contains((sourceFilePath as NSString).lastPathComponent) else { return nil }
								return mockScopedManifestPath(sourceFilePath)
							}
							for instantiable in module.instantiables where instantiable.generatesMock {
								if let sourceFilePath = instantiable.sourceFilePath,
								   !manifestMockInputPaths.contains(sourceFilePath),
								   let mockScopedFilePath = mockScopedFilePath(resolving: sourceFilePath),
								   !manifestMockInputPaths.contains(mockScopedFilePath)
								{
									throw ManifestError.mockNotInManifest(typeName: instantiable.concreteInstantiable.asSource, sourceFilePath: mockScopedFilePath)
								}
							}
							let configurationFilePaths = Set(module.configurations.compactMap(\.sourceFilePath).compactMap(mockScopedFilePath(resolving:)))
							if let sourceFilePath = configurationFilePaths.subtracting(manifest.configurationFilePaths).min() {
								throw ManifestError.configurationNotInManifest(sourceFilePath: sourceFilePath)
							}
							// Only the mocks the selected configuration lists are generated; the files of the others
							// are written without code.
							let configuredAdditionalMocksToGenerate = sourceConfiguration?.additionalMocksToGenerate ?? []
							if let typeName = Set(configuredAdditionalMocksToGenerate).subtracting(manifest.additionalMocksToGenerate).min() {
								throw ManifestError.additionalMockNotInManifest(typeName: typeName)
							}
							additionalMocksToGenerate = configuredAdditionalMocksToGenerate
						}
					}
					// Only the configuration these conditions select is judged: `scan` lists the mocks of every
					// configuration, and those of the others are written without code. So is the mock of a listed
					// type that is declared only in clauses these conditions leave inactive.
					try sourceConfiguration?.validateAdditionalMocksToGenerate(
						fulfilledBy: typeDescriptionToFulfillingInstantiableMap,
						orDeclaredAmong: instantiableTypeNamesInAnyClause,
					)
					// A type whose only declaration is `mockOnly` has its mock already: the hand-written one.
					try sourceConfiguration?.validateAdditionalMocksToGenerate(namingMockOnlyDeclarationsIn: typeDescriptionToFulfillingInstantiableMap)
					// A type another module generates a public mock for is called there, never generated here.
					try sourceConfiguration?.validateAdditionalMocksToGenerate(
						namingPublicMocksOf: typeDescriptionToFulfillingInstantiableMap.values.filter { instantiable in
							instantiable.generateMock == .public && instantiable.moduleName != nil && instantiable.moduleName != module.moduleName
						},
					)

					// A manifest's dependency-tree file of each input file.
					var dependencyTreeDestinationsBySource = [String: URL]()
					for entry in manifest?.dependencyTreeGeneration ?? [] {
						guard dependencyTreeDestinationsBySource[entry.inputFilePath] == nil else {
							throw ValidationError("Manifest contains duplicate dependencyTreeGeneration inputFilePath: \(entry.inputFilePath). List each input file once.")
						}
						dependencyTreeDestinationsBySource[entry.inputFilePath] = URL(fileURLWithPath: entry.outputFilePath)
					}
					return (additionalMocksToGenerate, dependencyTreeDestinationsBySource)
				}

				// The mock files `scan` planned for the module's own files, which the run generates mocks for when they or
				// the configuration's list ask for one.
				let currentModuleMockSourceFiles: [String]
				if let manifest {
					let additionalMockTypeNames = Set(manifest.additionalMocksToGenerate)
					currentModuleMockSourceFiles = manifest.mockGeneration
						.map(\.inputFilePath)
						.filter { !additionalMockTypeNames.contains($0) }
				} else {
					// Sorted for deterministic combined output.
					currentModuleMockSourceFiles = Set(
						module.instantiables.filter(\.generatesMock).compactMap(\.sourceFilePath),
					).sorted()
				}
				let hasAnyMockGeneration = !currentModuleMockSourceFiles.isEmpty
					|| !listedAdditionalMocksToGenerate.isEmpty
				// Use the config's mockConditionalCompilation if a config exists;
				// default to "DEBUG" when no config exists (per-type opt-in without config).
				let mockConditionalCompilation: String? = if let sourceConfiguration {
					sourceConfiguration.mockConditionalCompilation
				} else {
					"DEBUG"
				}

				// The run's one call of the driver, which builds the trees once for their code, their warnings and the DOT
				// graph, and then the mocks. A run whose lists fail their checks generates no mock and draws no graph: the
				// lists' error is reported once the trees are known to generate.
				let mockRequest: DependencyTreeGenerator.MockRequest?
				let listsPassTheirChecks: Bool
				switch listChecks {
				case let .success(lists):
					mockRequest = hasAnyMockGeneration
						? DependencyTreeGenerator.MockRequest(
							mockConditionalCompilation: mockConditionalCompilation,
							currentModuleSourceFilePaths: manifest.map { Set($0.mockGeneration.map(\.inputFilePath)) } ?? Set(currentModuleMockSourceFiles),
							additionalMocksToGenerate: Set(lists.additionalMocksToGenerate),
							// A module info carries the plan of each public mock the module declares.
							storesPublicMockPlans: moduleInfoDestination != nil,
						)
						: nil
					listsPassTheirChecks = true
				case .failure:
					mockRequest = nil
					listsPassTheirChecks = false
				}
				// The mocks are generated by a generator of their own, beside the roots' and seams' trees: each generator is an
				// actor, and the mocks read nothing the trees build. Each runs as a child task of a group, never as an `async let`:
				// Swift 6.2 miscompiles an `async let` in a frame where a task-local scope opens beneath it, and the task aborts
				// with "freed pointer was not the last allocation" when it frees the child's context (seen in a debug build running
				// four modules at once). A child task allocates from its own allocator, so the scopes either generator opens are
				// its own. An error in the trees is thrown first, as one generator threw it before building any mock.
				let endOfTreesWalk = EndOfTreesWalk()
				let generated = await Self.generatingTreesAndMocks(
					treesGenerator: generator,
					treesRequest: DependencyTreeGenerator.GenerationRequest(
						generatesDependencyTrees: true,
						mocks: nil,
						generatesDOTTree: dotFileOutput != nil && listsPassTheirChecks,
						endOfTreesWalk: endOfTreesWalk,
						storesBodySteps: moduleInfoDestination != nil,
					),
					treesGeneratorReadingSeams: makeGenerator,
					mocksGenerator: mockRequest.map { _ in makeGenerator(seams: seamResolution) },
					mocksRequest: DependencyTreeGenerator.GenerationRequest(
						generatesDependencyTrees: false,
						mocks: mockRequest,
						generatesDOTTree: false,
						endOfTreesWalk: endOfTreesWalk,
					),
				)
				let results = try generated.trees.get()
				warnings.append(contentsOf: results.warnings)
				let mocksGeneration = try generated.mocks?.get()
				let mocksResult = mocksGeneration?.mocks
				let (additionalMocksToGenerate, dependencyTreeDestinationsBySource) = try listChecks.get()
				dotGraph = results.dotTree
				storedSeamSignatures = results.storedSeamSignatures
				storedBodySteps = results.storedBodySteps
				typesOfCalledSeamsTakingABuilder = results.typesOfCalledSeamsTakingABuilder
				storedPublicMockPlans = mocksResult?.storedPublicMockPlans ?? []

				// Build a map from source file path → the roots whose extension code it holds.
				var sourceFileToExtensions = [String: [DependencyTreeGenerator.GeneratedRoot]]()
				for root in results.generatedRoots where !GeneratedCodeLoss.lostRoots.contains(root.typeDescription.asSource) {
					if let sourceFilePath = root.sourceFilePath, !root.code.isEmpty {
						sourceFileToExtensions[sourceFilePath, default: []].append(root)
					}
				}

				// Accumulate every emission as a `(destination, holdsMockCode, pieces)`
				// triple, whose body is its pieces joined by a blank line. `destination == nil` means the write is combined-
				// only (no standalone file). A manifest-driven run
				// populates destinations from the manifest; a
				// combined-output run leaves them all nil and lets the
				// concat step below do the emission under one header.
				// Each file's header imports what its content needs, at the
				// levels its declarations need where they compile, so it is
				// made from its body. Generated mocks compile only where the
				// mock condition is active, so they import what the module's
				// `#if` blocks select there.
				// A write keeps its roots' code as pieces, never joined into a body: the output can be tens of megabytes, and
				// a joined copy of it beside the roots' code it copies would add to the run's peak memory. Each file is
				// written once, from its pieces, into bytes of its exact size.
				var writes: [(destination: URL?, holdsMockCode: Bool, pieces: [String], fulfillers: Set<FulfillerImports.Fulfiller>)] = []
				// Each mock's code alone, in the order the combined output holds them, with the mocked type's spelling,
				// which '--split-combined-output-mocks' spreads over its files. The mock configuration has none.
				var mockParts = [(code: String, typeName: String?, fulfillers: Set<FulfillerImports.Fulfiller>)]()
				// The types whose code the writes hold, which is checked against the declarations before a file is written.
				var written: DependencyTreeGenerator.WrittenOutput = [:]
				func appendWrite(destination: URL?, holdsMockCode: Bool, roots: [DependencyTreeGenerator.GeneratedRoot]) {
					for root in roots where !root.code.isEmpty {
						written[holdsMockCode ? .mock : .initializer, default: []].insert(root.typeDescription)
					}
					if holdsMockCode, splitCombinedOutputMocks {
						for root in roots.sorted(by: { $0.code < $1.code }) where !root.code.isEmpty {
							mockParts.append((code: root.code, typeName: root.typeDescription.asSource, fulfillers: Set(root.fulfillers)))
						}
					}
					writes.append((
						destination: destination,
						holdsMockCode: holdsMockCode,
						pieces: roots.map(\.code).sorted(),
						fulfillers: Set(roots.flatMap(\.fulfillers)),
					))
				}
				// The functions the module declares once at file scope stand before the first root that needs them, in the first file
				// that holds one.
				var namesDeclared = Set<String>()
				func appendDependencyTreeWrite(destination: URL?, roots: [DependencyTreeGenerator.GeneratedRoot]) {
					appendWrite(destination: destination, holdsMockCode: false, roots: roots)
					// The roots arrive in the order their generation ended, and stand in the file in the order of their code.
					let functions = roots.sorted { $0.code < $1.code }.flatMap(\.functionsDeclaredOncePerModule).filter { namesDeclared.insert($0.name).inserted }
					writes[writes.count - 1].pieces.insert(contentsOf: functions.map(\.code), at: 0)
				}
				let separator = "\n\n"

				// ---- Dependency tree ----
				let dependencyTreeSourcesInOrder: [String] = if let manifest {
					manifest.dependencyTreeGeneration.map(\.inputFilePath)
				} else {
					// Combined mode: enumerate current-module roots.
					// Sort by source file path so the concatenated
					// output is stable for stable inputs.
					Set(
						module.instantiables
							.filter { $0.isRoot || ($0.generatesDependencyTree && $0.sourceFilePath.map(ownFilePaths.contains) == true) }
							.compactMap(\.sourceFilePath),
					).sorted()
				}
				for sourceFile in dependencyTreeSourcesInOrder {
					appendDependencyTreeWrite(
						destination: dependencyTreeDestinationsBySource[sourceFile],
						roots: sourceFileToExtensions[sourceFile, default: []],
					)
				}

				// ---- Mocks ----
				if let mockResult = mocksResult {
					var sourceFileToMockExtensions = [String: [DependencyTreeGenerator.GeneratedRoot]]()
					var typeNameToMockExtensions = [String: [DependencyTreeGenerator.GeneratedRoot]]()
					for mock in mockResult.generatedRoots where !GeneratedCodeLoss.lostMocks.contains(mock.typeDescription.asSource) {
						if let sourceFilePath = mock.sourceFilePath {
							sourceFileToMockExtensions[sourceFilePath, default: []].append(mock)
						}
						typeNameToMockExtensions[mock.typeDescription.asSource, default: []].append(mock)
					}
					// A type declared here with `generateMock: true` and also listed in
					// `additionalMocksToGenerate` gets its mock only once, where its source file's
					// mock goes: emitting it twice fails to compile.
					let currentModuleMockSourceFileSet = Set(currentModuleMockSourceFiles)
					let typeNamesEmittedBySource = Set(
						mockResult.generatedRoots
							.filter { $0.sourceFilePath.map(currentModuleMockSourceFileSet.contains) ?? false }
							.map(\.typeDescription.asSource),
					)

					if let manifest {
						let additionalMockTypeNames = Set(manifest.additionalMocksToGenerate)
						for entry in manifest.mockGeneration {
							let extensions: [DependencyTreeGenerator.GeneratedRoot]? = if additionalMockTypeNames.contains(entry.inputFilePath) {
								typeNamesEmittedBySource.contains(entry.inputFilePath) ? nil : typeNameToMockExtensions[entry.inputFilePath]
							} else {
								sourceFileToMockExtensions[entry.inputFilePath]
							}
							appendWrite(
								destination: URL(fileURLWithPath: entry.outputFilePath),
								holdsMockCode: true,
								roots: extensions ?? [],
							)
						}
						// A manifest may list a type in additionalMocksToGenerate and declare no file for its mock, which is then
						// generated and left out as asked: nothing is missing.
						let inputsWithOutput = Set(manifest.mockGeneration.map(\.inputFilePath))
						for mock in mockResult.generatedRoots where !mock.code.isEmpty {
							let typeName = mock.typeDescription.asSource
							if additionalMockTypeNames.contains(typeName), !inputsWithOutput.contains(typeName), !typeNamesEmittedBySource.contains(typeName) {
								written[.mock, default: []].insert(mock.typeDescription)
							}
						}
						// Shared mock-configuration file. Declared even
						// when empty — the build system expects the
						// output to exist.
						if let mockConfigurationOutputFilePath = manifest.mockConfigurationOutputFilePath {
							writes.append((
								destination: URL(fileURLWithPath: mockConfigurationOutputFilePath),
								holdsMockCode: true,
								pieces: [mockResult.mockConfigurationCode ?? ""],
								fulfillers: mockResult.mockConfigurationFulfillers,
							))
						}
					} else {
						// Combined mode: per-source mocks sorted, then
						// per-type-name additional mocks sorted.
						for sourceFile in currentModuleMockSourceFiles {
							appendWrite(destination: nil, holdsMockCode: true, roots: sourceFileToMockExtensions[sourceFile, default: []])
						}
						// Skip types already emitted via the per-source loop.
						for typeName in Set(additionalMocksToGenerate).sorted()
							where !typeNamesEmittedBySource.contains(typeName)
						{
							appendWrite(destination: nil, holdsMockCode: true, roots: typeNameToMockExtensions[typeName, default: []])
						}
						if let mockConfigurationCode = mockResult.mockConfigurationCode,
						   !mockConfigurationCode.isEmpty
						{
							writes.append((destination: nil, holdsMockCode: true, pieces: [mockConfigurationCode], fulfillers: mockResult.mockConfigurationFulfillers))
							mockParts.append((code: mockConfigurationCode, typeName: nil, fulfillers: mockResult.mockConfigurationFulfillers))
						}
					}
				}

				try await generator.validateEveryDeclarationIsWritten(mocks: mockRequest, written: written)

				// ---- Emission ----
				if let combinedOutput, splitCombinedOutputMocks {
					// The dependency trees in the combined file, and the mocks spread over the mock files, each mock whole,
					// in the file its type's name picks, and the mock configuration in the first.
					let dependencyTreeWrites = writes.filter { !$0.holdsMockCode }
					var mockPartIndicesByFile = Array(repeating: [Int](), count: MockFileDistribution.fileCount)
					for (index, mockPart) in mockParts.enumerated() {
						let fileIndex = mockPart.typeName.map { MockFileDistribution.fileIndex(ofMockOfTypeSpelled: $0) } ?? 0
						mockPartIndicesByFile[fileIndex].append(index)
					}
					// Each file keeps its code as pieces, written once into bytes of the file's exact size, as the combined file
					// is below. A write's body is empty exactly when it has no piece, or one empty piece.
					var files = [(path: String, file: DependencyTreeGenerator.GeneratedFile, pieces: [String])]()
					let dependencyTreePieces = dependencyTreeWrites.filter { $0.pieces.count > 1 || $0.pieces.first?.isEmpty == false }.flatMap(\.pieces)
					files.append((
						path: combinedOutput,
						file: DependencyTreeGenerator.GeneratedFile(content: .dependencyTree(code: { UnreadTypeComment.resolvingMarkers(in: dependencyTreePieces.joined(separator: "\n\n")) }), fulfillers: Set(dependencyTreeWrites.flatMap(\.fulfillers))),
						pieces: dependencyTreePieces,
					))
					for (path, indices) in zip(combinedOutputMockFilePaths(combinedOutput: combinedOutput), mockPartIndicesByFile) {
						let fileParts = indices.map { mockParts[$0] }
						let pieces = fileParts.map(\.code)
						files.append((
							path: path,
							file: DependencyTreeGenerator.GeneratedFile(content: .mock(code: { UnreadTypeComment.resolvingMarkers(in: pieces.joined(separator: "\n\n")) }, mockConditionalCompilation: mockConditionalCompilation), fulfillers: Set(fileParts.flatMap(\.fulfillers))),
							pieces: pieces,
						))
					}
					let headers = await generator.fileHeaders(for: files.map(\.file))
					// Each file in order, as soon as its bytes are written, so only one file's bytes are held at a time.
					for (file, header) in zip(files, headers) {
						try UnreadTypeComment.resolvingMarkers(joining: file.pieces, separator: separator, after: header + compileTimeAssertions)
							.writeIfChanged(toPath: file.path)
					}
				} else if let combinedOutput {
					// Concat every non-empty body under a single header,
					// with one blank line between each body. An empty
					// module (no roots, no mocks) still writes the
					// header-only file so the build system's declared
					// output is populated. A file that holds mocks imports
					// what both the dependency tree and the mocks need.
					// A write's body is empty exactly when it has no piece, or one empty piece. Joining the non-empty bodies
					// by a blank line joins their pieces by one.
					let pieces = writes.filter { $0.pieces.count > 1 || $0.pieces.first?.isEmpty == false }.flatMap(\.pieces)
					// The header reads the dependency-tree code apart from the mock code, which compiles only under the mock
					// condition. It reads the code only where its imports spell levels, so each text is joined only then.
					// Each text is its writes' bodies joined by a blank line, an empty body included: a write with no piece reads as
					// one empty piece, so joining every piece by a blank line gives the same text.
					let dependencyTreePieces = writes.filter { !$0.holdsMockCode }.flatMap { $0.pieces.isEmpty ? [""] : $0.pieces }
					let mockPieces = writes.filter(\.holdsMockCode).flatMap { $0.pieces.isEmpty ? [""] : $0.pieces }
					let combinedContent: DependencyTreeGenerator.GeneratedFileContent = if hasAnyMockGeneration {
						.dependencyTreeAndMock(
							dependencyTreeCode: { UnreadTypeComment.resolvingMarkers(in: String(joining: dependencyTreePieces, separator: "\n\n")) },
							mockCode: { UnreadTypeComment.resolvingMarkers(in: String(joining: mockPieces, separator: "\n\n")) },
							mockConditionalCompilation: mockConditionalCompilation,
						)
					} else {
						.dependencyTree(code: { UnreadTypeComment.resolvingMarkers(in: pieces.joined(separator: "\n\n")) })
					}
					let headers = await generator.fileHeaders(for: [DependencyTreeGenerator.GeneratedFile(content: combinedContent, fulfillers: Set(writes.flatMap(\.fulfillers)))])
					// The header, then the pieces, one blank line between each, written once into bytes of the file's exact
					// size. One comment names the types the file's `public` declarations name that SafeDI reads no
					// declaration of.
					let code = UnreadTypeComment.resolvingMarkers(joining: pieces, separator: separator, after: headers.joined() + compileTimeAssertions)
					// Written only when its bytes change, so a build that compares modification times, as Xcode does for a
					// script phase's outputs, recompiles the module only when its generated code changed. Bazel removes an
					// action's outputs before it runs, so every Bazel run writes the file it declares.
					try code.writeIfChanged(toPath: combinedOutput)
				} else {
					// Every file's header in one call, which reads the module's own files at most once.
					let filesToWrite = writes.compactMap { write in write.destination.map { (destination: $0, write: write) } }
					let headers = await generator.fileHeaders(for: filesToWrite.map { file in
						DependencyTreeGenerator.GeneratedFile(
							content: file.write.holdsMockCode
								? .mock(code: { [pieces = file.write.pieces] in pieces.joined(separator: "\n\n") }, mockConditionalCompilation: mockConditionalCompilation)
								: .dependencyTree(code: { [pieces = file.write.pieces] in pieces.joined(separator: "\n\n") }),
							fulfillers: file.write.fulfillers,
						)
					})
					// Each file in order, as soon as its bytes are written, so only one file's bytes are held at a time.
					var checksummedOutputs = [GenerateSkip.WrittenOutput]()
					for ((destination, write), header) in zip(filesToWrite, headers) {
						let bytes = [UInt8](joining: write.pieces, separator: separator, after: header + compileTimeAssertions)
						try bytes.writeIfChanged(toPath: destination.path, atomically: true)
						if ownFilesReadLog != nil {
							checksummedOutputs.append(GenerateSkip.WrittenOutput(path: destination.path, checksum: GenerateSkip.Checksum(of: bytes)))
						}
					}
					if ownFilesReadLog != nil {
						writtenOutputs = checksummedOutputs
					}
				}
			}
		}

		if dotFileOutput != nil, dotGraph == nil {
			// A run that generates no code, or whose files have syntax errors, makes its one call of `generate(_:)` for the
			// graph alone.
			dotGraph = try await generator.generate(DependencyTreeGenerator.GenerationRequest(generatesDependencyTrees: false, mocks: nil, generatesDOTTree: true)).dotTree
		}
		if let dotFileOutput, let dotGraph {
			try """
			graph SafeDI {
			    ranksep=2
			\(dotGraph)
			}
			""".write(toPath: dotFileOutput)
		}
		// Written last, once every validation passed, so a run that fails publishes no module info for its dependents to
		// read; and only when its bytes change, so a dependent whose build compares modification times reruns only when
		// what the file describes changed.
		if let moduleInfoDestination {
			let moduleInfoFile = ModuleInfoFile(module: module, moduleName: moduleInfoDestination.moduleName, seamSignatures: storedSeamSignatures, publicMockPlans: storedPublicMockPlans, bodySteps: storedBodySteps, typesOfCalledSeamsTakingABuilder: typesOfCalledSeamsTakingABuilder, compilesGeneratedMocks: evaluator.compilesGeneratedMocks, walkedUnder: evaluator, view: moduleInfoViewToWrite, storesOwnEntryChecksum: moduleInfoViewsReferToModules)
			try moduleInfoFile.moduleInfoData.writeIfChanged(toPath: moduleInfoDestination.path)
			if let moduleTypesOutput {
				try ModuleDeclaredTypes(of: moduleInfoFile).moduleTypesData.writeIfChanged(toPath: moduleTypesOutput)
			}
			if let moduleProjectionOutput {
				try ModuleProjection(of: moduleInfoFile, seamSignatures: storedSeamSignatures).moduleProjectionData.writeIfChanged(toPath: moduleProjectionOutput)
			}
		}
		if let unusedInputsListOutput {
			// Bazel leaves each file this list names out of the action’s key in its local action cache, so it names only
			// files whose bytes cannot have changed anything this run wrote: those it never opened. A file whose first fields
			// alone the reference resolver read gave it only the module the file describes, which its target fixes.
			let pathsOpenedForReferences = await referenceResolver.openedPaths
			let transitiveModuleInfoPaths = try moduleInfoPaths(listedIn: transitiveModuleInfoFilePath)
			var transitiveInputPaths = Set(transitiveModuleInfoPaths)
			if moduleTypesBesideModuleInfo {
				transitiveInputPaths.formUnion(transitiveModuleInfoPaths.map(ModuleDeclaredTypes.path(besideModuleInfoAt:)))
			}
			if moduleProjectionsBesideModuleInfo {
				transitiveInputPaths.formUnion(transitiveModuleInfoPaths.map(ModuleProjection.path(besideModuleInfoAt:)))
			}
			let unopenedPaths = transitiveInputPaths
				.subtracting(listedModuleInfoPaths)
				.subtracting(pathsBeneathOpened)
				.subtracting(pathsOpenedForReferences)
				.sorted()
			try unopenedPaths.map { "\($0)\n" }.joined().write(toPath: unusedInputsListOutput)
		}
		return Output(
			warnings: warnings,
			module: module,
			seamSignaturesWrittenToModuleInfo: moduleInfoDestination.map { _ in storedSeamSignatures },
			publicMockPlansWrittenToModuleInfo: moduleInfoDestination.map { _ in storedPublicMockPlans },
			readsScanCache: initialModuleIsFromCache,
			dependentModuleNames: dependentModuleNames,
			// Only what the run reads until its end: holding a value it is done with sooner would raise its peak memory.
			builtValues: [generator, moduleInfoViewToWrite],
			writtenOutputs: writtenOutputs,
		)
	}

	/// What the steps of `generate` after its module is assembled read of the steps before them.
	struct GenerationInputs {
		/// The module this run generates code for, with the module that declares each of its declarations.
		let module: ModuleInfo
		/// The module info files this run reads, the listed ones and those read from beneath, in the order it combines them.
		let dependentModuleInfoFiles: [(file: ModuleInfoFile, path: String)]
		/// The modules those files describe, each once.
		let dependentModuleInfo: [ModuleInfo]
		/// The module entries the files’ views refer to, each resolved once.
		let references: ResolvedModuleReferences
		/// The module info files opened beneath the listed ones.
		let pathsBeneathOpened: [String]
		/// The module info files the build system listed.
		let listedModuleInfoFiles: [(file: ModuleInfoFile, path: String)]
		/// The paths of the module info files the build system listed.
		let listedModuleInfoPaths: [String]
		/// What resolves the module entries the views refer to.
		let referenceResolver: ModuleReferenceResolver
		/// The module that declares each file, as the build system tells this run, if it does.
		let membership: ModuleMembership?
		/// The manifest this run writes the outputs of.
		let manifest: SafeDIToolManifest?
		/// The bytes `manifest` was decoded from, which the digest of a run the skip admits covers.
		let manifestBytes: Data?
		/// Where the module info this run writes goes, and the module it names.
		let moduleInfoDestination: (path: String, moduleName: String)?
		/// How the manifest’s project spells its files, or `nil` without a project root.
		let projectFilePaths: ProjectFilePaths?
		/// How this run compares paths.
		let comparisonFilePaths: ProjectFilePaths
		/// The files this run was given.
		let inputFilePaths: Set<String>
		/// The module’s own files.
		let ownProjectFilePaths: Set<ProjectFilePath>
		/// The configuration the module’s own files declare.
		let sourceConfiguration: SafeDIConfiguration?
		/// The conditions the module’s files were walked under.
		let evaluator: ConditionalCompilationEvaluator
		/// The modules every generated file imports, from the options and the configuration.
		let resolvedAdditionalImportedModules: [String]
		/// The warnings reported so far.
		let warnings: [SourceDiagnostic]
		/// Whether the module was read from scan’s cache.
		let readsScanCache: Bool
	}

	// MARK: Private

	/// The files '--split-combined-output-mocks' spreads the mocks over, in order: the combined output's path with
	/// `_Mocks1` … `_Mocks32` before its `.swift` extension, or none when the flag is not set.
	private func combinedOutputMockFilePaths(combinedOutput: String) -> [String] {
		guard splitCombinedOutputMocks else {
			return []
		}
		let stem = combinedOutput.dropLast(".swift".count)
		return (1...MockFileDistribution.fileCount).map { "\(stem)_Mocks\($0).swift" }
	}

	/// What the trees' generator and the mocks' generator each returned, or threw.
	private struct GeneratedTreesAndMocks {
		var trees: Result<DependencyTreeGenerator.GenerationResults, any Error>
		/// `nil` where the run generates no mock.
		var mocks: Result<DependencyTreeGenerator.GenerationResults, any Error>?
	}

	/// Runs `mocksRequest` on `mocksGenerator` as the child task of a group while `treesRequest` runs on `treesGenerator`, and
	/// waits for both. Each result is kept apart, so the caller throws the trees' error before the mocks' whichever finishes
	/// first. A group's child task is allocated apart from the task that runs the trees, which opens task-local scopes while
	/// the child runs: an `async let`'s child is not, and Swift 6.2 miscompiles that (see the caller).
	///
	/// Where the trees throw, the mocks are cancelled, since the caller reads nothing of them: the walk of the mocks' routes,
	/// which on a large loop takes far longer than finding the trees' error, stops at its next step.
	///
	/// Where the trees throw on account of library types that this module can build itself, they are built once more that way
	/// (`DependencyTreeGenerator.seamsBuildingLibraryTypesInline(insteadOf:)`), by a generator of their own.
	///
	/// The mocks' walk of every route starts once the trees' has ended (`EndOfTreesWalk`), or here at the latest, where an
	/// earlier error left the trees without one.
	private static func generatingTreesAndMocks(
		treesGenerator: DependencyTreeGenerator,
		treesRequest: DependencyTreeGenerator.GenerationRequest,
		treesGeneratorReadingSeams: (SeamResolution) -> DependencyTreeGenerator,
		mocksGenerator: DependencyTreeGenerator?,
		mocksRequest: DependencyTreeGenerator.GenerationRequest,
	) async -> GeneratedTreesAndMocks {
		await withTaskGroup(of: Result<DependencyTreeGenerator.GenerationResults, any Error>.self, returning: GeneratedTreesAndMocks.self) { taskGroup in
			if let mocksGenerator {
				taskGroup.addTask {
					await result(of: mocksRequest, on: mocksGenerator)
				}
			}
			var trees = await result(of: treesRequest, on: treesGenerator)
			if case let .failure(error) = trees {
				do {
					if let seams = try await treesGenerator.seamsBuildingLibraryTypesInline(insteadOf: error) {
						trees = await result(of: treesRequest, on: treesGeneratorReadingSeams(seams)).mapError { _ in error }
					}
				} catch {
					trees = .failure(error)
				}
			}
			treesRequest.endOfTreesWalk?.reach()
			// A test that compares the walk with the fold needs each walk to end (`ValidationWalkObservation.foldComparison`),
			// one of the exceptions "Observers record and never choose a path" in `.claude/rules/test-design.md` names.
			if case .failure = trees, ValidationWalkObservation.foldComparison == nil {
				taskGroup.cancelAll()
			}
			return await GeneratedTreesAndMocks(trees: trees, mocks: taskGroup.next())
		}
	}

	/// What `generator` returns for `request`, or the error it throws.
	private static func result(of request: DependencyTreeGenerator.GenerationRequest, on generator: DependencyTreeGenerator) async -> Result<DependencyTreeGenerator.GenerationResults, any Error> {
		do {
			return try await .success(generator.generate(request))
		} catch {
			return .failure(error)
		}
	}

	/// The warning for `--additional-imported-modules`, deprecated in 2.3.0 and removed in 3.0, which names the
	/// configuration that imports the same `modules`, in the order the option listed them.
	private static func additionalImportedModulesDeprecationWarning(modules: [String]) -> SourceDiagnostic {
		let moduleList = modules.map { "\"\($0)\"" }.joined(separator: ", ")
		return SourceDiagnostic(
			severity: .warning,
			location: nil,
			message: "`--additional-imported-modules` is deprecated and will be removed in SafeDI 3.0: list its modules in the module’s `#SafeDIConfiguration` instead, as `#SafeDIConfiguration(additionalImportedModules: [\(moduleList)])`.",
		)
	}

	/// The warning for a manifest written by hand, deprecated in 2.3.0 and rejected in 3.0. `scan` writes every field
	/// a hand-written manifest may omit, so a manifest that lacks one was written by hand; one that spells them all
	/// cannot be told from `scan`'s and gets no warning.
	private static func handWrittenManifestDeprecationWarning(manifestPath: String) -> SourceDiagnostic {
		SourceDiagnostic(
			severity: .warning,
			location: nil,
			message: "The manifest `\(manifestPath)` lacks fields `scan` always writes, so it was written by hand: hand-written manifests are deprecated and will be an error in SafeDI 3.0. Pass `--swift-manifest` a manifest `scan` wrote, or use `--output-directory`, which runs `scan` for you, or `--combined-output`, which writes every output to one file.",
		)
	}

	/// The manifest names the files `generate` writes, and `scan` chose them before the build ran: a file for
	/// each declaration that decides which files exist, in any clause of any `#if` block. `generate` writes a
	/// file without code for a declaration these conditions leave inactive, but it cannot write a file the
	/// manifest does not name, which happens when a source file gained such a declaration after `scan` ran,
	/// or when a hand-written manifest omits it. These errors say so instead of omitting code, and reject a
	/// hand-written manifest whose paths `generate` cannot match or whose outputs would overwrite one another.
	private enum ManifestError: Error, CustomStringConvertible {
		case rootNotInManifest(sourceFilePath: String)
		case dependencyTreeTypeNotInManifest(typeName: String, sourceFilePath: String)
		case mockNotInManifest(typeName: String, sourceFilePath: String)
		case configurationNotInManifest(sourceFilePath: String)
		case additionalMockNotInManifest(typeName: String)
		case mockScopedFileListedUnderTwoSpellings(firstSpelling: String, secondSpelling: String)
		case outputWrittenTwice(outputFilePath: String, firstOutput: ManifestOutput, secondOutput: ManifestOutput)
		case outputWrittenTwiceIgnoringLetterCase(firstOutputFilePath: String, secondOutputFilePath: String, firstOutput: ManifestOutput, secondOutput: ManifestOutput)

		var description: String {
			switch self {
			case let .rootNotInManifest(sourceFilePath):
				"Found @\(InstantiableVisitor.macroName)(isRoot: true) in '\(sourceFilePath)', but this file is not listed in the manifest’s dependencyTreeGeneration. \(Self.planningExplanation) A hand-written manifest must list the file, or the type must not be a root."
			case let .dependencyTreeTypeNotInManifest(typeName, sourceFilePath):
				"Found @\(InstantiableVisitor.macroName)(generateDependencyTree: true) on `\(typeName)` in '\(sourceFilePath)', but this file is not listed in the manifest’s dependencyTreeGeneration. \(Self.planningExplanation) A hand-written manifest must list the file, or the type must not set `generateDependencyTree: true`."
			case let .mockNotInManifest(typeName, sourceFilePath):
				"Found @\(InstantiableVisitor.macroName)(generateMock: true) on `\(typeName)` in '\(sourceFilePath)', but this file is not listed in the manifest’s mockGeneration. \(Self.planningExplanation) A hand-written manifest must list the file, or the type must not set `generateMock: true`."
			case let .configurationNotInManifest(sourceFilePath):
				"Found #\(SafeDIConfigurationVisitor.macroName) in '\(sourceFilePath)', but this file is not listed in the manifest’s configurationFilePaths. \(Self.planningExplanation) A hand-written manifest must list the file."
			case let .additionalMockNotInManifest(typeName):
				"The #\(SafeDIConfigurationVisitor.macroName) lists `\(typeName)` in additionalMocksToGenerate, but the manifest’s additionalMocksToGenerate does not. \(Self.planningExplanation) A hand-written manifest must list the type in additionalMocksToGenerate and mockGeneration."
			case let .mockScopedFileListedUnderTwoSpellings(firstSpelling, secondSpelling):
				"The manifest’s mockScopedFilePaths lists one file as both '\(firstSpelling)' and '\(secondSpelling)'. A hand-written manifest must list each file once, spelled as its configurationFilePaths and mockGeneration spell it."
			case let .outputWrittenTwice(outputFilePath, firstOutput, secondOutput):
				"The manifest’s \(firstOutput) and its \(secondOutput) both write '\(outputFilePath)'. A hand-written manifest must name a different file for each."
			case let .outputWrittenTwiceIgnoringLetterCase(firstOutputFilePath, secondOutputFilePath, firstOutput, secondOutput):
				"The manifest’s \(firstOutput) and its \(secondOutput) write '\(firstOutputFilePath)' and '\(secondOutputFilePath)', which name one file on a volume that ignores letter case or Unicode normalization, as macOS’s does by default. A hand-written manifest must name a different file for each, ignoring letter case."
			}
		}

		private static let planningExplanation = "SafeDI decides which files to generate before the build runs, listing every file that declares a root, a type that sets `generateDependencyTree: true` or `generateMock: true`, or a #\(SafeDIConfigurationVisitor.macroName) in any clause of its `#if` blocks, so the file most likely changed after that decision. SwiftPM decides again when Package.swift or the list of files changes: run `touch Package.swift` in the package you build, then build again."
	}

	/// A file a manifest tells `generate` to write.
	private enum ManifestOutput: Equatable, CustomStringConvertible {
		case dependencyTree(inputFilePath: String)
		case mock(inputFilePath: String)
		case mockConfiguration

		var description: String {
			switch self {
			case let .dependencyTree(inputFilePath):
				"dependencyTreeGeneration entry for '\(inputFilePath)'"
			case let .mock(inputFilePath):
				"mockGeneration entry for '\(inputFilePath)'"
			case .mockConfiguration:
				"mockConfigurationOutputFilePath"
			}
		}
	}

	/// Throws when two of `manifest`'s outputs name one file, since the one written last would replace the
	/// other's code: two spellings of one path, two paths through a symbolic link to one directory, or two paths that
	/// differ only in letter case, which a volume that ignores letter case holds as one file. Like `scan`'s output
	/// names, the last is rejected on every platform. `scan` gives each output its own file, so only a hand-written
	/// manifest can do this. An entry listed twice writes the same code twice, so it is not rejected here.
	private static func validateEachOutputIsWrittenOnce(by manifest: SafeDIToolManifest) throws {
		let outputs: [(output: ManifestOutput, outputFilePath: String)] = manifest.dependencyTreeGeneration.map { (.dependencyTree(inputFilePath: $0.inputFilePath), $0.outputFilePath) }
			+ manifest.mockGeneration.map { (.mock(inputFilePath: $0.inputFilePath), $0.outputFilePath) }
			+ (manifest.mockConfigurationOutputFilePath.map { [(.mockConfiguration, $0)] } ?? [])
		// Files are written at their paths relative to the working directory, so two spellings can name one file.
		var outputFilePaths = OutputFilePaths()
		var outputsByFilePath = [OutputFilePath: (output: ManifestOutput, outputFilePath: String, filePath: OutputFilePath)]()
		for (output, outputFilePath) in outputs {
			let filePath = outputFilePaths.outputFilePath(of: outputFilePath)
			if let firstOutput = outputsByFilePath[filePath] {
				guard firstOutput.output == output else {
					if firstOutput.filePath.path == filePath.path {
						throw ManifestError.outputWrittenTwice(outputFilePath: firstOutput.outputFilePath, firstOutput: firstOutput.output, secondOutput: output)
					} else {
						throw ManifestError.outputWrittenTwiceIgnoringLetterCase(
							firstOutputFilePath: firstOutput.outputFilePath,
							secondOutputFilePath: outputFilePath,
							firstOutput: firstOutput.output,
							secondOutput: output,
						)
					}
				}
			} else {
				outputsByFilePath[filePath] = (output, outputFilePath, filePath)
			}
		}
	}

	/// The module's own files, which the module this run generates code for compiles, as this run compares paths: the
	/// files the manifest's `mockScopedFilePaths` lists (a build tool plugin's target files, or `--mock-scoped-files`);
	/// and, without a manifest or with a hand-written one that lists none, the files the input CSV or `--include`
	/// names. A file reached through `additionalDirectoriesToInclude` is another module's. Both the access check
	/// (`isOwnFile`) and the seams (`ownFilePaths`, without a module name) read this one definition, as `scan` plans a
	/// seam's output for a mock-scoped file alone. `generate` spells them once per run, and every reader takes that set.
	/// - Parameters:
	///   - inputProjectFilePaths: The files the input CSV and `--include` name, spelled by `comparisonFilePaths`, read
	///     only without a list of mock-scoped files.
	///   - comparisonFilePaths: How this run compares paths, which spells a file the same way whichever spelling names
	///     it.
	private static func ownProjectFilePaths(
		manifest: SafeDIToolManifest?,
		inputProjectFilePaths: @autoclosure () -> Set<ProjectFilePath>,
		comparisonFilePaths: ProjectFilePaths,
	) -> Set<ProjectFilePath> {
		if let mockScopedFilePaths = manifest?.mockScopedFilePaths {
			Set(mockScopedFilePaths.map(comparisonFilePaths.projectFilePath(of:)))
		} else {
			inputProjectFilePaths()
		}
	}

	/// Whether a file a declaration records is one of the module's own files (see `ownProjectFilePaths`), so that the
	/// generated code needs only `internal` access to a declaration in it.
	/// A run with a seam asks this about every declaration its access proof and its seams' tier checks read, many times
	/// each, so a path is spelled for comparison only when its file name is an own file's (`ProjectFileSet`), and each of
	/// `recordedFilePaths`, the files the run's declarations record, is answered once, before any is asked.
	private static func isOwnFile(
		ownProjectFilePaths: Set<ProjectFilePath>,
		comparisonFilePaths: ProjectFilePaths,
		answeringOnceEach recordedFilePaths: [String] = [],
	) -> @Sendable (String) -> Bool {
		ProjectFileSet(ownProjectFilePaths, spelledBy: comparisonFilePaths).answeringOnceEach(of: recordedFilePaths)
	}

	/// What the module's own files (see `ownProjectFilePaths`) say that decides an import added for a fulfiller. A build
	/// system reruns `generate` when one of them changes, as it declares them inputs of the command that reads them. `log`
	/// learns the bytes read, which a run the skip admits records.
	private static func ownFilesReader(
		ownProjectFilePaths: Set<ProjectFilePath>,
		conditionalCompilation evaluator: ConditionalCompilationEvaluator,
		log: GenerateSkip.OwnFilesReadLog?,
	) -> @Sendable () async -> FulfillerImports.OwnFiles {
		let filePaths = ownProjectFilePaths.map(\.path)
		return {
			let ownFilesAndRead = await ownFiles(at: filePaths, conditionalCompilation: evaluator)
			await log?.record(ownFilesAndRead.read)
			return ownFilesAndRead.ownFiles
		}
	}

	/// The files of the module this run generates code for, spelled as the declarations read from them spell
	/// `sourceFilePath`: the files the build system attributes to that module when it attributes files to modules, and
	/// otherwise the module's own files (see `ownProjectFilePaths`).
	private func ownFilePaths(
		of module: ModuleInfo,
		membership: ModuleMembership?,
		ownProjectFilePaths: Set<ProjectFilePath>,
		comparisonFilePaths: ProjectFilePaths,
	) -> [String] {
		if let membership, let moduleName = membership.moduleName {
			module.instantiables.filter { $0.moduleName == moduleName }.compactMap(\.sourceFilePath)
		} else {
			module.instantiables
				.compactMap(\.sourceFilePath)
				.filter { ownProjectFilePaths.contains(comparisonFilePaths.projectFilePath(of: $0)) }
		}
	}

	/// How this run treats each seam among the declarations it read. A seam one of the module's own files declares is
	/// one this run generates. A seam another module declares is called with the signature that module computed, so
	/// this run computes it from the declarations that module saw: under a build system that runs `generate` once per
	/// module, its `.safedi` holds its own declarations and names the modules it depends on directly, whose
	/// declarations the views of the `.safedi` files this run was given carry (`moduleInfoView`); under the SwiftPM
	/// plugin, the target graph names each target's direct dependencies, and the module's run read the files of every
	/// target it depends on, directly or through another.
	/// A seam whose module SafeDITool does not know is built inline, as any other type is. Under the target graph, this
	/// run read every module's files under its own mock condition, the one `configuration` names, so each foreign seam
	/// carries its module's, for the generator to compare.
	private func seamResolution(
		normalizedInstantiables: [Instantiable],
		ownFilePaths: Set<String>,
		module: ModuleInfo,
		configuration: SafeDIConfiguration?,
		dependentModuleInfo: [ModuleInfo],
		moduleInfoView: MergedModuleInfoView,
		membership: ModuleMembership?,
		readsStoredSeamSignatures: Bool,
	) throws -> SeamResolution {
		let seamInstantiables = normalizedInstantiables.filter(\.generatesDependencyTree)
		// The `generateMock: .public` types other modules declare, whose public mocks this module's mock trees call.
		let publicMockInstantiables = normalizedInstantiables.filter { $0.generateMock == .public && $0.sourceFilePath.map(ownFilePaths.contains) != true }
		// A module with a public mock of its own checks it over the declarations its callers see.
		let declaresPublicMock = module.instantiables.contains { $0.generateMock == .public }
		guard !seamInstantiables.isEmpty || !publicMockInstantiables.isEmpty || declaresPublicMock else { return .none }
		// A `mockOnly` declaration with `generateDependencyTree: true`, which the macro rejects, has no tree of its own:
		// reported here, as a plain error at the declaration, since every seam type the generator sees must be a
		// production declaration's concrete type, which the seam maps rely on.
		let mockOnlySeams = seamInstantiables.filter(\.mockOnly)
		if !mockOnlySeams.isEmpty {
			throw MockOnlySeamError(sourceDiagnostics: SourceDiagnostic.joiningInSourceOrder(mockOnlySeams.map { seam in
				[SourceDiagnostic(
					severity: .error,
					location: seam.declarationLocation,
					message: "`\(seam.concreteInstantiable.asSource)` is declared `mockOnly: true` and `generateDependencyTree: true`. The @Instantiable macro rejects that: a `mockOnly` declaration provides a hand-written mock and has no dependency tree. Remove `generateDependencyTree: true`.",
				)]
			}))
		}
		// The declarations as each module read them: normalization qualifies a nested type among the declarations a
		// run sees, so a module's seams are computed from its declarations normalized among what it saw.
		let unnormalizedInstantiables = dependentModuleInfo.flatMap(\.instantiables) + module.instantiables
		let plainTypeDeclarations = dependentModuleInfo.flatMap(\.plainTypeDeclarations) + module.plainTypeDeclarations
		// The modules this run was given, each once (`generate` reads a module given twice once), by name.
		var directModulesByName = [String: ModuleInfo]()
		for dependentModule in dependentModuleInfo {
			if let moduleName = dependentModule.moduleName {
				directModulesByName[moduleName] = dependentModule
			}
		}
		let resolver = VisibleDeclarationsResolver(
			unnormalizedInstantiables: unnormalizedInstantiables,
			plainTypeDeclarations: plainTypeDeclarations,
			configurations: module.configurations,
			directModulesByName: directModulesByName,
			moduleInfoView: moduleInfoView,
			membership: membership,
		)
		var generatedSeams = Set<TypeDescription>()
		var foreignSeams = [TypeDescription: SeamResolution.ForeignSeam]()
		var foreignPublicMocks = [TypeDescription: SeamResolution.ForeignPublicMock]()
		// Each module's seams, gathered once rather than searched per seam.
		let storedSeamTypesByModuleName = moduleInfoView.storedSeamSignaturesByModuleName.mapValues { Set($0.seamTypes) }
		let storedPublicMockTypesByModuleName = moduleInfoView.storedPublicMockPlansByModuleName.mapValues { Set($0.mockedTypes) }
		/// The signatures the module info of the module named `moduleName` carries of its seams, when they include `seam`,
		/// as that module's run named it.
		func storedSignatures(of seam: TypeDescription, inModuleNamed moduleName: String) -> StoredSeamSignatures? {
			guard readsStoredSeamSignatures,
			      storedSeamTypesByModuleName[moduleName]?.contains(seam) == true,
			      let signatures = moduleInfoView.storedSeamSignaturesByModuleName[moduleName]
			else { return nil }
			return signatures.stored
		}
		/// Reads the steps of the module named `moduleName`, from its file or projection, or from the copy of it in a file above it.
		func storedBodySteps(ofModuleNamed moduleName: String) -> (@Sendable () throws -> StoredBodySteps)? {
			guard let steps = moduleInfoView.bodyStepsByModuleName[moduleName] else { return nil }
			return { try StoredBlockDecodeObservation.reading(.bodySteps) { () throws(BinaryDecodingError) in try steps.decoded } }
		}
		/// The seam `seam` of the module named `moduleName`, whose visible declarations are resolved only when the
		/// generator computes its signature: a module whose seams no tree reaches, or whose module info carries their
		/// signatures, costs nothing.
		func foreignSeam(_ seam: Instantiable, ofModuleNamed moduleName: String) -> SeamResolution.ForeignSeam {
			let readFromModuleInfo = resolver.readsModuleInfo(ofModuleNamed: moduleName)
			return SeamResolution.ForeignSeam(
				declaringModule: ModuleIdentity(moduleName: moduleName, packageName: seam.packageName),
				visibleDeclarations: { try resolver.visibleDeclarations(ofModuleNamed: moduleName) },
				callComment: readFromModuleInfo ? .moduleInfo(declaringModuleName: moduleName) : .plugin,
				// A module info holds the module's declarations as the module read them.
				declaringModuleMockCondition: readFromModuleInfo ? nil : resolver.mockCondition(ofModuleNamed: moduleName),
				storedSignatures: readFromModuleInfo ? storedSignatures(of: seam.concreteInstantiable, inModuleNamed: moduleName) : nil,
				storedBodySteps: readsStoredSeamSignatures && readFromModuleInfo ? storedBodySteps(ofModuleNamed: moduleName) : nil,
			)
		}
		/// The public mock of `publicMock`, of the module named `moduleName`, whose visible declarations are resolved only
		/// when the generator computes its plan.
		func foreignPublicMock(_ publicMock: Instantiable, ofModuleNamed moduleName: String) -> SeamResolution.ForeignPublicMock {
			// The plans the module's own run computed, when its module info carries one of this mock.
			var storedPlans: StoredPublicMockPlans?
			if readsStoredSeamSignatures,
			   resolver.readsModuleInfo(ofModuleNamed: moduleName),
			   storedPublicMockTypesByModuleName[moduleName]?.contains(publicMock.concreteInstantiable) == true
			{
				storedPlans = moduleInfoView.storedPublicMockPlansByModuleName[moduleName]?.stored
			}
			return SeamResolution.ForeignPublicMock(
				declaringModule: ModuleIdentity(moduleName: moduleName, packageName: publicMock.packageName),
				visibleDeclarations: { try resolver.visibleDeclarations(ofModuleNamed: moduleName) },
				callComment: resolver.readsModuleInfo(ofModuleNamed: moduleName) ? .moduleInfo(declaringModuleName: moduleName) : .plugin,
				declaringModuleMockCondition: resolver.mockCondition(ofModuleNamed: moduleName),
				storedPlans: storedPlans,
				moduleNamesRead: { resolver.moduleNamesRead(byRunOfModuleNamed: moduleName) },
			)
		}
		for seam in seamInstantiables {
			if seam.sourceFilePath.map(ownFilePaths.contains) == true {
				generatedSeams.insert(seam.concreteInstantiable)
			} else if let moduleName = seam.moduleName {
				foreignSeams[seam.concreteInstantiable] = foreignSeam(seam, ofModuleNamed: moduleName)
			}
		}
		for publicMock in publicMockInstantiables {
			guard let moduleName = publicMock.moduleName else { continue }
			foreignPublicMocks[publicMock.concreteInstantiable] = foreignPublicMock(publicMock, ofModuleNamed: moduleName)
		}
		// Under the plugin's target graph, which names this module, callers compute this module's seams from the
		// files the graph lists, which leaves out the directories its configuration adds.
		let callersComputeFromTargetGraph = module.moduleName.map { membership?.dependencyModuleNames(ofModuleNamed: $0) != nil } ?? false
		// The declarations the callers of this module's seams see, when some declaration this run sees is not among
		// them: resolved as the callers resolve them, so a seam's signature can be computed over the callers' view and
		// compared with this run's. A module whose name is unknown has no callers computing a signature. Under module info
		// the callers see exactly what this run reads: every module info names its module, and the views carry the
		// declarations of every module this run read.
		let callersVisibleInstantiables: [TypeDescription: Instantiable]?
		// The callers see the plain type declarations of the modules they see, each with its module.
		var callersVisiblePlainTypeDeclarations = [PlainTypeDeclaration]()
		if !generatedSeams.isEmpty || declaresPublicMock,
		   callersComputeFromTargetGraph,
		   let moduleName = module.moduleName,
		   // A declaration the graph places in no module is in a directory the configuration adds.
		   unnormalizedInstantiables.contains(where: { $0.moduleName == nil }) || plainTypeDeclarations.contains(where: { $0.moduleName == nil })
		{
			let callersVisibleModuleNames = Self.visibleModuleNames(from: moduleName, in: membership)
			callersVisiblePlainTypeDeclarations = plainTypeDeclarations.filter { $0.moduleName.map(callersVisibleModuleNames.contains) == true }
			callersVisibleInstantiables = try resolver.resolved(
				unnormalizedInstantiables.filter { $0.moduleName.map(callersVisibleModuleNames.contains) == true },
				plainTypeDeclarations: callersVisiblePlainTypeDeclarations,
				fromModuleNamed: moduleName,
			)
		} else {
			callersVisibleInstantiables = nil
		}
		// Under module info, the seams and public mocks each module whose signatures a nested computation computes sees
		// among the modules it depends on, read from the views: never this run's global maps, which hold the seams and
		// public mocks of the modules this run was given alone.
		let foreignDeclarationsSeenByModule: [String: SeamResolution.ForeignDeclarations]?
		// Under the target graph, the global maps hold the seams and public mocks of every module that the graph lists, of which
		// a module sees those of the modules it depends on.
		let moduleNamesSeenByModule: (@Sendable (String) -> Set<String>)?
		if membership?.isTargetGraph == true {
			foreignDeclarationsSeenByModule = nil
			moduleNamesSeenByModule = { Generate.visibleModuleNames(from: $0, in: membership) }
		} else {
			var seenByModule = [String: SeamResolution.ForeignDeclarations]()
			// In module name order; a module's seams and public mocks are read once, whichever module sees them first.
			for (moduleName, entry) in moduleInfoView.declarationsByModuleName.sorted(by: { $0.key < $1.key }) where entry.declaresSeamOrPublicMock {
				var seenSeams = [TypeDescription: SeamResolution.ForeignSeam]()
				var seenPublicMocks = [TypeDescription: SeamResolution.ForeignPublicMock]()
				for dependency in (moduleInfoView.identitiesByModuleName[moduleName]?.dependencyModuleNames ?? []).compactMap({ moduleInfoView.declarationsByModuleName[$0] }) {
					for instantiable in dependency.instantiables where instantiable.moduleName == dependency.moduleName {
						if instantiable.generatesDependencyTree {
							seenSeams[instantiable.concreteInstantiable] = foreignSeam(instantiable, ofModuleNamed: dependency.moduleName)
						}
						if instantiable.generateMock == .public {
							seenPublicMocks[instantiable.concreteInstantiable] = foreignPublicMock(instantiable, ofModuleNamed: dependency.moduleName)
						}
					}
				}
				seenByModule[moduleName] = SeamResolution.ForeignDeclarations(seams: seenSeams, publicMocks: seenPublicMocks)
			}
			foreignDeclarationsSeenByModule = seenByModule
			moduleNamesSeenByModule = nil
		}
		return SeamResolution(
			currentModule: ModuleIdentity(moduleName: module.moduleName, packageName: module.packageName),
			currentModuleMockCondition: Self.mockCondition(of: configuration),
			generatedSeams: generatedSeams,
			foreignSeams: foreignSeams,
			foreignPublicMocks: foreignPublicMocks,
			foreignDeclarationsSeenByModule: foreignDeclarationsSeenByModule,
			moduleNamesSeenByModule: moduleNamesSeenByModule,
			moduleNamesBeneath: moduleNamesSeenByModule ?? { moduleName in
				Generate.moduleNames(reachedFrom: moduleName) { moduleInfoView.identitiesByModuleName[$0]?.dependencyModuleNames ?? (module.moduleName == $0 ? module.dependencyModuleNames : []) }
			},
			callersComputeFromTargetGraph: callersComputeFromTargetGraph,
			callersVisibleInstantiables: callersVisibleInstantiables,
			callersVisiblePlainTypeDeclarations: callersVisiblePlainTypeDeclarations,
			// Every build tool plugin's run is given a manifest or an output directory. Any other run – Bazel's, Tuist's, a
			// custom script's – reads only the modules whose module info it is given.
			carriesUnreadTypeComment: swiftManifest == nil && outputDirectory == nil,
			// The configuration of the module this run generates, which declares the seams it generates.
			generatesPlainDependencyTreeInitializers: configuration?.generatePlainDependencyTreeInitializers ?? false,
			modulesNotListed: membership?.isTargetGraph == true || moduleInfoView.viewOnlyDeclarations.isEmpty ? nil : SeamResolution.ModulesNotListed(
				declarations: { resolver.declarationsOfEveryModule(beneathModuleNamed: module.moduleName) },
				requireEveryDeclaration: {
					if let projectedModuleName = moduleInfoView.projectedSeamTypesTakingNoBuilderByModuleName.keys.min() {
						throw ModuleProjectionInsufficiency(moduleName: projectedModuleName)
					}
				},
				moduleNamesToList: transitiveModuleInfoFilePath == nil ? moduleInfoView.viewOnlyDeclarations.filter { !$0.instantiables.isEmpty }.map(\.moduleName).sorted() : [],
			),
		)
	}

	/// The module each type `viewOnlyDeclarations` declare is declared in, with the module the run was given whose view
	/// carries it: the one the run reaches it through on the shortest path along the module graph, the first by name on a
	/// tie.
	private static func viewDeclaringModules(of viewOnlyDeclarations: [ViewedModule], in moduleInfoView: MergedModuleInfoView) -> [TypeDescription: DependencyTreeGenerator.ViewDeclaringModule] {
		guard !viewOnlyDeclarations.isEmpty else { return [:] }
		// Breadth first from the modules the run was given, in name order, so each module is reached by the first of the
		// shortest paths. Every module a view carries declarations of is in the module graph the views carry, which
		// reaches it from a module the run was given.
		var viewDeclaringModules = [TypeDescription: DependencyTreeGenerator.ViewDeclaringModule]()
		var reachedModuleNames = moduleInfoView.directModuleNames
		var modulesToVisit = moduleInfoView.directModuleNames.sorted().map { (moduleName: $0, throughModuleName: $0) }
		var visitIndex = 0
		while visitIndex < modulesToVisit.count {
			let (moduleName, throughModuleName) = modulesToVisit[visitIndex]
			visitIndex += 1
			for dependencyModuleName in moduleInfoView.identitiesByModuleName[moduleName]?.dependencyModuleNames ?? [] where reachedModuleNames.insert(dependencyModuleName).inserted {
				modulesToVisit.append((moduleName: dependencyModuleName, throughModuleName: throughModuleName))
				// A declaration in a directory the module's `#SafeDIConfiguration` adds records no module, but the module's
				// `.safedi` carries it, so listing the module fulfills it as well.
				for instantiable in moduleInfoView.declarationsByModuleName[dependencyModuleName]?.instantiables ?? [] where !instantiable.mockOnly {
					for instantiableType in instantiable.instantiableTypes {
						viewDeclaringModules[instantiableType] = DependencyTreeGenerator.ViewDeclaringModule(moduleName: dependencyModuleName, throughModuleName: throughModuleName)
					}
				}
			}
		}
		return viewDeclaringModules
	}

	/// The declarations a module sees, as `seamResolution` reads them for the seams and public mocks it declares.
	/// Resolves the declarations a module sees as its own run resolves them, from what this run read: a module info's
	/// view, or the files the target graph lists.
	private struct VisibleDeclarationsResolver: Sendable {
		init(
			unnormalizedInstantiables: [Instantiable],
			plainTypeDeclarations: [PlainTypeDeclaration],
			configurations: [SafeDIConfiguration],
			directModulesByName: [String: ModuleInfo],
			moduleInfoView: MergedModuleInfoView,
			membership: ModuleMembership?,
		) {
			self.unnormalizedInstantiables = unnormalizedInstantiables
			self.plainTypeDeclarations = plainTypeDeclarations
			self.configurations = configurations
			self.directModulesByName = directModulesByName
			self.moduleInfoView = moduleInfoView
			self.membership = membership
			dependencyModuleNamesByModuleName = moduleInfoView.identitiesByModuleName.mapValues(\.dependencyModuleNames)
		}

		/// Whether the declarations the module named `moduleName` sees are read from its module info rather than from
		/// the files the target graph lists.
		func readsModuleInfo(ofModuleNamed moduleName: String) -> Bool {
			moduleInfoView.identitiesByModuleName[moduleName] != nil && moduleInfoView.declarationsByModuleName[moduleName] != nil
		}

		/// The modules whose declarations `visibleDeclarations(ofModuleNamed:)` takes from module info, the module named `moduleName`
		/// among them: none for a module read from the files the target graph lists.
		func moduleNamesRead(byRunOfModuleNamed moduleName: String) -> Set<String> {
			guard readsModuleInfo(ofModuleNamed: moduleName), let identity = moduleInfoView.identitiesByModuleName[moduleName] else { return [] }
			return Set((identity.dependencyModuleNames + [moduleName]).filter { moduleInfoView.declarationsByModuleName[$0] != nil })
		}

		/// The condition the module named `moduleName` guards its mocks with.
		func mockCondition(ofModuleNamed moduleName: String) -> MockCondition {
			if let identity = moduleInfoView.identitiesByModuleName[moduleName], moduleInfoView.declarationsByModuleName[moduleName] != nil {
				// A module info holds the condition the module read its declarations under.
				MockCondition(identity.mockConditionalCompilation)
			} else {
				// This run read the module's files under its own mock condition, while the module reads them under
				// the one its own configuration names: of the configurations this run read, the one in a file the
				// graph attributes to the module.
				Generate.mockCondition(of: configurations.first { configuration in
					configuration.sourceFilePath.flatMap { membership?.declaringModule(ofFileAt: $0)?.moduleName } == moduleName
				})
			}
		}

		/// The declarations the module named `moduleName` sees.
		func visibleDeclarations(ofModuleNamed moduleName: String) throws -> SeamResolution.VisibleDeclarations {
			if let identity = moduleInfoView.identitiesByModuleName[moduleName], let entry = moduleInfoView.declarationsByModuleName[moduleName] {
				// A projection leaves out the declarations only its module's run can name, which computing what that module
				// sees needs.
				if let projectedModuleName = ([moduleName] + identity.dependencyModuleNames).first(where: { moduleInfoView.projectedSeamTypesTakingNoBuilderByModuleName[$0] != nil }) {
					throw ModuleProjectionInsufficiency(moduleName: projectedModuleName)
				}
				// The module's declarations and those of each module it depends on directly, which its own run read. Every
				// view carries them for a module that declares a seam or a public mock, the only modules whose visible
				// declarations are read, so each lookup finds its module; one that did not would leave out declarations
				// the module's run did not read either.
				// A module this run was given is read from its own file, whose declarations carry their ranked locations, so
				// a diagnostic about one names its file; only a module a view alone carries is read without them.
				func declarations(ofModuleNamed moduleName: String) -> (instantiables: [Instantiable], plainTypeDeclarations: [PlainTypeDeclaration])? {
					if let directModule = directModulesByName[moduleName] {
						(directModule.instantiables, directModule.plainTypeDeclarations)
					} else {
						moduleInfoView.declarationsByModuleName[moduleName].map { ($0.instantiables, $0.plainTypeDeclarations) }
					}
				}
				var instantiables = directModulesByName[moduleName]?.instantiables ?? entry.instantiables
				var visiblePlainTypeDeclarations = directModulesByName[moduleName]?.plainTypeDeclarations ?? entry.plainTypeDeclarations
				for dependency in identity.dependencyModuleNames.compactMap(declarations(ofModuleNamed:)) {
					instantiables += dependency.instantiables
					visiblePlainTypeDeclarations += dependency.plainTypeDeclarations
				}
				// A module info holds the module's declarations as the module read them, and the condition it read them under.
				return try SeamResolution.VisibleDeclarations(
					instantiables: resolved(instantiables, plainTypeDeclarations: visiblePlainTypeDeclarations, fromModuleNamed: moduleName),
					plainTypeDeclarations: visiblePlainTypeDeclarations,
				)
			} else {
				// The module is in the target graph: a declaration's module is named only by the graph, or by the
				// options, which name this run's own module.
				let visibleModuleNames = Generate.visibleModuleNames(from: moduleName, in: membership)
				let instantiables = unnormalizedInstantiables.filter { $0.moduleName.map(visibleModuleNames.contains) == true }
				let visiblePlainTypeDeclarations = plainTypeDeclarations.filter { $0.moduleName.map(visibleModuleNames.contains) == true }
				return try SeamResolution.VisibleDeclarations(
					instantiables: resolved(instantiables, plainTypeDeclarations: visiblePlainTypeDeclarations, fromModuleNamed: moduleName),
					plainTypeDeclarations: visiblePlainTypeDeclarations,
				)
			}
		}

		/// What the run's module would see if its list named every module beneath it. Two modules that the list leaves out may each declare
		/// a type of one name, which no list could hold. Such a type is what the run's own list says, or else one of those that several
		/// declarations fulfill; it keeps nothing else from being seen.
		func declarationsOfEveryModule(beneathModuleNamed moduleName: String?) -> SeamResolution.VisibleDeclarations {
			let moduleName = moduleName ?? ""
			let notListed = moduleInfoView.viewOnlyDeclarations
			let everyPlainTypeDeclaration = notListed.flatMap(\.plainTypeDeclarations) + plainTypeDeclarations
			var (instantiables, typesOfSeveralDeclarations) = resolveSafeDIFulfilledTypesToldApart(instantiables: toldApart(notListed.flatMap(\.instantiables) + unnormalizedInstantiables, plainTypeDeclarations: everyPlainTypeDeclaration, fromModuleNamed: moduleName))
			let holdsEveryDeclaration = typesOfSeveralDeclarations.isEmpty
			if !holdsEveryDeclaration {
				let listed = resolveSafeDIFulfilledTypesToldApart(instantiables: toldApart(unnormalizedInstantiables, plainTypeDeclarations: plainTypeDeclarations, fromModuleNamed: moduleName)).fulfilledTypes
				for (type, instantiable) in listed where typesOfSeveralDeclarations.remove(type) != nil {
					instantiables[type] = instantiable
				}
			}
			return SeamResolution.VisibleDeclarations(instantiables: instantiables, plainTypeDeclarations: everyPlainTypeDeclaration, typesOfSeveralDeclarations: typesOfSeveralDeclarations, holdsEveryDeclaration: holdsEveryDeclaration)
		}

		/// `instantiables` as the module named `moduleName` resolves them, and `plainTypeDeclarations` that they read.
		func resolved(_ instantiables: [Instantiable], plainTypeDeclarations: [PlainTypeDeclaration], fromModuleNamed moduleName: String) throws -> [TypeDescription: Instantiable] {
			try resolveSafeDIFulfilledTypes(instantiables: toldApart(instantiables, plainTypeDeclarations: plainTypeDeclarations, fromModuleNamed: moduleName))
		}

		/// `instantiables` as the module named `moduleName` names them.
		private func toldApart(_ instantiables: [Instantiable], plainTypeDeclarations: [PlainTypeDeclaration], fromModuleNamed moduleName: String) -> [Instantiable] {
			let viewer = ModuleIdentity(moduleName: moduleName, packageName: instantiables.first { $0.moduleName == moduleName }?.packageName)
			func modulesRead(byRunOfModuleNamed moduleName: String) -> TypeAccessProof.ModuleReach.ModulesRead {
				Generate.modulesRead(byRunOfModuleNamed: moduleName, dependencyModuleNamesByModuleName: dependencyModuleNamesByModuleName, membership: membership)
			}
			return distinguishingTypesUnnameable(
				from: viewer,
				among: normalizingInstantiableTypes(
					of: instantiables,
					plainTypeDeclarations: plainTypeDeclarations,
					reach: TypeAccessProof.ModuleReach(viewer: viewer, instantiables: instantiables, plainTypeDeclarations: plainTypeDeclarations, modulesReadByRunOfModule: modulesRead(byRunOfModuleNamed:)),
				),
				plainTypeDeclarations: plainTypeDeclarations,
				modulesRead: modulesRead(byRunOfModuleNamed:),
			)
		}

		private let unnormalizedInstantiables: [Instantiable]
		private let plainTypeDeclarations: [PlainTypeDeclaration]
		private let configurations: [SafeDIConfiguration]
		private let directModulesByName: [String: ModuleInfo]
		private let moduleInfoView: MergedModuleInfoView
		private let membership: ModuleMembership?
		private let dependencyModuleNamesByModuleName: [String: [String]]
	}

	/// The condition a module whose configuration is `configuration` guards its mocks and mock-only declarations with,
	/// as the module's own run reads them: `DEBUG` for a module that declares no configuration.
	private static func mockCondition(of configuration: SafeDIConfiguration?) -> MockCondition {
		MockCondition(configuration.map(\.mockConditionalCompilation) ?? "DEBUG")
	}

	/// The modules whose declarations the run of `generate` for the module named `moduleName` reads, itself included, as
	/// this run knows them: the modules whose module info that run read, which the module info this run reads for the
	/// module names (`dependencyModuleNamesByModuleName`), or else, under the target graph, every module the module
	/// depends on, directly or not, whose files that run's input CSV lists (`visibleModuleNames(from:in:)`). These are
	/// the modules whose declarations `seamResolution` computes the signature of a seam the module declares from
	/// (`visibleDeclarations(ofModuleNamed:)`). Only the target graph lists every module the module can import: a module
	/// of a run given module info files can import a module beneath one it lists, which its run does not read.
	private static func modulesRead(
		byRunOfModuleNamed moduleName: String,
		dependencyModuleNamesByModuleName: [String: [String]],
		membership: ModuleMembership?,
	) -> TypeAccessProof.ModuleReach.ModulesRead {
		if let dependencyModuleNames = dependencyModuleNamesByModuleName[moduleName] {
			TypeAccessProof.ModuleReach.ModulesRead(moduleNames: Set([moduleName] + dependencyModuleNames), includesEveryModuleItCanImport: false)
		} else {
			TypeAccessProof.ModuleReach.ModulesRead(
				moduleNames: visibleModuleNames(from: moduleName, in: membership),
				includesEveryModuleItCanImport: membership?.dependencyModuleNames(ofModuleNamed: moduleName) != nil,
			)
		}
	}

	/// The modules whose declarations a module named `moduleName` sees under the target graph `membership` describes:
	/// itself and, transitively, the modules it depends on. The graph lists every module whose files it names
	/// (`ModuleMembership.dependencyModuleNames(ofModuleNamed:)`).
	private static func visibleModuleNames(from moduleName: String, in membership: ModuleMembership?) -> Set<String> {
		moduleNames(reachedFrom: moduleName) { membership?.dependencyModuleNames(ofModuleNamed: $0) ?? [] }
	}

	/// The module named `moduleName` with every module that `dependencyModuleNames` leads to from it.
	private static func moduleNames(reachedFrom moduleName: String, dependencyModuleNames: (String) -> [String]) -> Set<String> {
		var visibleModuleNames: Set<String> = [moduleName]
		var moduleNamesToVisit = [moduleName]
		while let visitedModuleName = moduleNamesToVisit.popLast() {
			for dependencyModuleName in dependencyModuleNames(visitedModuleName) where visibleModuleNames.insert(dependencyModuleName).inserted {
				moduleNamesToVisit.append(dependencyModuleName)
			}
		}
		return visibleModuleNames
	}

	/// Which module this run's own files belong to, as the build system tells it, or `nil` when it tells nothing. The
	/// options, when either is given, describe a build system that runs `generate` once per module. Otherwise the target
	/// graph the SafeDIGenerator plugin writes beside its input CSV describes the files, when there is one.
	/// - Parameters:
	///   - targetGraphInputSourcesFilePath: The input CSV beside which a target graph is read, or `nil` for a run that
	///     reads none.
	///   - inputProjectFilePaths: The files the input CSV and `--include` name, spelled by `comparisonFilePaths`, read
	///     only when a module or package name is given.
	///   - comparisonFilePaths: How this run compares paths.
	private func moduleMembership(
		targetGraphInputSourcesFilePath: String?,
		inputProjectFilePaths: @autoclosure () -> Set<ProjectFilePath>,
		comparisonFilePaths: ProjectFilePaths,
	) throws -> ModuleMembership? {
		if moduleName != nil || packageName != nil {
			ModuleMembership(
				moduleName: moduleName,
				packageName: packageName,
				inputFilePaths: inputProjectFilePaths(),
				filePathsSpelledBy: comparisonFilePaths,
			)
		} else if let targetGraphInputSourcesFilePath,
		          let targetGraph = try PluginTargetGraph(besideInputSourcesFileAt: targetGraphInputSourcesFilePath)
		{
			ModuleMembership(targetGraph: targetGraph)
		} else {
			nil
		}
	}

	/// The files the input CSV and `--include` name.
	private struct InputFiles {
		/// - Parameters:
		///   - foundFilePaths: The Swift files `--include` names, as `findSwiftFiles(inDirectories:)` found them.
		///   - listedFilePaths: The files the input CSV lists, as it spells them.
		init(foundFilePaths: Set<NormalizedFilePath>, listedFilePaths: [String]) {
			self.foundFilePaths = foundFilePaths
			self.listedFilePaths = listedFilePaths
			filePaths = Set(foundFilePaths.map(\.path)).union(listedFilePaths)
		}

		/// Each file as the parse names it: as `--include` found it, normalized, or as the input CSV spells it.
		let filePaths: Set<String>

		/// Each file as `comparisonFilePaths` spells it for comparison. A file `--include` found is normalized already,
		/// so only the input CSV's paths are normalized, since normalizing a path costs far more than comparing one.
		/// `generate` calls this at most once per run.
		func projectFilePaths(comparedBy comparisonFilePaths: ProjectFilePaths) -> Set<ProjectFilePath> {
			Set(foundFilePaths.map(comparisonFilePaths.projectFilePath(of:)))
				.union(listedFilePaths.map(comparisonFilePaths.projectFilePath(of:)))
		}

		private let foundFilePaths: Set<NormalizedFilePath>
		private let listedFilePaths: [String]
	}

	private func findGenerateSwiftFiles() async throws -> InputFiles {
		let foundFilePaths = try await findSwiftFiles(inDirectories: include)
		let listedFilePaths = try swiftSourcesFilePath.map { swiftSourcesFilePath in
			// safedi-source-rule: allow outsideRead — the input list, before the module is assembled, which every run makes again, one the generate skip admits included; the digest covers the files it names (`GenerateSkip.Digest.Entry.inputFiles`).
			try String(contentsOfFile: swiftSourcesFilePath, encoding: .utf8).parsedPathListCSV()
		} ?? []
		return InputFiles(foundFilePaths: foundFilePaths, listedFilePaths: listedFilePaths)
	}

	/// Whether this run writes the module's info for other modules to read, and has no target graph that would tell it
	/// which of the module's types they name: a build system that runs `generate` once per module, such as the Bazel
	/// rule or the Tuist plugin. Such a run keeps every plain type declaration another module can name.
	private var writesModuleInfoWithoutTargetGraph: Bool {
		moduleInfoOutput != nil && swiftManifest == nil
	}

	/// Whether a file imports a module this run read nothing of: under the plugin's target graph, a module the graph does
	/// not hold; in a run that reads or writes module info, one whose module info it was not given. `nil` for a run that
	/// does neither, as the Xcode project plugin's, since it cannot tell which modules it read. `SafeDI` itself declares
	/// nothing SafeDI reads.
	/// It reads only the imports of the run's own files: another module's file may be out of the run's reach (Bazel's
	/// sandbox gives `generate` only its own sources), and a path another project recorded may name a different file of
	/// this one.
	/// - Parameters:
	///   - dependentModuleInfo: The module info this run read.
	///   - isOwnFile: Whether a file is one of the run's own files.
	private func unreadImports(
		membership: ModuleMembership?,
		dependentModuleInfo: [ModuleInfo],
		isOwnFile: @escaping @Sendable (String) -> Bool,
		comparisonFilePaths: ProjectFilePaths,
		conditionalCompilation evaluator: ConditionalCompilationEvaluator,
	) -> DependencyTreeGenerator.UnreadImports? {
		let integration: DependencyTreeGenerator.UnreadImports.Integration
		let moduleNamesRead: Set<String>
		if let targetGraphModuleNames = membership?.targetGraphModuleNames {
			integration = .targetGraph
			moduleNamesRead = targetGraphModuleNames
		} else if writesModuleInfoWithoutTargetGraph || dependentModuleInfoFilePath != nil {
			integration = .moduleInfo
			// Every module info names its module (`--module-info-output` requires `--module-name`).
			moduleNamesRead = Set(dependentModuleInfo.compactMap(\.moduleName))
		} else {
			return nil
		}
		return DependencyTreeGenerator.UnreadImports(integration: integration) { filePath in
			// A declaration records its file as this run named it: relative to the project root, or else to the working
			// directory, or absolute.
			isOwnFile(filePath)
				? importedModuleNames(ofFileAt: comparisonFilePaths.projectFilePath(of: filePath).path, conditionalCompilation: evaluator)
				.map { !$0.isSubset(of: moduleNamesRead.union([Self.safeDIModuleName])) }
				: nil
		}
	}

	/// The module SafeDI's macros and wrappers are declared in, which declares no `@Instantiable` type.
	private static let safeDIModuleName = "SafeDI"

	/// Loads the parsed `ModuleInfo` for this module. When scan ran earlier
	/// (plugin-setup subprocess of this same build, or this command's own
	/// scan for `--output-directory`), it persisted the parsed result
	/// alongside the manifest; reading that JSON is dramatically cheaper
	/// than re-parsing every Swift file through SwiftParser.
	///
	/// Returns `(module, isFromCache)`. On a cache hit the returned module
	/// already includes files discovered through
	/// `#SafeDIConfiguration.additionalDirectoriesToInclude`, so the caller
	/// should skip its additional-directory re-parse.
	///
	/// Cache is only consulted when `include` is empty — CLI callers who
	/// pass `--include` expect those directories scanned afresh, and scan
	/// doesn't see `--include`.
	///
	/// The cache is also bypassed when any file scan read reports
	/// modification times other than those scan recorded before reading it —
	/// e.g. a manual `generate` invocation after a source edit without
	/// rerunning `scan` would otherwise consume stale parse results and emit
	/// stale code. Plugin-driven builds rerun `scan` every build, so this
	/// check passes on the fast path, at one or two system calls per input.
	///
	/// A cache that cannot be read (cut short, corrupted, or written by a
	/// SafeDITool whose cached types are laid out differently; see
	/// `BinaryFile`) falls through to a fresh parse rather than aborting
	/// the build — the cache is an optimization sidecar, not a correctness
	/// requirement.
	///
	/// - Parameters:
	///   - inputFilePaths: The files `generate` was given, which with `include` empty are exactly the CSV's paths.
	///   - manifestPath: The path of the manifest `generate` runs with: the one passed with `--swift-manifest`, or,
	///     with `--output-directory`, the one the inline scan just wrote, whose cache spares parsing every file twice.
	///   - manifest: The manifest `generate` runs with, whose `configurationFilePaths` name the files that can
	///     declare this module's configuration. In multi-module builds the CSV includes every module's files, so
	///     several configurations may be present; without a manifest every input file belongs to this module.
	///   - projectFilePaths: How the manifest's project spells its files, or `nil` without a project root.
	///   - ownProjectFilePaths: The module's own files (see `ownProjectFilePaths`).
	///   - comparisonFilePaths: How this run compares paths.
	///   - activeCompilationConditions: The conditions supplied on the command line and through the manifest.
	private func parsedModule(
		inputFilePaths: Set<String>,
		manifestPath: String?,
		manifest: SafeDIToolManifest?,
		projectFilePaths: ProjectFilePaths?,
		ownProjectFilePaths: Set<ProjectFilePath>,
		comparisonFilePaths: ProjectFilePaths,
		activeCompilationConditions: Set<String>,
	) async throws -> (module: ParsedModule, isFromCache: Bool) {
		// Only `scan` writes a cache, beside a manifest that records its project root.
		if include.isEmpty,
		   let manifestPath,
		   let manifest,
		   let projectFilePaths,
		   let cached = try await loadCachedModule(
		   	manifestPath: manifestPath,
		   	inputFilePaths: inputFilePaths,
		   	// The cached `ModuleInfo` names files as scan recorded them in the manifest.
		   	configurationFilePaths: Set(manifest.configurationFilePaths),
		   	mockScopedFilePaths: manifest.mockScopedFilePaths.map(Set.init),
		   	projectFilePaths: projectFilePaths,
		   	activeCompilationConditions: activeCompilationConditions,
		   )
		{
			return (cached, true)
		} else {
			// Without a list of the module's own files, every input is one, which needs no path spelled for comparison.
			let isReadingModuleFile: (String) -> Bool = if manifest?.mockScopedFilePaths != nil {
				Self.isOwnFile(ownProjectFilePaths: ownProjectFilePaths, comparisonFilePaths: comparisonFilePaths)
			} else {
				{ _ in true }
			}
			// The manifest's configuration files, matched among the CSV's paths.
			let configurationFilePaths = manifest.map { $0.configurationFilePaths(among: inputFilePaths, in: projectFilePaths) } ?? inputFilePaths
			guard let projectFilePaths else {
				// Without a project root, a fresh parse names each file as the CSV does.
				return try await (
					parseModule(
						filePaths: inputFilePaths,
						configurationFilePaths: configurationFilePaths,
						activeCompilationConditions: activeCompilationConditions,
						keepsTypeDeclarationsOtherModulesCanName: writesModuleInfoWithoutTargetGraph,
						isReadingModuleFile: isReadingModuleFile,
					).module,
					false,
				)
			}
			// With one, each file is parsed under the path scan parses it under and named as the manifest names it, as
			// scan's cache names it, so the module is the same whether `generate` reads the cache or parses afresh.
			// Spelling a path goes through the file system, so the paths are spelled concurrently, as scan spells them.
			let projectFilePathsByInputPath = await Array(inputFilePaths).concurrentlyMapped { ($0, projectFilePaths.projectFilePath(of: $0)) }
			var scannedPathsByInputPath = [String: String]()
			var fileNamesByScannedPath = [String: String]()
			for (inputPath, projectFilePath) in projectFilePathsByInputPath {
				scannedPathsByInputPath[inputPath] = projectFilePath.path
				fileNamesByScannedPath[projectFilePath.path] = projectFilePaths.manifestPath(of: projectFilePath)
			}
			return try await (
				parseModule(
					filePaths: Set(scannedPathsByInputPath.values),
					configurationFilePaths: Set(configurationFilePaths.compactMap { scannedPathsByInputPath[$0] }),
					activeCompilationConditions: activeCompilationConditions,
					keepsTypeDeclarationsOtherModulesCanName: writesModuleInfoWithoutTargetGraph,
					isReadingModuleFile: isReadingModuleFile,
					fileNamesByParsedPath: fileNamesByScannedPath,
				).module,
				false,
			)
		}
	}

	private func loadCachedModule(
		manifestPath: String,
		inputFilePaths: Set<String>,
		configurationFilePaths: Set<String>,
		mockScopedFilePaths: Set<String>?,
		projectFilePaths: ProjectFilePaths,
		activeCompilationConditions: Set<String>,
	) async throws -> ParsedModule? {
		let cacheURL = scannedModuleInfoURL(forManifestPath: manifestPath)

		// Treat a missing cache and one that cannot be read as cache misses, not hard errors — the
		// cache may be corrupted or have been written by a SafeDITool whose cached types are laid
		// out differently, such as one that recorded no modification times.
		// safedi-source-rule: allow outsideRead — scan’s cache, before the module is assembled, which every run makes again, one the generate skip admits included, whose result the digest covers as the module (`GenerateSkip.Digest.Entry.module`).
		guard let data = try? Data(contentsOf: cacheURL),
		      let cached = try? CachedScannedModuleInfo(scanCacheData: data)
		else { return nil }

		// Bypass the cache if the current CSV's file set differs from what
		// scan observed — a custom script could reuse a manifest path with a
		// changed CSV, in which case the cached ModuleInfo is for the wrong
		// input set. Plugin-driven builds always pair scan+generate with the
		// same CSV, so this check is effectively free on the fast path.
		// (An unreadable CSV never reaches here: `run` reads it first and
		// surfaces the missing-file error.)
		guard inputFilePaths == Set(cached.csvInputPaths) else {
			return nil
		}

		// Bypass the cache if new Swift files have been added to any of the
		// `additionalDirectoriesToInclude` directories since scan ran. The
		// modification-time check below only catches files scan already knew
		// about — it would miss a newly-added file whose path doesn't appear in
		// `cached.scannedInputs`.
		if !cached.additionalDirectories.isEmpty {
			let currentAdditionalFiles = await (try? findSwiftFiles(inDirectories: cached.additionalDirectories.map(\.path))) ?? []
			// Compared as scan compared the files it found with the inputs.
			guard Set(currentAdditionalFiles.map(projectFilePaths.projectFilePath(of:)))
				== Set(cached.additionalInputAbsolutePaths.map(projectFilePaths.projectFilePath(of:)))
			else {
				return nil
			}
		}

		// Bypass the cache if any file scan read reports different
		// modification times than scan recorded before reading it: edited,
		// touched, moved back in time, deleted, or a symbolic link pointed
		// elsewhere. We check every path scan read (including files reached
		// through `#SafeDIConfiguration.additionalDirectoriesToInclude`,
		// which don't appear in `findGenerateSwiftFiles()`'s output).
		guard cached.scannedInputs.allSatisfy({ scannedInput in
			FileModificationStamp(ofFileAtPath: scannedInput.path) == scannedInput.modificationStamp
		}) else {
			return nil
		}
		// Scan rejected more than one configuration in scope, so the first by path is the module's.
		let configuration = (cached.moduleInfo.configurations + cached.conditionSensitiveFileScans.flatMap(\.fileScan.configurations))
			.filter { configuration in
				guard let sourceFilePath = configuration.sourceFilePath else { return false }
				return configurationFilePaths.contains(sourceFilePath)
			}
			.sorted { ($0.sourceFilePath ?? "") < ($1.sourceFilePath ?? "") }
			.first
		let evaluator = conditionalCompilationEvaluator(
			activeCompilationConditions: activeCompilationConditions,
			configuration: configuration,
		)
		// Scan kept the plain declarations of the types its walk's declarations mention, which these conditions can select
		// differently. The module's files are named as the manifest names them, which is how it lists its own files.
		guard let fileScans = try await refreshed(
		      	cached.conditionSensitiveFileScans,
		      	from: cached,
		      	activeCompilationConditions: activeCompilationConditions,
		      	evaluator: evaluator,
		      	keepingDeclarationsOfTypesNamed: cached.keptPlainTypeNames,
		      	mentionedByModuleInfo: cached.moduleInfo,
		      	keepsTypeDeclarationsOtherModulesCanName: writesModuleInfoWithoutTargetGraph,
		      	isReadingModuleFile: { mockScopedFilePaths?.contains($0) != false },
		      ),
		      let additionalFileScans = try await refreshed(
		      	cached.additionalConditionSensitiveFileScans,
		      	from: cached,
		      	activeCompilationConditions: activeCompilationConditions,
		      	evaluator: evaluator,
		      	keepingDeclarationsOfTypesNamed: cached.additionalKeptPlainTypeNames,
		      	mentionedByModuleInfo: nil,
		      	keepsTypeDeclarationsOtherModulesCanName: false,
		      	// A file reached through `additionalDirectoriesToInclude` is another module's.
		      	isReadingModuleFile: { _ in false },
		      )
		else {
			return nil
		}
		return ParsedModule(
			moduleInfo: cached.moduleInfo.adding(fileScans).including(cached.additionalModuleInfo.adding(additionalFileScans)),
			configuration: configuration,
			conditionalCompilationEvaluator: evaluator,
			additionalDirectories: cached.additionalDirectories,
			reservedTypeNameDeclarations: cached.reservedTypeNameDeclarations,
		)
	}

	/// What each file in `cachedFileScans` contributes under `activeCompilationConditions`, or `nil` when
	/// the module must be parsed afresh.
	///
	/// A file's scan records every bare condition whose value decided what the file contributed, so a
	/// file is walked again only when one of those has a different value now. The build settings
	/// usually report more conditions than the build tool plugin handed `scan`, such as `DEBUG` and
	/// `SWIFT_PACKAGE`, and only the files whose `#if` blocks consult them are walked again. Each is
	/// walked under the name scan gave it, so the locations it records read as scan's do.
	///
	/// A file that declares a configuration in any clause of its `#if` blocks could declare a different one
	/// now, or one where it declared none, which would change the evaluator every file is walked with, so
	/// then the whole module is parsed afresh. So is a module whose declarations, once its files are walked again, mention
	/// other types than scan's did (`mentionedTypeNames(of:)`), when `mentionedByModuleInfo` gives the module's other
	/// files: scan kept the plain declarations of the types its walk's declarations mention, and asserted the decisions
	/// that select a clause declaring one a mention names, and a fresh parse keeps and asserts those of the types the
	/// module's declarations mention now, in another file as in a file walked again. A top-level `@Instantiable` type's
	/// name is left out of both sides: its own declaration proves it, so no plain declaration of its name is read, and a
	/// `#if DEBUG` declaration that mentions one, the usual case, keeps the cache. The name stays in when a plain declaration
	/// the module keeps under a block with decisions shares it (`FileScan.keptGuardedPlainTypeNames`), such as a nested
	/// type of that name: a mention of it decides whether that block's decisions are asserted.
	///
	/// A file walked again keeps the plain type declarations, and asserts the decisions about them, of the types scan
	/// kept (`keptTypeNames`), and, when `keepsTypeDeclarationsOtherModulesCanName`, the `package` ones, as a fresh parse
	/// keeps them. A file that mentions no SafeDI marker but declares such a type is parsed again too: the conditions of
	/// its blocks select which of its declarations are read.
	/// - Parameter isReadingModuleFile: Whether the file a cached scan names, as the manifest names it, is one of the
	///   module's own files (see `parseModule`).
	private func refreshed(
		_ cachedFileScans: [CachedFileScan],
		from cached: CachedScannedModuleInfo,
		activeCompilationConditions: Set<String>,
		evaluator: ConditionalCompilationEvaluator,
		keepingDeclarationsOfTypesNamed keptTypeNames: KeptPlainTypeNames,
		mentionedByModuleInfo moduleInfo: ModuleInfo?,
		keepsTypeDeclarationsOtherModulesCanName: Bool,
		isReadingModuleFile: (String) -> Bool,
	) async throws -> [FileScan]? {
		let scanActiveCompilationConditions = Set(cached.activeCompilationConditions)
		func hasChangedValue(_ condition: String) -> Bool {
			scanActiveCompilationConditions.contains(condition) != activeCompilationConditions.contains(condition)
		}
		let staleFileScans = cachedFileScans.filter { cachedFileScan in
			cachedFileScan.fileScan.consultedCompilationConditions.contains(where: hasChangedValue)
		}
		guard !staleFileScans.contains(where: \.fileScan.outputFileDeclarations.declaresConfiguration) else {
			return nil
		}
		// safedi-source-rule: allow uniqueKeysWithValues — each cached scan names the file scan parsed under its own absolute path.
		let manifestPathByScannedPath = Dictionary(uniqueKeysWithValues: staleFileScans.map { ($0.scannedPath, $0.fileScan.path) })
		// Scan parsed every file under its absolute path, so the file is read from the name it is parsed under.
		let rescans = try await parseSwiftFilesDeclaringTypes(
			Set(staleFileScans.map(\.scannedPath)),
			conditionalCompilation: evaluator,
			keepingDeclarationsOfTypesNamed: keptTypeNames,
			keepsTypeDeclarationsOtherModulesCanName: keepsTypeDeclarationsOtherModulesCanName,
			isReadingModuleFile: { scannedPath in manifestPathByScannedPath[scannedPath].map(isReadingModuleFile) == true },
		)
		// safedi-source-rule: allow uniqueKeysWithValues — `parseSwiftFilesDeclaringTypes` walks or parses each path of a set once, and names each scan by the path it walked.
		let rescanByScannedPath = Dictionary(uniqueKeysWithValues: rescans.map { ($0.path, $0) })
		let staleScannedPaths = Set(staleFileScans.map(\.scannedPath))
		// A file that mentions no SafeDI marker and no longer declares a type scan kept contributes nothing, as in a fresh
		// parse.
		let refreshedFileScans = cachedFileScans.compactMap { cachedFileScan in
			if staleScannedPaths.contains(cachedFileScan.scannedPath) {
				rescanByScannedPath[cachedFileScan.scannedPath]?
					.relocated(to: cachedFileScan.fileScan.path)
			} else if cachedFileScan.fileScan.importOnlyConsultedCompilationConditions.contains(where: hasChangedValue) {
				// Only the file's imports depend on a changed condition, and its import segments hold them.
				cachedFileScan.fileScan.withImports(evaluatedWith: evaluator)
			} else {
				cachedFileScan.fileScan
			}
		}
		if let moduleInfo {
			// Scan kept the declarations, and asserted the decisions, of the types its declarations mentioned; a mention
			// that appeared or went away would change which a fresh parse keeps and asserts, in a file not walked again too.
			// Scan's names and these are both read without the top-level `@Instantiable` types of either walk, but for a
			// name a kept plain declaration under a block with decisions shares, whose decisions a mention of it decides.
			let guardedTypeNames = Set((cachedFileScans.map(\.fileScan) + refreshedFileScans).flatMap(\.keptGuardedPlainTypeNames))
			let exemptTypeNames = Set((moduleInfo.instantiables + cachedFileScans.flatMap(\.fileScan.instantiables) + refreshedFileScans.flatMap(\.instantiables)).compactMap { instantiable in
				instantiable.concreteInstantiable.popNested == nil ? instantiable.concreteInstantiable.outermostTypeName : nil
			}).subtracting(guardedTypeNames)
			guard mentionedTypeNames(of: moduleInfo.instantiables + refreshedFileScans.flatMap(\.instantiables)).subtracting(exemptTypeNames)
				== keptTypeNames.mentionedTypeNames.subtracting(exemptTypeNames)
			else {
				return nil
			}
		}
		return refreshedFileScans
	}

	/// The paths the CSV file at `csvPath` lists, each once, in path order. Their order is the order in which their
	/// module info files' declarations are combined, which decides which duplicate declaration is reported and the order
	/// of the files with errors that generated code lists. Path order is the order in which a module's own files are
	/// combined, and it does not change when a build system lists a target's dependencies in another order.
	private func moduleInfoPaths(listedIn csvPath: String?) throws -> [String] {
		if let csvPath {
			// safedi-source-rule: allow outsideRead — the list of module info files, before the module is assembled, which every run makes again, one the generate skip admits included; the generate skip admits no run given module info (`GenerateSkip.isAdmitted(by:manifest:)`).
			try Set(String(contentsOfFile: csvPath, encoding: .utf8).parsedPathListCSV()).sorted()
		} else {
			[]
		}
	}

	/// The module info files at `paths`, each with the path it was read from, in the order of `paths` whatever order the
	/// parallel reads finish in.
	/// - Parameter readingViews: Whether to read each file's view, which grows with the modules beneath the file's module.
	///   `false` leaves every view empty.
	/// - Throws: When a file cannot be read.
	private func loadSafeDIModuleInfo(at paths: [String], readingViews: Bool = true) async throws -> [(file: ModuleInfoFile, path: String)] {
		try await Self.loadSafeDIModuleInfo(at: paths, readingViews: readingViews)
	}

	/// One module info file's read, as a task of `loadSafeDIModuleInfo` returns it. A struct, not a tuple: release builds
	/// of Swift 6.3 with `-Osize`, 6.4.1 and 6.4.2 on Linux, and 2.3.1's published macOS binary, miscompiled a task group
	/// whose element is a tuple holding a `Result` with an existential error (see `QueryNeeds.ModuleRead`).
	private struct ModuleInfoFileRead: Sendable {
		let index: Int
		let read: Result<ModuleInfoFile, any Error>
	}

	static func loadSafeDIModuleInfo(at paths: [String], readingViews: Bool = true) async throws -> [(file: ModuleInfoFile, path: String)] {
		let moduleInfoURLs = paths.map(\.asFileURL)
		let reads = await withTaskGroup(
			of: ModuleInfoFileRead.self,
			returning: [ModuleInfoFileRead].self,
		) { taskGroup in
			for (index, moduleInfoURL) in moduleInfoURLs.enumerated() {
				taskGroup.addTask {
					ModuleInfoFileRead(index: index, read: Result { try UnreadableModuleInfoError.reading(moduleInfoURL, readingViews: readingViews) })
				}
			}
			var reads = [ModuleInfoFileRead]()
			for await read in taskGroup {
				reads.append(read)
			}
			return reads
		}
		// The files are read in parallel, so their failures arrive in any order: the one reported is that of the first path.
		return try reads
			.sorted { $0.index < $1.index }
			.map { try (file: $0.read.get(), path: moduleInfoURLs[$0.index].path) }
	}

	/// `listedFiles`, read from `listedPaths`, with those of the files `--transitive-module-info-file-path` lists that
	/// `ModulesBeneathSelection` picks, in the order of the paths of them all, the entries the references of all their
	/// views resolve to, and the path of each file beneath it opened, which `--unused-inputs-list-output` leaves out. Opens
	/// files beneath only when the module's trees reach a type that the module and `listedFiles` do not declare, and otherwise
	/// none: then, under `--module-types-beside-module-info`, the index of every module beneath and the file of each module
	/// the selection reads, and otherwise every file beneath, to choose among them.
	/// - Throws: When a file cannot be read.
	private func moduleInfoFilesIncludingThoseBeneath(
		listedFiles: [(file: ModuleInfoFile, path: String)],
		listedReferences: ResolvedModuleReferences,
		listedPaths: [String],
		ownModule: ModuleInfo,
		referenceResolver: ModuleReferenceResolver,
	) async throws -> (files: [(file: ModuleInfoFile, path: String)], references: ResolvedModuleReferences, pathsBeneathOpened: [String]) {
		// A run given no modules beneath builds no selection, whose tables hold every declaration read.
		guard let transitiveModuleInfoFilePath else {
			return (files: listedFiles, references: listedReferences, pathsBeneathOpened: [])
		}
		var selection = ModulesBeneathSelection(ownModule: ownModule, listedFiles: listedFiles.map(\.file), references: listedReferences)
		guard try selection.reachesTypeNothingReadDeclares() else {
			return (files: listedFiles, references: listedReferences, pathsBeneathOpened: [])
		}
		let otherPaths = try Set(moduleInfoPaths(listedIn: transitiveModuleInfoFilePath)).subtracting(listedPaths).sorted()
		let modulesBeneath: ModulesBeneathSelection.ModulesBeneath
		if moduleTypesBesideModuleInfo {
			let indexPaths = otherPaths.map(ModuleDeclaredTypes.path(besideModuleInfoAt:))
			modulesBeneath = try await ModulesBeneathSelection.ModulesBeneath(
				declaredTypes: Self.loadDeclaredTypes(at: indexPaths),
				file: { index in try UnreadableModuleInfoError.reading(otherPaths[index].asFileURL, readingViews: false) },
			)
		} else {
			let otherFiles = try await loadSafeDIModuleInfo(at: otherPaths, readingViews: false).map(\.file)
			modulesBeneath = ModulesBeneathSelection.ModulesBeneath(declaredTypes: otherFiles.map(ModuleDeclaredTypes.init(of:)), file: { otherFiles[$0] })
		}
		let indicesToRead = try selection.indicesOfFilesToRead(among: modulesBeneath)
		let pathsToRead = indicesToRead.sorted().map { otherPaths[$0] }
		let filesToRead = try await loadSafeDIModuleInfo(at: pathsToRead)
		let references = try await referenceResolver.resolvingReferences(in: filesToRead)
		let files = zip(listedPaths + pathsToRead, listedFiles + filesToRead)
			.sorted { $0.0 < $1.0 }
			.map(\.1)
		let pathsBeneathOpened = if moduleTypesBesideModuleInfo {
			otherPaths.map(ModuleDeclaredTypes.path(besideModuleInfoAt:)) + pathsToRead
		} else {
			otherPaths
		}
		return (files: files, references: references, pathsBeneathOpened: pathsBeneathOpened)
	}

	/// The index of declared types at each of `paths`, in the order of `paths`, read in parallel.
	/// - Throws: The error of the first of `paths` that cannot be read.
	private static func loadDeclaredTypes(at paths: [String]) async throws -> [ModuleDeclaredTypes] {
		let urls = paths.map(\.asFileURL)
		let reads = await withTaskGroup(of: DeclaredTypesRead.self, returning: [DeclaredTypesRead].self) { taskGroup in
			for (index, url) in urls.enumerated() {
				taskGroup.addTask {
					DeclaredTypesRead(index: index, read: Result { try UnreadableModuleInfoError.readingDeclaredTypes(url) })
				}
			}
			var reads = [DeclaredTypesRead]()
			for await read in taskGroup {
				reads.append(read)
			}
			return reads
		}
		return try reads.sorted { $0.index < $1.index }.map { try $0.read.get() }
	}

	/// One index's read, as a task of `loadDeclaredTypes(at:)` returns it: a struct, not a tuple, as `ModuleInfoFileRead` says.
	private struct DeclaredTypesRead: Sendable {
		let index: Int
		let read: Result<ModuleDeclaredTypes, any Error>
	}

	/// Where `--module-info-output` writes the module's info, and the module it names, or `nil` when the run writes none.
	/// - Throws: When `--module-info-output` is given without `--module-name`: a module info file names its module.
	private func moduleInfoDestination() throws -> (path: String, moduleName: String)? {
		switch (moduleInfoOutput, moduleName) {
		case (nil, _):
			nil
		case let (path?, moduleName?):
			(path: path, moduleName: moduleName)
		case (_?, nil):
			throw ValidationError("'--module-info-output' requires '--module-name': a module info file names the module it describes.")
		}
	}
}

extension SafeDIConfiguration {
	/// Throws when an `additionalMocksToGenerate` entry names no type an `@Instantiable` declaration declares in any
	/// clause of any `#if` block, whose mock can then never be generated. An entry that names a type declared only in
	/// clauses the conditions leave inactive is no mistake: its mock's file is written without code, as the file of
	/// any other declaration the conditions leave inactive is. Mock generation matches an entry to the declared type
	/// that the entry spells exactly, so each error also names the declared types that differ from the entry only in
	/// leading components, and the declared type that fulfills the entry when an `@Instantiable` fulfills it as an
	/// additional type.
	///
	/// - Parameters:
	///   - typeDescriptionToFulfillingInstantiableMap: Every type the active `@Instantiable` declarations SafeDI read
	///     fulfill, mapped to the declaration that fulfills it.
	///   - instantiableTypeNamesInAnyClause: The type each `@Instantiable` declaration SafeDI read declares, whether
	///     or not the conditions leave the declaration active.
	func validateAdditionalMocksToGenerate(
		fulfilledBy typeDescriptionToFulfillingInstantiableMap: [TypeDescription: Instantiable],
		orDeclaredAmong instantiableTypeNamesInAnyClause: Set<String>,
	) throws(AdditionalMocksNameNoInstantiableError) {
		let declaredTypeNames = Set(typeDescriptionToFulfillingInstantiableMap.values.map(\.concreteInstantiable.asSource))
			.union(instantiableTypeNamesInAnyClause)
		let undeclaredTypeNames = Set(additionalMocksToGenerate).subtracting(declaredTypeNames).sorted()
		guard !undeclaredTypeNames.isEmpty else { return }
		throw AdditionalMocksNameNoInstantiableError(sourceDiagnostics: undeclaredTypeNames.map { typeName in
			let similarTypeNames = declaredTypeNames
				.filter { $0.hasSuffix(".\(typeName)") || typeName.hasSuffix(".\($0)") }
				.sorted()
			let similarTypeNamesDescription = similarTypeNames.isEmpty
				? ""
				: " SafeDI read @\(InstantiableVisitor.macroName) types with similar names: \(similarTypeNames.map { "`\($0)`" }.joined(separator: ", "))."
			let fulfillingTypeNameDescription = typeDescriptionToFulfillingInstantiableMap
				.filter { $0.key.asSource == typeName }
				.map(\.value.concreteInstantiable.asSource)
				.min()
				.map { " `\(typeName)` is fulfilled by the @\(InstantiableVisitor.macroName) type `\($0)`." }
				?? ""
			return SourceDiagnostic(
				severity: .error,
				location: declarationLocation,
				message: "This #\(SafeDIConfigurationVisitor.macroName) lists `\(typeName)` in \(SafeDIConfigurationVisitor.additionalMocksToGenerateArgumentLabel), but no @\(InstantiableVisitor.macroName) declaration SafeDI read declares `\(typeName)`, so SafeDI cannot generate its mock.\(fulfillingTypeNameDescription)\(similarTypeNamesDescription) Correct the name to that of an @\(InstantiableVisitor.macroName) type, or remove `\(typeName)` from \(SafeDIConfigurationVisitor.additionalMocksToGenerateArgumentLabel).",
			)
		})
	}
}

extension SafeDIConfiguration {
	/// Reports each `additionalMocksToGenerate` entry that names a type whose every declaration SafeDI read is `mockOnly`,
	/// in name order: that declaration's hand-written mock is the type's mock, so a `mock()` generated for it could only
	/// call the hand-written one. A production declaration that a `mockOnly` one merges into, under any of the type's
	/// keys, is not `mockOnly`, so such a type's mock is generated as before.
	func validateAdditionalMocksToGenerate(namingMockOnlyDeclarationsIn typeDescriptionToFulfillingInstantiableMap: [TypeDescription: Instantiable]) throws(AdditionalMocksNameMockOnlyDeclarationError) {
		let listedTypeNames = Set(additionalMocksToGenerate)
		var declarationsByTypeName = [String: [Instantiable]]()
		for instantiable in typeDescriptionToFulfillingInstantiableMap.values where listedTypeNames.contains(instantiable.concreteInstantiable.asSource) {
			declarationsByTypeName[instantiable.concreteInstantiable.asSource, default: []].append(instantiable)
		}
		// The declarations of one type under its several keys are one declaration, so they name one mock method.
		let mockMethodNameByTypeName = declarationsByTypeName.compactMapValues { declarations in
			declarations.allSatisfy(\.mockOnly) ? declarations.compactMap(\.customMockName).min() ?? InstantiableVisitor.mockMethodName : nil
		}
		guard !mockMethodNameByTypeName.isEmpty else { return }
		throw AdditionalMocksNameMockOnlyDeclarationError(sourceDiagnostics: mockMethodNameByTypeName.keys.sorted().map { typeName in
			let mockMethodName = mockMethodNameByTypeName[typeName, default: InstantiableVisitor.mockMethodName]
			return SourceDiagnostic(
				severity: .error,
				location: declarationLocation,
				message: "This #\(SafeDIConfigurationVisitor.macroName) lists `\(typeName)` in \(SafeDIConfigurationVisitor.additionalMocksToGenerateArgumentLabel), but the only @\(InstantiableVisitor.macroName) declaration of `\(typeName)` SafeDI read is `mockOnly: true`, so its hand-written `\(mockMethodName)()` is already its mock. Remove `\(typeName)` from \(SafeDIConfigurationVisitor.additionalMocksToGenerateArgumentLabel) and call `\(typeName).\(mockMethodName)()`; or, if a production @\(InstantiableVisitor.macroName) declaration of `\(typeName)` is in another module, make that module one SafeDI reads for this target: add its target to this target’s `dependencies` in `Package.swift`, list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, or list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist.",
			)
		})
	}

	/// Reports each `additionalMocksToGenerate` entry that names a type whose public mock (`generateMock: .public`) another
	/// module generates: that module's `mock()` is the type's mock, and a second one here would make every call ambiguous.
	/// - Parameter publicMockTypes: The declarations of other modules that set `generateMock: .public`.
	func validateAdditionalMocksToGenerate(namingPublicMocksOf publicMockTypes: [Instantiable]) throws(AdditionalMocksNameNoInstantiableError) {
		let moduleNameByTypeName = publicMockTypes.reduce(into: [String: String]()) { result, instantiable in
			result[instantiable.concreteInstantiable.asSource] = instantiable.moduleName
		}
		let typeNames = Set(additionalMocksToGenerate).filter { moduleNameByTypeName[$0] != nil }.sorted()
		guard !typeNames.isEmpty else { return }
		throw AdditionalMocksNameNoInstantiableError(sourceDiagnostics: typeNames.map { typeName in
			SourceDiagnostic(
				severity: .error,
				location: declarationLocation,
				message: "`\(typeName)` already has a public `mock()` generated by `\(moduleNameByTypeName[typeName] ?? "")`. Remove it from \(SafeDIConfigurationVisitor.additionalMocksToGenerateArgumentLabel) and call `\(typeName).mock()`.",
			)
		})
	}
}

/// A `#SafeDIConfiguration` lists, in `additionalMocksToGenerate`, types no `@Instantiable` declaration declares.
/// Each diagnostic names one such type, in name order.
struct AdditionalMocksNameNoInstantiableError: SourceLocatedError {
	let sourceDiagnostics: [SourceDiagnostic]
}

/// A `#SafeDIConfiguration` lists, in `additionalMocksToGenerate`, types whose every declaration SafeDI read is `mockOnly`.
/// Each diagnostic names one such type, in name order.
struct AdditionalMocksNameMockOnlyDeclarationError: SourceLocatedError {
	let sourceDiagnostics: [SourceDiagnostic]
}

/// Types the module's own files declare whose names begin with a prefix SafeDI reserves for the types it generates, which
/// the `@Instantiable` macro does not see. Each diagnostic is at one declaration's name, in source order.
struct ReservedTypeNameError: SourceLocatedError {
	let sourceDiagnostics: [SourceDiagnostic]
}

/// A `mockOnly: true` declaration that is also `generateDependencyTree: true`, which the `@Instantiable` macro rejects:
/// `generate` runs before the compiler expands the macro, so it reports the shape plainly rather than relying on it.
struct MockOnlySeamError: SourceLocatedError {
	let sourceDiagnostics: [SourceDiagnostic]
}

/// A `.safedi` file named by `--dependent-module-info-file-path` that this SafeDITool cannot read.
struct UnreadableModuleInfoError: Error, CustomStringConvertible {
	let path: String
	/// Why the file could not be read, the same on every run: never Foundation’s own error, which prints its details in
	/// the hash order of a dictionary.
	let reason: String

	var description: String {
		"Could not read the SafeDI module info file at \(path): \(reason)"
	}

	/// The module info file at `url`, with its view when `readingViews`.
	/// - Throws: `UnreadableModuleInfoError` when the file is missing, cannot be opened, or is not a module info file.
	static func reading(_ url: URL, readingViews: Bool) throws(UnreadableModuleInfoError) -> ModuleInfoFile {
		let data = try contents(of: url)
		do {
			return try ModuleInfoFile.reading(moduleInfoData: data, readingView: readingViews)
		} catch {
			throw UnreadableModuleInfoError(path: url.path, reason: "\(error) \(BinaryFile.unreadableFileExplanation)")
		}
	}

	/// The index of declared types at `url`, which `--module-types-output` wrote beside a module's `.safedi`.
	/// - Throws: `UnreadableModuleInfoError` when the file is missing, cannot be opened, or is not a module types file.
	static func readingDeclaredTypes(_ url: URL) throws(UnreadableModuleInfoError) -> ModuleDeclaredTypes {
		let data = try contents(of: url)
		do {
			return try ModuleDeclaredTypes(moduleTypesData: data)
		} catch {
			throw UnreadableModuleInfoError(path: url.path, reason: "\(error) \(BinaryFile.unreadableFileExplanation)")
		}
	}

	/// The projection at `url`, which `--module-projection-output` wrote beside a module's `.safedi`.
	/// - Throws: `UnreadableModuleInfoError` when the file is missing, cannot be opened, or is not a module projection file.
	static func readingProjection(_ url: URL) throws(UnreadableModuleInfoError) -> ModuleProjection {
		let data = try contents(of: url)
		do {
			return try ModuleProjection(moduleProjectionData: data)
		} catch {
			throw UnreadableModuleInfoError(path: url.path, reason: "\(error) \(BinaryFile.unreadableFileExplanation)")
		}
	}

	/// The first fields of the module info file at `url`.
	/// - Throws: `UnreadableModuleInfoError` when the file is missing, cannot be opened, or is not a module info file.
	static func readingHead(_ url: URL) throws(UnreadableModuleInfoError) -> ModuleInfoFile.Head {
		let data = try contents(of: url)
		do {
			return try ModuleInfoFile.Head(moduleInfoData: data)
		} catch {
			throw UnreadableModuleInfoError(path: url.path, reason: "\(error) \(BinaryFile.unreadableFileExplanation)")
		}
	}

	private static func contents(of url: URL) throws(UnreadableModuleInfoError) -> Data {
		ModuleInfoOpenObservation.observer?(url.path)
		do {
			// safedi-source-rule: allow outsideRead — a module info file, before the module is assembled, which every run makes again, one the generate skip admits included; the generate skip admits no run given module info (`GenerateSkip.isAdmitted(by:manifest:)`).
			return try Data(contentsOf: url)
		} catch {
			throw UnreadableModuleInfoError(
				path: url.path,
				// safedi-source-rule: allow outsideRead — words an error about a module info file that cannot be read.
				reason: FileManager.default.fileExists(atPath: url.path) ? "The path names a directory, or a file SafeDI may not open." : "No file exists at that path.",
			)
		}
	}
}

/// What a test makes `generate` lose of what it generated, to show that a loss is reported: nothing else sets these.
enum GeneratedCodeLoss {
	/// The names of the types whose generated initializers are lost.
	@TaskLocal static var lostRoots = Set<String>()
	/// The names of the types whose generated mocks are lost.
	@TaskLocal static var lostMocks = Set<String>()
}
