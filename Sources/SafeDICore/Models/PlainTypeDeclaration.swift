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

/// A declaration of a type that is not `@Instantiable` – a `struct`, `class`, `actor`, `enum`, `protocol`, or
/// `typealias`, such as an enum used as a namespace – whose access bounds the types an extension of it declares, and the
/// type an `@Instantiable` extension of it declares: code that names such a type names the extended type too. Its access
/// is also the access of the type, which proves the access of a parameter of a generated initializer or mock that names
/// it (`TypeAccessProof`).
///
/// A declaration is recorded with the access its chain spells, directly inside an extension or not, from each clause of
/// an `#if` block `FileVisitor` scans: the clause the reported conditions select, and every clause of a block a platform
/// condition decides, any of which the compiler may select. A block that guards mock-only declarations is read so for
/// the mock condition too: its clauses selected as if that condition were active, and those selected as if it were
/// inactive. A type declared in several such clauses has several records, and counts as the narrowest of their levels. A
/// declaration in a clause the conditions skip is not recorded.
public struct PlainTypeDeclaration: Codable, Hashable, Sendable {
	public init(
		typeDescription: TypeDescription,
		access: AccessDeclaration,
		enclosingTypeAccess: [AccessDeclaration],
		enclosingExtensionAccess: AccessDeclaration? = nil,
		moduleName: String? = nil,
		packageName: String? = nil,
		sourceFilePath: String? = nil,
		importKind: String? = nil,
	) {
		self.typeDescription = typeDescription
		self.access = access
		self.enclosingTypeAccess = enclosingTypeAccess
		self.enclosingExtensionAccess = enclosingExtensionAccess
		self.moduleName = moduleName
		self.packageName = packageName
		self.sourceFilePath = sourceFilePath
		self.importKind = importKind
	}

	/// The type the declaration declares, with the types enclosing it in its file, and, for a declaration inside an
	/// extension, the type the extension extends before them.
	public let typeDescription: TypeDescription
	/// The access the declaration spells.
	public let access: AccessDeclaration
	/// The access of each type declaration enclosing this one in its file, outermost first, as
	/// `Instantiable.enclosingTypeAccess` records it.
	public let enclosingTypeAccess: [AccessDeclaration]
	/// The access of the extension the outermost of those declarations is directly inside, or `nil` outside every
	/// extension, as `Instantiable.enclosingExtensionAccess` records it.
	public let enclosingExtensionAccess: AccessDeclaration?
	/// The module that declares the declaration's file, or `nil` when SafeDITool does not know it.
	public var moduleName: String?
	/// The package of the module that declares the declaration's file, or `nil` when SafeDITool does not know it.
	public var packageName: String?
	/// The file that holds the declaration.
	public var sourceFilePath: String?
	/// The word that an import of the type by itself is written with (`import enum Module.Type`), or `nil` for a type that
	/// can’t enclose another, and in a module’s info for a type that encloses no `@Instantiable` type
	/// (`[PlainTypeDeclaration].keepingImportKinds(ofTypesEnclosing:)`).
	public var importKind: String?

	/// Whether code in another file than the declaration's can name the type: a `private` or `fileprivate` level
	/// anywhere in its chain – its own, or that of a type enclosing it in its file – keeps code in any other file from
	/// naming it, so an extension in another file cannot extend it, and such a declaration can be the type an extension
	/// extends only when it is in the extension's own file. Every level counts, not only the outermost:
	/// `public enum Outer { private enum Space {} }` is as invisible from another file as a file-scope `private` type. A
	/// declaration directly inside a `private` or `fileprivate` extension takes its level when it spells none.
	public var isVisibleOutsideItsFile: Bool {
		!(enclosingTypeAccess + [access]).enumerated().contains { index, declaration in
			AccessLevel.ownLevel(of: declaration, directlyInside: index == 0 ? enclosingExtensionAccess : nil).isPrivateOrFilePrivate
		}
	}

	/// The access with which code outside the declaration can name the type, before the type an enclosing extension
	/// extends caps it: the level its declaration spells – or, when it spells none, `internal`, or the default of the
	/// extension it is directly inside – capped by the level of each type declaration enclosing it in its file, the
	/// outermost of which follows the same rule. The extended type is declared elsewhere, so it is not part of this.
	public var levelBeforeExtendedTypeCap: AccessLevel {
		AccessLevel.effective(of: access, enclosedBy: enclosingTypeAccess, directlyInside: enclosingExtensionAccess)
	}

	/// The type the extension the declaration is inside extends, or `nil` for a declaration outside every extension.
	public var extendedType: TypeDescription? {
		guard enclosingExtensionAccess != nil else { return nil }
		var extendedType: TypeDescription? = typeDescription
		for _ in 0...enclosingTypeAccess.count {
			extendedType = extendedType?.popNested
		}
		return extendedType
	}
}

extension TypeDescription {
	/// What a plain declaration of this type, which names no generic arguments, is recorded and looked up by: its
	/// spelling without the backticks it was written with, since Swift reads `` `Token` `` and `Token` as one name, so a
	/// declaration and a mention that spell it differently find each other.
	public var plainDeclarationKey: String {
		asSource.spelledWithoutBackticks
	}
}

extension [PlainTypeDeclaration] {
	/// These declarations, of which only those of the outermost types that enclose types of `instantiables` keep their
	/// `importKind`: generated code imports such a type by itself, and of every other type that isn’t `@Instantiable` none.
	public func keepingImportKinds(ofTypesEnclosing instantiables: [Instantiable]) -> [PlainTypeDeclaration] {
		let enclosingTypeNames = Set(instantiables.lazy.filter { $0.concreteInstantiable.popNested != nil }.compactMap(\.concreteInstantiable.outermostTypeName?.spelledWithoutBackticks))
		return map { declaration in
			guard declaration.importKind != nil, !enclosingTypeNames.contains(declaration.typeDescription.plainDeclarationKey) else { return declaration }
			var declaration = declaration
			declaration.importKind = nil
			return declaration
		}
	}

	/// Orders declarations by source file path while keeping each file's declarations in the order they appear in it,
	/// as `[Instantiable].sortedByDeclaration()` orders instantiables.
	public func sortedByDeclaration() -> [PlainTypeDeclaration] {
		enumerated()
			.sorted { lhs, rhs in
				(lhs.element.sourceFilePath ?? "", lhs.offset) < (rhs.element.sourceFilePath ?? "", rhs.offset)
			}
			.map(\.element)
	}
}
