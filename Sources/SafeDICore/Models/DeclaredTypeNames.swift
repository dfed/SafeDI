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
/// A type of such a name hides the standard library’s type or the module of that name, so comparing an erased instantiator’s
/// first generic argument with a built type’s forwarded properties doesn’t see through it. What a file needs only to import a
/// type is worked out when it is asked for, since a module asks for few.
struct DeclaredTypeNames: Sendable {
	/// - Parameters:
	///   - instantiables: The `@Instantiable` declarations. An extension declares no type of the name it extends.
	///   - plainTypeDeclarations: The other declarations.
	///   - importingModule: The module whose files import a type by itself, or `nil` where none does.
	init(instantiables: [Instantiable] = [], plainTypeDeclarations: [PlainTypeDeclaration] = [], importedByModule importingModule: ModuleIdentity? = nil) {
		self.instantiables = instantiables
		self.plainTypeDeclarations = plainTypeDeclarations
		self.importingModule = importingModule
		for (index, instantiable) in instantiables.enumerated() where !instantiable.declarationType.isExtension {
			if case let .simple(name, _) = instantiable.concreteInstantiable {
				declarationsByTypeName[name, default: []].append(.instantiable(index))
			}
		}
		for (index, declaration) in plainTypeDeclarations.enumerated() where declaration.extendedType == nil {
			if case let .simple(name, _) = declaration.typeDescription {
				declarationsByTypeName[name, default: []].append(.plain(index))
			}
		}
	}

	/// Whether any module declares a type named `name`.
	func contains(_ name: String) -> Bool {
		declarationsByTypeName[name] != nil
	}

	/// Whether a module other than the one named `moduleName` declares a type named `name`. A declaration of an unknown
	/// module counts as another's, since it may be.
	func isDeclared(_ name: String, outsideModuleNamed moduleName: String) -> Bool {
		declarationsByTypeName[name, default: []].contains { self.moduleName(of: $0) != moduleName }
	}

	/// Whether the module named `moduleName` declares a type named `name`.
	func isDeclared(_ name: String, inModuleNamed moduleName: String) -> Bool {
		declarationsByTypeName[name, default: []].contains { self.moduleName(of: $0) == moduleName }
	}

	/// The one module that declares a type named `name`, or `nil` where several do or its name is unknown.
	func onlyModuleName(declaring name: String) -> String? {
		guard let declarations = declarationsByTypeName[name], !areOfSeveralModules(declarations) else { return nil }
		return declarations.first.flatMap(moduleName(of:))
	}

	/// The word that an import of the type named `name` that the module named `moduleName` declares is written with, where a
	/// file imports the type by itself, or `nil` where SafeDI doesn’t know what kind of type it is, or where the importing
	/// module’s access doesn’t reach it: another package's `package` type is no declaration its files see.
	func importKind(ofTypeNamed name: String, declaredInModuleNamed moduleName: String) -> String? {
		let kinds = Set(declarationsByTypeName[name, default: []].lazy.filter { self.moduleName(of: $0) == moduleName }.map(importKind(of:)))
		return kinds.count == 1 ? kinds.first.flatMap(\.self) : nil
	}

	/// The names that more than one module declares a type by.
	var namesOfSeveralModules: Set<String> {
		Set(declarationsByTypeName.lazy.filter { areOfSeveralModules($0.value) }.map(\.key))
	}

	/// A declaration by its index among those of its kind.
	private enum Declaration {
		case instantiable(Int)
		case plain(Int)
	}

	private let instantiables: [Instantiable]
	private let plainTypeDeclarations: [PlainTypeDeclaration]
	private let importingModule: ModuleIdentity?
	private var declarationsByTypeName = [String: [Declaration]]()

	private func moduleName(of declaration: Declaration) -> String? {
		switch declaration {
		case let .instantiable(index): instantiables[index].moduleName
		case let .plain(index): plainTypeDeclarations[index].moduleName
		}
	}

	private func areOfSeveralModules(_ declarations: [Declaration]) -> Bool {
		guard declarations.count > 1, let first = declarations.first else { return false }
		let firstModuleName = moduleName(of: first)
		return declarations.contains { moduleName(of: $0) != firstModuleName }
	}

	private func importKind(of declaration: Declaration) -> String? {
		switch declaration {
		case let .instantiable(index):
			let instantiable = instantiables[index]
			return canImport(typeOfAccess: .effective(ofTypeDeclaredBy: instantiable), declaredIn: ModuleIdentity(moduleName: instantiable.moduleName, packageName: instantiable.packageName)) ? instantiable.declarationType.importKind : nil
		case let .plain(index):
			let declaration = plainTypeDeclarations[index]
			return canImport(typeOfAccess: declaration.levelBeforeExtendedTypeCap, declaredIn: ModuleIdentity(moduleName: declaration.moduleName, packageName: declaration.packageName)) ? declaration.importKind : nil
		}
	}

	private func canImport(typeOfAccess level: AccessLevel, declaredIn module: ModuleIdentity) -> Bool {
		guard let importingModule else { return false }
		return level.satisfies(AccessLevel.required(toConstructFrom: importingModule, declaredIn: module, isOwnFile: false))
	}
}
