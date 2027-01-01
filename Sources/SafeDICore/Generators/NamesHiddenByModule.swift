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

/// The names of types that the module generated code is written for declares itself at file scope. A declaration of another
/// module that writes one of them means a type of a module beneath it, while the bare name in generated code means the
/// module’s own type: `any Den`, which a library’s type receives, is no type in an app that has a class `Den`. So those
/// names are marked in other modules’ declarations (`TypeDescription.hidden`), and generated code spells such a value as
/// the module’s own declarations do where they alone give it.
public struct NamesHiddenByModule: Sendable {
	/// - Parameters:
	///   - moduleName: The module that generated code is written for.
	///   - names: The names that the module declares types by.
	init(moduleName: String, names: Set<String>) {
		self.moduleName = moduleName
		self.names = names
	}

	/// `instantiable` with each name that the module hides marked in what its members spell, or `nil` where it is the module’s
	/// own or spells none. Asked while a pass reads the declaration for another reason, so that no run reads the declarations
	/// once more for it.
	func marked(_ instantiable: Instantiable) -> Instantiable? {
		let namesHiddenName = { (type: TypeDescription) in type.namesOutermostName(where: names.contains) }
		guard !names.isEmpty, let declaringModuleName = instantiable.moduleName, declaringModuleName != moduleName,
		      instantiable.membersSpellType(where: namesHiddenName)
		else { return nil }
		GenerationWork.record(1, by: .markingHiddenNames)
		return instantiable.respellingMembers(markedIfAny)
	}

	/// Whether the module hides one of `names`, without which there is nothing to mark.
	public func hidesName(among names: some Sequence<String>) -> Bool {
		names.contains(where: self.names.contains)
	}

	/// Whether another module declares a type of one of the names, as `declaredTypeNames` lists them. Reads each name once.
	func hidesTypeOfAnotherModule(among declaredTypeNames: DeclaredTypeNames) -> Bool {
		names.contains { declaredTypeNames.isDeclared($0, outsideModuleNamed: moduleName) }
	}

	/// `type`, which another module writes, with each name that the module hides marked.
	public func marked(_ type: TypeDescription) -> TypeDescription {
		markedIfAny(type) ?? type
	}

	// MARK: Private

	private let moduleName: String
	private let names: Set<String>

	private func markedIfAny(_ type: TypeDescription) -> TypeDescription? {
		type.replacingOutermostNamesIfAny { name, generics in
			names.contains(name) && !Dependency.isWrapperTypeName(name) ? .hidden(.simple(name: name, generics: generics)) : nil
		}
	}
}
