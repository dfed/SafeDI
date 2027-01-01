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

#if canImport(Darwin)
	import Darwin
#elseif canImport(Glibc)
	import Glibc
#elseif canImport(Musl)
	import Musl
#endif
import Foundation
import Testing

/// Compiles the combined test input + generated output with `swiftc` and
/// records an `Issue` if the combination fails to compile. The module is
/// compiled against the already-built `SafeDI` module and the `SafeDIMacros`
/// compiler plugin.
///
/// On the green path the verifier issues a single `swiftc` invocation for
/// inputs + generated output together. When that pass fails, the verifier
/// compiles the inputs alone as a fallback so the diagnostic can attribute
/// the failure to the fixture vs. the generated code.
///
/// A warning the compiler reports in a generated file also records an `Issue`:
/// a build that treats warnings as errors fails on it, and its author cannot
/// edit generated code. A warning the fixture draws too is not SafeDI's to
/// avoid, as when generated code repeats an import the fixture wrote.
///
/// See `compileSwift` for why the compile emits an object file rather than
/// stopping after type checking.
///
/// Fixtures must be self-contained Swift that compiles against SafeDI alone —
/// define stand-in types rather than importing platform frameworks that
/// aren't available on the host SDK (e.g., UIKit on macOS). A test whose
/// fixtures span modules runs them through `executeSafeDIToolMultiModuleTest`,
/// which compiles each module against the ones before it with `verifyModulesCompile`.
///
/// Set the `SAFEDI_SKIP_COMPILE_CHECK` environment variable (to any value) to
/// disable the verification pass for faster local iteration.
///
/// - Parameter passedCheckCache: The checks that passed in earlier runs, by default the one the
///   `SAFEDI_COMPILE_CHECK_PASSED_CACHE` environment variable names (none when it is unset). When it holds this
///   check, nothing is compiled; when the check passes, it is recorded there.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
func verifyGeneratedCodeCompiles(
	inputSwiftFiles: [URL],
	additionalDirectorySwiftFiles: [URL],
	generatedFiles: [String: String],
	activeCompilationConditions: [String] = [],
	mockConditionalCompilation: String?,
	compilerSettings: VerificationCompilerSettings = VerificationCompilerSettings(),
	passedCheckCache: PassedCompileCheckCache? = .current,
	filesToDelete: inout [URL],
	sourceLocation: SourceLocation = #_sourceLocation,
) async throws {
	guard compileVerificationIsEnabled, let artifacts = locateBuildArtifacts(sourceLocation: sourceLocation) else { return }

	let module = ModuleCompileSources(
		moduleName: standaloneVerificationModuleName,
		packageName: nil,
		dependencyModuleNames: [],
		inputSwiftFiles: inputSwiftFiles + additionalDirectorySwiftFiles,
		generatedFiles: generatedFiles,
		activeCompilationConditions: activeCompilationConditions,
		mockConditionalCompilation: mockConditionalCompilation,
		compilerSettings: compilerSettings,
	)
	let check = try CompileCheckModule(sources: module, staged: stageCompileSources(of: module, filesToDelete: &filesToDelete), emitsModule: false)
	var passedCheckKey: String?
	if let passedCheckCache {
		if let build = await CompileCheckBuild.description {
			passedCheckKey = try PassedCompileCheckCache.key(of: [check], build: build)
		} else {
			passedCheckCache.countCompiledWithoutAKey()
		}
	}
	if let passedCheckCache, let passedCheckKey, passedCheckCache.holds(passedCheckKey) {
		return
	}

	let outcome = try await compileModule(check, moduleSearchPaths: [], artifacts: artifacts)
	outcome.recordIssues(skippingVerificationBy: "pass `skipCompileVerification: true`", sourceLocation: sourceLocation)
	if let passedCheckCache, let passedCheckKey, outcome.compiledWithoutGeneratedCodeWarnings {
		try passedCheckCache.recordPass(of: passedCheckKey)
	}
}

/// Compiles each of `modules` in order, each against the modules it depends on, and records an `Issue` for each
/// module that fails to compile or whose generated code draws a warning, as `verifyGeneratedCodeCompiles` does
/// for one module. Every module is compiled, whether or not it generated anything: a dependency with no SafeDI
/// content still has to produce the `.swiftmodule` the modules after it import.
///
/// Each module is staged in a directory of its own, since generated file names such as
/// `SafeDIMockConfiguration.swift` repeat across modules, and is compiled with `-module-name` and
/// `-package-name` from `modules`, emitting its `.swiftmodule` into that directory, which the compile of every
/// module that names it in `dependencyModuleNames` searches. So `canImport(M)` holds in a module only for the
/// modules it depends on, and an import of any other module fails, as it does in a build.
///
/// - Parameters:
///   - recordsIssues: Whether a failure records an `Issue`. A test that expects a module not to compile
///     passes `false` and asserts on the returned outcome instead.
///   - passedCheckCache: The checks that passed in earlier runs, as `verifyGeneratedCodeCompiles` takes it. Only a
///     call that records issues uses it: when it holds the check, nothing is compiled, and when every module compiles
///     without a warning in generated code, the check is recorded there. A call that returns its outcome to assert on
///     always compiles.
/// - Returns: Each module's outcome, or `nil` when compile verification is disabled, the build artifacts
///   cannot be found, which records an `Issue` as it does for one module, or `passedCheckCache` holds the check.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
func verifyModulesCompile(
	_ modules: [ModuleCompileSources],
	recordsIssues: Bool,
	passedCheckCache: PassedCompileCheckCache? = .current,
	filesToDelete: inout [URL],
	sourceLocation: SourceLocation = #_sourceLocation,
) async throws -> MultiModuleCompileOutcome? {
	guard compileVerificationIsEnabled, let artifacts = locateBuildArtifacts(sourceLocation: sourceLocation) else { return nil }

	var checks = [CompileCheckModule]()
	for module in modules {
		try checks.append(CompileCheckModule(sources: module, staged: stageCompileSources(of: module, filesToDelete: &filesToDelete), emitsModule: true))
	}
	let passedCheckCache = recordsIssues ? passedCheckCache : nil
	var passedCheckKey: String?
	if let passedCheckCache {
		if let build = await CompileCheckBuild.description {
			passedCheckKey = try PassedCompileCheckCache.key(of: checks, build: build)
		} else {
			passedCheckCache.countCompiledWithoutAKey()
		}
	}
	if let passedCheckCache, let passedCheckKey, passedCheckCache.holds(passedCheckKey) {
		return nil
	}

	var compiledOutcomes = [ModuleCompileOutcome]()
	for check in checks {
		let outcome = try await compileModule(
			check,
			moduleSearchPaths: compiledOutcomes.filter { check.sources.dependencyModuleNames.contains($0.moduleName) }.map(\.directory),
			artifacts: artifacts,
		)
		compiledOutcomes.append(outcome)
		// A later module would import a module that did not build, so its failure would say nothing new.
		guard outcome.failure == nil else { break }
	}
	// A missing `any` that the fixture of a module a module imports draws is that fixture's wherever the module's generated
	// code copies its spelling. `dependencyModuleNames` lists every module a module imports, those it imports through
	// another included, since its compile searches only theirs.
	let inputWarningMessagesByModuleName = Dictionary(compiledOutcomes.map { ($0.moduleName, $0.inputWarningMessages) }) { first, _ in first }
	let outcomes = zip(checks, compiledOutcomes).map { check, outcome in
		outcome.excludingGeneratedCodeWarnings(withExistentialAnyMessagesIn: check.sources.dependencyModuleNames.reduce(into: Set<String>()) { messages, dependencyModuleName in
			messages.formUnion(inputWarningMessagesByModuleName[dependencyModuleName] ?? [])
		})
	}
	if recordsIssues {
		for outcome in outcomes {
			outcome.recordIssues(skippingVerificationBy: "pass `compileVerification: .skipped`", sourceLocation: sourceLocation)
		}
	}
	if let passedCheckCache, let passedCheckKey, outcomes.count == checks.count, outcomes.allSatisfy(\.compiledWithoutGeneratedCodeWarnings) {
		try passedCheckCache.recordPass(of: passedCheckKey)
	}
	return MultiModuleCompileOutcome(modules: outcomes)
}

