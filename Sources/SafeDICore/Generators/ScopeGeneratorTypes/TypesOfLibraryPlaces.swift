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
/// A type that fulfills the name alone fills the place unless another fulfills the library's type under the name spelled with
/// its module. By the name, its module can mean the library's type, as through a `typealias`, or a type of its own; the type
/// can conform to the library's then all the same, in a way that no declaration SafeDI reads needs to say, so Swift judges it
/// where the generated code hands it over, and a comment there says why it stands there (`reasonFilled(for:writtenIn:)`). A type
/// that is merely named like the place's is meant for no place. Where SafeDI can't tell what a module means, or can't write
/// the module's name, the place keeps its name in every respect, so that the compiler decides
/// (`isFilledUnderUncertainName(_:writtenIn:)`).
///
/// Where only one module is known to declare a name, no type is spelled with its module here, so a type listed for
/// `(any Lib.Hall).self` fills no place whose type is written `any Hall`, as in SafeDI 2.4.6: an optional place is `nil`.
/// Listed for `(any Hall).self`, it fills the place.
struct TypesOfLibraryPlaces {
	/// - Parameters:
	///   - moduleName: The module that calls the libraries, or `nil` where SafeDI doesn't know its name, which spells no type.
	///   - instantiables: The declarations that the module sees, by the types they fulfill.
	///   - declaredTypeNames: The names of the types that the modules declare.
	///   - mentionedDeclarations: Makes what tells which declaration a module means by a type’s name: by the names handed to it
	///     alone, so that a module with few names of several modules reads few declarations, or by every name for `nil`. Called at
	///     most once for each of the two.
	init(
		moduleName: String?,
		instantiables: [TypeDescription: Instantiable],
		declaredTypeNames: DeclaredTypeNames,
		mentionedDeclarations: @escaping @Sendable (_ names: Set<String>?) -> TypeAccessProof.MentionedDeclarations,
	) {
		self.moduleName = moduleName
		self.instantiables = instantiables
		self.declaredTypeNames = declaredTypeNames
		namesOfSeveralModules = declaredTypeNames.namesOfSeveralModules
		makeMentionedDeclarations = mentionedDeclarations
	}

	/// Whether several modules declare a type of one name. Where none do, every type stays as written.
	var hasNamesOfSeveralModules: Bool {
		!namesOfSeveralModules.isEmpty
	}

	/// Whether `type` holds the name of a type that several modules declare. One that holds none stays as written, which is so
	/// for nearly every type of a module, and to tell what the names mean takes a table of all that its declarations mention.
	func holdsNameOfSeveralModules(_ type: TypeDescription) -> Bool {
		guard hasNamesOfSeveralModules else { return false }
		var holdsName = false
		_ = type.nestingOutermostNamesIfAny { name in
			holdsName = holdsName || namesOfSeveralModules.contains(name)
			return nil
		}
		return holdsName
	}

	/// `type`, which the module named `libraryModuleName` writes, with the module before each name that means another type in the
	/// calling module, or in the module of the type that fulfills the name, or `nil` where every name stays as written.
	mutating func spelled(_ type: TypeDescription, writtenIn libraryModuleName: String?) -> TypeDescription? {
		guard holdsNameOfSeveralModules(type) else { return nil }
		return type.nestingOutermostNamesIfAny { module(of: $0, writtenIn: libraryModuleName) }
			?? spelledBesideTypeOfAnotherMeaning(type, writtenIn: libraryModuleName)
	}

	/// The module that `spelled(_:writtenIn:)` spells before each outermost name in `type`, or `nil` for a name that stays as
	/// written.
	mutating func modulesSpelled(in type: TypeDescription, writtenIn libraryModuleName: String?) -> [String: TypeDescription?] {
		var modulesSpelled = [String: TypeDescription?]()
		_ = type.nestingOutermostNames { name in
			let module = module(of: name, writtenIn: libraryModuleName)
			modulesSpelled.updateValue(module, forKey: name)
			return nil
		}
		guard modulesSpelled.values.allSatisfy({ $0 == nil }) else { return modulesSpelled }
		for name in modulesSpelled.keys {
			modulesSpelled.updateValue(moduleBesideTypeOfAnotherMeaning(of: name, in: type, writtenIn: libraryModuleName), forKey: name)
		}
		return modulesSpelled
	}

