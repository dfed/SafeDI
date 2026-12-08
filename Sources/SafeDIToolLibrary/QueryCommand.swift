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

/// Questions about the `@Instantiable` types in a set of modules. Each question is a subcommand, so that further
/// questions – the dependents of a type, the provider of a type in a root – join without changing this one.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
struct Query: AsyncParsableCommand {
	static let configuration = CommandConfiguration(
		abstract: "Answer a question about the `@Instantiable` types in a set of modules (`needs` in beta, `graph` in alpha).",
		subcommands: [QueryNeeds.self, QueryGraph.self],
	)
}

/// Reports what `@Instantiable` types need, so that a project can be assembled from exactly the modules one type
/// needs: a focused app that builds the type, or its mock, with mock data.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
public struct QueryNeeds: AsyncParsableCommand {
	public init() {}

	public static let configuration = CommandConfiguration(
		commandName: "needs",
		abstract: "Report what types need: the modules whose declarations build each and its dependencies, the `@Forwarded` parameters it takes, the dependencies no `@Instantiable` declaration fulfills, and what its mock needs.",
		discussion: "Reads the modules named with `--include` and `--module-info` once, builds each type with every dependency it receives provided by an `@Instantiable` declaration, as its mock does, and reports the modules those declarations are in. It then reports the same for the type’s mock: the `mock()` the project generates, the hand-written mock that stands in when the project generates none, or the `mock()` a `#SafeDIConfiguration` listing the type in `additionalMocksToGenerate` would generate. A project that depends on the reported modules alone builds the type, or its mock, from them. With `--json`, the report and any error are printed as JSON, in the format SafeDI’s Documentation/QueryNeeds.md documents. This command is in beta: its options, text, and JSON may change in any release, which the JSON’s `formatVersion` of 0 says; 1 will be the first stable format.",
	)

	@Argument(help: "The names of `@Instantiable` types: each its own name, as `additionalMocksToGenerate` would list it, not a type it fulfills. The modules are read once for all of them.") var typeNames: [String]

	@Option(parsing: .upToNextOption, help: "Directories containing Swift files to include, relative to the executing directory, as `generate` takes them. Each directory is a module holding the Swift files found in it recursively, named after its last path component, or after as many trailing components as tell it apart from the other modules (`Home/Sources`); a Swift file named directly belongs to its directory’s module. The files are read as `generate` reads a module’s own files: the module’s `#SafeDIConfiguration` applies to them, and its `additionalDirectoriesToInclude` is not followed, since every module is named here.") var include: [String] = []

	@Option(parsing: .upToNextOption, help: "`.safedi` module info files to include, relative to the executing directory, as `generate --module-info-output` writes them. Each file is a module holding the declarations its build read, named after the module the file records, whatever the file is called; two files that record one module are an error. A file is read as `generate --dependent-module-info-file-path` reads one, with what its build read under that build’s compilation conditions, so `--active-compilation-conditions` does not apply to it.") var moduleInfo: [String] = []

	@Option(parsing: .upToNextOption, help: "The compilation conditions that are active for the build, matching the compiler’s -D flags. SafeDI declarations in `#if` blocks of the files under `--include` are read only when the block’s condition evaluates to true.") var activeCompilationConditions: [String] = []

	@Flag(help: "Print the report, or the error, as JSON rather than as text.") var json = false

	public func run() async throws {
		do {
			let report = try await query()
			if json {
				try print(report.json())
			} else {
				print(report.formatted)
			}
		} catch let error as any SourceLocatedError where !json {
			// Print located errors in the compiler's format, as `generate` does.
			// safedi-source-rule: allow outsideRead — not on `generate`’s path.
			FileHandle.standardError.write(Data("\(error.sourceDiagnostics.map(\.formatted).joined(separator: "\n"))\n".utf8))
			throw ExitCode.failure
		} catch where json {
			// A script reads the error from the same stream as the report, as data.
			try print(QueryErrorReport(error).json())
			throw ExitCode.failure
		}
	}

	/// Reads the modules and reports what each type needs.
	/// Throws errors as-is so tests can inspect them; `run()` formats them.
	public func query() async throws -> QueryReport {
		let parsedModules = try await readIncludedModules()
		do {
			return try await query(parsedModules)
		} catch {
			// A diagnostic about a declaration read from a module info file prints its line, as `generate` prints it.
			var locator = Self.diagnosticLocator(of: parsedModules, activeCompilationConditions: activeCompilationConditions)
			throw locator.locating(error)
		}
	}