/// The module name the standalone verifier compiles under, which no fixture names.
let standaloneVerificationModuleName = "SafeDICodegenVerification"

/// The upcoming feature that has the compiler warn where a protocol is spelled as a type without `any`, which every
/// compile check and every graph fuzzer compile enables. Swift 6.2 warns rather than fails there, so a fixture that spells a
/// protocol without `any` still compiles, and its warning is its own (`warningsOnlyGeneratedCodeDraws`,
/// `warnings(_:excludingExistentialAnyMessagesIn:)`); generated code that drops an `any` the fixture spells draws a warning
/// of its own.
let existentialAnyFeature = "ExistentialAny"

/// What ends the message of a warning the compiler reports under `existentialAnyFeature`: its diagnostic group.
private let existentialAnyDiagnosticGroup = "[#\(existentialAnyFeature)]"

private func locateBuildArtifacts(sourceLocation: SourceLocation) -> SafeDIBuildArtifacts? {
	guard let artifacts = SafeDIBuildArtifactLocator.locate() else {
		Issue.record(
			"""
			Could not locate SafeDI build artifacts for compilation verification. \
			Ensure the package is built before running tests, or set \
			SAFEDI_SKIP_COMPILE_CHECK=1 to skip.
			""",
			sourceLocation: sourceLocation,
		)
		return nil
	}
	return artifacts
}

/// How the compiler that verifies a module is configured beyond the conditions it defines: the language mode, the
/// upcoming features it enables, the module's default isolation, and whether each file is given `import SafeDI`.
struct VerificationCompilerSettings {
	/// The `-swift-version` the module compiles in.
	var swiftLanguageMode = "6"
	/// The upcoming features the compile enables, each passed as `-enable-upcoming-feature`. `ExistentialAny` by default, as
	/// Swift 6 adopters enable it, so that generated code that spells a protocol where a fixture spells `any P` draws a
	/// warning (`existentialAnyFeature`).
	var upcomingFeatures = [existentialAnyFeature]
	/// The isolation the module's declarations default to, passed as `-default-isolation` (`MainActor`, as SwiftPM's
	/// `defaultIsolation(MainActor.self)` and a new Xcode 26 app target set it), or `nil` to pass none, so that they
	/// are nonisolated by default.
	var defaultIsolation: String?
	/// Whether `stageCompileSources` prepends `import SafeDI` to every file. A fixture that spells its own import of
	/// SafeDI, as one that gives an import an access level must, since an import without one beside it is ambiguous,
	/// passes `false`, and its generated files import SafeDI as the fixture's files do.
	var prependsSafeDIImport = true
	/// The virtual memory, in megabytes, the compiler may use on Linux (`ulimit -v`), past which it fails rather than
	/// take the machine's memory, or `nil` for no limit. macOS does not enforce the limit, so there the compile runs
	/// without one.
	var memoryLimitInMegabytes: Int?
}

/// What one module's compile is given: its sources, which `stageCompileSources` stages, and how the compiler
/// names the module.
struct ModuleCompileSources {
	let moduleName: String
	/// The package the module belongs to, which the compile passes as `-package-name`, or `nil` for none.
	let packageName: String?
	/// The names of the modules this one may import: those compiled before it whose staging directories its
	/// compile searches.
	let dependencyModuleNames: [String]
	let inputSwiftFiles: [URL]
	let generatedFiles: [String: String]
	let activeCompilationConditions: [String]
	/// The condition the module's generated mocks are wrapped in, which the compile defines so the mocks compile
	/// too, as the module's mock-enabled configuration does. `DEBUG` is defined unless `definesDebug` is `false`.
	let mockConditionalCompilation: String?
	/// Whether the compile defines `DEBUG` and the mock condition, as a debug build does, rather than compile as a
	/// release build, where neither is defined, so mock-only content and generated mocks are not compiled.
	var definesDebug = true
	/// The language mode, upcoming features, and staging of the compile.
	var compilerSettings = VerificationCompilerSettings()

	/// The conditions the compile is given: `activeCompilationConditions` and, in a debug build, the condition generated
	/// mocks are wrapped in (`#if <mockConditionalCompilation>`), so the mocks compile too, as the module's mock-enabled
	/// configuration does. A release build defines neither the mock condition nor `DEBUG`, which `compileSwift` defines
	/// by `definesDebug` alone.
	var compilationConditions: [String] {
		activeCompilationConditions + (definesDebug ? [mockConditionalCompilation].compactMap(\.self) : [])
	}
}

/// Why a module did not compile.
enum ModuleCompileFailure {
	/// The inputs failed to compile on their own, before any generated code: the compile of the inputs alone.
	case inputsFailedOnTheirOwn(SwiftCompileResult)
	/// The inputs compile on their own, and fail with the generated code.
	case generatedCodeFailedAlongsideInputs
}

/// How one module's compile went.
struct ModuleCompileOutcome {
	let moduleName: String
	/// The compile of the module's inputs and generated files together.
	let result: SwiftCompileResult
	/// Why the module did not compile, or `nil` when it did.
	let failure: ModuleCompileFailure?
	/// The warning lines the compiler reported in the generated files whose message it did not also report in
	/// an input file of this module, nor, in a compile of several modules, for a missing `any`, in an input file of a
	/// module this one imports (`warnings(_:excludingExistentialAnyMessagesIn:)`).
	let generatedCodeWarnings: [String]
	/// The messages of the warnings the compiler reported in the module's input files.
	let inputWarningMessages: Set<String>
	/// The directory the module's sources were staged in, where the compiler wrote its output.
	let directory: URL

