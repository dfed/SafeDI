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

/// The names the modules SafeDI read declare types by at file scope, each with the modules that declare it.
struct DeclaredTypeNames: Sendable {
	/// - Parameter moduleNamesByTypeName: The modules that declare a type of each name, `nil` for a declaration whose
	///   module SafeDITool does not know.
	///   - importKindsByModuleName: The words that an import of a type of each name by itself is written with
	///     (`PlainTypeDeclaration.importKind`), over the declarations of each module.
	init(
		moduleNamesByTypeName: [String: Set<String?>] = [:],
		importKindsByModuleName: [String: [String: Set<String?>]] = [:],
	) {
		self.moduleNamesByTypeName = moduleNamesByTypeName
		self.importKindsByModuleName = importKindsByModuleName
	}

	/// Whether any module declares a type named `name`.
	func contains(_ name: String) -> Bool {
		moduleNamesByTypeName[name] != nil
	}

	/// Whether a module other than the one named `moduleName` declares a type named `name`. A declaration of an unknown
	/// module counts as another's, since it may be.
	func isDeclared(_ name: String, outsideModuleNamed moduleName: String) -> Bool {
		moduleNamesByTypeName[name, default: []].contains { $0 != moduleName }
	}

	/// Whether the module named `moduleName` declares a type named `name`.
	func isDeclared(_ name: String, inModuleNamed moduleName: String) -> Bool {
		moduleNamesByTypeName[name]?.contains(moduleName) == true
	}

	/// The one module that declares a type named `name`, or `nil` where several do or its name is unknown.
	func onlyModuleName(declaring name: String) -> String? {
		guard let moduleNames = moduleNamesByTypeName[name], moduleNames.count == 1 else { return nil }
		return moduleNames.first.flatMap(\.self)
	}

	/// The word that an import of the type named `name` that the module named `moduleName` declares is written with, where a
	/// file imports the type by itself, or `nil` where SafeDI doesn’t know what kind of type it is.
	func importKind(ofTypeNamed name: String, declaredInModuleNamed moduleName: String) -> String? {
		guard let kinds = importKindsByModuleName[name]?[moduleName], kinds.count == 1 else { return nil }
		return kinds.first.flatMap(\.self)
	}

	/// The names that more than one module declares a type by.
	var namesOfSeveralModules: Set<String> {
		Set(moduleNamesByTypeName.lazy.filter { $0.value.count > 1 }.map(\.key))
	}

	private let moduleNamesByTypeName: [String: Set<String?>]
	private let importKindsByModuleName: [String: [String: Set<String?>]]
}