	private func query(_ parsedModules: [ParsedQueryModule]) async throws -> QueryReport {
		let attributionsByFilePath = try Self.attributionsByFilePath(of: parsedModules)

		let typeDescriptionToFulfillingInstantiableMap = try resolveSafeDIFulfilledTypes(
			instantiables: normalizingInstantiableTypes(
				of: parsedModules.flatMap(\.moduleInfo.instantiables),
				plainTypeDeclarations: parsedModules.flatMap(\.moduleInfo.plainTypeDeclarations),
				// The query has no emitting module, and `--include` directories record no package.
				reach: .unknown,
			),
		)
		func generator(over typeDescriptionToFulfillingInstantiableMap: [TypeDescription: Instantiable]) -> DependencyTreeGenerator {
			DependencyTreeGenerator(
				importStatements: [],
				mockImportStatements: [],
				typeDescriptionToFulfillingInstantiableMap: typeDescriptionToFulfillingInstantiableMap,
				// The query describes no one build whose mock condition would decide whether the mock is compiled, so it
				// checks the hand-written mocks the mock calls as a build that compiles the mock does.
				compilesGeneratedMocks: true,
			)
		}
		let mockGenerator = generator(over: typeDescriptionToFulfillingInstantiableMap)
		// What a type needs in production is built from the declarations with every hand-written mock removed, and
		// without the declarations that exist only for mocks.
		let productionGenerator = generator(over: typeDescriptionToFulfillingInstantiableMap.compactMapValues { $0.mockOnly ? nil : $0.withoutHandWrittenMock })

		// What the report says of each type named, each once, before either view is built.
		var typeEntries = [QueriedType]()
		var mockQueries = [DependencyTreeGenerator.RequirementsQuery]()
		var reportedTypeNames = Set<String>()
		for typeName in typeNames where reportedTypeNames.insert(typeName).inserted {
			let declarationsOfType = typeDescriptionToFulfillingInstantiableMap.values.filter { $0.concreteInstantiable.asSource == typeName }
			// The modules that generate `mock()` for the type: the module of each declaration that sets
			// `generateMock: true`, and each module whose configuration lists the type.
			let generatingModuleNames = Set(
				declarationsOfType.filter(\.generatesMock).map { FileAttribution.attribution(ofFileAt: $0.sourceFilePath, in: attributionsByFilePath).moduleName }
					+ parsedModules.filter { $0.configuration?.additionalMocksToGenerate.contains(typeName) == true }.map(\.includedModule.name),
			).sorted()
			// A mock root is built from the entry under the type's own key (`mockRootInstantiable`), so that entry's
			// hand-written mock is the one the root calls. A hand-written method named `mock` on another entry for the
			// type returns another type, which kept it off that entry, and collides with a generated `mock()`.
			let rootDeclaration = declarationsOfType.map(\.concreteInstantiable).min().flatMap { typeDescriptionToFulfillingInstantiableMap[$0] }
			let handWrittenMockName: String? = if rootDeclaration?.mockInitializer != nil {
				rootDeclaration?.customMockName ?? InstantiableVisitor.mockMethodName
			} else {
				nil
			}
			let hasHandWrittenMethodNamedMock = declarationsOfType.contains { $0.mockInitializer != nil && $0.customMockName == nil }
			// The mock reported, and its method: `nil` when SafeDI can build no mock for the type.
			let (mockKind, mockMethodName): (TypeReport.Mock.Kind?, String) = if !generatingModuleNames.isEmpty {
				(.generated, InstantiableVisitor.mockMethodName)
			} else if let handWrittenMockName {
				(.handWritten, handWrittenMockName)
			} else if hasHandWrittenMethodNamedMock {
				(nil, InstantiableVisitor.mockMethodName)
			} else {
				(.wouldBeGenerated, InstantiableVisitor.mockMethodName)
			}
			// A hand-written mock is the root's mock only when the project generates none; otherwise a method named
			// `mock` is rejected, as `generate` rejects it.
			let generatesMock = mockKind != .handWritten
			// The module that generates the mock decides which hand-written mocks it can call, and so which of the mock's
			// flat parameters default to one, as its run of `generate` decides it. Several modules can each generate a
			// mock of their own, and a mock that would be generated has no module yet: then every hand-written mock is
			// taken to be callable.
			let mockEmittingModule: DependencyTreeGenerator.EmittingModule? = if mockKind == .generated,
			                                                                     generatingModuleNames.count == 1,
			                                                                     let generatingModule = parsedModules.first(where: { $0.includedModule.name == generatingModuleNames[0] })
			{
				generatingModule.emittingModule(attributionsByFilePath: attributionsByFilePath)
			} else {
				nil
			}
			var mock: (kind: TypeReport.Mock.Kind, queryIndex: Int)?
			if let mockKind {
				mock = (mockKind, mockQueries.count)
				mockQueries.append(DependencyTreeGenerator.RequirementsQuery(typeName: typeName, generatesMock: generatesMock, mockEmittingModule: mockEmittingModule))
			}
			typeEntries.append(QueriedType(
				typeName: typeName,
				generatesMock: generatesMock,
				mock: mock,
				mockMethodName: mockMethodName,
				generatingModuleNames: generatingModuleNames,
			))
		}

		// Each view builds the scope map its types' mock roots are built from once, for every type named. The two views are
		// separate generators, so they are built side by side; the mock view's results are read first, type by type, so that
		// a missing name is reported from the full map, whichever view finishes first.
		// The queries are a constant made before the `async let`: Swift 6.4 with `-sanitize=thread` refuses the child task
		// reading the variable `typeEntries` ("sending 'typeEntries' risks causing data races").
		let productionQueries = typeEntries.map {
			DependencyTreeGenerator.RequirementsQuery(typeName: $0.typeName, generatesMock: $0.generatesMock, mockEmittingModule: nil)
		}
		async let productionResults = productionGenerator.requirements(of: productionQueries)
		let mockResults = await mockGenerator.requirements(of: mockQueries)
		var typeReports = [TypeReport]()
		for (typeEntry, productionResult) in await zip(typeEntries, productionResults) {
			let typeName = typeEntry.typeName
			let mockMethodName = typeEntry.mockMethodName
			let generatingModuleNames = typeEntry.generatingModuleNames
			// What the type's mock needs, or would need: built from every declaration.
			let mockReport: TypeReport.MockReport
			if let (mockKind, mockQueryIndex) = typeEntry.mock {
				// `requirements(of:)` returns a result for every query.
				guard let mockRequirements = try mockResults[mockQueryIndex].get() else {
					let fulfilledBy = Set(typeDescriptionToFulfillingInstantiableMap.filter { $0.key.asSource == typeName }.map(\.value.concreteInstantiable.asSource)).sorted()
					throw QueryError.noInstantiableNamed(
						typeName,
						fulfilledBy: fulfilledBy,
						similarlyNamed: Self.similarlyNamedTypes(to: typeName, among: typeDescriptionToFulfillingInstantiableMap, excluding: fulfilledBy),
					)
				}
				mockReport = .mock(TypeReport.Mock(
					kind: mockKind,
					methodName: mockMethodName,
					generatedIn: mockKind == .generated ? generatingModuleNames : nil,
					requirements: mockRequirements,
					attributionsByFilePath: attributionsByFilePath,
				))
			} else {
				mockReport = .none(TypeReport.NoMock(
					reasonKind: .handWrittenMockNamedMockReturnsAnotherType,
					reason: "`\(typeName)` has no mock: no module generates `\(typeName).\(InstantiableVisitor.mockMethodName)()`, and a hand-written `\(typeName).\(InstantiableVisitor.mockMethodName)` that returns another type would collide with a generated one, so no #\(SafeDIConfigurationVisitor.macroName) can list `\(typeName)` in `additionalMocksToGenerate`.",
				))
			}
			guard let productionRequirements = try productionResult.get() else {
				throw QueryError.onlyMockOnlyDeclarationNamed(typeName)
			}
			typeReports.append(TypeReport(productionRequirements, mockReport: mockReport, attributionsByFilePath: attributionsByFilePath))
		}
		return QueryReport(types: typeReports)
	}

	/// A type `query()` reports, with what decides its mock.
	private struct QueriedType {
		let typeName: String
		let generatesMock: Bool
		/// The mock reported, with the index of the type's query among the mock view's, or `nil` when SafeDI can build no
		/// mock for the type.
		let mock: (kind: TypeReport.Mock.Kind, queryIndex: Int)?
		let mockMethodName: String
		/// The modules that generate `mock()` for the type.
		let generatingModuleNames: [String]
	}

	/// The included modules, each read as `generate` reads it: a directory as a module's own files, with its own
	/// configuration, and a module info file as a dependent module's. Ordered by name, whatever order their reads
	/// finished in, which is the order their declarations are combined in.
	/// - Throws: The error of the module first by name whose read fails, whatever order the reads finish in.
	func readIncludedModules() async throws -> [ParsedQueryModule] {
		try await Self.readIncludedModules(including: include, moduleInfo: moduleInfo, activeCompilationConditions: activeCompilationConditions)
	}

	/// The modules the `--include` directories and `--module-info` files name, each read as `generate` reads it, ordered by
	/// name. `query graph` reads its modules through this too.
	static func readIncludedModules(including include: [String], moduleInfo: [String], activeCompilationConditions: [String]) async throws -> [ParsedQueryModule] {
		let moduleInfoFiles = try await readModuleInfoFiles(at: moduleInfo)
		let includedModules = try IncludedModule.modules(including: include, moduleInfo: moduleInfoFiles)
		guard !includedModules.isEmpty else {
			throw QueryError.noModuleIncluded
		}
		let activeCompilationConditions = Set(activeCompilationConditions)
		let reads = await withTaskGroup(of: ModuleRead.self, returning: [ModuleRead].self) { taskGroup in
			for includedModule in includedModules {
				taskGroup.addTask {
					do {
						return try await ModuleRead(name: includedModule.name, read: .success(ParsedQueryModule(reading: includedModule, activeCompilationConditions: activeCompilationConditions)))
					} catch {
						return ModuleRead(name: includedModule.name, read: .failure(error))
					}
				}
			}
			var reads = [ModuleRead]()
			for await read in taskGroup {
				reads.append(read)
			}
			return reads
		}
		// The modules are read in parallel, so their failures arrive in any order: the one reported is that of the module
		// first by name.
		return try reads
			.sorted { $0.name < $1.name }
			.map { try $0.read.get() }
	}

