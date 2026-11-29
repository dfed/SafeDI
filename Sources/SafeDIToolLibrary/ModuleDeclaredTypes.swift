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

/// The production types a module's `@Instantiable` declarations fulfill, which `generate --module-types-output` writes
/// beside the module's `.safedi` as a file of its own: all that a run above reads of a module beneath to choose which
/// modules beneath to read (`ModulesBeneathSelection`).
///
/// Bazel leaves out of an action's key, in its local action cache, every input the action lists unused, so a run that
/// reaches a hole lists unused every `.safedi` beneath it that it did not open. It opens the index of every module beneath
/// instead, and the `.safedi` only of a module that declares a type it reaches. Most edits to a module (a new dependency, a
/// changed attribute, a moved declaration) change its `.safedi` and leave its index byte-identical, so they rerun only the
/// runs that opened the `.safedi`.
struct ModuleDeclaredTypes: Equatable, Sendable {
	/// The index of `file`: the types its production declarations fulfill, each once, in spelling order, so that the
	/// order of its declarations, which a moved declaration changes, changes no byte.
	init(of file: ModuleInfoFile) {
		var types = [TypeDescription]()
		for instantiable in file.instantiables where !instantiable.mockOnly {
			types += instantiable.instantiableTypes
		}
		// `==` reads `any P` and `P` as one type, so of two such spellings the one first in spelling order is kept, whatever
		// order the declarations are in.
		var typesKept = Set<TypeDescription>()
		self.init(moduleName: file.moduleName, declaredTypes: types.sorted().filter { typesKept.insert($0).inserted })
	}

	init(moduleName: String, declaredTypes: [TypeDescription]) {
		self.moduleName = moduleName
		self.declaredTypes = declaredTypes
	}

	/// The module the index describes, as its `.safedi` names it.
	let moduleName: String
	/// Each type a production declaration of the module fulfills (`Instantiable.instantiableTypes`).
	let declaredTypes: [TypeDescription]

	/// The index `data` holds.
	init(moduleTypesData data: Data) throws(BinaryFileReadError) {
		self = try BinaryFile.value(.moduleTypes, from: data)
	}

	/// This index as a module types file.
	var moduleTypesData: Data {
		get throws(BinaryFileWriteError) {
			try BinaryFile.data(.moduleTypes, holding: self)
		}
	}

	/// Where the index of the module whose `.safedi` is at `moduleInfoPath` is written and read: beside it, its path
	/// followed by `_types`.
	static func path(besideModuleInfoAt moduleInfoPath: String) -> String {
		moduleInfoPath + "_types"
	}
}

extension ModuleDeclaredTypes: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("moduleName", \.moduleName),
				BinaryLayoutField("declaredTypes", \.declaredTypes),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(moduleName: reader.read(), declaredTypes: reader.read())
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(moduleName)
		writer.write(declaredTypes)
	}
}
