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

/// What a module's dependents read of it through a view's reference, which `generate --module-projection-output` writes
/// beside the module's `.safedi` as a file of its own: the module's entry (`ModuleInfoFile.ownEntry`) without the
/// declarations no other module can name.
///
/// A view the Bazel rule writes refers to the modules it carries by the checksum of the bytes of their entries, and a run
/// above reads each entry from the module's own file, which every edit changes. Under
/// `--module-projections-beside-module-info` it reads this file instead, which an edit inside the module's internal
/// declarations leaves byte-identical, so Bazel's local action cache, which leaves out of an action's key every input the
/// action lists unused, reruns none of the runs above that read only it. The checksum a reference holds is this entry's.
///
/// It keeps the module's imports and mock imports, which a module above imports in turn, each `@Instantiable` declaration
/// whose type is `package` or wider (`AccessLevel.effective(ofTypeDeclaredBy:)`, `open` for an extension's), each plain
/// type declaration `package` or wider (`PlainTypeDeclaration.levelBeforeExtendedTypeCap`), and the seam signatures and
/// public mock plans the module's run stored. What it leaves out, no declaration of another module can name, so a run of
/// another module reads only its stored signatures and plans and its nameable declarations, except where it computes a
/// signature or a plan of the module, or walks the tree of one of the module's seams that takes a builder, or reports an
/// error; `generate` then reads the module's own file (`ModuleProjectionInsufficiency`), running again from the start
/// unless the selection of the modules beneath is what asked.
struct ModuleProjection: Sendable {
	/// The projection of `file`, whose run stored `seamSignatures`: its `projectedOwnEntry`.
	init(of file: ModuleInfoFile, seamSignatures: [StoredSeamSignature]) {
		let entry = file.projectedOwnEntry
		self.init(
			checksum: file.ownEntryChecksum ?? entry.checksum,
			entry: entry,
			seamTypesTakingNoBuilder: seamSignatures
				.filter { $0.signature?.takesNoBuilder ?? true }
				.map(\.seamType)
				.sorted(),
		)
	}

	init(checksum: UInt64, entry: ViewedModule, seamTypesTakingNoBuilder: [TypeDescription]) {
		self.checksum = checksum
		self.entry = entry
		self.seamTypesTakingNoBuilder = seamTypesTakingNoBuilder
	}

	/// The checksum of `entry` (`ViewedModule.checksum`), which a reference to the module holds and the module's own file
	/// stores (`ModuleInfoFile.ownEntryChecksum`). Stored, so a reader compares it without encoding the entry.
	let checksum: UInt64
	/// The module's declarations that other modules can name, with its seam signatures and public mock plans.
	let entry: ViewedModule
	/// The seams of the module whose stored signature takes no builder, in spelling order: the module's run read every
	/// type such a seam's tree builds, so a run above that reaches one needs nothing beneath it for the seam
	/// (`ModulesBeneathSelection`).
	let seamTypesTakingNoBuilder: [TypeDescription]
	/// See `ModuleInfoFile.bodySteps`, which `entry` holds and doesn't write.
	private var bodySteps: ModuleBodySteps? {
		entry.bodySteps
	}

	/// The projection `data` holds.
	init(moduleProjectionData data: Data) throws(BinaryFileReadError) {
		self = try BinaryFile.value(.moduleProjection, from: data)
	}

	/// This projection as a module projection file.
	var moduleProjectionData: Data {
		get throws(BinaryFileWriteError) {
			try BinaryFile.data(.moduleProjection, holding: self)
		}
	}

	/// Where the projection of the module whose `.safedi` is at `moduleInfoPath` is written and read: beside it, its path
	/// followed by `_projection`.
	static func path(besideModuleInfoAt moduleInfoPath: String) -> String {
		moduleInfoPath + "_projection"
	}
}

extension ModuleProjection: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("checksum", \.checksum),
				BinaryLayoutField("entry", \.entry),
				BinaryLayoutField("seamTypesTakingNoBuilder", \.seamTypesTakingNoBuilder),
				BinaryLayoutField("bodySteps", \.bodySteps),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		let checksum = try reader.read() as UInt64
		var entry = try reader.read() as ViewedModule
		let seamTypesTakingNoBuilder = try reader.read() as [TypeDescription]
		entry.bodySteps = try reader.read()
		self.init(checksum: checksum, entry: entry, seamTypesTakingNoBuilder: seamTypesTakingNoBuilder)
	}

	/// Writes the entry with every position absent, as a module info file writes its seam signatures and public mock plans
	/// (``BinaryWriter/writingPositionsAsAbsent(_:)``), which carry the lines and columns of the declarations they name: an
	/// edit that moves a line of the module would otherwise change the projection. Its declarations hold none already.
	func write(to writer: inout BinaryWriter) {
		writer.write(checksum)
		writer.writingPositionsAsAbsent { writer in
			writer.write(entry)
		}
		writer.write(seamTypesTakingNoBuilder)
		writer.write(bodySteps)
	}
}

/// What a run that read a module's projection throws where it needs more of the module than the projection holds: to
/// compute what the module sees, or to walk the tree of one of its seams that takes a builder. `generate` then runs again
/// reading the module's own file.
struct ModuleProjectionInsufficiency: Error {
	/// The module whose declarations the run needs.
	let moduleName: String
}

extension AccessLevel {
	/// Whether a declaration at this level can be named by code of another module: `package` or wider.
	var isNameableByOtherModules: Bool {
		switch self {
		case .open, .public, .package:
			true
		case .internal, .fileprivate, .private:
			false
		}
	}
}
