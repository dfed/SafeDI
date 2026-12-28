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

/// The types that declarations fulfill under a name spelled with its module, as `fulfillingAdditionalTypes: [(any Core.Window).self]`
/// does, and which dependencies mean one of them without spelling the module.
///
/// A type is looked up by its name as written, so nothing else finds such a declaration for a dependency on `any Window` of a
/// module where that name means `Core`'s. It is found where SafeDI knows that both mean one type. Everywhere else a dependency is
/// looked up as written: where a declaration fulfills the name as written and may mean the same type by it, and where SafeDI
/// can't tell what a name means. A declaration that means another type by the name as written doesn't hold the dependency back.
///
/// Where no declaration fulfills a type so, nothing is read but the types that the declarations fulfill.
public struct ClaimsUnderModuleNames: Sendable {
	/// - Parameters:
	///   - instantiables: The declarations that a module sees.
	///   - plainTypeDeclarations: The other type declarations that it sees.
	///   - viewerModuleName: The module's name.
	///   - reach: Makes what tells which declarations each module can name. Called only where a declaration fulfills a type so.
	public init?(
		instantiables: [Instantiable],
		plainTypeDeclarations: [PlainTypeDeclaration],
		viewerModuleName: String?,
		reach: () -> TypeAccessProof.ModuleReach,
	) {
		// A type that a declaration declares itself is spelled without its module, but for one that an extension extends. A view
		// can have told a type apart with a module's name, which nobody wrote, but only one that its module can't name.
		let nestedClaims = instantiables.lazy
			.filter { !$0.mockOnly }
			.flatMap { instantiable in
				(instantiable.declarationType.isExtension ? instantiable.instantiableTypes[...] : instantiable.instantiableTypes.dropFirst())
					.compactMap { $0.mayBeginWithModuleName ? (type: $0, instantiable: instantiable) : nil }
			}
		var isClaimFound = false
		for _ in nestedClaims {
			isClaimFound = true
			break
		}
		guard isClaimFound else { return nil }

		let moduleNames = Set(instantiables.compactMap(\.moduleName)).union(plainTypeDeclarations.compactMap(\.moduleName))
		let moduleReach = reach()
		let claims = nestedClaims.compactMap { claim in
			claim.type.removingModuleName(among: moduleNames).map { (type: claim.type, typeWithoutModule: $0, instantiable: claim.instantiable) }
		}.filter { !moduleReach.cannotName($0.instantiable, from: viewerModuleName) }
		guard !claims.isEmpty else { return nil }

		let typesWithoutModule = Set(claims.map(\.typeWithoutModule))
		let mentionedTypes = Set(claims.flatMap { TypeAccessProof.mentionedTypes(in: $0.type) })
		// A claim says itself that its module declares the type. The module may record nothing of it, if no declaration of its
		// own mentions the type.
		let typesOfModules = mentionedTypes.compactMap { mentionedType -> PlainTypeDeclaration? in
			guard let moduleName = mentionedType.outermostTypeName, moduleNames.contains(moduleName), let type = mentionedType.droppingOutermostType else { return nil }
			return PlainTypeDeclaration(typeDescription: type, access: AccessDeclaration(level: .public), enclosingTypeAccess: [], moduleName: moduleName)
		}
		let recordedTypes = Set(plainTypeDeclarations.map { TypeOfModule(moduleName: $0.moduleName, type: $0.typeDescription) })
			.union(instantiables.map { TypeOfModule(moduleName: $0.moduleName, type: $0.concreteInstantiable) })
		self.moduleNames = moduleNames
		mentionedDeclarations = TypeAccessProof.MentionedDeclarations(
			instantiables: instantiables,
			plainTypeDeclarations: plainTypeDeclarations + typesOfModules.filter { !recordedTypes.contains(TypeOfModule(moduleName: $0.moduleName, type: $0.typeDescription)) },
			reach: moduleReach,
			names: Set(typesWithoutModule.flatMap { TypeAccessProof.mentionedTypes(in: $0) }.compactMap(\.outermostTypeName)),
		)
		self.typesWithoutModule = typesWithoutModule

		var claimsByMeaning = [Meaning: Set<TypeDescription>]()
		for claim in claims {
			if let meaning = meaning(of: claim.type, inModuleNamed: claim.instantiable.moduleName) {
				claimsByMeaning[meaning, default: []].insert(claim.type)
			}
		}
		// Two spellings of one type are two types to a look-up, and none of them is the one that the dependency means.
		self.claimsByMeaning = claimsByMeaning.compactMapValues { $0.count == 1 ? $0.first : nil }
		for instantiable in instantiables where !instantiable.mockOnly {
			for type in instantiable.instantiableTypes where typesWithoutModule.contains(type) {
				meaningsOfTypesFulfilledAsWritten[type, default: []].append(meaning(of: type, inModuleNamed: instantiable.moduleName))
			}
		}
	}