	/// This outcome without the generated code's warnings of a missing `any` whose message is one of `messages`.
	func excludingGeneratedCodeWarnings(withExistentialAnyMessagesIn messages: Set<String>) -> ModuleCompileOutcome {
		ModuleCompileOutcome(
			moduleName: moduleName,
			result: result,
			failure: failure,
			generatedCodeWarnings: warnings(generatedCodeWarnings, excludingExistentialAnyMessagesIn: messages),
			inputWarningMessages: inputWarningMessages,
			directory: directory,
		)
	}

	var exitCode: Int32 {
		result.exitCode
	}

	var standardError: String {
		result.stderr
	}

	/// Whether the module compiled and its generated code drew no warning: what a passed compile check records.
	var compiledWithoutGeneratedCodeWarnings: Bool {
		failure == nil && generatedCodeWarnings.isEmpty
	}

	/// Records what `verifyGeneratedCodeCompiles` records: a failure, attributed to the inputs or to the
	/// generated code, or a warning drawn by generated code.
	/// - Parameter skippingVerificationHint: How the caller's test opts out of verification, which the message
	///   for inputs that do not compile on their own suggests when the failure is unavoidable.
	func recordIssues(skippingVerificationBy skippingVerificationHint: String, sourceLocation: SourceLocation) {
		switch failure {
		case nil:
			if !generatedCodeWarnings.isEmpty {
				Issue.record(
					"""
					\(generatedCodeWarningMessage)
					\(generatedCodeWarnings.joined(separator: "\n"))
					""",
					sourceLocation: sourceLocation,
				)
			}
		case let .inputsFailedOnTheirOwn(inputsOnlyResult):
			Issue.record(
				"""
				Test inputs failed to compile on their own (before SafeDI codegen \
				runs). The fixture must be valid Swift against SafeDI alone. \
				Common causes: referencing types that aren't declared in the \
				fixture or stubbed out (define stand-ins instead of importing \
				platform frameworks like UIKit that are unavailable on the host \
				SDK), syntax errors in the fixture, or relying on symbols from \
				modules that aren't imported. If the failure is unavoidable for \
				the scenario under test, \(skippingVerificationHint) \
				and add a comment explaining why.
				\(inputsOnlyResult.stderr)
				""",
				sourceLocation: sourceLocation,
			)
		case .generatedCodeFailedAlongsideInputs:
			Issue.record(
				"""
				\(generatedCodeCompilationFailureMessage)
				\(result.stderr)
				""",
				sourceLocation: sourceLocation,
			)
		}
	}
}

/// How each module of a multi-module compile went.
struct MultiModuleCompileOutcome {
	/// Each compiled module's outcome, in the order the modules were given, ending with the first module that
	/// failed: the modules after it are not compiled.
	let modules: [ModuleCompileOutcome]

	/// The outcome of the module that failed, or `nil` when every module compiled.
	var failure: ModuleCompileOutcome? {
		modules.last.flatMap { $0.failure == nil ? nil : $0 }
	}
}

/// Stages one module's sources as `stageCompileSources` does, with the module's staging settings.
func stageCompileSources(of module: ModuleCompileSources, filesToDelete: inout [URL]) throws -> StagedCompileSources {
	try stageCompileSources(
		inputSwiftFiles: module.inputSwiftFiles,
		generatedFiles: module.generatedFiles,
		prependsSafeDIImport: module.compilerSettings.prependsSafeDIImport,
		filesToDelete: &filesToDelete,
	)
}

/// Compiles one staged module's inputs and generated files together, against the modules whose staging
/// directories `moduleSearchPaths` names. When that fails, the inputs are compiled alone to attribute the
/// failure; the extra subprocess is only paid when something is broken.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
private func compileModule(
	_ check: CompileCheckModule,
	moduleSearchPaths: [URL],
	artifacts: SafeDIBuildArtifacts,
) async throws -> ModuleCompileOutcome {
	let module = check.sources
	let staged = check.staged
	func compile(_ sources: [URL]) async throws -> SwiftCompileResult {
		try await compileSwift(
			sources: sources,
			outputDirectory: staged.directory,
			artifacts: artifacts,
			activeCompilationConditions: module.compilationConditions,
			moduleName: module.moduleName,
			packageName: module.packageName,
			emitsModule: check.emitsModule,
			moduleSearchPaths: moduleSearchPaths,
			definesDebug: module.definesDebug,
			swiftLanguageMode: module.compilerSettings.swiftLanguageMode,
			upcomingFeatures: module.compilerSettings.upcomingFeatures,
			defaultIsolation: module.compilerSettings.defaultIsolation,
			memoryLimitInMegabytes: module.compilerSettings.memoryLimitInMegabytes,
		)
	}

	let combinedResult = try await compile(staged.inputFiles + staged.generatedFiles)
	let failure: ModuleCompileFailure?
	let generatedCodeWarnings: [String]
	if combinedResult.exitCode == 0 {
		failure = nil
		generatedCodeWarnings = warningsOnlyGeneratedCodeDraws(
			inCompilerOutput: combinedResult.stderr,
			generatedFiles: staged.generatedFiles,
			inputFiles: staged.inputFiles,
		)
	} else {
		let inputsOnlyResult = try await compile(staged.inputFiles)
		failure = inputsOnlyResult.exitCode == 0 ? .generatedCodeFailedAlongsideInputs : .inputsFailedOnTheirOwn(inputsOnlyResult)
		generatedCodeWarnings = []
	}
	return ModuleCompileOutcome(
		moduleName: module.moduleName,
		result: combinedResult,
		failure: failure,
		generatedCodeWarnings: generatedCodeWarnings,
		inputWarningMessages: warningMessagesInputsDraw(inCompilerOutput: combinedResult.stderr, inputFiles: staged.inputFiles),
		directory: staged.directory,
	)
}

private let generatedCodeCompilationFailureMessage = "Generated code failed to compile alongside test inputs."
private let generatedCodeWarningMessage = "Generated code compiled with a warning."

/// The warning lines of `compilerOutput` that generated code draws, whose message the compiler does not also
/// report in one of `inputFiles`: those located in `generatedFiles`.
///
/// The graph fuzzer compiles several graphs together and asks about each graph's files in turn, so only
/// `generatedFiles` count.
func warningsOnlyGeneratedCodeDraws(
	inCompilerOutput compilerOutput: String,
	generatedFiles: [URL],
	inputFiles: [URL],
) -> [String] {
	let warnings = compilerOutput.split(separator: "\n").compactMap { line -> (line: Substring, location: Substring, message: Substring)? in
		guard let markerRange = line.range(of: warningMarker) else { return nil }
		return (line: line, location: line[..<markerRange.lowerBound], message: line[markerRange.upperBound...])
	}
	guard !warnings.isEmpty else { return [] }
	func isLocated(_ location: Substring, in files: [URL]) -> Bool {
		files.contains { location.hasPrefix("\($0.path):") }
	}
	let messagesInputsDraw = Set(warnings.filter { isLocated($0.location, in: inputFiles) }.map(\.message))
	return warnings.filter { warning in
		isLocated(warning.location, in: generatedFiles) && !messagesInputsDraw.contains(warning.message)
	}.map { String($0.line) }
}

