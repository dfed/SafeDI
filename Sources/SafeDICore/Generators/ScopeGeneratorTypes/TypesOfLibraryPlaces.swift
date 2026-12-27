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

/// The types of the places that the libraries of other modules leave open, as the module that calls the libraries has to look
/// them up and write them.
///
/// A library names a place's type as its own module does. Where the calling module declares a type of that name itself, the
/// name means that type there, which the library can’t mean: the place's type is then spelled with the module that the library
/// means it from, so the calling module's own type neither fills the place nor stands in the code that hands the place on. A
/// name stays as written where SafeDI doesn’t know the one module that the library means it from, or where a type hides that
/// module's name.
///
/// A type that fulfills the name alone can still be meant for the place: by the name, its own module can mean the library's
/// type, as through a `typealias`, or a type that conforms to the library's, or the type itself can say that it conforms to it.
/// It fills the place then, and the name is kept to look it up by, unless another type fulfills the library's type under the
/// name spelled with its module. Where nothing the declarations say makes it the library's type, it fills no place, and SafeDI
/// reports the place, also one instantiated only if available (`fulfillerOfAnotherType(of:declaredAs:writtenIn:isInMock:)`). Where SafeDI can't
/// tell what a module means, or can't write the module's name, the place keeps its name in every respect, so that the compiler
/// decides (`isFilledUnderUncertainName(_:writtenIn:)`).
struct TypesOfLibraryPlaces {
	/// - Parameters:
	///   - moduleName: The module that calls the libraries, or `nil` where SafeDI doesn't know its name, which spells no type.
	///   - instantiables: The declarations that the module sees, by the types they fulfill.
	///   - declaredTypeNames: The names of the types that the modules declare.
	///   - mentionedDeclarations: Makes what tells which declaration a module means by a type’s name. Called once, by a
	///     module that declares a type of the name of a place's.
	init(
		moduleName: String?,
		instantiables: [TypeDescription: Instantiable],
		declaredTypeNames: DeclaredTypeNames,
		mentionedDeclarations: @escaping @Sendable () -> TypeAccessProof.MentionedDeclarations,
	) {
		self.moduleName = moduleName
		self.instantiables = instantiables
		self.declaredTypeNames = declaredTypeNames
		makeMentionedDeclarations = mentionedDeclarations
	}

	/// `type`, which the module named `libraryModuleName` writes, with the module before each name that means another type in the
	/// calling module, or in the module of the type that fulfills the name, or `nil` where every name stays as written.
	mutating func spelled(_ type: TypeDescription, writtenIn libraryModuleName: String?) -> TypeDescription? {
		type.nestingOutermostNamesIfAny { module(of: $0, writtenIn: libraryModuleName) }
			?? spelledBesideTypeOfAnotherMeaning(type, writtenIn: libraryModuleName)
	}

	/// The type to look up what fills a place by, whose type the module named `libraryModuleName` writes as `type`, or `nil`
	/// where that is `type` in every respect.
	mutating func typeToFulfill(for type: TypeDescription, writtenIn libraryModuleName: String?) -> TypeDescription? {
		guard let spelledType = spelled(type, writtenIn: libraryModuleName) else { return nil }
		guard instantiables[spelledType] == nil, let libraryModuleName, let fulfiller = instantiables[type], let fulfillersModuleName = fulfiller.moduleName else { return spelledType }
		var isMeaningKnown = true
		var isLibrarysType = true
		_ = type.nestingOutermostNames { name in
			guard let typeOfLibrary = declaredType(meantBy: name, in: libraryModuleName) else { return nil }
			let typeOfFulfiller = declaredType(meantBy: name, in: fulfillersModuleName)
			isMeaningKnown = isMeaningKnown && typeOfFulfiller != nil
			isLibrarysType = isLibrarysType && (
				typeOfFulfiller == typeOfLibrary
					|| type == .simple(name: name) && fulfiller.concreteInstantiable != type
					&& mentionedDeclarations.isAny(of: [type] + fulfiller.inheritedTypes, writtenIn: fulfillersModuleName, inheritingFrom: typeOfLibrary)
			)
			return nil
		}
		return isMeaningKnown ? (isLibrarysType ? type : spelledType) : nil
	}

	/// The type that fulfills another type of the name of a place's, whose type the module named `libraryModuleName` writes as
	/// `type` and declares as `declaredType`, where nothing fulfills the library's: the place is reported then, also one
	/// instantiated only if available, since the type may be meant for it. `nil` where the place has what fills it, or no type
	/// claims to fulfill its name: a type that is merely named so is meant for no place. A `mockOnly` declaration counts where
	/// `isInMock`.
	mutating func fulfillerOfAnotherType(of type: TypeDescription, declaredAs declaredType: TypeDescription, writtenIn libraryModuleName: String?, isInMock: Bool) -> FulfillerOfAnotherType? {
		guard let typeToFulfill = typeToFulfill(for: type, writtenIn: libraryModuleName), typeToFulfill != type, instantiables[typeToFulfill] == nil,
		      let fulfiller = instantiables[type], isInMock || !fulfiller.mockOnly, fulfiller.concreteInstantiable != type
		else { return nil }
		let spelledType = spelled(declaredType.asInstantiatedTypeSpelledAsDeclared, writtenIn: libraryModuleName) ?? typeToFulfill
		return FulfillerOfAnotherType(fulfiller: fulfiller.concreteInstantiable, typeFulfilled: type, typeToFulfill: typeToFulfill, claimToAdd: spelledType.asTypeLiteralSource)
	}

