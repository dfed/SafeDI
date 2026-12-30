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
import SafeDICore

/// How a run of `generate` under a build tool plugin skips generation when nothing it reads changed.
///
/// Everything `generate` does before its module is assembled runs as always, every check and warning of it included.
/// There a run that the gate admits (`isAdmitted(by:manifest:)`) computes a digest of everything the steps after it
/// read (`Digest`), and, when the record a run before it wrote beside the manifest holds that digest and every output it
/// lists still holds the bytes that run wrote, returns the warnings that run's generation reported and writes nothing.
/// Otherwise it deletes the record, generates, and writes a new record last. Generation is deterministic in what the
/// digest covers, so a record whose digest and output checksums match describes outputs a generation now would write,
/// whichever run wrote each file: a cancelled run that writes after the next one recorded makes the checksums disagree,
/// and a record written last for other inputs holds another digest. Every read or write of the record is best-effort:
/// one that fails makes the run generate, and never fails it.
enum GenerateSkip {
	/// What a process that may skip generation tells `generate`, or `nil`, which turns the skip off. The `SafeDITool`
	/// executable sets it (`SafeDITool.runningAsExecutable`); a test sets it where it tests the skip, so every other test
	/// compares two real generations.
	struct Settings: Sendable {
		/// Settings whose build of the tool is `toolIdentity`.
		init(toolIdentity: String) {
			source = .given(toolIdentity)
		}

		/// The settings of the running executable, which describe its file only when a run the skip admits asks
		/// (`toolIdentity`): every command of the executable binds them, and describing the file costs a run that cannot
		/// skip, `--version` included, a few million instructions it would otherwise not spend.
		static let ofRunningExecutable = Settings(source: .runningExecutable)

		/// What tells this build of the tool from every other, so that a record another build wrote is never read, or
		/// `nil`, which turns the skip off, where the build cannot be described.
		@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
		var toolIdentity: String? {
			switch source {
			case let .given(toolIdentity):
				toolIdentity
			case .runningExecutable:
				// safedi-source-rule: allow outsideRead — names the running executable, the digest’s `toolIdentity`.
				GenerateSkip.toolIdentity(ofExecutableAt: Bundle.main.executablePath)
			}
		}

		private enum Source: Sendable {
			case given(String)
			case runningExecutable
		}

		private init(source: Source) {
			self.source = source
		}

		private let source: Source
	}

	@TaskLocal static var settings: Settings?