	/// The type to look up what fills a place by, whose type the module named `libraryModuleName` writes as `type`, or `nil`
	/// where that is `type` in every respect.
	mutating func typeToFulfill(for type: TypeDescription, writtenIn libraryModuleName: String?) -> TypeDescription? {
		guard let spelledType = spelled(type, writtenIn: libraryModuleName) else { return nil }
		guard instantiables[spelledType] == nil, let fulfiller = instantiables[type] else { return spelledType }
		return switch isTypeOfLibrary(type, meantBy: fulfiller, writtenIn: libraryModuleName) {
		case true?:
			type
		case false?:
			fulfiller.concreteInstantiable == type ? spelledType : type
		case nil:
			nil
		}
	}

	/// The types of `hole`, a place that the module named `libraryModuleName` writes, as the calling module looks them up and
	/// writes them, or `nil` where it does both as the library does.
	mutating func typesSpelledWithModule(of hole: SeamSignature.Hole, writtenIn libraryModuleName: String?) -> SeamSignature.Hole.TypesSpelledWithModule? {
		guard let builtType = spelled(hole.builtType, writtenIn: libraryModuleName),
		      let instantiatedType = typeToFulfill(for: hole.instantiatedType, writtenIn: libraryModuleName)
		else { return nil }
		let instantiatedTypeOfProperty = hole.property.typeDescription.asInstantiatedType
		return SeamSignature.Hole.TypesSpelledWithModule(
			builtType: builtType,
			instantiatedType: instantiatedType,
			instantiatedTypeOfProperty: typeToFulfill(for: instantiatedTypeOfProperty, writtenIn: libraryModuleName) ?? instantiatedTypeOfProperty,
			reasonFilled: reasonFilled(for: hole.instantiatedType, writtenIn: libraryModuleName),
		)
	}