/// The messages of the warnings `compilerOutput` reports in one of `inputFiles`: those the fixture's own code draws.
func warningMessagesInputsDraw(inCompilerOutput compilerOutput: String, inputFiles: [URL]) -> Set<String> {
	Set(compilerOutput.split(separator: "\n").compactMap { line -> String? in
		guard let markerRange = line.range(of: warningMarker), inputFiles.contains(where: { line.hasPrefix("\($0.path):") }) else { return nil }
		return String(line[markerRange.upperBound...])
	})
}

/// `warnings`, warning lines of the compiler's output, without those of a missing `any` (`existentialAnyFeature`) whose
/// message is one of `messages`: those the fixture of a module the compiled module imports draws too. A module's generated
/// code spells a protocol as the declarations it reads spell it, so where such a fixture spells a protocol without `any`,
/// the module whose generated code names the type draws the same warning, which is the fixture's, not the generator's. A
/// warning of any other kind, and one only the fixture of a module that imports the compiled module draws, whose spelling
/// the compiled module cannot have read, stays generated code's own.
func warnings(_ warnings: [String], excludingExistentialAnyMessagesIn messages: Set<String>) -> [String] {
	warnings.filter { line in
		guard line.hasSuffix(existentialAnyDiagnosticGroup), let markerRange = line.range(of: warningMarker) else { return true }
		return !messages.contains(String(line[markerRange.upperBound...]))
	}
}

private let warningMarker = ": warning: "

extension Issue {
	/// Whether this is the issue `verifyGeneratedCodeCompiles` records when the fixture compiles on its own but
	/// fails to compile with the generated code, and the compiler's output includes `diagnostic`. A test that
	/// documents a known generator bug matches its known issue with this, so that any other failure, such as a
	/// fixture that does not compile, still fails the test.
	func isGeneratedCodeCompilationFailure(reporting diagnostic: String) -> Bool {
		comments.contains { comment in
			comment.rawValue.hasPrefix(generatedCodeCompilationFailureMessage)
				&& comment.rawValue.contains(diagnostic)
		}
	}
}

/// Whether `verifyGeneratedCodeCompiles` compiles generated code: `false` when the `SAFEDI_SKIP_COMPILE_CHECK`
/// environment variable is set. A test that expects a compilation failure as a known issue expects it only when
/// this is `true`.
var compileVerificationIsEnabled: Bool {
	ProcessInfo.processInfo.environment["SAFEDI_SKIP_COMPILE_CHECK"] == nil
}

struct SafeDIBuildArtifacts {
	let swiftModuleSearchPath: URL
	let safeDIMacrosToolPath: URL
}

enum SafeDIBuildArtifactLocator {
	static func locate() -> SafeDIBuildArtifacts? {
		for configurationDirectory in candidateConfigurationDirectories() {
			guard let moduleSearchPath = moduleSearchPath(in: configurationDirectory) else { continue }

			// `swift build` names the macro plugin executable `SafeDIMacros-tool`;
			// Xcode names it `SafeDIMacros`. Match either.
			for toolName in ["SafeDIMacros-tool", "SafeDIMacros-tool.exe", "SafeDIMacros"] {
				let toolURL = configurationDirectory.appendingPathComponent(toolName)
				guard FileManager.default.fileExists(atPath: toolURL.path) else { continue }
				var isDirectory: ObjCBool = false
				_ = FileManager.default.fileExists(atPath: toolURL.path, isDirectory: &isDirectory)
				// Xcode writes a `SafeDIMacros.swiftmodule` directory alongside
				// the executable — skip directory matches so we only return the
				// compiled plugin binary.
				guard !isDirectory.boolValue else { continue }
				return SafeDIBuildArtifacts(
					swiftModuleSearchPath: moduleSearchPath,
					safeDIMacrosToolPath: toolURL,
				)
			}
		}
		return nil
	}

	/// The directory of `configurationDirectory` that holds the SafeDI module of its newest build, or `nil` where none does.
	///
	/// `swift build` writes the module to `Modules/`, and to `Modules-tool/` where it builds the module for the machine that
	/// builds, as Xcode 26.0’s SwiftPM does for what a test target with a macro depends on. A build of the tests alone then
	/// writes only the second, and the first stays as an earlier build left it: CI’s Xcode 26 jobs compiled their checks against
	/// a module from a cached build of main. Xcode writes the module to the configuration directory itself
	/// (`Build/Products/Debug/SafeDI.swiftmodule`).
	static func moduleSearchPath(in configurationDirectory: URL) -> URL? {
		let candidates = [
			configurationDirectory.appendingPathComponent("Modules"),
			configurationDirectory.appendingPathComponent("Modules-tool"),
			configurationDirectory,
		].compactMap { directory -> (directory: URL, builtAt: Date)? in
			let module = directory.appendingPathComponent("SafeDI.swiftmodule")
			guard let builtAt = try? FileManager.default.attributesOfItem(atPath: module.path)[.modificationDate] as? Date else { return nil }
			return (directory, builtAt)
		}
		// The first one of two built at the same moment.
		return candidates.reduce(nil as (directory: URL, builtAt: Date)?) { newest, candidate in
			if let newest, newest.builtAt >= candidate.builtAt {
				newest
			} else {
				candidate
			}
		}?.directory
	}

	private static func candidateConfigurationDirectories() -> [URL] {
		var results = [URL]()
		var seen = Set<String>()

		func append(_ url: URL) {
			let standardized = url.standardizedFileURL.path
			if seen.insert(standardized).inserted {
				results.append(url)
			}
		}

		// Xcode's test runner is the shared `xctest` binary from the toolchain,
		// so `Bundle.main.executablePath` lives outside DerivedData. Xcode
		// exports the real build-products directory via these environment
		// variables — use them first when present.
		let environment = ProcessInfo.processInfo.environment
		if let builtProductsDirectoryPaths = environment["__XCODE_BUILT_PRODUCTS_DIR_PATHS"] {
			for path in builtProductsDirectoryPaths.split(separator: ":") where !path.isEmpty {
				append(URL(fileURLWithPath: String(path)))
			}
		}
		if let xctestBundlePath = environment["XCTestBundlePath"] {
			// `<config>/<test target>.xctest` — the config directory is its parent.
			append(URL(fileURLWithPath: xctestBundlePath).deletingLastPathComponent())
		}

		// Walk up from the test binary's executable path. Xcode's test runner
		// lives inside `<config>/<test target>.xctest/Contents/MacOS/` —
		// four levels deep from the config directory — while `swift test` runs
		// directly from `.build/<platform>/<config>/`. Keep the walk deep
		// enough to cover both.
		if let executablePath = Bundle.main.executablePath {
			var directory = URL(fileURLWithPath: executablePath).deletingLastPathComponent()
			for _ in 0..<10 {
				append(directory)
				directory = directory.deletingLastPathComponent()
			}
		}

		// Also probe the standard `.build` locations relative to the cwd
		// (helps when tests are driven from `swift test` at the project root).
		// The native build system lays products out as `.build/<platform>/<config>/`.
		// The `swiftbuild` build system (the default starting with Swift 6.4) lays
		// them out as `.build/out/Products/<Config>/` and symlinks
		// `.build/<config>` to that directory, so probe the symlinks directly too.
		let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
		let buildRoot = cwd.appendingPathComponent(".build")
		append(buildRoot.appendingPathComponent("debug"))
		append(buildRoot.appendingPathComponent("release"))
		if let platformDirectories = try? FileManager.default.contentsOfDirectory(
			at: buildRoot,
			includingPropertiesForKeys: nil,
		) {
			for platformDirectory in platformDirectories {
				append(platformDirectory.appendingPathComponent("debug"))
				append(platformDirectory.appendingPathComponent("release"))
			}
		}

		return results
	}
}

