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

// This file is SafeDI's only place that normalizes or resolves a file path, or makes one relative to a directory.
// The SafeDIGenerator plugin compiles it too, through a symbolic link, so the plugin and SafeDITool spell paths by
// the same rules. See "File path spelling" in CLAUDE.md for which spelling each consumer of a path receives.

#if canImport(Darwin)
	import Darwin
#elseif canImport(Glibc)
	import Glibc
#elseif canImport(Musl)
	import Musl
#endif
import Foundation

/// A file path made absolute and normalized: without `.` or `..` components or repeated `/`, and, on Apple
/// platforms, without the leading `/private` Foundation removes from a path that names an existing file under
/// `/private/tmp`, `/private/var`, or `/private/etc`. A path that names no file keeps its `/private`. It resolves no
/// other symbolic link, so two spellings of one file through any other link stay distinct; `ProjectFilePath` makes
/// the project root's spellings agree.
public struct NormalizedFilePath: Hashable, Comparable, Sendable {
	/// - Parameters:
	///   - path: An absolute path, or one relative to `directory`.
	///   - directory: The directory a relative `path` is relative to, itself absolute or relative to the working
	///     directory. `nil` means the working directory.
	public init(_ path: String, relativeTo directory: String? = nil) {
		self.init(path, relativeTo: directory.map(Self.directoryURL(_:)))
	}

	fileprivate init(_ path: String, relativeTo directoryURL: URL?) {
		self.path = URL(fileURLWithPath: path, relativeTo: directoryURL).standardizedFileURL.path
	}

	/// - Parameter normalizedPath: A path already spelled by this rule.
	fileprivate init(normalizedPath: String) {
		path = normalizedPath
	}

	/// The normalized path.
	public let path: String

	/// This path relative to `directory`, or the whole path when the file does not lie inside `directory`.
	public func path(relativeTo directory: NormalizedFilePath) -> String {
		path(relativeToDirectoryPrefix: directory.directoryPrefix)
	}

	/// This path spelled under `directory` as the caller spelled it – `directorySpelling`, which named `directory` –
	/// when the file lies inside `directory`, and otherwise the normalized path. `query` reports a declaration's
	/// file under the `--include` argument that named its module, so the path opens from where the tool ran and
	/// does not change with the working directory's own spelling.
	public func path(under directory: NormalizedFilePath, spelled directorySpelling: String) -> String {
		let relativePath = path(relativeTo: directory)
		return if relativePath == path {
			path
		} else {
			(directorySpelling as NSString).appendingPathComponent(relativePath)
		}
	}

	public static func < (lhs: NormalizedFilePath, rhs: NormalizedFilePath) -> Bool {
		lhs.path < rhs.path
	}

	/// The URL of the directory at `path`, against which relative paths are made absolute.
	fileprivate static func directoryURL(_ path: String) -> URL {
		URL(fileURLWithPath: path, isDirectory: true)
	}

	/// This path followed by a `/`, which every path inside this directory starts with.
	fileprivate var directoryPrefix: String {
		path.hasSuffix("/") ? path : path + "/"
	}

	fileprivate func path(relativeToDirectoryPrefix directoryPrefix: String) -> String {
		if path.hasPrefix(directoryPrefix) {
			String(path.dropFirst(directoryPrefix.count))
		} else {
			path
		}
	}
}

/// The directory `realpath(3)` resolves the relative `path` of an existing file under: its resolution with the path's own
/// components taken off its end, or `nil` where `path` is absolute, names no file, or resolves to a path that does not end
/// in those components. A sandboxed Bazel action's inputs are symbolic links to the files of the execution root, which holds
/// every module's sources at the paths their `.safedi` files record, so another module's file opens under the root of one
/// of the action's inputs.
public func resolvedRoot(ofRelativePath path: String) -> String? {
	// safedi-source-rule: allow outsideRead — the directory a relative input resolves under decides only whether another module’s file is read for a diagnostic, and where an error points; a run that throws leaves no generate record.
	guard !path.hasPrefix("/"), let resolvedFilePath = realpath(path, nil) else { return nil }
	defer { free(resolvedFilePath) }
	let resolvedPath = String(cString: resolvedFilePath)
	// The path's components, normalized, after a `/`.
	let ownComponents = NormalizedFilePath(path, relativeTo: "/").path
	guard resolvedPath.hasSuffix(ownComponents) else { return nil }
	return String(resolvedPath.dropLast(ownComponents.count))
}

