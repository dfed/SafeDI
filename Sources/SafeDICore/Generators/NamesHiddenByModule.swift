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
/// the module’s own declarations do where they alone give it, and the library’s name with its module elsewhere.
public struct NamesHiddenByModule: Sendable {
	/// - Parameters:
	///   - moduleName: The module that generated code is written for.
	///   - instantiables: Every declaration that the run reads.
	init(moduleName: String, declaredTypeNames: DeclaredTypeNames, instantiables: some Sequence<Instantiable>) {
		self.moduleName = moduleName
		self.declaredTypeNames = declaredTypeNames
		isConcreteByName = declaredTypeNames.namesDeclared(
			inModuleNamed: moduleName,
			instantiableTypeNames: Set(instantiables.lazy.filter { $0.moduleName == moduleName }.compactMap(\.concreteInstantiable.outermostTypeName)),
		)
	}

	/// `instantiables` with each name that the module hides marked in what the members of other modules’ declarations spell.
	mutating func marked(in instantiables: [TypeDescription: Instantiable]) -> [TypeDescription: Instantiable] {
		guard !isConcreteByName.isEmpty else { return instantiables }
		GenerationWork.record(instantiables.count, by: .markingHiddenNames)
		var marked = instantiables
		for (type, instantiable) in instantiables {
			guard let declaringModuleName = instantiable.moduleName, declaringModuleName != moduleName, hidesName(spelledBy: instantiable) else { continue }
			var markedInstantiable = instantiable.respellingMembers { markedType($0, writtenInModuleNamed: declaringModuleName) }
			// Generated code names a type nested in one of a hidden name (`Space.Pin`) where it builds it.
			markedInstantiable.instantiableTypes = instantiable.instantiableTypes.map { markedType($0, writtenInModuleNamed: declaringModuleName) ?? $0 }
			marked[type] = markedInstantiable
		}
		return marked
	}

	/// Whether another module declares a type of one of the names. Reads each name once.
	var hidesTypeOfAnotherModule: Bool {
		isConcreteByName.keys.contains { declaredTypeNames.isDeclared($0, outsideModuleNamed: moduleName) }
	}

	/// Marks the names that the module hides in what the module named `writingModuleName` stored of its types.
	func marker(ofNamesWrittenInModuleNamed writingModuleName: String) -> Marker {
		Marker(hiddenNames: self, writingModuleName: writingModuleName)
	}

	/// Marks the names that a module hides in the types that one other module writes.
	public struct Marker: Sendable {
		/// Whether the module hides one of `names`, without which there is nothing to mark.
		public func hidesName(among names: some Sequence<String>) -> Bool {
			names.contains { hiddenNames.isConcreteByName[$0] != nil }
		}

		/// `type` with each name that the module hides marked.
		public mutating func marked(_ type: TypeDescription) -> TypeDescription {
			hiddenNames.markedType(type, writtenInModuleNamed: writingModuleName) ?? type
		}

		fileprivate init(hiddenNames: NamesHiddenByModule, writingModuleName: String) {
			self.hiddenNames = hiddenNames
			self.writingModuleName = writingModuleName
		}

		private var hiddenNames: NamesHiddenByModule
		private let writingModuleName: String
	}

	// MARK: Private

	private let moduleName: String
	private let declaredTypeNames: DeclaredTypeNames
	/// Each name, with whether `any` can’t be written before the module’s type of the name.
	fileprivate let isConcreteByName: [String: Bool]
	private var modulesBeneath = DeclaredTypeNames.ModulesBeneath()

	private func hidesName(spelledBy instantiable: Instantiable) -> Bool {
		(instantiable.instantiableTypes + instantiable.typesMembersSpell).contains { $0.namesOutermostName { isConcreteByName[$0] != nil } }
	}

	fileprivate mutating func markedType(_ type: TypeDescription, writtenInModuleNamed writingModuleName: String) -> TypeDescription? {
		type.replacingOutermostNamesIfAny { name, generics, isAfterAnyOrBeforeMember in
			guard let isConcrete = isConcreteByName[name], !Dependency.isWrapperTypeName(name) else { return nil }
			// `Den` alone, or a protocol’s `any Den`, is a type of the module too, so code that compiles with it is kept as it is.
			guard isConcrete, isAfterAnyOrBeforeMember else {
				return .hidden(.simple(name: name, generics: generics), moduleName: nil)
			}
			let stepCountBefore = modulesBeneath.stepCount
			let declaringModuleName = declaredTypeNames.moduleName(declaring: name, writtenInModuleNamed: writingModuleName, reading: &modulesBeneath)
			GenerationWork.record(modulesBeneath.stepCount - stepCountBefore, by: .markingHiddenNames)
			return .hidden(.simple(name: name, generics: generics), moduleName: declaringModuleName)
		}
	}
}