struct SwiftCompileResult {
	var exitCode: Int32
	let stdout: String
	let stderr: String
	/// The number of the signal that ended the process, which `exitCode` then holds too, or `nil` where it exited.
	var terminatingSignal: Int32?
	/// The CPU time the process and every process it waited for used (`ExitedProcess.cpuSeconds`).
	var cpuSeconds = 0.0
}

/// Fixture and generated files written into a scratch directory the way the compiler will see them.
struct StagedCompileSources {
	/// The scratch directory holding the files, where the compiler also writes its output.
	let directory: URL
	let inputFiles: [URL]
	let generatedFiles: [URL]
}

/// Writes the fixture and generated files into a scratch directory the way the compiler will see them.
///
/// `import SafeDI` is prepended to each file. Fixture files are authored without imports to keep
/// them compact, and the import is added at this layer rather than inside the fixture string
/// because SafeDITool propagates user imports into generated output, so adding it to the fixture
/// would rewrite every test's expected output to include a `#if canImport(SafeDI)` block. Generated
/// files reference SafeDI types but carry no imports in production, where they sit in the same
/// target as the user's code, which imports SafeDI once. A caller whose fixtures spell their own import of SafeDI
/// passes `prependsSafeDIImport: false`.
func stageCompileSources(
	inputSwiftFiles: [URL],
	generatedFiles: [String: String],
	prependsSafeDIImport: Bool = true,
	filesToDelete: inout [URL],
) throws -> StagedCompileSources {
	let prependedImport = prependsSafeDIImport ? "import SafeDI\n" : ""
	let scratchDirectory = TestTemporaryDirectory.root.appendingPathComponent("safedi-verify-\(UUID().uuidString)")
	try FileManager.default.createDirectory(at: scratchDirectory, withIntermediateDirectories: true)
	filesToDelete.append(scratchDirectory)

	let inputCompileFiles = try inputSwiftFiles.enumerated().map { index, sourceFile in
		let destination = scratchDirectory.appendingPathComponent("input_\(index)_\(sourceFile.lastPathComponent)")
		try (prependedImport + String(contentsOf: sourceFile, encoding: .utf8)).write(to: destination, atomically: true, encoding: .utf8)
		return destination
	}
	// In name order, so the compiler is given the files in the same order on every run.
	let generatedCompileFiles = try generatedFiles.sorted(by: { $0.key < $1.key }).map { fileName, contents in
		let destination = scratchDirectory.appendingPathComponent(fileName)
		try (prependedImport + contents).write(to: destination, atomically: true, encoding: .utf8)
		return destination
	}
	return StagedCompileSources(
		directory: scratchDirectory,
		inputFiles: inputCompileFiles,
		generatedFiles: generatedCompileFiles,
	)
}

/// Compiles `sources` as one module and writes the object file into `outputDirectory`.
///
/// The compile emits an object file rather than stopping after type checking because some errors
/// in generated code are reported only once the compiler lowers the module to SIL: a nested
/// function that captures a local declared after it ("closure captures 'x' before it is
/// declared") is diagnosed while generating SIL, and `self` used before `self.init` or a constant
/// read before it is initialized is diagnosed by definite initialization, one of the mandatory SIL
/// passes. `-typecheck` reports none of these. Whole-module mode runs one frontend job for the
/// module instead of one per file, so the macro plugin and the `SafeDI` module load once; that
/// saves more than emitting the object file costs, so this is cheaper than per-file `-typecheck`.
///
/// - Parameters:
///   - activeCompilationConditions: Conditions defined for the compile, mirroring what the
///     test supplied to SafeDITool. `DEBUG` is defined unless `definesDebug` is `false`, as it is in a debug build.
///   - moduleName: The module's name, which also names the object file and the `.swiftmodule`.
///   - packageName: The package the module belongs to, passed as `-package-name`, or `nil` for none.
///   - emitsModule: Whether to emit `<moduleName>.swiftmodule` into `outputDirectory` as well, for the
///     modules compiled after this one to import.
///   - moduleSearchPaths: Directories searched for imported modules, after the one holding `SafeDI`.
///   - enablesTesting: Whether to compile with `-enable-testing`, so that a module compiled after this one can
///     `@testable import` it.
///   - parsesAsLibrary: Whether to compile with `-parse-as-library`, so that a module of one file is a library
///     rather than a script that defines `main`, which a link into an executable would duplicate.
///   - definesDebug: Whether to define `DEBUG`, as a debug build does; a release build defines neither it nor any
///     condition `activeCompilationConditions` spells `DEBUG`.
///   - swiftLanguageMode: The `-swift-version` to compile in.
///   - optimized: Whether to compile with `-O`, as a release build does.
///   - upcomingFeatures: The upcoming features to enable, each passed as `-enable-upcoming-feature`.
///   - defaultIsolation: The isolation the module's declarations default to, passed as `-default-isolation`, or `nil`
///     to pass none.
///   - memoryLimitInMegabytes: The virtual memory the compiler may use on Linux, set with `ulimit -v` in a shell that
///     then runs it, or `nil` for no limit. macOS does not enforce `ulimit -v`, so there the compile has no limit.
///   - cpuTimeLimitInSeconds: The CPU time each process of the compiler may use (`runSwiftCompiler`).
/// - Throws: `SwiftCompilerTimeLimitError` when the compiler used the CPU time it may.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
func compileSwift(
	sources: [URL],
	outputDirectory: URL,
	artifacts: SafeDIBuildArtifacts,
	activeCompilationConditions: [String] = [],
	moduleName: String = standaloneVerificationModuleName,
	packageName: String? = nil,
	emitsModule: Bool = false,
	moduleSearchPaths: [URL] = [],
	enablesTesting: Bool = false,
	parsesAsLibrary: Bool = false,
	definesDebug: Bool = true,
	swiftLanguageMode: String = "6",
	optimized: Bool = false,
	upcomingFeatures: [String] = [],
	defaultIsolation: String? = nil,
	memoryLimitInMegabytes: Int? = nil,
	cpuTimeLimitInSeconds: Int = swiftCompilerCPUTimeLimitInSeconds,
) async throws -> SwiftCompileResult {
	var arguments = swiftCompilerCommand.arguments
	arguments.append(contentsOf: [
		"-emit-object",
		"-whole-module-optimization",
		"-o", outputDirectory.appendingPathComponent("\(moduleName).o").path,
		"-module-name", moduleName,
		"-I", artifacts.swiftModuleSearchPath.path,
	])
	for moduleSearchPath in moduleSearchPaths {
		arguments.append(contentsOf: ["-I", moduleSearchPath.path])
	}
	arguments.append(contentsOf: [
		"-load-plugin-executable", "\(artifacts.safeDIMacrosToolPath.path)#SafeDIMacros",
		"-swift-version", swiftLanguageMode,
	])
	for upcomingFeature in upcomingFeatures {
		arguments.append(contentsOf: ["-enable-upcoming-feature", upcomingFeature])
	}
	if let defaultIsolation {
		arguments.append(contentsOf: ["-default-isolation", defaultIsolation])
	}
	if optimized {
		arguments.append("-O")
	}
	if definesDebug {
		arguments.append("-DDEBUG")
	}
	if enablesTesting {
		arguments.append("-enable-testing")
	}
	if parsesAsLibrary {
		arguments.append("-parse-as-library")
	}
	if let packageName {
		arguments.append(contentsOf: ["-package-name", packageName])
	}
	if emitsModule {
		arguments.append(contentsOf: ["-emit-module", "-emit-module-path", outputDirectory.appendingPathComponent("\(moduleName).swiftmodule").path])
	}
	arguments.append(contentsOf: Set(activeCompilationConditions).subtracting(["DEBUG"]).sorted().map { "-D\($0)" })
	arguments.append(contentsOf: sources.map(\.path))
	return try await runSwiftCompiler(
		arguments: arguments,
		compiling: "module `\(moduleName)` (\(sources.count) files, the first \(sources.first?.lastPathComponent ?? "none"))",
		cpuTimeLimitInSeconds: cpuTimeLimitInSeconds,
		memoryLimitInMegabytes: memoryLimitInMegabytes,
	)
}

