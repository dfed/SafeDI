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

/// Resolves the references views hold to the entries they refer to, each read once from its module's own file: a file the
/// run was given, or else one `--transitive-module-info-file-path` lists. The first time a reference names a module the
/// given files do not describe, the resolver reads the first fields of every listed file (`ModuleInfoFile.Head`) to learn
/// which module each describes, and then reads whole, without its view, only each file a reference resolves to.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
actor ModuleReferenceResolver {
	/// - Parameter readsProjections: Whether a reference to a module no given file describes resolves to the module's
	///   projection (`ModuleProjection`), beside its file, rather than to the file read whole.
	init(transitiveModuleInfoListPath: String?, readsProjections: Bool = false) {
		self.transitiveModuleInfoListPath = transitiveModuleInfoListPath
		self.readsProjections = readsProjections
	}

	/// Every file the resolver read whole to resolve a reference, as the transitive list spells it, or, where it reads
	/// projections, the projection beside each such file: the run reads its declarations and seam signatures, so a change
	/// to it can change the run's output.
	private(set) var openedPaths = Set<String>()
	/// Every file of the transitive list whose first fields the resolver read to learn which module it describes, as the
	/// list spells it. Its module name is all the run took from such a file.
	private(set) var headReadPaths = Set<String>()

	/// The entry each reference in the views of `files` resolves to, with those of the resolver's earlier calls: each
	/// module's once, outside any file's view, so that a module many views refer to is held, and compared, once.
	/// - Throws: `UnresolvableModuleReferenceError` when no file describes a referenced module, and
	///   `ModuleInfoDisagreementError` when the file that does describes it differently from the reference.
	func resolvingReferences(in files: [(file: ModuleInfoFile, path: String)]) async throws -> ResolvedModuleReferences {
		// A file given whole replaces a projection of its module that an earlier call read, so a reader of the module's
		// entry reads every declaration the run was given.
		for (file, path) in files where ownEntries[file.moduleName]?.isProjection == true {
			ownEntries[file.moduleName] = ResolvedModuleReferences.OwnEntry(file: file, path: path)
		}
		guard files.contains(where: { !$0.file.view.references.isEmpty }) else {
			return ResolvedModuleReferences(entriesByModuleName: ownEntries)
		}
		for (file, path) in files where ownEntries[file.moduleName] == nil {
			ownEntries[file.moduleName] = ResolvedModuleReferences.OwnEntry(file: file, path: path)
		}
		var referringPathsByUnresolvedName = [String: [String]]()
		for (file, path) in files {
			for reference in file.view.references where ownEntries[reference.moduleName] == nil {
				referringPathsByUnresolvedName[reference.moduleName, default: []].append(path)
			}
		}
		if !referringPathsByUnresolvedName.isEmpty {
			var headsByModuleName = try await transitiveHeadsByModuleName()
			// TRIAL: Tuist and Xcode put the files of all modules in one folder, so one that no list names stands beside the file that names it.
			if ProcessInfo.processInfo.environment["SAFEDI_TRIAL_BESIDE"] != nil {
				for (moduleName, paths) in referringPathsByUnresolvedName where headsByModuleName[moduleName] == nil {
					let besides = Set(paths.map { ($0 as NSString).deletingLastPathComponent }).sorted().map { ($0 as NSString).appendingPathComponent(moduleName + ".safedi") }.filter { FileManager.default.fileExists(atPath: $0) }
					headsByModuleName[moduleName] = besides.isEmpty ? nil : besides.map { ($0, nil) }
				}
			}
			var pathsToRead = [String]()
			for moduleName in referringPathsByUnresolvedName.keys.sorted(by: { Array($0.utf8).lexicographicallyPrecedes(Array($1.utf8)) }) {
				guard let heads = headsByModuleName[moduleName] else {
					continue
				}
				// Two files that name a referenced module and describe it differently are reported, as two given files of
				// one module are, rather than one of them chosen.
				if let differing = heads.first(where: { $0.ownEntryChecksum != heads[0].ownEntryChecksum }) {
					throw ModuleInfoDisagreementError(moduleName: moduleName, filePaths: [heads[0].path, differing.path])
				}
				pathsToRead.append(heads[0].path)
			}
			pathsToRead.sort()
			if readsProjections {
				let projectionPaths = pathsToRead.map(ModuleProjection.path(besideModuleInfoAt:))
				for (projectionPath, projection) in try await zip(projectionPaths, Self.loadProjections(at: projectionPaths)) {
					openedPaths.insert(projectionPath)
					if ownEntries[projection.entry.moduleName] == nil {
						ownEntries[projection.entry.moduleName] = ResolvedModuleReferences.OwnEntry(projection: projection, path: projectionPath)
					}
				}
			} else {
				for (listedPath, (file, path)) in try await zip(pathsToRead, Generate.loadSafeDIModuleInfo(at: pathsToRead, readingViews: false)) {
					openedPaths.insert(listedPath)
					if ownEntries[file.moduleName] == nil {
						ownEntries[file.moduleName] = ResolvedModuleReferences.OwnEntry(file: file, path: path)
					}
				}
			}
		}
		if let (moduleName, referringPaths) = referringPathsByUnresolvedName
			.filter({ ownEntries[$0.key] == nil })
			.min(by: { Array($0.key.utf8).lexicographicallyPrecedes(Array($1.key.utf8)) })
		{
			throw UnresolvableModuleReferenceError(moduleName: moduleName, referringFilePaths: Set(referringPaths).sorted())
		}
		for (file, path) in files {
			for reference in file.view.references {
				// safedi-source-rule: allow forceUnwrap — every reference's module was resolved above, or the run threw.
				let ownEntry = ownEntries[reference.moduleName]!
				guard ownEntry.checksum == reference.checksum else {
					throw ModuleInfoDisagreementError(moduleName: reference.moduleName, filePaths: [path, ownEntry.path])
				}
			}
		}
		return ResolvedModuleReferences(entriesByModuleName: ownEntries)
	}

	/// Forgets every entry and path read so far, and reads files whole from here on: for a run whose projections fall
	/// short (`ModuleProjectionInsufficiency`). What it learned from the heads of the listed files stays.
	func readFilesWhole() {
		readsProjections = false
		ownEntries = [:]
		openedPaths = []
	}

	// MARK: Private

	private let transitiveModuleInfoListPath: String?
	private var readsProjections: Bool
	private var ownEntries = [String: ResolvedModuleReferences.OwnEntry]()
	private var cachedTransitiveHeadsByModuleName: [String: [(path: String, ownEntryChecksum: UInt64?)]]?

	/// The read of the head of the transitive list's file at `index`. A struct, never a tuple
	/// (`taskGroupTupleElement` in `.claude/rules/source-rules.md`).
	private struct HeadRead: Sendable {
		let index: Int
		let read: Result<ModuleInfoFile.Head, UnreadableModuleInfoError>
	}

	/// The read of the projection at the position given among those a call reads. A struct, never a tuple
	/// (`taskGroupTupleElement` in `.claude/rules/source-rules.md`).
	private struct ProjectionRead: Sendable {
		let index: Int
		let read: Result<ModuleProjection, UnreadableModuleInfoError>
	}

	/// The projection at each of `paths`, in the order of `paths`, read in parallel.
	/// - Throws: The error of the first of `paths` that cannot be read.
	private static func loadProjections(at paths: [String]) async throws -> [ModuleProjection] {
		let reads = await withTaskGroup(of: ProjectionRead.self, returning: [ProjectionRead].self) { taskGroup in
			for (index, path) in paths.enumerated() {
				taskGroup.addTask {
					ProjectionRead(index: index, read: Result { () throws(UnreadableModuleInfoError) in try UnreadableModuleInfoError.readingProjection(path.asFileURL) })
				}
			}
			var reads = [ProjectionRead]()
			for await read in taskGroup {
				reads.append(read)
			}
			return reads
		}
		// The failures arrive in any order: the one reported is that of the first path.
		return try reads.sorted { $0.index < $1.index }.map { try $0.read.get() }
	}

	/// The files the transitive list names, as it spells them, with each one's own-entry checksum, by the module each names,
	/// in path order: read once, so which file a reference resolves to follows the module's name and the paths alone,
	/// never the order the reads finished in.
	private func transitiveHeadsByModuleName() async throws -> [String: [(path: String, ownEntryChecksum: UInt64?)]] {
		if let cachedTransitiveHeadsByModuleName {
			return cachedTransitiveHeadsByModuleName
		}
		var headsByModuleName = [String: [(path: String, ownEntryChecksum: UInt64?)]]()
		if let transitiveModuleInfoListPath {
			// safedi-source-rule: allow outsideRead — the transitive module info list, before the module is assembled, which every run makes again, one the generate skip admits included; the generate skip admits no run given module info (`GenerateSkip.isAdmitted(by:manifest:)`).
			let paths = try Set(String(contentsOfFile: transitiveModuleInfoListPath, encoding: .utf8).parsedPathListCSV()).sorted()
			let reads = await withTaskGroup(
				of: HeadRead.self,
				returning: [HeadRead].self,
			) { taskGroup in
				for (index, path) in paths.enumerated() {
					taskGroup.addTask {
						HeadRead(index: index, read: Result { () throws(UnreadableModuleInfoError) in try UnreadableModuleInfoError.readingHead(path.asFileURL) })
					}
				}
				var reads = [HeadRead]()
				for await read in taskGroup {
					reads.append(read)
				}
				return reads
			}
			// The files are read in parallel, so their failures arrive in any order: the one reported is that of the first path.
			for headRead in reads.sorted(by: { $0.index < $1.index }) {
				let head = try headRead.read.get()
				headsByModuleName[head.moduleName, default: []].append((path: paths[headRead.index], ownEntryChecksum: head.ownEntryChecksum))
			}
			headReadPaths = Set(paths)
		}
		cachedTransitiveHeadsByModuleName = headsByModuleName
		return headsByModuleName
	}
}