	/// One module's read, as a task of `readIncludedModules` returns it. A struct, not a tuple: release builds of Swift 6.3
	/// with `-Osize` (2.3.1's published Linux binary), Swift 6.4.1 and 6.4.2 on Linux, and 2.3.1's published macOS
	/// binary miscompiled the task group's `(name: String, read: Result<ParsedQueryModule, any Error>)`, so `query`
	/// crashed in `swift_taskGroup_wait_next_throwing`, or returned no modules. Swift 6.2 with `-O` compiles it correctly.
	private struct ModuleRead: Sendable {
		let name: String
		let read: Result<ParsedQueryModule, any Error>
	}

	/// One module info file's read, as a task of `readModuleInfoFiles` returns it. A struct, not a tuple, for the
	/// miscompilation `ModuleRead` describes.
	private struct ModuleInfoFileRead: Sendable {
		let index: Int
		let read: Result<ModuleInfoFile, any Error>
	}

	/// How the report attributes each file the modules hold, keyed by the file's path as read.
	/// - Throws: When a file belongs to two modules, or a file holds a declaration SafeDI cannot read.
	/// What gives the lines and columns a module info file leaves out back to the locations read from it, as `generate`
	/// gives them back to its diagnostics: each file is read again where its path, as the file records it, opens.
	static func diagnosticLocator(of parsedModules: [ParsedQueryModule], activeCompilationConditions: [String]) -> DiagnosticLocator {
		var moduleInfoFiles = [ModuleInfoFile]()
		for parsedModule in parsedModules {
			switch parsedModule.includedModule.source {
			case .directory:
				break
			case let .moduleInfo(_, file):
				moduleInfoFiles.append(file)
			}
		}
		return DiagnosticLocator(inputs: DiagnosticLocator.Inputs(
			moduleInfoFiles: moduleInfoFiles,
			evaluator: ConditionalCompilationEvaluator(activeCompilationConditions: Set(activeCompilationConditions)),
			inputFilePaths: [],
		))
	}

	static func attributionsByFilePath(of parsedModules: [ParsedQueryModule]) throws -> [String: FileAttribution] {
		// Every declaration the query reports was read from one of these files, under this spelling.
		var attributionsByFilePath = [String: FileAttribution]()
		for parsedModule in parsedModules {
			for (filePath, attribution) in parsedModule.fileAttributions {
				if let otherModuleName = attributionsByFilePath[filePath]?.moduleName {
					throw QueryError.fileInTwoModules(filePath: filePath, moduleNames: [otherModuleName, parsedModule.includedModule.name])
				} else {
					attributionsByFilePath[filePath] = attribution
				}
			}
		}
		let filesWithUnexpectedNodes = parsedModules.flatMap { $0.moduleInfo.filesWithUnexpectedNodes ?? [] }
		guard filesWithUnexpectedNodes.isEmpty else {
			throw QueryError.filesWithUnexpectedNodes(filesWithUnexpectedNodes)
		}
		return attributionsByFilePath
	}

	/// The module info file each of `paths` names, in the order of `paths`. Each file is read once, however many
	/// arguments name it, and the files are read in parallel.
	/// - Throws: The error of the first path, in the order of `paths`, whose file cannot be read, whatever order the
	///   reads finish in.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func readModuleInfoFiles(at paths: [String]) async throws -> [(path: String, file: ModuleInfoFile)] {
		// Each file is read under the first argument that names it, so an error names the file as that argument spells it.
		var pathsToRead = [String]()
		var readIndexesByFile = [NormalizedFilePath: Int]()
		let readIndexes = paths.map { path in
			let file = NormalizedFilePath(path)
			if let readIndex = readIndexesByFile[file] {
				return readIndex
			} else {
				readIndexesByFile[file] = pathsToRead.count
				pathsToRead.append(path)
				return pathsToRead.count - 1
			}
		}
		let reads = await withTaskGroup(
			of: ModuleInfoFileRead.self,
			returning: [Result<ModuleInfoFile, any Error>].self,
		) { taskGroup in
			for (index, path) in pathsToRead.enumerated() {
				taskGroup.addTask {
					ModuleInfoFileRead(index: index, read: Result { try ParsedQueryModule.readModuleInfoFile(at: path) })
				}
			}
			var indexedReads = [ModuleInfoFileRead]()
			for await indexedRead in taskGroup {
				indexedReads.append(indexedRead)
			}
			return indexedReads.sorted { $0.index < $1.index }.map(\.read)
		}
		let files = try reads.map { try $0.get() }
		return zip(paths, readIndexes).map { path, readIndex in
			(path: path, file: files[readIndex])
		}
	}

	/// The names of the concrete types that contain `typeName` or that it contains, ignoring case – the likeliest
	/// misspellings – closest in length first, at most five, leaving out the `excluded` names.
	private static func similarlyNamedTypes(to typeName: String, among typeDescriptionToFulfillingInstantiableMap: [TypeDescription: Instantiable], excluding excluded: [String]) -> [String] {
		let loweredTypeName = typeName.lowercased()
		return Array(
			Set(typeDescriptionToFulfillingInstantiableMap.values.map(\.concreteInstantiable.asSource))
				.subtracting(excluded)
				.filter { name in
					let loweredName = name.lowercased()
					return loweredName != loweredTypeName && (loweredName.contains(loweredTypeName) || loweredTypeName.contains(loweredName))
				}
				.sorted { (abs($0.count - typeName.count), $0) < (abs($1.count - typeName.count), $1) }
				.prefix(5),
		)
	}
}

/// A module named with `--include` or `--module-info`: what it is read from, and the arguments that name it.
struct IncludedModule {
	/// A directory's module is named by the last component of its path, or as many of its trailing components as tell it
	/// apart from the other directories, joined by `/`. A module info file's module is the module the file records.
	let name: String
	let source: Source
	/// The arguments that name the module, in the order they were given.
	let paths: [String]

	/// What a module is read from.
	enum Source {
		/// The Swift files under a directory named with `--include`, or named directly: the directory, and the
		/// directory as the first of `paths` spelled it, under which the module's files are reported.
		case directory(NormalizedFilePath, spelling: String)
		/// A `.safedi` module info file named with `--module-info`, and the file as read without its view.
		case moduleInfo(NormalizedFilePath, file: ModuleInfoFile)
	}