/// A file path as one project's `ProjectFilePaths` spells it for comparison: normalized, with the project root's
/// reported spelling replaced by its resolved one. Only `ProjectFilePaths` creates one, so a comparison between two
/// `ProjectFilePath`s type-checks only when both went through the same rule.
public struct ProjectFilePath: Hashable, Comparable, Sendable {
	fileprivate init(_ normalizedPath: NormalizedFilePath) {
		self.normalizedPath = normalizedPath
	}

	/// The path, absolute and normalized, which the tool parses the file under and reads it from.
	public var path: String {
		normalizedPath.path
	}

	public static func < (lhs: ProjectFilePath, rhs: ProjectFilePath) -> Bool {
		lhs.normalizedPath < rhs.normalizedPath
	}

	fileprivate let normalizedPath: NormalizedFilePath
}

/// A set of a project's files that answers whether a path, as a declaration records it, names one of them, spelling the
/// path for comparison only when its file name is one of theirs. Spelling a path for comparison changes its directories,
/// never its last component, unless that component is `.` or `..` or empty, so a path whose last component is none of
/// those and no file's name in the set names none of them.
public struct ProjectFileSet: Sendable {
	/// - Parameters:
	///   - files: The files, spelled for comparison.
	///   - filePaths: How the paths asked about are spelled for comparison.
	public init(_ files: Set<ProjectFilePath>, spelledBy filePaths: ProjectFilePaths) {
		self.files = files
		self.filePaths = filePaths
		fileNames = Set(files.map { Self.lastComponent(of: $0.path) })
	}

	/// Whether `path`, absolute or relative to the reported project root, names one of the files.
	public func contains(filePathAsRecorded path: String) -> Bool {
		let lastComponent = Self.lastComponent(of: path)
		guard fileNames.contains(lastComponent) || lastComponent.isEmpty || lastComponent == "." || lastComponent == ".." else {
			return false
		}
		return files.contains(filePaths.projectFilePath(of: path))
	}

	private let files: Set<ProjectFilePath>
	private let filePaths: ProjectFilePaths
	private let fileNames: Set<Substring>

	private static func lastComponent(of path: String) -> Substring {
		path.lastIndex(of: "/").map { path[path.index(after: $0)...] } ?? path[...]
	}
}

/// How SafeDI spells the paths of one project's files for each consumer, given the project root as a build system
/// reported it.
///
/// A build system may report the root through a symbolic link while the tool's working directory, which
/// `getcwd(3)` reports resolved, reaches the same files without it. The root is therefore resolved once, when this
/// is created, and every path inside it is compared, and named in the manifest, relative to the resolved root;
/// no other path is resolved, so the cost does not grow with the number of files.
public struct ProjectFilePaths: Sendable {
	/// - Parameter projectRoot: The project root as the build system reported it: absolute, or relative to the
	///   working directory.
	public init(projectRoot: String) {
		let reportedProjectRootURL = URL(fileURLWithPath: projectRoot, isDirectory: true)
		reportedProjectRoot = URL(fileURLWithPath: projectRoot).path
		let reportedRoot = NormalizedFilePath(projectRoot)
		// safedi-source-rule: allow outsideRead — the project root, resolved before the module is assembled, which every run makes again, one the generate skip admits included; the generate skip digests it as resolved (`GenerateSkip.Digest.Entry.projectRoot`).
		let resolvedFilePath = realpath(reportedProjectRoot, nil)
		defer { free(resolvedFilePath) }
		let resolvedProjectRoot = resolvedFilePath.map { String(cString: $0) }
		normalizedProjectRoot = resolvedProjectRoot.map { NormalizedFilePath($0) } ?? reportedRoot
		self.reportedRoot = reportedRoot
		reportedRootPrefix = reportedRoot.directoryPrefix
		rootPrefix = normalizedProjectRoot.directoryPrefix
		self.reportedProjectRootURL = reportedProjectRootURL
	}

	/// The project root as the build system reported it, made absolute against the working directory and without a
	/// trailing `/`, but not normalized: the build system spells the files inside the root by joining this with their
	/// paths inside it, and the manifest records it as its `projectRoot`.
	public let reportedProjectRoot: String

	/// The resolved project root, normalized. Every path inside the project is relative to it.
	public let normalizedProjectRoot: NormalizedFilePath

	/// The comparable spelling of `path`, an absolute path or one relative to the reported project root. A file
	/// inside the project has one comparable spelling whichever spelling of the root reaches it.
	public func projectFilePath(of path: String) -> ProjectFilePath {
		projectFilePath(of: NormalizedFilePath(path, relativeTo: reportedProjectRootURL))
	}