/// The CPU time one process of the compiler may use, by default: far more than the minute or so the longest compile
/// seen in the draws' suites uses. A compiler that uses more is not going to finish in a time a CI job has: Swift 6.4.4 spent over ten minutes
/// on the errors of one module that declared the same types 50 times, and took the whole job with it.
let swiftCompilerCPUTimeLimitInSeconds = 600

/// The error `runSwiftCompiler` throws when the compiler used the CPU time it may.
struct SwiftCompilerTimeLimitError: Error, CustomStringConvertible {
	/// What was compiled.
	let subject: String
	let cpuTimeLimitInSeconds: Int

	var description: String {
		"The Swift compiler used \(cpuTimeLimitInSeconds) seconds of CPU time on \(subject) without finishing, and was stopped. The code may be fine and the compiler slow on it, or on its errors: compile less in one call, or find what it hangs on."
	}
}

/// Runs the Swift compiler with `arguments` (`runProcess`), and stops each process of it that uses more than
/// `cpuTimeLimitInSeconds` of CPU time, so that a compiler that never finishes fails its own test rather than its job.
///
/// The limit is on CPU time, not on time passed, so that a machine busy with other work fails no compile. A compiler that
/// waits without computing is not stopped.
///
/// A shell sets the limits, which the compiler and every process it starts inherit, and then becomes the compiler. The
/// system ends a process past its limit with `SIGXCPU`, which leaves no core file here. The compiler may catch that signal
/// and write a crash report instead. It then ends with signal 6 or exit status 1, and on macOS even with exit status 0, so
/// the report tells, with the CPU time used, that the limit stopped it.
///
/// A compiler that writes a crash report has not finished, so its result is never a success: its exit status, where it is
/// 0, is replaced by 1.
/// - Parameters:
///   - compiler: The compiler to run; a test hands a program that ends as a compiler can.
///   - subject: What is compiled, for the error of a compile past its limit.
///   - memoryLimitInMegabytes: The virtual memory each process may use on Linux (`ulimit -v`), or `nil` for no limit.
///     macOS does not enforce `ulimit -v`, so there it has no limit.
/// - Throws: `SwiftCompilerTimeLimitError` when the compiler was stopped.
func runSwiftCompiler(
	_ compiler: URL = swiftCompilerCommand.executable,
	arguments: [String],
	compiling subject: String,
	cpuTimeLimitInSeconds: Int = swiftCompilerCPUTimeLimitInSeconds,
	memoryLimitInMegabytes: Int? = nil,
) async throws -> SwiftCompileResult {
	var limits = ["ulimit -c 0", "ulimit -S -t \(cpuTimeLimitInSeconds)"]
	#if os(Linux)
		if let memoryLimitInMegabytes {
			limits.append("ulimit -v \(memoryLimitInMegabytes * 1_024)")
		}
	#endif
	var result = try await runProcess(
		URL(fileURLWithPath: "/bin/sh"),
		arguments: ["-c", (limits + ["exec \"$@\""]).joined(separator: " && "), "sh", compiler.path] + arguments,
	)
	// The driver becomes the compiler's one process, or reports the signal that ended a process it started.
	guard result.terminatingSignal != SIGXCPU, result.exitCode == 0 || !result.stderr.contains("due to signal \(SIGXCPU) ") else {
		throw SwiftCompilerTimeLimitError(subject: subject, cpuTimeLimitInSeconds: cpuTimeLimitInSeconds)
	}
	if (result.stdout + result.stderr).contains(swiftCompilerCrashReportText) {
		// The system counts the time by its clock's ticks, so it can stop a process that by `wait4` used up to a second less, or a
		// tenth of a long limit less. A crash that close to the limit counts as the limit's.
		guard result.cpuSeconds < Double(cpuTimeLimitInSeconds) - max(1, Double(cpuTimeLimitInSeconds) / 10) else {
			throw SwiftCompilerTimeLimitError(subject: subject, cpuTimeLimitInSeconds: cpuTimeLimitInSeconds)
		}
		if result.exitCode == 0 {
			result.exitCode = 1
		}
	}
	return result
}

/// What every crash report of the Swift compiler asks for, whichever of its processes crashed.
let swiftCompilerCrashReportText = "Please submit a bug report"