	/// The modules the arguments name, ordered by name. Arguments naming one directory, or one file, are one module.
	/// - Parameter moduleInfoFiles: Each `--module-info` argument, with its file, which names the module it records.
	/// - Throws: When two module info files record one module, or a directory's module is named like a module a module
	///   info file records: one module included twice.
	static func modules(including directoryPaths: [String], moduleInfo moduleInfoFiles: [(path: String, file: ModuleInfoFile)]) throws(QueryError) -> [IncludedModule] {
		/// What tells two included modules apart: the file a module is read from, and not what was read from it.
		enum SourceKey: Hashable {
			case directory(NormalizedFilePath, spelling: String)
			case moduleInfo(NormalizedFilePath)
		}
		struct Entry {
			let source: Source
			var paths: [String]
			/// The components the module is named from, the last of which names the module on its own.
			let nameComponents: [String]
		}
		var directoryEntries = [Entry]()
		var moduleInfoEntries = [Entry]()
		var entryIndexesBySource = [SourceKey: Int]()
		for path in directoryPaths {
			// `generate --include` reads a Swift file named directly, as it reads the files of a directory.
			let directorySpelling = path.hasSuffix(".swift") ? (path as NSString).deletingLastPathComponent : path
			let spelling = directorySpelling.isEmpty ? "." : directorySpelling
			let directory = NormalizedFilePath(spelling)
			let source = Source.directory(directory, spelling: spelling)
			let sourceKey = SourceKey.directory(directory, spelling: spelling)
			if let index = entryIndexesBySource[sourceKey] {
				directoryEntries[index].paths.append(path)
			} else {
				entryIndexesBySource[sourceKey] = directoryEntries.count
				directoryEntries.append(Entry(source: source, paths: [path], nameComponents: directory.path.split(separator: "/").map(String.init)))
			}
		}
		for (path, file) in moduleInfoFiles {
			let moduleInfoPath = NormalizedFilePath(path)
			let sourceKey = SourceKey.moduleInfo(moduleInfoPath)
			if let index = entryIndexesBySource[sourceKey] {
				moduleInfoEntries[index].paths.append(path)
			} else {
				entryIndexesBySource[sourceKey] = moduleInfoEntries.count
				// A module info file names the module it describes.
				moduleInfoEntries.append(Entry(source: .moduleInfo(moduleInfoPath, file: file), paths: [path], nameComponents: [file.moduleName]))
			}
		}
		// Two layouts need more than the last component: `Modules/Home/Sources` and `Modules/Settings/Sources`
		// are `Home/Sources` and `Settings/Sources`. Distinct directories differ in some component.
		func name(of components: [String], length: Int) -> String {
			components.suffix(length).joined(separator: "/")
		}
		let longestNameComponentCount = directoryEntries.map(\.nameComponents.count).max() ?? 0
		let directoryModules = directoryEntries.map { entry in
			var length = 1
			while length < longestNameComponentCount,
			      directoryEntries.filter({ name(of: $0.nameComponents, length: length) == name(of: entry.nameComponents, length: length) }).count > 1
			{
				length += 1
			}
			return IncludedModule(name: name(of: entry.nameComponents, length: length), source: entry.source, paths: entry.paths)
		}
		let moduleInfoModules = moduleInfoEntries.map { IncludedModule(name: $0.nameComponents[0], source: $0.source, paths: $0.paths) }
		let moduleInfoModulesByName = Dictionary(grouping: moduleInfoModules, by: \.name)
		if let (moduleName, modules) = moduleInfoModulesByName.filter({ $0.value.count > 1 }).min(by: { $0.key < $1.key }) {
			throw .moduleInfoNamedTwice(moduleName: moduleName, paths: modules.flatMap(\.paths).sorted())
		}
		if let directoryModule = directoryModules.filter({ moduleInfoModulesByName[$0.name] != nil }).min(by: { $0.name < $1.name }) {
			throw .modulesShareName(moduleName: directoryModule.name, paths: (directoryModule.paths + (moduleInfoModulesByName[directoryModule.name] ?? []).flatMap(\.paths)).sorted())
		}
		return (directoryModules + moduleInfoModules).sorted { $0.name < $1.name }
	}
}

/// A module `QueryNeeds` read.
struct ParsedQueryModule {
	/// Reads the module as `generate` reads it.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	init(reading includedModule: IncludedModule, activeCompilationConditions: Set<String>) async throws {
		self.includedModule = includedModule
		switch includedModule.source {
		case let .directory(directory, spelling):
			let filePaths = try await findSwiftFiles(inDirectories: includedModule.paths)
			// A directory that holds no Swift file is most likely misspelled: one that does not exist enumerates as empty.
			guard !filePaths.isEmpty else {
				throw QueryError.moduleHasNoSwiftFiles(name: includedModule.name, paths: includedModule.paths)
			}
			let parsed = try await parseModule(
				filePaths: Set(filePaths.map(\.path)),
				configurationFilePaths: Set(filePaths.map(\.path)),
				activeCompilationConditions: activeCompilationConditions,
			)
			// Every file the directory holds belongs to the module, whose package the query does not know.
			identity = ModuleIdentity(moduleName: includedModule.name, packageName: nil)
			moduleInfo = parsed.module.moduleInfo.declaringEveryInstantiable(in: DeclaringModule(moduleName: includedModule.name, packageName: nil))
			configuration = parsed.module.configuration
			// Each file is reported under the `--include` argument that named the module, as that argument was given.
			fileAttributions = filePaths.sorted().map { filePath in
				(
					filePath: filePath.path,
					attribution: FileAttribution(
						moduleName: includedModule.name,
						modulePaths: includedModule.paths,
						filePath: filePath.path(under: directory, spelled: spelling),
					),
				)
			}
		case let .moduleInfo(_, file):
			// The file's view of the modules it depends on was not read: the query includes every module it reads.
			let readModuleInfo = file.module
			// Every declaration the file holds belongs to the module, named, with its package, as the build that wrote the
			// file named them. They decide only which hand-written mocks a module that generates a mock can call.
			identity = ModuleIdentity(moduleName: includedModule.name, packageName: readModuleInfo.packageName)
			moduleInfo = readModuleInfo.declaringEveryInstantiable(in: DeclaringModule(
				moduleName: includedModule.name,
				packageName: readModuleInfo.packageName,
			))
			// `parseModule` rejects a module with more than one configuration, so a module info file holds at most one.
			configuration = moduleInfo.configurations.first
			// A module info file names each file as the build that wrote it did, so the module's declarations are
			// attributed, and reported, by those names.
			fileAttributions = Set(moduleInfo.instantiables.flatMap { instantiable in
				[instantiable.sourceFilePath, instantiable.declarationLocation?.filePath, instantiable.mockDeclarationLocation?.filePath].compactMap(\.self)
			})
			.sorted()
			.map { filePath in
				(filePath: filePath, attribution: FileAttribution(moduleName: includedModule.name, modulePaths: includedModule.paths, filePath: filePath))
			}
		}
	}

	/// The module info file at `path`, as given, without its view of the modules it depends on: the query includes every
	/// module it reads, and a view grows with the modules beneath the file's module.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func readModuleInfoFile(at path: String) throws -> ModuleInfoFile {
		// safedi-source-rule: allow outsideRead — not on `generate`’s path.
		guard FileManager.default.fileExists(atPath: path) else {
			throw QueryError.moduleInfoNotReadable(path: path, reason: "No file exists at that path.")
		}
		// A file that cannot be opened reports the file system's error as `generate` does.
		// safedi-source-rule: allow outsideRead — not on `generate`’s path.
		let data = try Data(contentsOf: path.asFileURL)
		// A module info file stores no line or column: an error locates its diagnostics, and `query graph` its lines, by
		// reading each declaration's file again (`QueryNeeds.diagnosticLocator(of:activeCompilationConditions:)`).
		do {
			return try ModuleInfoFile.reading(moduleInfoData: data, readingView: false)
		} catch {
			throw QueryError.moduleInfoNotReadable(path: path, reason: "\(error) \(BinaryFile.unreadableFileExplanation)")
		}
	}

	let includedModule: IncludedModule
	/// The module as its declarations record it: named, and in a package only when a module info file records one.
	let identity: ModuleIdentity
	let moduleInfo: ModuleInfo
	let configuration: SafeDIConfiguration?
	/// The files whose declarations the module holds, each with how the report attributes it, sorted by path.
	let fileAttributions: [(filePath: String, attribution: FileAttribution)]

	/// The module as the code it generates compiles in, as far as the query knows it: its own files are those the query
	/// attributes to it. Only whether it can call a hand-written mock is asked of it, so the parts of a run that report an
	/// error are left empty.
	func emittingModule(attributionsByFilePath: [String: FileAttribution]) -> DependencyTreeGenerator.EmittingModule {
		let moduleName = includedModule.name
		return DependencyTreeGenerator.EmittingModule(
			identity: identity,
			isOwnFile: { filePath in attributionsByFilePath[filePath]?.moduleName == moduleName },
			isReadableFile: { _ in false },
			additionalMocksToGenerateLocation: nil,
			modulesReadByRunOfModule: nil,
		)
	}
}