	/// A type that fulfills another type of the name of a library's place.
	struct FulfillerOfAnotherType: Codable, Sendable {
		let fulfiller: TypeDescription
		/// The type as the fulfiller's module writes it, which is how the library writes its own.
		let typeFulfilled: TypeDescription
		/// The library's type, spelled with its module.
		let typeToFulfill: TypeDescription
		/// What the fulfiller lists to fulfill the library's type too.
		let claimToAdd: String

		/// What an error about the place says of the fulfiller.
		var remedy: String {
			"`\(fulfiller.asSource)` fulfills another `\(typeFulfilled.asSource)`. If `\(fulfiller.asSource)` conforms to `\(typeToFulfill.asSource)` too, add `\(claimToAdd)` to its `fulfillingAdditionalTypes`."
		}
	}

	/// Whether a type of another module than the library's fills a place whose type the module named `libraryModuleName` writes
	/// as `type`, though SafeDI can’t tell that both modules mean one type by it, or tells that they don't and can't write the
	/// library's. The code that fills the place names the type as written then, so that Swift refuses it where the type is
	/// another or the calling module sees two of the name. Asked where `spelled(_:writtenIn:)` or
	/// `typeToFulfill(for:writtenIn:)` is `nil`.
	mutating func isFilledUnderUncertainName(_ type: TypeDescription, writtenIn libraryModuleName: String?) -> Bool {
		guard let (libraryModuleName, fulfillersModuleName) = modulesApart(libraryNamed: libraryModuleName, fulfillerOf: type) else { return false }
		var isUncertain = false
		_ = type.nestingOutermostNames { name in
			let typeOfLibrary = declaredType(meantBy: name, in: libraryModuleName)
			isUncertain = isUncertain || typeOfLibrary == nil || typeOfLibrary != declaredType(meantBy: name, in: fulfillersModuleName)
			return nil
		}
		return isUncertain
	}

	private let moduleName: String?
	private let instantiables: [TypeDescription: Instantiable]
	private let declaredTypeNames: DeclaredTypeNames
	private let makeMentionedDeclarations: @Sendable () -> TypeAccessProof.MentionedDeclarations
	private lazy var mentionedDeclarations = makeMentionedDeclarations()

	/// `type` with the library's module before each name that the module of the type that fulfills it means another type by, or
	/// `nil` where there is none, or where SafeDI can't tell.
	private mutating func spelledBesideTypeOfAnotherMeaning(_ type: TypeDescription, writtenIn libraryModuleName: String?) -> TypeDescription? {
		guard let (libraryModuleName, fulfillersModuleName) = modulesApart(libraryNamed: libraryModuleName, fulfillerOf: type.asInstantiatedType) else { return nil }
		return type.nestingOutermostNamesIfAny { name in
			guard let typeOfLibrary = declaredType(meantBy: name, in: libraryModuleName),
			      let typeOfFulfiller = declaredType(meantBy: name, in: fulfillersModuleName),
			      typeOfLibrary != typeOfFulfiller,
			      let meantModuleName = meantModuleName(by: name, in: libraryModuleName),
			      !declaredTypeNames.contains(meantModuleName)
			else { return nil }
			return .simple(name: meantModuleName)
		}
	}

	/// The library's module and the module of the type that fulfills `type`, where both differ and neither is the calling
	/// module's own place.
	private func modulesApart(libraryNamed libraryModuleName: String?, fulfillerOf type: TypeDescription) -> (libraryModuleName: String, fulfillersModuleName: String)? {
		guard let libraryModuleName, libraryModuleName != moduleName,
		      let fulfillersModuleName = instantiables[type]?.moduleName, fulfillersModuleName != libraryModuleName
		else { return nil }
		return (libraryModuleName, fulfillersModuleName)
	}

	/// The module to spell before `name`, which the module named `libraryModuleName` writes, or `nil` to keep the name.
	private mutating func module(of name: String, writtenIn libraryModuleName: String?) -> TypeDescription? {
		guard let moduleName, let libraryModuleName, libraryModuleName != moduleName,
		      declaredTypeNames.isDeclared(name, inModuleNamed: moduleName),
		      declaredType(meantBy: name, in: libraryModuleName) != nil,
		      let meantModuleName = meantModuleName(by: name, in: libraryModuleName),
		      meantModuleName != moduleName,
		      !declaredTypeNames.contains(meantModuleName)
		else { return nil }
		return .simple(name: meantModuleName)
	}

	/// The one module whose type `name` means where the module named `mentioningModuleName` writes it, or `nil` where SafeDI
	/// knows no such module.
	private mutating func meantModuleName(by name: String, in mentioningModuleName: String) -> String? {
		let meaning = mentionedDeclarations.meaning(of: .simple(name: name), mentionedFrom: .generatedCode(ofModuleNamed: mentioningModuleName, isRunsOwnModule: false))
		return meaning.isSingleKnownDeclaration ? meaning.moduleNames.first : nil
	}

	/// The type that `name` means where the module named `mentioningModuleName` writes it, whatever type aliases stand between,
	/// or `nil` where SafeDI can’t tell.
	private mutating func declaredType(meantBy name: String, in mentioningModuleName: String) -> TypeAccessProof.MentionedDeclarations.DeclaredType? {
		mentionedDeclarations.declaredType(meantBy: .simple(name: name), mentionedFrom: .generatedCode(ofModuleNamed: mentioningModuleName, isRunsOwnModule: false))
	}
}
