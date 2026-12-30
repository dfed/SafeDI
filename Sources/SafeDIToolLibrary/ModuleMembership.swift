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

extension PluginTargetGraph {
	/// The target graph the plugin wrote beside the input CSV at `inputSourcesFilePath`, or `nil` when no file is
	/// there, as for the Xcode project plugin, a SafeDIGenerator plugin that predates the file, or a script.
	init?(besideInputSourcesFileAt inputSourcesFilePath: String) throws {
		let filePath = inputSourcesFilePath + Self.fileNameSuffix
		// safedi-source-rule: allow outsideRead — the target graph, before the module is assembled, which every run makes again, one the generate skip admits included; the digest covers its bytes (`GenerateSkip.Digest.Entry.targetGraph`).
		guard FileManager.default.fileExists(atPath: filePath) else {
			return nil
		}
		do {
			// safedi-source-rule: allow outsideRead — the target graph, before the module is assembled, which every run makes again, one the generate skip admits included; the digest covers its bytes (`GenerateSkip.Digest.Entry.targetGraph`).
			self = try JSONDecoder().decode(Self.self, from: Data(contentsOf: URL(fileURLWithPath: filePath)))
		} catch {
			throw UnreadableTargetGraphError(path: filePath)
		}
	}
}

/// A target graph the SafeDIGenerator plugin wrote that this SafeDITool cannot read. The reason is left out: the
/// cure is the same whatever it is, and Foundation words it differently on each platform.
struct UnreadableTargetGraphError: Error, CustomStringConvertible {
	let path: String

	var description: String {
		"Could not read the target graph the SafeDIGenerator plugin wrote at \(path) as this SafeDITool reads it. A different version of SafeDI most likely wrote this file. To fix this, clean your build (in Xcode: Product > Clean Build Folder) and build again, so that the plugin writes it again."
	}
}

/// The module, and the package of that module, that declares a file `generate` reads. Either is `nil` when SafeDITool
/// does not know it.
struct DeclaringModule: Hashable, Sendable {
	let moduleName: String?
	let packageName: String?
}

/// What the build system tells `generate` about modules: the module whose code it generates, and the module that
/// declares each file it reads.
struct ModuleMembership: Sendable {
	/// Every input file, and no other file, belongs to the module `generate` generates code for. The options that name
	/// that module say this for a build system that runs `generate` once per module, such as the Bazel rule and the
	/// Tuist plugin.
	/// - Parameters:
	///   - inputFilePaths: The files the input CSV and `--include` name, which are the module's own files. Files reached
	///     through `#SafeDIConfiguration(additionalDirectoriesToInclude:)` belong to another module.
	///   - projectFilePaths: How a declaration's file is spelled for comparison with `inputFilePaths`: a fresh parse
	///     names a file as the CSV does, and scan's cache as its manifest does.
	init(
		moduleName: String?,
		packageName: String?,
		inputFilePaths: Set<ProjectFilePath>,
		filePathsSpelledBy projectFilePaths: ProjectFilePaths,
	) {
		self.moduleName = moduleName
		self.packageName = packageName
		isTargetGraph = false
		dependencyModuleNames = []
		targetGraphModuleNames = nil
		dependencyModuleNamesByModuleName = [:]
		filePathsByModuleName = [:]
		let declaringModule = DeclaringModule(moduleName: moduleName, packageName: packageName)
		declaringModuleOfFile = { filePath in
			inputFilePaths.contains(projectFilePaths.projectFilePath(of: filePath)) ? declaringModule : nil
		}
	}

