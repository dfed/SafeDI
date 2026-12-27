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

/// Which types a type alias of theirs would be a warning or an error for, with what the declarations of the types they are
/// nested in spell, also where those stand apart from them: in `extension Plans { public final class Block {} }`, the
/// declaration of `Plans` may be generic, `@_spi` or `@available`.
public struct TypesRefusingAliases {
	/// - Parameters:
	///   - instantiables: The `@Instantiable` declarations of the modules read.
	///   - plainTypeDeclarations: The other type declarations of those modules, each with the module that declares it.
	public init(instantiables: [Instantiable], plainTypeDeclarations: [PlainTypeDeclaration]) {
		guard instantiables.contains(where: { $0.generatesDependencyTree && $0.enclosingExtensionAccess != nil }) else { return }
		for instantiable in instantiables where !instantiable.declarationType.isExtension {
			declarationsByType[DeclaredType(instantiable.concreteInstantiable, inModuleNamed: instantiable.moduleName), default: []].append(Declaration(
				extendedType: instantiable.typeExtendedAroundIt,
				refusesTypeAlias: instantiable.refusesTypeAlias,
			))
		}
		for declaration in plainTypeDeclarations {
			declarationsByType[DeclaredType(declaration.typeDescription, inModuleNamed: declaration.moduleName), default: []].append(Declaration(
				extendedType: declaration.extendedType,
				// What the alias stands for may be generic, or of another module.
				refusesTypeAlias: declaration.refusesTypeAlias || declaration.aliasedType != nil,
			))
		}
	}

	/// Whether a type alias of the type `instantiable` declares would be a warning or an error. It counts as one where the
	/// module of `instantiable` holds no declaration of the type it extends, since nothing says then what that one spells.
	public func contains(_ instantiable: Instantiable) -> Bool {
		var refusesTypeAlias = instantiable.refusesTypeAlias
		var extendedType = instantiable.generatesDependencyTree ? instantiable.typeExtendedAroundIt : nil
		// Each type is nested less deeply than the one before it.
		while !refusesTypeAlias, let type = extendedType {
			let declarations = declarationsByType[DeclaredType(type, inModuleNamed: instantiable.moduleName), default: []]
			refusesTypeAlias = declarations.isEmpty || declarations.contains(where: \.refusesTypeAlias)
			// Clauses of an `#if` block can hold several declarations, each in an extension of the one type that encloses it.
			extendedType = declarations.lazy.compactMap(\.extendedType).max { $0.asSource.utf8.count < $1.asSource.utf8.count }
		}
		return refusesTypeAlias
	}

	/// A type by the name its declaration spells and the module that declares it.
	private struct DeclaredType: Hashable {
		init(_ type: TypeDescription, inModuleNamed moduleName: String?) {
			name = type.plainDeclarationKey
			self.moduleName = moduleName
		}

		private let name: String
		private let moduleName: String?
	}

	private struct Declaration {
		let extendedType: TypeDescription?
		let refusesTypeAlias: Bool
	}

	private var declarationsByType = [DeclaredType: [Declaration]]()
}