/// The module a file the query read belongs to, and how the report spells the file.
struct FileAttribution {
	let moduleName: String
	/// The `--include` or `--module-info` arguments that name the module, as given.
	let modulePaths: [String]
	/// The file's path as the report spells it: under the `--include` argument that named its module, as that
	/// argument was given, or as the `--module-info` file that named its module records it.
	let filePath: String

	/// The attribution of the file, which is one of the files the query read: every declaration the query reports
	/// was read from a file of an included module, under the spelling `attributionsByFilePath` keys. `nil` and
	/// unknown paths are reported under a module of their own, since the model allows them.
	static func attribution(ofFileAt filePath: String?, in attributionsByFilePath: [String: FileAttribution]) -> FileAttribution {
		filePath.flatMap { attributionsByFilePath[$0] }
			?? FileAttribution(moduleName: "(outside the included modules)", modulePaths: [], filePath: filePath ?? "")
	}
}

enum QueryError: Error, CustomStringConvertible, Equatable {
	case noModuleIncluded
	case moduleHasNoSwiftFiles(name: String, paths: [String])
	/// The `--module-info` file at `path`, as given, could not be read, for `reason`.
	case moduleInfoNotReadable(path: String, reason: String)
	case fileInTwoModules(filePath: String, moduleNames: [String])
	/// Two `--module-info` files, at `paths`, record the module `moduleName`.
	case moduleInfoNamedTwice(moduleName: String, paths: [String])
	/// An `--include` directory's module and a `--module-info` file's, at `paths`, are both named `moduleName`.
	case modulesShareName(moduleName: String, paths: [String])
	case filesWithUnexpectedNodes([String])
	/// No declaration has the name. `fulfilledBy` holds the concrete types of the declarations that fulfill a type
	/// of that name, and `similarlyNamed` the concrete types named most like it, both sorted.
	case noInstantiableNamed(String, fulfilledBy: [String], similarlyNamed: [String])
	case onlyMockOnlyDeclarationNamed(String)

	var description: String {
		switch self {
		case .noModuleIncluded:
			"Name at least one module: a directory of Swift files with --include, or a `.safedi` module info file with --module-info."
		case let .moduleHasNoSwiftFiles(name, paths):
			"The module '\(name)' has no Swift files at \(paths.map { "'\($0)'" }.joined(separator: ", ")). Include a directory that holds the module’s Swift files, or a Swift file; a `.safedi` module info file is named with --module-info."
		case let .moduleInfoNotReadable(path, reason):
			"Could not read the SafeDI module info file at '\(path)': \(reason)"
		case let .fileInTwoModules(filePath, moduleNames):
			"The file '\(filePath)' is in two modules: \(moduleNames.map { "'\($0)'" }.joined(separator: " and ")). A file belongs to one module, so include directories and module info files that do not overlap."
		case let .moduleInfoNamedTwice(moduleName, paths):
			"The module info files \(paths.map { "'\($0)'" }.joined(separator: " and ")) both record module '\(moduleName)'. Name each module once."
		case let .modulesShareName(moduleName, paths):
			"\(paths.map { "'\($0)'" }.joined(separator: " and ")) are both module '\(moduleName)': a directory is named after its last path component, and a module info file after the module it records. Name each module once."
		case let .filesWithUnexpectedNodes(filePaths):
			"Compiler errors prevent SafeDI from reading these files:\n\t\(filePaths.joined(separator: "\n\t"))"
		case let .noInstantiableNamed(typeName, fulfilledBy, similarlyNamed):
			"No @\(InstantiableVisitor.macroName) declaration in the included modules declares a type named `\(typeName)`."
				+ (fulfilledBy.isEmpty ? "" : " \(Self.backticked(fulfilledBy)) \(fulfilledBy.count == 1 ? "fulfills" : "fulfill") `\(typeName)`: query \(fulfilledBy.count == 1 ? "that type" : "one of those types") instead.")
				+ (similarlyNamed.isEmpty ? "" : " Similarly named types: \(Self.backticked(similarlyNamed)).")
				+ " Name the type as `additionalMocksToGenerate` would: by its own name, not by a type it fulfills."
		case let .onlyMockOnlyDeclarationNamed(typeName):
			"`\(typeName)` is declared only with `mockOnly: true`, which builds nothing in production. Name a type that an @\(InstantiableVisitor.macroName) declaration without `mockOnly` declares."
		}
	}

	/// The error's kind as the JSON report names it.
	var kind: String {
		switch self {
		case .noModuleIncluded:
			"noModuleIncluded"
		case .moduleHasNoSwiftFiles:
			"moduleHasNoSwiftFiles"
		case .moduleInfoNotReadable:
			"moduleInfoNotReadable"
		case .fileInTwoModules:
			"fileInTwoModules"
		case .moduleInfoNamedTwice:
			"moduleInfoNamedTwice"
		case .modulesShareName:
			"modulesShareName"
		case .filesWithUnexpectedNodes:
			"filesWithUnexpectedNodes"
		case .noInstantiableNamed:
			"noInstantiableNamed"
		case .onlyMockOnlyDeclarationNamed:
			"onlyMockOnlyDeclarationNamed"
		}
	}

	private static func backticked(_ names: [String]) -> String {
		names.map { "`\($0)`" }.joined(separator: ", ")
	}
}

/// What `QueryNeeds` reports: one report per type named, in the order named.
public struct QueryReport: Encodable, Equatable, Sendable {
	/// The version of the JSON format, so that a script can refuse a shape it does not know. `0` while the command
	/// is in beta: the shape may change in any release without raising it. `1` is the first stable format, from which
	/// it is raised when a key is renamed, removed, or changes meaning, and not when a key is added.
	static let formatVersion = 0

	public let types: [TypeReport]

	/// The report as text: each type's report, in the order named.
	public var formatted: String {
		types.map(\.formatted).joined(separator: "\n\n")
	}