	/// Each file belongs to the target that lists it, and the module `generate` generates code for is the target the
	/// plugin planned. The target graph spells each file exactly as the input CSV does, and so does every declaration
	/// `generate` reads from a file the CSV lists: a fresh parse names the file by its CSV entry, and scan's cache names
	/// it relative to the package directory when it lies inside it, and normalized otherwise, which is how the plugin
	/// spells the entry. A file no target lists, such as one of a checkout package reached through
	/// `additionalDirectoriesToInclude`, belongs to no module SafeDITool knows, and neither does a file two targets
	/// list, which the target graph cannot attribute to either.
	init(targetGraph: PluginTargetGraph) {
		moduleName = targetGraph.target.moduleName
		packageName = targetGraph.target.packageID
		isTargetGraph = true
		dependencyModuleNames = targetGraph.target.dependencyModuleNames
		targetGraphModuleNames = Set(([targetGraph.target] + targetGraph.dependencyTargets).map(\.moduleName))
		// A module name repeats only in a target graph a hand wrote: the first target keeps it.
		dependencyModuleNamesByModuleName = Dictionary(
			([targetGraph.target] + targetGraph.dependencyTargets).map { ($0.moduleName, $0.dependencyModuleNames) },
			uniquingKeysWith: { first, _ in first },
		)
		filePathsByModuleName = Dictionary(
			([targetGraph.target] + targetGraph.dependencyTargets).map { ($0.moduleName, $0.sourceFilePaths) },
			uniquingKeysWith: { first, _ in first },
		)
		let declaringModulesByFilePath = Dictionary(
			([targetGraph.target] + targetGraph.dependencyTargets).flatMap { target in
				target.sourceFilePaths.map { filePath in
					(filePath, Optional(DeclaringModule(moduleName: target.moduleName, packageName: target.packageID)))
				}
			},
			uniquingKeysWith: { _, _ in nil },
		)
		declaringModuleOfFile = { filePath in
			declaringModulesByFilePath[filePath] ?? nil
		}
	}

	/// Whether the plugin's target graph describes the modules, which names every module whose files the input CSV lists.
	let isTargetGraph: Bool
	/// The module `generate` generates code for, or `nil` when the build system did not say.
	let moduleName: String?
	/// The package of the module `generate` generates code for, or `nil` when the build system did not say.
	let packageName: String?
	/// The modules the module `generate` generates code for depends on directly, as the target graph lists them. The
	/// options name none: the module info a run per module reads names them.
	let dependencyModuleNames: [String]
	/// Every module of the target graph – the module `generate` generates code for and each module whose files the input
	/// CSV holds – or `nil` when the options, not a target graph, describe the module.
	let targetGraphModuleNames: Set<String>?

	/// The module that declares the file a declaration names as `filePath`, or `nil` when SafeDITool does not know it.
	func declaringModule(ofFileAt filePath: String) -> DeclaringModule? {
		declaringModuleOfFile(filePath)
	}

	/// The modules the module named `moduleName` depends on directly, as the target graph lists them, or `nil` when the
	/// build system said nothing of that module: the options describe only the module `generate` runs for, and the
	/// target graph lists the planned target and the targets whose files the input CSV holds.
	func dependencyModuleNames(ofModuleNamed moduleName: String) -> [String]? {
		dependencyModuleNamesByModuleName[moduleName]
	}

	/// The files of the module named `moduleName`, as the target graph lists them. The options list no module's files.
	func filePaths(ofModuleNamed moduleName: String) -> [String] {
		filePathsByModuleName[moduleName, default: []]
	}

	private let declaringModuleOfFile: @Sendable (String) -> DeclaringModule?
	private let dependencyModuleNamesByModuleName: [String: [String]]
	private let filePathsByModuleName: [String: [String]]
}