	/// What tells the executable at `path` from any other build, by its version, path, size and modification time, or
	/// `nil`, which turns the skip off, where the file cannot be described. One `stat`, which costs far less than
	/// `FileManager`'s attributes.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func toolIdentity(ofExecutableAt path: String?) -> String? {
		guard let path else {
			return nil
		}
		// safedi-source-rule: allow outsideRead — the tool’s own build, the digest’s `toolIdentity`.
		var information = stat()
		// safedi-source-rule: allow outsideRead — the tool’s own build, the digest’s `toolIdentity`.
		guard stat(path, &information) == 0 else {
			return nil
		}
		let modificationTime = FileModificationStamp.modificationTime(of: information)
		return "\(SafeDITool.currentVersion) \(path) \(information.st_size) \(modificationTime.map(String.init).joined(separator: "."))"
	}

	/// One entry a test leaves out of the digest, to show that a change to what it covers alone makes the skip wrong:
	/// nothing else sets it.
	@TaskLocal static var entryLeftOutOfDigest: Digest.Entry?

	/// Whether a run with `command`'s options and `manifest` may skip: one that a build tool plugin runs, with a manifest
	/// `scan` wrote, writing one file per output and reading no module info. Every other run generates.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func isAdmitted(by command: Generate, manifest: SafeDIToolManifest?) -> Bool {
		guard settings != nil, let manifest, !manifest.lacksFieldsScanAlwaysWrites else {
			return false
		}
		return command.include.isEmpty
			&& command.moduleInfoOutput == nil
			&& command.dependentModuleInfoFilePath == nil
			&& command.transitiveModuleInfoFilePath == nil
			&& command.unusedInputsListOutput == nil
			&& command.moduleTypesOutput == nil
			&& command.combinedOutput == nil
			&& command.dotFileOutput == nil
			&& command.treeForcersOutput == nil
	}

	/// Where the record of the run whose manifest is at `manifestPath` goes: beside the manifest, as scan's cache is.
	static func recordPath(forManifestPath manifestPath: String) -> String {
		manifestPath + ".safediGenerateRecord"
	}

	// MARK: Digest

	/// A checksum of everything the steps of `generate` after its module is assembled read, beside the module's own files
	/// a generated file's imports read (`OwnFilesRead`), which the record keeps on its own.
	struct Digest: Equatable {
		/// What the digest covers, each written apart, tagged and prefixed by its length, in this order.
		enum Entry: UInt8, CaseIterable, Sendable {
			/// The build of the tool.
			case toolIdentity
			/// The value of every option of the command (`Generate.optionValuesDigested`).
			case options
			/// The directory the run works in, against which relative paths resolve.
			case workingDirectory
			/// The manifest’s bytes, as `generate` read them.
			case manifest
			/// The bytes of the target graph the plugin wrote beside the input CSV, or that there is none.
			case targetGraph
			/// The files the run was given.
			case inputFiles
			/// The module's own files.
			case ownFiles
			/// The project root as reported, as normalized, and as resolved.
			case projectRoot
			/// The module, positions included.
			case module
			/// The configuration the module's own files declare.
			case configuration
			/// The conditions the module's files were walked under.
			case evaluator
			/// The modules every generated file imports.
			case additionalImportedModules
		}

		/// The digest of what `inputs` and `command` hand the rest of the run.
		@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
		init(of inputs: Generate.GenerationInputs, command: Generate, toolIdentity: String) {
			var stream = DigestStream()
			for entry in Entry.allCases where entry != GenerateSkip.entryLeftOutOfDigest {
				var bytes = [UInt8]()
				switch entry {
				case .toolIdentity:
					bytes.append(contentsOf: toolIdentity.utf8)
				case .options:
					for (label, value) in command.optionValuesDigested {
						bytes.append(contentsOf: "\(label)=\(value)\n".utf8)
					}
				case .workingDirectory:
					// safedi-source-rule: allow outsideRead — the digest’s `workingDirectory` entry.
					bytes.append(contentsOf: FileManager.default.currentDirectoryPath.utf8)
				case .manifest:
					bytes.append(contentsOf: inputs.manifestBytes ?? Data())
				case .targetGraph:
					if let swiftSourcesFilePath = command.swiftSourcesFilePath,
					   // safedi-source-rule: allow outsideRead — the digest’s `targetGraph` entry, the bytes `ModuleMembership` decodes.
					   let targetGraph = FileManager.default.contents(atPath: swiftSourcesFilePath + PluginTargetGraph.fileNameSuffix)
					{
						bytes.append(1)
						bytes.append(contentsOf: targetGraph)
					} else {
						bytes.append(0)
					}
				case .inputFiles:
					for path in inputs.inputFilePaths.sorted() {
						bytes.append(contentsOf: "\(path)\n".utf8)
					}
				case .ownFiles:
					for path in inputs.ownProjectFilePaths.map(\.path).sorted() {
						bytes.append(contentsOf: "\(path)\n".utf8)
					}
				case .projectRoot:
					// A run the skip admits has a manifest written by `scan`, which records its project root.
					bytes.append(contentsOf: (inputs.projectFilePaths.map { "some \($0.reportedProjectRoot)\n" } ?? "none\n").utf8)
					bytes.append(contentsOf: "\(inputs.comparisonFilePaths.reportedProjectRoot)\n\(inputs.comparisonFilePaths.normalizedProjectRoot.path)\n".utf8)
				case .module:
					var writer = BinaryWriter.writingStringsInline()
					writer.write(inputs.module)
					bytes = writer.bytes
				case .configuration:
					var writer = BinaryWriter.writingStringsInline()
					writer.write(inputs.sourceConfiguration)
					bytes = writer.bytes
				case .evaluator:
					for condition in inputs.evaluator.activeCompilationConditions.sorted() {
						bytes.append(contentsOf: "\(condition.utf8.count) \(condition)\n".utf8)
					}
					bytes.append(contentsOf: (inputs.evaluator.mockConditionalCompilation.map { "some \($0)" } ?? "none").utf8)
				case .additionalImportedModules:
					bytes.append(contentsOf: inputs.resolvedAdditionalImportedModules.joined(separator: "\n").utf8)
				}
				stream.append(entry: entry, bytes: bytes)
			}
			checksum = stream.checksum
		}

		let checksum: Checksum

		/// The tagged entries of a digest, one after another.
		private struct DigestStream {
			/// Changes whenever how the stream is written changes, so a record of another layout never matches.
			static let formatTag = "safedi-generate-digest-1"

			mutating func append(entry: Entry, bytes: [UInt8]) {
				self.bytes.append(entry.rawValue)
				withUnsafeBytes(of: UInt64(bytes.count).littleEndian) { self.bytes.append(contentsOf: $0) }
				self.bytes.append(contentsOf: bytes)
			}

			var checksum: Checksum {
				Checksum(of: bytes)
			}

			private var bytes = Array(formatTag.utf8)
		}
	}

	// MARK: Checksum

	/// A 128-bit checksum of some bytes: two lanes of xxHash64's rounds from different seeds, each mixed at its end, and
	/// the length. It is not cryptographic, and need not be: the bytes are the project's own sources and the code
	/// generated from them, which whoever could forge a collision already controls.
	struct Checksum: BinaryCodable, Hashable, Sendable {
		init(of bytes: [UInt8]) {
			let (first, second) = bytes.withUnsafeBytes { bytes in
				(Self.lane(of: bytes, seed: 0x27D4EB2F165667C5), Self.lane(of: bytes, seed: 0x165667B19E3779F9))
			}
			self.first = first
			self.second = second
			length = UInt64(bytes.count)
		}

		init(of data: Data) {
			self.init(of: [UInt8](data))
		}

		init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
			first = try reader.readUnsigned()
			second = try reader.readUnsigned()
			length = try reader.readUnsigned()
		}

		func write(to writer: inout BinaryWriter) {
			writer.writeUnsigned(first)
			writer.writeUnsigned(second)
			writer.writeUnsigned(length)
		}

		let first: UInt64
		let second: UInt64
		let length: UInt64

		private static func lane(of bytes: UnsafeRawBufferPointer, seed: UInt64) -> UInt64 {
			let checksum = BinaryFile.checksum(of: bytes, seed: seed)
			// xxHash64's avalanche, so that every bit of the last round reaches every bit of the lane.
			var mixed = checksum ^ (checksum >> 33)
			mixed = mixed &* 0xC2B2AE3D27D4EB4F
			mixed ^= mixed >> 29
			mixed = mixed &* 0x165667B19E3779F9
			return mixed ^ (mixed >> 32)
		}
	}

	// MARK: Own files

	/// A file as the run read it.
	struct FileRead: Sendable {
		init(path: String, contents: Data?) {
			self.path = path
			checksum = contents.map { Checksum(of: $0) }
		}

		let path: String
		/// The checksum of the bytes read, or `nil` where none could be.
		let checksum: Checksum?
	}

	/// The module's own files as a generated file's imports read them (`FulfillerImports.OwnFiles`), and the files whose
	/// imports tell what a place's type means (`Generate.importStatementsOfModulesWithClaimedPlaces`): their paths, and a
	/// checksum of the bytes the read found in each, or of its being unreadable.
	struct OwnFilesRead: BinaryCodable, Equatable, Sendable {
		/// The checksum of the files at `paths` as they are now.
		init(readingFilesAt paths: [String]) {
			// safedi-source-rule: allow outsideRead — the module’s own files a generated file’s imports read, each checksummed into the record (`OwnFilesRead`) and compared before a skip.
			self.init(paths: paths, contents: paths.map { FileManager.default.contents(atPath: $0) })
		}

		/// The checksum of `contents`, each the bytes read from the path at its index, or `nil` where none could be read.
		init(paths: [String], contents: [Data?]) {
			self.init(files: zip(paths, contents).map { FileRead(path: $0, contents: $1) })
		}

		init(files: [FileRead]) {
			var bytes = [UInt8]()
			for file in files.sorted(by: { $0.path < $1.path }) {
				bytes.append(contentsOf: "\(file.path)\n".utf8)
				if let checksum = file.checksum {
					bytes.append(contentsOf: "\(checksum.first) \(checksum.second) \(checksum.length)\n".utf8)
				} else {
					bytes.append(contentsOf: "unreadable\n".utf8)
				}
			}
			paths = files.map(\.path).sorted()
			checksum = Checksum(of: bytes)
		}

		init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
			paths = try reader.read()
			checksum = try reader.read()
		}

		func write(to writer: inout BinaryWriter) {
			writer.write(paths)
			writer.write(checksum)
		}

		let paths: [String]
		let checksum: Checksum

		/// Whether the files hold now what the read found.
		var isUnchanged: Bool {
			OwnFilesRead(readingFilesAt: paths) == self
		}
	}

	/// What a run read of its module's own files, which the generator reads at most once, when a generated file's header
	/// needs to know them, and of the files whose imports tell what a place's type means. It lives as long as the run.
	actor OwnFilesReadLog {
		/// What the run read, or `nil` where it read none of these files.
		var read: OwnFilesRead? {
			files.isEmpty ? nil : OwnFilesRead(files: files)
		}

		func record(_ files: [FileRead]) {
			self.files += files
		}

		private var files = [FileRead]()
	}

	// MARK: Record

	/// An output a run wrote: its path as the manifest names it, and a checksum of the bytes the run produced for it.
	struct WrittenOutput: BinaryCodable, Equatable, Sendable {
		init(path: String, checksum: Checksum) {
			self.path = path
			self.checksum = checksum
		}

		init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
			path = try reader.readString()
			checksum = try reader.read()
		}

		func write(to writer: inout BinaryWriter) {
			writer.writeString(path)
			writer.write(checksum)
		}

		let path: String
		let checksum: Checksum

		/// Whether the file holds the bytes the run produced.
		var isUnchanged: Bool {
			// safedi-source-rule: allow outsideRead — an output’s bytes, compared with the checksum the record holds before a skip.
			FileManager.default.contents(atPath: path).map { Checksum(of: $0) } == checksum
		}
	}

	/// What a run that generated left beside the manifest for the next run to compare with.
	struct Record: Sendable {
		/// The digest of the run, which covers the build of the tool that ran it (`Digest.Entry.toolIdentity`).
		let digest: Checksum
		/// Every output the run wrote, whether or not its bytes changed.
		let outputs: [WrittenOutput]
		/// What the run's generation warned about, after the warnings made before the module is assembled, which every run
		/// makes again.
		let warnings: [SourceDiagnostic]
		/// What the run read of its module's own files, or `nil` where it read none.
		let ownFilesRead: OwnFilesRead?

		/// The record at `path`, or `nil` where there is none or it cannot be read.
		init?(atPath path: String) {
			// safedi-source-rule: allow outsideRead — the record itself, which a skip compares.
			guard let data = FileManager.default.contents(atPath: path),
			      let record = try? data.withUnsafeBytes({ bytes in try Self.read(from: bytes) })
			else {
				return nil
			}
			self = record
		}

		init(digest: Checksum, outputs: [WrittenOutput], warnings: [SourceDiagnostic], ownFilesRead: OwnFilesRead?) {
			self.digest = digest
			self.outputs = outputs
			self.warnings = warnings
			self.ownFilesRead = ownFilesRead
		}

		/// Whether a run whose digest is `digest` may return this record's warnings in place of generating: every output
		/// and own file holds what this run wrote and read.
		func describesOutputsOfRun(withDigest digest: Digest) -> Bool {
			self.digest == digest.checksum
				&& outputs.allSatisfy(\.isUnchanged)
				&& ownFilesRead?.isUnchanged != false
		}

		/// Writes the record to `path` in one step, so that no run reads part of it. Best-effort.
		@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
		func write(toPath path: String) {
			guard let data = try? encoded() else { return }
			try? data.write(toPath: path, atomically: true)
		}

		/// The record in SafeDITool's binary format: a magic string, then the digest, the outputs and the own files read.
		/// The warnings follow as JSON, and only where there are any, since describing a value through `Codable` costs
		/// every run that writes one: most runs warn about nothing.
		private func encoded() throws -> Data {
			var writer = BinaryWriter()
			writer.writeString(Self.magic)
			writer.write(digest)
			writer.write(outputs)
			writer.write(ownFilesRead)
			if warnings.isEmpty {
				writer.writeEncoding([])
			} else {
				try writer.writeEncoding([UInt8](JSONEncoder().encode(warnings)))
			}
			return Data(writer.encoded)
		}

		/// The record `bytes` hold, or `nil` where they hold another kind of file.
		private static func read(from bytes: UnsafeRawBufferPointer) throws -> Record? {
			var reader = try BinaryReader(bytes: bytes)
			guard try reader.readString() == magic else {
				return nil
			}
			let digest = try reader.read() as Checksum
			let outputs = try reader.read() as [WrittenOutput]
			let ownFilesRead = try reader.read() as OwnFilesRead?
			let warningBytes = try reader.readEncoding()
			try reader.finish()
			let warnings = try warningBytes.isEmpty ? [] : JSONDecoder().decode([SourceDiagnostic].self, from: Data(warningBytes))
			return Record(digest: digest, outputs: outputs, warnings: warnings, ownFilesRead: ownFilesRead)
		}

		/// Opens every record, so that a file of another kind, or a record another format of it wrote, is not read.
		private static let magic = "safedi-generate-record-1"

		/// Removes the record at `path`, so that a run that fails or is stopped after it leaves no record. Best-effort.
		static func remove(atPath path: String) {
			// safedi-source-rule: allow outsideRead — removes the record, so a run that fails leaves none.
			try? FileManager.default.removeItem(atPath: path)
		}
	}
}

extension SourceDiagnostic: Codable {
	enum CodingKeys: String, CodingKey {
		case severity
		case location
		case message
		case fixIts
	}

	public init(from decoder: any Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		try self.init(
			severity: container.decode(Severity.self, forKey: .severity),
			location: container.decodeIfPresent(Dependency.DeclarationLocation.self, forKey: .location),
			message: container.decode(String.self, forKey: .message),
			fixIts: container.decode([FixIt].self, forKey: .fixIts),
		)
	}

	public func encode(to encoder: any Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		try container.encode(severity, forKey: .severity)
		try container.encodeIfPresent(location, forKey: .location)
		try container.encode(message, forKey: .message)
		try container.encode(fixIts, forKey: .fixIts)
	}
}

extension SourceDiagnostic.Severity: Codable {}

extension SourceDiagnostic.FixIt: Codable {
	enum CodingKeys: String, CodingKey {
		case range
		case replacement
	}

	public init(from decoder: any Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		try self.init(
			range: container.decode(Dependency.SourceRange.self, forKey: .range),
			replacement: container.decode(String.self, forKey: .replacement),
		)
	}

	public func encode(to encoder: any Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		try container.encode(range, forKey: .range)
		try container.encode(replacement, forKey: .replacement)
	}
}