	/// The report as JSON, with its keys sorted. The format is documented in `Documentation/QueryNeeds.md`.
	public func json() throws -> String {
		try Self.json(of: self)
	}

	public func encode(to encoder: any Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		try container.encode(Self.formatVersion, forKey: .formatVersion)
		try container.encode(types, forKey: .types)
	}

	/// `value` as JSON with its keys sorted, as every JSON the query prints is.
	static func json(of value: some Encodable) throws -> String {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
		return String(decoding: try encoder.encode(value), as: UTF8.self)
	}

	private enum CodingKeys: String, CodingKey {
		case formatVersion
		case types
	}
}

/// An error `QueryNeeds` prints as JSON, with the same version as a report, a `kind` a script can match, and what
/// the text report would have said.
public struct QueryErrorReport: Encodable, Sendable {
	public init(_ error: any Error) {
		self.error = error
	}

	let error: any Error

	public func json() throws -> String {
		try QueryReport.json(of: self)
	}

	public func encode(to encoder: any Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		try container.encode(QueryReport.formatVersion, forKey: .formatVersion)
		var errorContainer = container.nestedContainer(keyedBy: ErrorCodingKeys.self, forKey: .error)
		if let queryError = error as? QueryError {
			try errorContainer.encode(queryError.kind, forKey: .kind)
			try errorContainer.encode(queryError.description, forKey: .message)
			switch queryError {
			case let .noInstantiableNamed(typeName, fulfilledBy, similarlyNamed):
				try errorContainer.encode(typeName, forKey: .typeName)
				try errorContainer.encode(fulfilledBy, forKey: .fulfilledBy)
				try errorContainer.encode(similarlyNamed, forKey: .similarlyNamed)
			case let .onlyMockOnlyDeclarationNamed(typeName):
				try errorContainer.encode(typeName, forKey: .typeName)
			case let .moduleHasNoSwiftFiles(_, paths):
				try errorContainer.encode(paths, forKey: .paths)
			case let .moduleInfoNotReadable(path, _):
				try errorContainer.encode([path], forKey: .paths)
			case let .fileInTwoModules(filePath, _):
				try errorContainer.encode([filePath], forKey: .paths)
			case let .moduleInfoNamedTwice(_, paths), let .modulesShareName(_, paths):
				try errorContainer.encode(paths, forKey: .paths)
			case let .filesWithUnexpectedNodes(filePaths):
				try errorContainer.encode(filePaths, forKey: .paths)
			case .noModuleIncluded:
				break
			}
		} else if let sourceLocatedError = error as? any SourceLocatedError {
			// What `generate` would print for the same declarations, each diagnostic with its location.
			try errorContainer.encode("diagnostics", forKey: .kind)
			try errorContainer.encode(sourceLocatedError.sourceDiagnostics.map(\.formatted).joined(separator: "\n"), forKey: .message)
			try errorContainer.encode(sourceLocatedError.sourceDiagnostics.map(Diagnostic.init), forKey: .diagnostics)
		} else {
			try errorContainer.encode("other", forKey: .kind)
			try errorContainer.encode("\(error)", forKey: .message)
		}
	}

	/// A located diagnostic, as `generate` prints it.
	struct Diagnostic: Encodable {
		init(_ diagnostic: SourceDiagnostic) {
			severity = diagnostic.severity.rawValue
			filePath = diagnostic.location?.filePath
			line = diagnostic.location?.position?.line
			column = diagnostic.location?.position?.column
			message = diagnostic.message
		}

		let severity: String
		let filePath: String?
		let line: Int?
		let column: Int?
		let message: String
	}

	private enum CodingKeys: String, CodingKey {
		case formatVersion
		case error
	}

	private enum ErrorCodingKeys: String, CodingKey {
		case kind
		case message
		case typeName
		case fulfilledBy
		case similarlyNamed
		case paths
		case diagnostics
	}
}

/// What one type needs, with each declaration attributed to the module that holds it, and what its mock needs.
public struct TypeReport: Encodable, Equatable, Sendable {
	// MARK: Initialization

	/// - Parameters:
	///   - requirements: What the type needs in production.
	///   - mockReport: What the type's mock needs, or why it has none.
	///   - attributionsByFilePath: The module and reported spelling of each file the query read.
	init(_ requirements: TypeRequirements, mockReport: MockReport, attributionsByFilePath: [String: FileAttribution]) {
		typeName = requirements.typeDescription.asSource
		modules = Module.modules(holding: requirements, attributionsByFilePath: attributionsByFilePath)
		// Production passes every forwarded value: a default on the initializer serves only mocks.
		forwardedParameters = requirements.forwardedParameters.map {
			ForwardedParameter(label: $0.label, type: $0.typeDescription.asFunctionParameter.asSource, defaultExpression: nil)
		}
		unfulfilledDependencies = requirements.requiredParameters.map(UnfulfilledDependency.init)
		self.mockReport = mockReport
	}

	// MARK: Internal

	/// The concrete type the report is about.
	let typeName: String
	/// The modules the type and its dependencies are built from in production, by name.
	let modules: [Module]
	/// The `@Forwarded` parameters of the type, in the order `mock()` declares them.
	let forwardedParameters: [ForwardedParameter]
	/// The dependencies of the type, and of the dependencies built beside it, that no `@Instantiable`
	/// declaration fulfills, which the project provides by hand.
	let unfulfilledDependencies: [UnfulfilledDependency]
	/// What the type's mock needs, or why it has none.
	public let mockReport: MockReport

	/// What a type's mock needs, or why SafeDI can build no mock for it.
	public enum MockReport: Equatable, Sendable {
		/// What the mock needs: the `mock()` the project generates, the hand-written mock when the project
		/// generates none, or the `mock()` a `#SafeDIConfiguration` listing the type would generate.
		case mock(Mock)
		/// Why the type has no mock.
		case none(NoMock)
	}

	/// What a type's mock needs.
	public struct Mock: Encodable, Equatable, Sendable {
		init(kind: Kind, methodName: String, generatedIn: [String]?, requirements: TypeRequirements, attributionsByFilePath: [String: FileAttribution]) {
			self.kind = kind
			self.methodName = methodName
			self.generatedIn = generatedIn
			modules = Module.modules(holding: requirements, attributionsByFilePath: attributionsByFilePath)
			forwardedParameters = requirements.forwardedParameters.map {
				ForwardedParameter(label: $0.label, type: $0.typeDescription.asFunctionParameter.asSource, defaultExpression: $0.defaultExpression)
			}
			unfulfilledDependencies = requirements.requiredParameters.map(UnfulfilledDependency.init)
		}

		let kind: Kind
		/// The mock method's name: `mock` unless the hand-written mock is the type's mock.
		let methodName: String
		/// The modules that generate the mock, sorted: the module of each declaration that sets `generateMock: true`,
		/// and each module whose `#SafeDIConfiguration` lists the type. `nil` unless `kind` is `generated`.
		let generatedIn: [String]?
		/// The modules the mock is built from, by name.
		let modules: [Module]
		/// The `@Forwarded` parameters of the mock, in order, with the defaults the mock gives them.
		let forwardedParameters: [ForwardedParameter]
		/// The dependencies no `@Instantiable` declaration fulfills, which the mock takes as parameters, in order.
		let unfulfilledDependencies: [UnfulfilledDependency]