/// The entries the references of a run's views resolve to, each module's read once from its own file, by module name.
/// Holds those entries, which the run's given files hold too, for as long as the run reads the views.
struct ResolvedModuleReferences: Sendable {
	/// A module's entry as its own file holds it, with the checksum of its bytes, which a reference to it holds.
	struct OwnEntry: Sendable {
		init(file: ModuleInfoFile, path: String) {
			entry = file.ownEntry
			checksum = file.ownEntryChecksum ?? entry.checksum
			self.path = path
			projectedSeamTypesTakingNoBuilder = nil
		}

		init(projection: ModuleProjection, path: String) {
			entry = projection.entry
			checksum = projection.checksum
			self.path = path
			projectedSeamTypesTakingNoBuilder = Set(projection.seamTypesTakingNoBuilder)
		}

		let entry: ViewedModule
		let checksum: UInt64
		let path: String
		/// Where `entry` is a projection, which holds only the declarations other modules can name, the seams of the
		/// module whose stored signature takes no builder; `nil` for an entry read from the module's own file.
		let projectedSeamTypesTakingNoBuilder: Set<TypeDescription>?

		var isProjection: Bool {
			projectedSeamTypesTakingNoBuilder != nil
		}
	}

	let entriesByModuleName: [String: OwnEntry]