/// Runs `executableURL` with `arguments` to completion and returns its exit status and everything it wrote.
///
/// The process writes its output into files, which are read once it exits. Output read from a pipe through a
/// `readabilityHandler` is lost now and then when processes run concurrently, as the graph fuzzer's batches do: the
/// handler that reads the last chunk can still be running after the process exits, when the caller has already taken
/// what was read, and a compile that passed then seems to report no warning. A file also cannot fill up and block
/// the process, as a pipe that no one drains can.
///
/// The caller is suspended, not blocked, while the process runs. A thread of Swift concurrency's cooperative pool,
/// which has one thread per core, that waited in `waitUntilExit()` for each running compile left every other test of
/// the process, and the code generation `generate` runs in detached tasks, waiting for a thread until a compile
/// finished. So a thread of the process's own launches it and waits for it, as the pool thread did, and resumes the
/// caller once it exits.
///
/// `ProcessSlots.shared` runs at most one process per core at once, as the width of the pool did, so that concurrent
/// tests do not start a compiler each and exhaust the machine's memory. A caller makes nothing for its process until
/// it holds a slot: Foundation on Linux crashed in `Process.run()` with `SIGSEGV` once the test process held more than
/// a thousand open file descriptors, which the output files of every test waiting for a slot made it hold.
///
/// The process gets `environment` with a temporary directory of its own (`TMPDIR`), deleted with its output once it
/// exits, because `swiftc` leaves a `TemporaryDirectory.*` folder in its temporary directory on every run.
///
/// The process is spawned and reaped with `posix_spawn` and `wait4` rather than through Foundation's `Process`, because
/// `wait4` reports the CPU time the process and every process it waited for used, which `Process` does not expose: the
/// graph fuzzer's long run adds it to the phase that ran the process (`GraphFuzzerPhaseAccount`). Foundation reaps only
/// the processes it launched, each by its identifier, so the two never reap each other's.
func runProcess(
	_ executableURL: URL,
	arguments: [String],
	environment: [String: String] = ProcessInfo.processInfo.environment,
) async throws -> SwiftCompileResult {
	await ProcessSlots.shared.acquire(for: Test.current?.id)
	do {
		let result = try await runProcessOnAThreadOfItsOwn(executableURL, arguments: arguments, environment: environment)
		await ProcessSlots.shared.release()
		return result
	} catch {
		await ProcessSlots.shared.release()
		throw error
	}
}

/// Runs `executableURL` with `arguments` as `runProcess` describes, for a caller that holds a slot.
private func runProcessOnAThreadOfItsOwn(_ executableURL: URL, arguments: [String], environment: [String: String]) async throws -> SwiftCompileResult {
	let invocationDirectory = TestTemporaryDirectory.uniquePath(prefix: "safedi-process-")
	let temporaryDirectory = invocationDirectory.appendingPathComponent("tmp")
	try FileManager.default.createDirectory(at: temporaryDirectory, withIntermediateDirectories: true)
	defer { try? FileManager.default.removeItem(at: invocationDirectory) }
	let processEnvironment = TestTemporaryDirectory.environment(withTemporaryDirectory: temporaryDirectory, from: environment)
	let standardOutput = invocationDirectory.appendingPathComponent("output")
	let standardError = invocationDirectory.appendingPathComponent("error")
	FileManager.default.createFile(atPath: standardOutput.path, contents: nil)
	FileManager.default.createFile(atPath: standardError.path, contents: nil)
	let standardOutputHandle = try FileHandle(forWritingTo: standardOutput)
	defer { try? standardOutputHandle.close() }
	let standardErrorHandle = try FileHandle(forWritingTo: standardError)
	defer { try? standardErrorHandle.close() }
	let standardOutputDescriptor = standardOutputHandle.fileDescriptor
	let standardErrorDescriptor = standardErrorHandle.fileDescriptor

	let exitedProcess: ExitedProcess = try await withCheckedThrowingContinuation { continuation in
		Thread {
			do {
				try continuation.resume(returning: spawnAndWait(
					executableURL.path,
					arguments: arguments,
					environment: processEnvironment,
					standardOutputDescriptor: standardOutputDescriptor,
					standardErrorDescriptor: standardErrorDescriptor,
				))
			} catch {
				continuation.resume(throwing: error)
			}
		}.start()
	}
	await GraphFuzzerPhaseAccount.recordProcess(cpuSeconds: exitedProcess.cpuSeconds)
	let terminationStatus = exitedProcess.terminationStatus
	return SwiftCompileResult(
		exitCode: terminationStatus,
		stdout: (try? String(contentsOf: standardOutput, encoding: .utf8)) ?? "",
		stderr: (try? String(contentsOf: standardError, encoding: .utf8)) ?? "",
		terminatingSignal: exitedProcess.terminatingSignal,
		cpuSeconds: exitedProcess.cpuSeconds,
	)
}

/// A process `spawnAndWait` ran to its end.
struct ExitedProcess {
	/// The exit status of a process that exited, or the number of the signal that ended one that did not, as
	/// `Process.terminationStatus` reports them.
	let terminationStatus: Int32
	/// The number of the signal that ended the process, or `nil` where it exited.
	let terminatingSignal: Int32?
	/// The user and system CPU time the process used, with that of every process it waited for (a compiler driver's
	/// frontend, for example).
	let cpuSeconds: Double
}

/// The error `spawnAndWait` throws when it cannot start or reap a process.
struct ProcessSpawnError: Error, CustomStringConvertible {
	let executablePath: String
	let operation: String
	let errorNumber: Int32

	var description: String {
		"\(operation) failed for \(executablePath): \(String(cString: strerror(errorNumber)))"
	}
}