		enum Kind: String, Encodable {
			/// The project generates `mock()` for the type: a declaration sets `generateMock: true`, or a
			/// `#SafeDIConfiguration` lists the type in `additionalMocksToGenerate`.
			case generated
			/// The project generates no `mock()` for the type, and a hand-written mock stands in.
			case handWritten
			/// Nothing gives the type a mock; the report is for the `mock()` a `#SafeDIConfiguration` listing the
			/// type in `additionalMocksToGenerate` would generate.
			case wouldBeGenerated
		}
	}

	/// Why SafeDI can build no mock for a type.
	public struct NoMock: Encodable, Equatable, Sendable {
		let reasonKind: ReasonKind
		/// The reason as the text report states it.
		let reason: String

		enum ReasonKind: String, Encodable {
			/// A hand-written method named `mock` that returns another type is declared for the type, which keeps
			/// it off the type's own entry and would collide with a generated `mock()`.
			case handWrittenMockNamedMockReturnsAnotherType
		}
	}

	public struct Module: Encodable, Equatable, Sendable {
		let name: String
		/// The `--include` or `--module-info` arguments that name the module, as given.
		let paths: [String]
		let declarations: [Declaration]

		public init(name: String, paths: [String], declarations: [Declaration]) {
			self.name = name
			self.paths = paths
			self.declarations = declarations
		}

		/// The modules `requirements`' declarations are in, by name, each with its declarations.
		fileprivate static func modules(holding requirements: TypeRequirements, attributionsByFilePath: [String: FileAttribution]) -> [Module] {
			func attribution(ofFileAt filePath: String?) -> FileAttribution {
				FileAttribution.attribution(ofFileAt: filePath, in: attributionsByFilePath)
			}
			var pathsByModuleName = [String: [String]]()
			var declarationsByModuleName = [String: [Declaration]]()
			func add(_ declaration: Declaration, to attribution: FileAttribution) {
				pathsByModuleName[attribution.moduleName] = attribution.modulePaths
				declarationsByModuleName[attribution.moduleName, default: []].append(declaration)
			}
			for declaration in requirements.declarations {
				let attribution = attribution(ofFileAt: declaration.sourceFilePath)
				add(Declaration(declaration, filePath: declaration.sourceFilePath.map { _ in attribution.filePath }), to: attribution)
			}
			// An erasure is built wherever any of its declarations is visible, so it costs a module only when
			// none of them is in a module already needed. Otherwise the first module by name is named, and the
			// rest are reported beside it.
			for erasure in requirements.erasures {
				let candidates = erasure.declarations.map { (attribution: attribution(ofFileAt: $0.sourceFilePath), declaration: $0) }
				if let chosen = candidates.first(where: { declarationsByModuleName[$0.attribution.moduleName] != nil })
					?? candidates.min(by: { $0.attribution.moduleName < $1.attribution.moduleName })
				{
					add(
						Declaration(
							kind: .erasure,
							typeName: chosen.declaration.declaringType.asSource,
							filePath: chosen.declaration.sourceFilePath.map { _ in chosen.attribution.filePath },
							methodName: nil,
							erasure: Declaration.Erasure(
								property: chosen.declaration.property.asSource,
								erasedTypeName: erasure.property.typeDescription.asSource,
								concreteTypeName: erasure.concreteType.asSource,
								alsoDeclaredInModules: Set(candidates.map(\.attribution.moduleName)).subtracting([chosen.attribution.moduleName]).sorted(),
							),
						),
						to: chosen.attribution,
					)
				}
			}
			return declarationsByModuleName
				.sorted { $0.key < $1.key }
				.map { Module(name: $0.key, paths: pathsByModuleName[$0.key, default: []], declarations: $0.value.sorted { $0.sortKey.lexicographicallyPrecedes($1.sortKey) }) }
		}
	}

	public struct Declaration: Encodable, Equatable, Sendable {
		let kind: Kind
		/// The type declared: the `@Instantiable` type, the type of the hand-written mock, or the type that
		/// declares the erasing property.
		let typeName: String
		/// The file that holds the declaration: under the `--include` argument that named its module, or as the
		/// `--module-info` file that named its module records it.
		let filePath: String?
		/// The hand-written mock's name.
		let methodName: String?
		let erasure: Erasure?

		public init(kind: Kind, typeName: String, filePath: String?, methodName: String?, erasure: Erasure?) {
			self.kind = kind
			self.typeName = typeName
			self.filePath = filePath
			self.methodName = methodName
			self.erasure = erasure
		}

		public enum Kind: String, Encodable, Sendable {
			case instantiable
			case handWrittenMock
			case erasure

			/// The order in which a module lists declarations of one type: what builds it, then what it calls.
			var order: Int {
				switch self {
				case .instantiable:
					0
				case .handWrittenMock:
					1
				case .erasure:
					2
				}
			}
		}

		public struct Erasure: Encodable, Equatable, Sendable {
			/// The `@Instantiated(erasedToConcreteExistential: true)` property, as declared.
			let property: String
			/// The received type built by erasure.
			let erasedTypeName: String
			/// The concrete type built and erased.
			let concreteTypeName: String
			/// The other modules that declare the same erasure, any of which would do instead, sorted.
			let alsoDeclaredInModules: [String]

			public init(property: String, erasedTypeName: String, concreteTypeName: String, alsoDeclaredInModules: [String]) {
				self.property = property
				self.erasedTypeName = erasedTypeName
				self.concreteTypeName = concreteTypeName
				self.alsoDeclaredInModules = alsoDeclaredInModules
			}
		}
	}

	struct ForwardedParameter: Encodable, Equatable {
		let label: String
		/// The parameter's type as `mock()` spells it.
		let type: String
		/// The parameter's default, or `nil` when the caller passes it.
		let defaultExpression: String?
	}

	/// A dependency no `@Instantiable` declaration fulfills, which a mock takes as a parameter.
	struct UnfulfilledDependency: Encodable, Equatable {
		let label: String
		/// The value's type as `mock()` spells it.
		let type: String
		/// The parameter's default, a call of the hand-written mock of its type, or `nil` when the caller passes it.
		let defaultExpression: String?
		let reasonKind: ReasonKind
		/// The reason as the text report states it.
		let reason: String

		enum ReasonKind: String, Encodable {
			case noInstantiableFulfillsType
			case typeHasForwardedProperties
			case erasedToMultipleConcreteTypes
		}
	}

