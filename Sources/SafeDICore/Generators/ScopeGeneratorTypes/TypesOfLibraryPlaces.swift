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
/// module's name. It stays too where the calling module's declaration is a `typealias` of the library's type, or one that
/// SafeDI can't follow to a type it knows: the name then means the library's type there, or the compiler tells the two apart.
///
/// A third module's type that fulfills the name can mean the library's type by it, as that module writes it: it fills the
/// place then, and the name is kept to look it up by. Where SafeDI can't tell what that module means, the place keeps its
/// name in every respect, so that the compiler decides.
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
	/// calling module, or `nil` where every name stays as written.
	mutating func spelled(_ type: TypeDescription, writtenIn libraryModuleName: String?) -> TypeDescription? {
		type.nestingOutermostNamesIfAny { module(of: $0, writtenIn: libraryModuleName) }
	}

	/// The type to look up what fills a place by, whose type the module named `libraryModuleName` writes as `type`, or `nil`
	/// where that is `type` in every respect.
	mutating func typeToFulfill(for type: TypeDescription, writtenIn libraryModuleName: String?) -> TypeDescription? {
		guard let spelledType = spelled(type, writtenIn: libraryModuleName) else { return nil }
		guard instantiables[spelledType] == nil,
		      let fulfillersModuleName = instantiables[type]?.moduleName,
		      fulfillersModuleName != moduleName
		else { return spelledType }
		var isMeaningKnown = true
		let typeFulfilled = type.nestingOutermostNames { name in
			guard let libraryModuleName, let module = module(of: name, writtenIn: libraryModuleName) else { return nil }
			let meantType = declaredType(meantBy: name, in: fulfillersModuleName)
			isMeaningKnown = isMeaningKnown && meantType != nil
			return meantType == declaredType(meantBy: name, in: libraryModuleName) ? module : nil
		}
		guard isMeaningKnown else { return nil }
		return typeFulfilled == spelledType ? type : spelledType
	}

	private let moduleName: String?
	private let instantiables: [TypeDescription: Instantiable]
	private let declaredTypeNames: DeclaredTypeNames
	private let makeMentionedDeclarations: @Sendable () -> TypeAccessProof.MentionedDeclarations
	private lazy var mentionedDeclarations = makeMentionedDeclarations()

	/// The module to spell before `name`, which the module named `libraryModuleName` writes, or `nil` to keep the name.
	private mutating func module(of name: String, writtenIn libraryModuleName: String?) -> TypeDescription? {
		guard let moduleName, let libraryModuleName, libraryModuleName != moduleName,
		      declaredTypeNames.isDeclared(name, inModuleNamed: moduleName),
		      let ownType = declaredType(meantBy: name, in: moduleName),
		      let librarysType = declaredType(meantBy: name, in: libraryModuleName),
		      ownType != librarysType,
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