/// Runs the executable at `executablePath` with `arguments` and `environment`, its standard input reading nothing and
/// its standard output and error written to the given descriptors, and blocks the calling thread until it exits.
///
/// The child resets every signal to its default action and blocks none, as a process a shell starts does, rather than
/// inherit the dispositions and mask of the thread that spawns it.
private func spawnAndWait(
	_ executablePath: String,
	arguments: [String],
	environment: [String: String],
	standardOutputDescriptor: Int32,
	standardErrorDescriptor: Int32,
) throws -> ExitedProcess {
	#if canImport(Darwin)
		var fileActions: posix_spawn_file_actions_t?
		var attributes: posix_spawnattr_t?
	#else
		var fileActions = posix_spawn_file_actions_t()
		var attributes = posix_spawnattr_t()
	#endif
	posix_spawn_file_actions_init(&fileActions)
	defer { posix_spawn_file_actions_destroy(&fileActions) }
	posix_spawnattr_init(&attributes)
	defer { posix_spawnattr_destroy(&attributes) }
	posix_spawn_file_actions_addopen(&fileActions, 0, "/dev/null", O_RDONLY, 0)
	posix_spawn_file_actions_adddup2(&fileActions, standardOutputDescriptor, 1)
	posix_spawn_file_actions_adddup2(&fileActions, standardErrorDescriptor, 2)
	var noSignals = sigset_t()
	sigemptyset(&noSignals)
	posix_spawnattr_setsigmask(&attributes, &noSignals)
	var defaultedSignals = sigset_t()
	sigfillset(&defaultedSignals)
	sigdelset(&defaultedSignals, SIGKILL)
	sigdelset(&defaultedSignals, SIGSTOP)
	posix_spawnattr_setsigdefault(&attributes, &defaultedSignals)
	var flags = Int32(POSIX_SPAWN_SETSIGMASK) | Int32(POSIX_SPAWN_SETSIGDEF)
	#if canImport(Darwin)
		// Only the three descriptors above reach the child. Linux has no such flag, so there the child also inherits
		// the test process's descriptors that are not close-on-exec, which it never reads.
		flags |= Int32(POSIX_SPAWN_CLOEXEC_DEFAULT)
	#endif
	posix_spawnattr_setflags(&attributes, Int16(flags))

	let argumentVector: [UnsafeMutablePointer<CChar>?] = ([executablePath] + arguments).map { strdup($0) } + [nil]
	defer { argumentVector.forEach { free($0) } }
	let environmentVector: [UnsafeMutablePointer<CChar>?] = environment.map { strdup("\($0.key)=\($0.value)") } + [nil]
	defer { environmentVector.forEach { free($0) } }
	var processIdentifier = pid_t()
	var spawnResult = posix_spawn(&processIdentifier, executablePath, &fileActions, &attributes, argumentVector, environmentVector)
	// Linux refuses to execute a file that any process holds open for writing ("Text file busy"). A test that writes
	// an executable and closes it can still meet that: a process another thread is spawning holds a copy of every
	// descriptor of the test process from its fork until its `exec`, which closes those that close on `exec`. That
	// lasts well under a millisecond, so the spawn is tried again for up to a second. In 4,000 spawns of a script
	// just written, beside three threads spawning processes, one met it, and its second try started the script.
	var triesWhileBusy = 0
	while spawnResult == ETXTBSY, triesWhileBusy < 200 {
		usleep(5_000)
		triesWhileBusy += 1
		spawnResult = posix_spawn(&processIdentifier, executablePath, &fileActions, &attributes, argumentVector, environmentVector)
	}
	guard spawnResult == 0 else {
		throw ProcessSpawnError(executablePath: executablePath, operation: "posix_spawn", errorNumber: spawnResult)
	}

	var status: Int32 = 0
	var usage = rusage()
	while wait4(processIdentifier, &status, 0, &usage) == -1 {
		let waitError = errno
		guard waitError == EINTR else {
			throw ProcessSpawnError(executablePath: executablePath, operation: "wait4", errorNumber: waitError)
		}
	}
	// `WIFEXITED`, `WEXITSTATUS` and `WTERMSIG`, which Swift does not import: the low seven bits hold the signal that
	// ended the process, zero when it exited, and the next eight bits its exit status.
	let terminatingSignal = status & 0x7F
	var cpuSeconds = Double(usage.ru_utime.tv_sec) + Double(usage.ru_utime.tv_usec) / 1_000_000
	cpuSeconds += Double(usage.ru_stime.tv_sec) + Double(usage.ru_stime.tv_usec) / 1_000_000
	return ExitedProcess(
		terminationStatus: terminatingSignal == 0 ? (status >> 8) & 0xFF : terminatingSignal,
		terminatingSignal: terminatingSignal == 0 ? nil : terminatingSignal,
		cpuSeconds: cpuSeconds,
	)
}

/// The slots `runProcess` takes one of for each process it runs, which bound how many processes run at once.
///
/// A caller that finds every slot taken is suspended, not blocked, until a process exits. A released slot goes to the
/// waiting caller whose test took its place in line earliest, and among one test's callers to the one that has waited
/// longest, so that a test that has begun runs its next compile before a test that began later runs its first. Every
/// test starts at once, so with slots handed out in the order callers asked, each compile of a test that compiles
/// several modules, or that compiles again to attribute a failure, waited behind the first compile of every test that
/// had not yet compiled, and such a test finished only when the whole run did.
///
/// A test takes its place in line when it begins, not when it first asks for a slot: `executeSafeDIToolTest`,
/// `executeSafeDIToolMultiModuleTest`, `GraphFuzzerOracle.results(forSeeds:)` and every `SharedTestWork` a test awaits
/// call `takePlaceInLine(for:)` before they do anything else. A test whose place were fixed by its first request would
/// lose its place to every test that began after it while it generated code or waited for work it shares with other
/// tests: the differential value comparator's tests, which first wait for the runtime they all compile against, and
/// the graph fuzzer's smoke tests, which first run every seed through the tool, then got no slot until every other
/// test had finished, and the smoke batch, the run's longest test, began compiling only once the rest of the suite was
/// done.
actor ProcessSlots {
	/// The slots every `runProcess` shares: one per core.
	static let shared = ProcessSlots(count: max(1, ProcessInfo.processInfo.activeProcessorCount))

	init(count: Int) {
		availableCount = count
	}

	/// Gives `test` the next place in the line slots are served in, unless it has one already.
	func takePlaceInLine(for test: Test.ID?) {
		guard let test, priorityByTest[test] == nil else { return }
		priorityByTest[test] = nextPriority
		nextPriority += 1
	}

	/// Takes a slot for a process of `test`, or of no test when it is `nil`, waiting for one to be released when none
	/// is free.
	func acquire(for test: Test.ID?) async {
		let priority = priority(of: test)
		guard availableCount == 0 else {
			availableCount -= 1
			return
		}
		await withCheckedContinuation { continuation in
			waiters.append(Waiter(priority: priority, continuation: continuation))
		}
	}

	/// Releases a slot, handing it to the waiting caller that comes first, if one waits.
	func release() {
		// The first of the waiters with the lowest priority number is the one of them that has waited longest.
		guard let index = waiters.indices.min(by: { waiters[$0].priority < waiters[$1].priority }) else {
			availableCount += 1
			return
		}
		waiters.remove(at: index).continuation.resume()
	}

	private struct Waiter {
		/// The caller's test's place in line: the lower, the sooner it is served.
		let priority: Int
		let continuation: CheckedContinuation<Void, Never>
	}

	private var availableCount: Int
	private var waiters = [Waiter]()
	private var priorityByTest = [Test.ID: Int]()
	private var nextPriority = 0

	/// The place in line of a caller in `test`, which takes one now if it has none, or for a caller in no test, the
	/// place of this request.
	private func priority(of test: Test.ID?) -> Int {
		takePlaceInLine(for: test)
		if let test, let priority = priorityByTest[test] {
			return priority
		} else {
			let priority = nextPriority
			nextPriority += 1
			return priority
		}
	}
}

/// Work computed once per process and shared by the tests that await its value, such as a batch of graphs several
/// tests check or a runtime every comparison compiles against. A test that awaits it takes its place in
/// `ProcessSlots`'s line first, so that it keeps the place of a test that began while it waits, and the work, which
/// runs in the context of the test that first reached it, compiles in that test's place.
struct SharedTestWork<Success: Sendable>: Sendable {
	init(_ operation: @escaping @Sendable () async throws -> Success) {
		task = Task(operation: operation)
	}

	/// The work's value, once it is done.
	var value: Success {
		get async throws {
			await ProcessSlots.shared.takePlaceInLine(for: Test.current?.id)
			return try await task.value
		}
	}

	private let task: Task<Success, any Error>
}

/// How this platform runs `swiftc`: through `xcrun` on Apple platforms, and from `PATH` elsewhere.
let swiftCompilerCommand: (executable: URL, arguments: [String]) = {
	#if os(Linux)
		(URL(fileURLWithPath: "/usr/bin/env"), ["swiftc"])
	#else
		(URL(fileURLWithPath: "/usr/bin/xcrun"), ["swiftc"])
	#endif
}()