	/// The comparable spelling of `path`, such as a file found relative to the working directory.
	public func projectFilePath(of path: NormalizedFilePath) -> ProjectFilePath {
		if path == reportedRoot {
			ProjectFilePath(normalizedProjectRoot)
		} else if reportedRootPrefix != rootPrefix, path.path.hasPrefix(reportedRootPrefix) {
			ProjectFilePath(NormalizedFilePath(normalizedPath: rootPrefix + path.path.dropFirst(reportedRootPrefix.count)))
		} else {
			ProjectFilePath(path)
		}
	}

	/// How a manifest and scan's cache name the file at `path`: relative to the project root when the file lies
	/// inside the project, and otherwise absolute and normalized.
	public func manifestPath(of path: ProjectFilePath) -> String {
		path.normalizedPath.path(relativeToDirectoryPrefix: rootPrefix)
	}

	/// How the build system spells the file at `path`, for the plugin to declare it as an input, and for a diagnostic
	/// an IDE maps to the file it has open: the reported project root joined with the file's path inside the project, or, for a file
	/// outside the project, its absolute normalized path. The build system hands the compiler the paths it reported
	/// to the plugin, which are inside the reported root. Normalizing the joined path would not keep that spelling:
	/// on Apple platforms, Foundation removes a leading `/private` from paths such as `/private/tmp/…`, which the
	/// compiler keeps.
	public func buildSystemPath(of path: ProjectFilePath) -> String {
		let manifestPath = manifestPath(of: path)
		return if (manifestPath as NSString).isAbsolutePath {
			manifestPath
		} else {
			(reportedProjectRoot as NSString).appendingPathComponent(manifestPath)
		}
	}

	private let reportedRoot: NormalizedFilePath
	private let reportedRootPrefix: String
	private let rootPrefix: String
	private let reportedProjectRootURL: URL
}

/// A file `generate` writes, as `OutputFilePaths` spells it. Two `OutputFilePath`s are equal when their paths differ
/// only in letter case or Unicode normalization (`CaseInsensitiveFileName`), since a volume that ignores both, such
/// as macOS's default, holds them as one file; SafeDI names its outputs apart under that comparison on every platform.
public struct OutputFilePath: Hashable, Sendable {
	fileprivate init(_ path: String) {
		self.path = path
		caseInsensitivePath = CaseInsensitiveFileName(path)
	}

	/// The path with its directory resolved, in the letter case the file system stores for the directory and the
	/// caller wrote for the file's name.
	public let path: String

	public static func == (lhs: OutputFilePath, rhs: OutputFilePath) -> Bool {
		lhs.caseInsensitivePath == rhs.caseInsensitivePath
	}

	public func hash(into hasher: inout Hasher) {
		hasher.combine(caseInsensitivePath)
	}

	private let caseInsensitivePath: CaseInsensitiveFileName
}

/// How `generate` spells the files it writes, so that it can tell when two spellings name one file: each file's
/// directory resolved with `realpath(3)`, once per spelling of the directory, joined with the file's name. The name
/// itself is not resolved, so a file is spelled the same before and after it exists, which a normalized path is not
/// on Apple platforms. A file whose directory does not exist keeps its normalized path: `generate` creates no
/// directory, so nothing can be written there.
public struct OutputFilePaths {
	public init() {}

	/// The comparable spelling of the output file at `path`, absolute or relative to the working directory.
	public mutating func outputFilePath(of path: String) -> OutputFilePath {
		// Made absolute against the working directory, so that a bare file name has a directory to resolve.
		let directoryPath = (URL(fileURLWithPath: path).path as NSString).deletingLastPathComponent
		let resolvedDirectoryPath: String?
		if let cachedResolvedDirectoryPath = resolvedDirectoryPathsByDirectoryPath[directoryPath] {
			resolvedDirectoryPath = cachedResolvedDirectoryPath
		} else {
			// safedi-source-rule: allow outsideRead — spells output paths to reject a hand-written manifest that names one file twice, before the module is assembled, which every run makes again, one the generate skip admits included.
			let resolvedFilePath = realpath(directoryPath, nil)
			defer { free(resolvedFilePath) }
			resolvedDirectoryPath = resolvedFilePath.map { String(cString: $0) }
			resolvedDirectoryPathsByDirectoryPath.updateValue(resolvedDirectoryPath, forKey: directoryPath)
		}
		return if let resolvedDirectoryPath {
			OutputFilePath((resolvedDirectoryPath as NSString).appendingPathComponent((path as NSString).lastPathComponent))
		} else {
			OutputFilePath(NormalizedFilePath(path).path)
		}
	}

	private var resolvedDirectoryPathsByDirectoryPath = [String: String?]()
}