	/// Whether an entry was read from a projection.
	var readsProjection: Bool {
		entriesByModuleName.values.contains(where: \.isProjection)
	}

	/// The declarations `view` carries: its copies, then the entry each of its references resolves to, each with the
	/// checksum it is known by, which a copy is not.
	func entries(of view: ModuleInfoView) -> [ViewedModuleEntry] {
		view.declarations.map { ViewedModuleEntry(entry: $0, checksum: nil) }
			+ view.references.compactMap { entriesByModuleName[$0.moduleName].map { ViewedModuleEntry(entry: $0.entry, checksum: $0.checksum, projectedSeamTypesTakingNoBuilder: $0.projectedSeamTypesTakingNoBuilder) } }
	}
}

/// A module's declarations as a view carries them, with the checksum of their bytes (`ViewedModule.checksum`) when it is
/// known without encoding them: a reference's, or a file's stored checksum of its own entry.
struct ViewedModuleEntry: Sendable {
	init(entry: ViewedModule, checksum: UInt64?, projectedSeamTypesTakingNoBuilder: Set<TypeDescription>? = nil) {
		self.entry = entry
		self.checksum = checksum
		self.projectedSeamTypesTakingNoBuilder = projectedSeamTypesTakingNoBuilder
	}

	let entry: ViewedModule
	let checksum: UInt64?
	/// See `ResolvedModuleReferences.OwnEntry.projectedSeamTypesTakingNoBuilder`.
	let projectedSeamTypesTakingNoBuilder: Set<TypeDescription>?
}