	/// Why a type that fulfills another type of the name fills a place whose type the module named `libraryModuleName` writes as
	/// `type`, and what to do where Swift refuses it, or `nil` where that isn't so. It reads as the comment of the generated
	/// code that fills the place.
	mutating func reasonFilled(for type: TypeDescription, writtenIn libraryModuleName: String?) -> String? {
		guard let fulfiller = instantiables[type], typeToFulfill(for: type, writtenIn: libraryModuleName) == type,
		      isTypeOfLibrary(type, meantBy: fulfiller, writtenIn: libraryModuleName) == false,
		      let spelledType = spelled(type, writtenIn: libraryModuleName)
		else { return nil }
		let fulfillerName = fulfiller.concreteInstantiable.asSource
		return "`\(fulfillerName)` is listed for another `\(type.asSource)`, and no type is listed for `\(spelledType.asSource)`. If Swift reports that `\(fulfillerName)` doesn’t conform to it, list a type that does, or rename one of the two types."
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
	private let namesOfSeveralModules: Set<String>
	private let makeMentionedDeclarations: @Sendable (_ names: Set<String>?) -> TypeAccessProof.MentionedDeclarations
	private lazy var mentionedDeclarationsOfNamesOfSeveralModules = makeMentionedDeclarations(namesOfSeveralModules)
	private lazy var mentionedDeclarationsOfEveryName = makeMentionedDeclarations(nil)

	/// Whether the module of `fulfiller` means by `type` what the module named `libraryModuleName` means by it, or `nil` where
	/// SafeDI can't tell.
	private mutating func isTypeOfLibrary(_ type: TypeDescription, meantBy fulfiller: Instantiable, writtenIn libraryModuleName: String?) -> Bool? {
		guard let libraryModuleName, let fulfillersModuleName = fulfiller.moduleName else { return nil }
		var isMeaningKnown = true
		var isTypeOfLibrary = true
		_ = type.nestingOutermostNames { name in
			guard let typeOfLibrary = declaredType(meantBy: name, in: libraryModuleName) else { return nil }
			let typeOfFulfiller = declaredType(meantBy: name, in: fulfillersModuleName)
			isMeaningKnown = isMeaningKnown && typeOfFulfiller != nil
			isTypeOfLibrary = isTypeOfLibrary && typeOfFulfiller == typeOfLibrary
			return nil
		}
		return isMeaningKnown ? isTypeOfLibrary : nil
	}

	/// `type` with the library's module before each name that the module of the type that fulfills it means another type by, or
	/// `nil` where there is none, or where SafeDI can't tell.
	private mutating func spelledBesideTypeOfAnotherMeaning(_ type: TypeDescription, writtenIn libraryModuleName: String?) -> TypeDescription? {
		guard modulesApart(libraryNamed: libraryModuleName, fulfillerOf: type.asInstantiatedType) != nil else {
			return typeListedUnderModuleName(type, writtenIn: libraryModuleName)
		}
		return type.nestingOutermostNamesIfAny { moduleBesideTypeOfAnotherMeaning(of: $0, in: type, writtenIn: libraryModuleName) }
	}

	/// `type` with the library's module before each name that several modules declare, where no type fulfills `type` as written and
	/// one fulfills it spelled so, or `nil` where that isn't so. The calling module needs no type of the name itself: SafeDI may
	/// not know of one that nothing mentions, and its test mocks have to find what the library's own code finds.
	private mutating func typeListedUnderModuleName(_ type: TypeDescription, writtenIn libraryModuleName: String?) -> TypeDescription? {
		guard let libraryModuleName, libraryModuleName != moduleName, instantiables[type.asInstantiatedType] == nil,
		      let spelledType = type.nestingOutermostNamesIfAny(in: { moduleOfNameOfSeveralModules($0, writtenIn: libraryModuleName) }),
		      instantiables[spelledType.asInstantiatedType] != nil
		else { return nil }
		return spelledType
	}

	/// The module to spell before `name`, which the module named `libraryModuleName` writes, where several modules declare a type of
	/// the name, or `nil` to keep it.
	private mutating func moduleOfNameOfSeveralModules(_ name: String, writtenIn libraryModuleName: String) -> TypeDescription? {
		guard namesOfSeveralModules.contains(name),
		      let meantModuleName = meantModuleName(by: name, in: libraryModuleName),
		      meantModuleName != moduleName,
		      !declaredTypeNames.contains(meantModuleName)
		else { return nil }
		return .simple(name: meantModuleName)
	}

	/// The module to spell before `name` in `type` where the module of the type that fulfills `type` means another type by it, or
	/// where a type is listed for `type` spelled with its modules alone.
	private mutating func moduleBesideTypeOfAnotherMeaning(of name: String, in type: TypeDescription, writtenIn libraryModuleName: String?) -> TypeDescription? {
		guard let (libraryModuleName, fulfillersModuleName) = modulesApart(libraryNamed: libraryModuleName, fulfillerOf: type.asInstantiatedType) else {
			return typeListedUnderModuleName(type, writtenIn: libraryModuleName) == nil ? nil : libraryModuleName.flatMap { moduleOfNameOfSeveralModules(name, writtenIn: $0) }
		}
		guard let typeOfLibrary = declaredType(meantBy: name, in: libraryModuleName),
		      let typeOfFulfiller = declaredType(meantBy: name, in: fulfillersModuleName),
		      typeOfLibrary != typeOfFulfiller,
		      let meantModuleName = meantModuleName(by: name, in: libraryModuleName),
		      !declaredTypeNames.contains(meantModuleName)
		else { return nil }
		return .simple(name: meantModuleName)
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
		let meaning = mentionedDeclarations(named: name).meaning(of: .simple(name: name), mentionedFrom: .generatedCode(ofModuleNamed: mentioningModuleName, isRunsOwnModule: false))
		return meaning.isSingleKnownDeclaration ? meaning.moduleNames.first : nil
	}

	/// The type that `name` means where the module named `mentioningModuleName` writes it, whatever type aliases stand between,
	/// or `nil` where SafeDI can’t tell.
	private mutating func declaredType(meantBy name: String, in mentioningModuleName: String) -> TypeAccessProof.MentionedDeclarations.DeclaredType? {
		guard declaredTypeNames.contains(name) else { return nil }
		return mentionedDeclarations(named: name).declaredType(meantBy: .simple(name: name), mentionedFrom: .generatedCode(ofModuleNamed: mentioningModuleName, isRunsOwnModule: false))
	}

	private mutating func mentionedDeclarations(named name: String) -> TypeAccessProof.MentionedDeclarations {
		namesOfSeveralModules.contains(name) ? mentionedDeclarationsOfNamesOfSeveralModules : mentionedDeclarationsOfEveryName
	}
}