extension ModuleInfo {
	/// This module as `membership`, when the build system gives one, describes it – the module `generate` generates code
	/// for, and each declaration with the module that declares its file – depending on the modules `membership` names
	/// and on `dependencyModuleNames`, whatever `membership` is. Without a membership the declarations are left as read.
	/// - Parameter dependencyModuleNames: The modules the dependent module info `generate` reads records, which are the
	///   direct dependencies a build system that runs `generate` once per module lists and the modules beneath them it
	///   read (`--transitive-module-info-file-path`), however it names this module's own files.
	func declared(by membership: ModuleMembership?, dependingOn dependencyModuleNames: [String]) -> ModuleInfo {
		guard let membership else {
			return replacing(
				instantiables: instantiables,
				plainTypeDeclarations: plainTypeDeclarations,
				moduleName: moduleName,
				packageName: packageName,
				dependencyModuleNames: dependencyModuleNames,
			)
		}
		// A file usually declares one or two types, and spelling a path for comparison costs more than looking it up.
		let declaringModuleByFilePath = Dictionary(
			// safedi-source-rule: allow uniqueKeysWithValues — the keys are the elements of a set of source file paths, each kept at most once.
			uniqueKeysWithValues: Set(instantiables.compactMap(\.sourceFilePath) + plainTypeDeclarations.compactMap(\.sourceFilePath)).compactMap { sourceFilePath in
				membership.declaringModule(ofFileAt: sourceFilePath).map { (sourceFilePath, $0) }
			},
		)
		return replacing(
			instantiables: instantiables.map { instantiable in
				instantiable.declared(in: instantiable.sourceFilePath.flatMap { declaringModuleByFilePath[$0] })
			},
			plainTypeDeclarations: plainTypeDeclarations.map { plainTypeDeclaration in
				plainTypeDeclaration.declared(in: plainTypeDeclaration.sourceFilePath.flatMap { declaringModuleByFilePath[$0] })
			},
			moduleName: membership.moduleName,
			packageName: membership.packageName,
			dependencyModuleNames: membership.dependencyModuleNames + dependencyModuleNames,
		)
	}

	/// This module with every declaration declared in `declaringModule`, as `query` reads a module: every file it reads
	/// belongs to the module that names the file.
	func declaringEveryInstantiable(in declaringModule: DeclaringModule) -> ModuleInfo {
		replacing(
			instantiables: instantiables.map { $0.declared(in: declaringModule) },
			plainTypeDeclarations: plainTypeDeclarations.map { $0.declared(in: declaringModule) },
			moduleName: moduleName,
			packageName: packageName,
			dependencyModuleNames: dependencyModuleNames,
		)
	}

	/// This module with `instantiables` and `plainTypeDeclarations`, generated code for the module `moduleName` names.
	private func replacing(
		instantiables: [Instantiable],
		plainTypeDeclarations: [PlainTypeDeclaration],
		moduleName: String?,
		packageName: String?,
		dependencyModuleNames: [String],
	) -> ModuleInfo {
		ModuleInfo(
			imports: imports,
			mockImports: mockImports,
			instantiables: instantiables,
			configurations: configurations,
			filesWithUnexpectedNodes: filesWithUnexpectedNodes,
			conditionalCompilationDecisions: conditionalCompilationDecisions,
			instantiableTypeNamesInAnyClause: instantiableTypeNamesInAnyClause,
			moduleName: moduleName,
			packageName: packageName,
			dependencyModuleNames: dependencyModuleNames,
			plainTypeDeclarations: plainTypeDeclarations,
		)
	}
}

extension Instantiable {
	/// This declaration in `declaringModule`, which also declares its hand-written mock, if it has one: a `mockOnly`
	/// declaration's mock reaches another declaration only when the two are merged.
	func declared(in declaringModule: DeclaringModule?) -> Instantiable {
		var instantiable = self
		instantiable.moduleName = declaringModule?.moduleName
		instantiable.packageName = declaringModule?.packageName
		instantiable.mockDeclarationModuleName = mockInitializer == nil ? nil : declaringModule?.moduleName
		instantiable.mockDeclarationPackageName = mockInitializer == nil ? nil : declaringModule?.packageName
		return instantiable
	}
}

extension PlainTypeDeclaration {
	/// This declaration in `declaringModule`.
	func declared(in declaringModule: DeclaringModule?) -> PlainTypeDeclaration {
		var plainTypeDeclaration = self
		plainTypeDeclaration.moduleName = declaringModule?.moduleName
		plainTypeDeclaration.packageName = declaringModule?.packageName
		return plainTypeDeclaration
	}
}