	/// The report as text.
	var formatted: String {
		var lines = [String]()
		lines.append("`\(typeName)` is built from declarations in \(Self.formattedCount(of: modules)):")
		lines.append(contentsOf: Self.formattedModules(modules))
		lines.append("")
		lines.append("@\(Dependency.Source.forwardedRawValue) parameters of `\(typeName)`:")
		lines.append(contentsOf: Self.formattedList(forwardedParameters.map { "\($0.label): \($0.type)" }))
		lines.append("")
		lines.append("Dependencies of `\(typeName)` no @\(InstantiableVisitor.macroName) declaration fulfills:")
		lines.append(contentsOf: Self.formattedList(unfulfilledDependencies.flatMap { ["\($0.label): \($0.type)", "  \($0.reason)"] }))
		lines.append("")
		switch mockReport {
		case let .mock(mock):
			let mockName = "`\(typeName).\(mock.methodName)()`"
			let listing = "`\(typeName)` in `additionalMocksToGenerate`"
			let builtFromSameDeclarations = mock.modules == modules
			let builtFrom = builtFromSameDeclarations ? "the same declarations." : "declarations in \(Self.formattedCount(of: mock.modules)):"
			let generatedIn = mock.generatedIn ?? []
			switch mock.kind {
			case .generated:
				lines.append("\(mockName) is generated in \(generatedIn.joined(separator: " and ")) from \(builtFrom)")
			case .handWritten:
				lines.append("\(mockName) is a hand-written mock built from \(builtFrom)")
			case .wouldBeGenerated:
				lines.append("No module generates \(mockName); a #\(SafeDIConfigurationVisitor.macroName) that lists \(listing) would generate it from \(builtFrom)")
			}
			if !builtFromSameDeclarations {
				lines.append(contentsOf: Self.formattedModules(mock.modules))
			}
			// A project that leaves out every module that generates the mock generates it itself.
			if mock.kind == .generated, !generatedIn.contains(where: { name in mock.modules.contains { $0.name == name } }) {
				lines.append("")
				lines.append("A project without \(generatedIn.joined(separator: " or ")) generates \(mockName) by listing \(listing) of a #\(SafeDIConfigurationVisitor.macroName).")
			}
			lines.append("")
			lines.append("Required @\(Dependency.Source.forwardedRawValue) parameters of \(mockName):")
			lines.append(contentsOf: Self.formattedList(mock.forwardedParameters.filter { $0.defaultExpression == nil }.map { "\($0.label): \($0.type)" }))
			lines.append("")
			lines.append("Defaulted @\(Dependency.Source.forwardedRawValue) parameters of \(mockName):")
			lines.append(contentsOf: Self.formattedList(mock.forwardedParameters.compactMap { parameter in
				parameter.defaultExpression.map { "\(parameter.label): \(parameter.type) = \($0)" }
			}))
			lines.append("")
			lines.append("Required parameters of \(mockName) that no @\(InstantiableVisitor.macroName) declaration removes:")
			lines.append(contentsOf: Self.formattedList(mock.unfulfilledDependencies.filter { $0.defaultExpression == nil }.flatMap { ["\($0.label): \($0.type)", "  \($0.reason)"] }))
			lines.append("")
			lines.append("Defaulted parameters of \(mockName) that no @\(InstantiableVisitor.macroName) declaration removes:")
			lines.append(contentsOf: Self.formattedList(mock.unfulfilledDependencies.compactMap { dependency in
				dependency.defaultExpression.map { ["\(dependency.label): \(dependency.type) = \($0)", "  \(dependency.reason)"] }
			}.flatMap(\.self)))
		case let .none(noMock):
			lines.append(noMock.reason)
		}
		return lines.joined(separator: "\n")
	}

	public func encode(to encoder: any Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		try container.encode(typeName, forKey: .typeName)
		try container.encode(modules, forKey: .modules)
		try container.encode(forwardedParameters, forKey: .forwardedParameters)
		try container.encode(unfulfilledDependencies, forKey: .unfulfilledDependencies)
		switch mockReport {
		case let .mock(mock):
			try container.encode(mock, forKey: .mock)
		case let .none(noMock):
			try container.encode(noMock, forKey: .noMock)
		}
	}

	// MARK: Private

	private enum CodingKeys: String, CodingKey {
		case typeName
		case modules
		case forwardedParameters
		case unfulfilledDependencies
		case mock
		case noMock
	}

	private static func formattedCount(of modules: [Module]) -> String {
		"\(modules.count) module\(modules.count == 1 ? "" : "s")"
	}

	private static func formattedModules(_ modules: [Module]) -> [String] {
		modules.flatMap { module in
			["", module.name] + module.declarations.map { "  \($0.formatted)" }
		}
	}

	private static func formattedList(_ items: [String]) -> [String] {
		items.isEmpty ? ["  (none)"] : items.map { "  \($0)" }
	}
}

extension TypeReport.Declaration {
	fileprivate init(_ declaration: TypeRequirements.Declaration, filePath: String?) {
		switch declaration.kind {
		case .instantiable:
			self.init(kind: .instantiable, typeName: declaration.typeDescription.asSource, filePath: filePath, methodName: nil, erasure: nil)
		case let .handWrittenMock(methodName):
			self.init(kind: .handWrittenMock, typeName: declaration.typeDescription.asSource, filePath: filePath, methodName: methodName, erasure: nil)
		}
	}

	/// Orders a module's declarations by type, then by kind, then by what distinguishes two of one kind.
	fileprivate var sortKey: [String] {
		[typeName, String(kind.order), methodName ?? "", erasure?.property ?? ""]
	}

	/// The declaration as the report lists it, by what it carries: an erasure, a hand-written mock's name, or neither.
	fileprivate var formatted: String {
		if let erasure {
			"@\(Dependency.Source.instantiatedRawValue)(erasedToConcreteExistential: true) \(erasure.property) on \(typeName), which builds \(erasure.erasedTypeName) as \(erasure.concreteTypeName)"
				+ (erasure.alsoDeclaredInModules.isEmpty ? "" : "; also declared in \(erasure.alsoDeclaredInModules.joined(separator: ", "))")
		} else if let methodName {
			"hand-written mock \(typeName).\(methodName)"
		} else {
			"@\(InstantiableVisitor.macroName) \(typeName)"
		}
	}
}

extension TypeReport.UnfulfilledDependency {
	fileprivate init(_ requiredParameter: TypeRequirements.RequiredParameter) {
		self.init(
			label: requiredParameter.label,
			type: requiredParameter.typeSource,
			defaultExpression: requiredParameter.defaultExpression,
			reasonKind: requiredParameter.reason.kind,
			reason: requiredParameter.reason.description,
		)
	}
}

extension TypeRequirements.RequiredParameter.Reason {
	/// The reason as the report states it.
	fileprivate var description: String {
		switch self {
		case let .noInstantiableFulfillsType(typeDescription):
			"No @\(InstantiableVisitor.macroName) declaration fulfills `\(typeDescription.asSource)`."
		case let .typeHasForwardedProperties(typeDescription, forwardedProperties):
			"`\(typeDescription.asSource)` declares @\(Dependency.Source.forwardedRawValue) properties (\(forwardedProperties.map { "`\($0.asSource)`" }.joined(separator: ", "))), so only an `Instantiator` handed their values can build it."
		case let .erasedToMultipleConcreteTypes(typeDescription, concreteTypes):
			"`\(typeDescription.asSource)` is erased from more than one concrete type (\(concreteTypes.map { "`\($0.asSource)`" }.joined(separator: ", "))), so nothing says which one to build."
		}
	}

	/// The reason's kind as the JSON report names it.
	fileprivate var kind: TypeReport.UnfulfilledDependency.ReasonKind {
		switch self {
		case .noInstantiableFulfillsType:
			.noInstantiableFulfillsType
		case .typeHasForwardedProperties:
			.typeHasForwardedProperties
		case .erasedToMultipleConcreteTypes:
			.erasedToMultipleConcreteTypes
		}
	}
}