	/// The type to look up what fulfills `type` by, which the module named `moduleName` writes, or `nil` where that is `type`.
	public func claim(meantBy type: TypeDescription, inModuleNamed moduleName: String?) -> TypeDescription? {
		guard typesWithoutModule.contains(type), let meaning = meaning(of: type, inModuleNamed: moduleName) else { return nil }
		let isFulfilledAsWritten = meaningsOfTypesFulfilledAsWritten[type, default: []].contains { $0 == nil || $0 == meaning }
		return isFulfilledAsWritten ? nil : claimsByMeaning[meaning]
	}

	/// `instantiable` with each dependency that it instantiates by a name that means a type fulfilled under its module's name
	/// built as that type.
	public func resolvingDependencies(of instantiable: Instantiable) -> Instantiable {
		var isResolved = false
		let types = instantiable.dependencies.map { dependency in
			guard dependency.isInstantiated, let claim = claim(meantBy: dependency.asInstantiatedType, inModuleNamed: instantiable.moduleName) else {
				return dependency.asInstantiatedType
			}
			isResolved = true
			return claim
		}
		return isResolved ? instantiable.instantiatingDependencies(as: types) : instantiable
	}

	/// What a type means: the type that each name in it stands for, by the name without its module. A name that SafeDI knows no
	/// declaration of means itself.
	private typealias Meaning = [TypeDescription: TypeAccessProof.MentionedDeclarations.DeclaredType?]

	private struct TypeOfModule: Hashable {
		let moduleName: String?
		let type: TypeDescription
	}

	private let moduleNames: Set<String>
	private let mentionedDeclarations: TypeAccessProof.MentionedDeclarations
	private let typesWithoutModule: Set<TypeDescription>
	private var claimsByMeaning = [Meaning: TypeDescription]()
	/// What each declaration that fulfills one of `typesWithoutModule` as written means by it, `nil` where SafeDI can't tell.
	private var meaningsOfTypesFulfilledAsWritten = [TypeDescription: [Meaning?]]()

	/// What the module named `moduleName` means by `type`, or `nil` where SafeDI can't tell which of the declarations of a name it
	/// means.
	private func meaning(of type: TypeDescription, inModuleNamed moduleName: String?) -> Meaning? {
		var meaning = Meaning()
		for mentionedType in TypeAccessProof.mentionedTypes(in: type) {
			let module = TypeAccessProof.MentioningModule.generatedCode(ofModuleNamed: moduleName, isRunsOwnModule: false)
			let declaredType = mentionedDeclarations.declaredType(meantBy: mentionedType, mentionedFrom: module)
			guard declaredType != nil || mentionedDeclarations.meaning(of: mentionedType, mentionedFrom: module).declarations.isEmpty else { return nil }
			meaning.updateValue(declaredType, forKey: mentionedType.removingModuleName(among: moduleNames) ?? mentionedType)
		}
		return meaning
	}
}

extension TypeDescription {
	/// Whether a module's name may stand before a name in the receiver, a type that a declaration fulfills.
	fileprivate var mayBeginWithModuleName: Bool {
		switch self {
		case .nested:
			true
		case let .composition(types):
			types.contains(where: \.mayBeginWithModuleName)
		case .any, .array, .attributed, .closure, .dictionary, .implicitlyUnwrappedOptional, .metatype, .optional, .simple, .some, .tuple, .unknown, .variadic, .void:
			false
		}
	}
}
