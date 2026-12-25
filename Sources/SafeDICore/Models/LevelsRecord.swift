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

/// What a module's file says of the builders one of its libraries (`SeamSignature`) or public mocks
/// (`StoredPublicMockPlan`) takes: the builders, the levels they open, and the members of each level, each member once,
/// however many ways through the type's tree lead to it.
///
/// What a library of a module beneath keeps out of a place's reach it doesn't repeat: it names the libraries whose
/// files say it (`librariesCalled`, `librariesBeneath`), and a reader takes those labels from there. So a file holds the labels of its
/// own module's ways alone, however many libraries stand on one another.
///
/// It holds no way to a place, and of a declaration that a level does not hand on its label alone. A module that reads it to
/// call the library fills the places from it. A run that has to report an error about a fill works out what the error names from the
/// declarations in the same file.
///
/// It carries diagnostic payload, where each value and place is declared, so it is not `Equatable`.
public struct LevelsRecord: Codable, Sendable {
	public init(builders: [SeamSignature.Builder], levels: [Level], librariesCalled: [Library], librariesBeneath: [Library]) {
		self.builders = builders
		self.levels = levels
		self.librariesCalled = librariesCalled
		self.librariesBeneath = librariesBeneath
	}

	/// The builders the generated initializer or `mock()` takes, in the order its signature takes them.
	public let builders: [SeamSignature.Builder]
	/// Every level the builders reach: the type's own, then those of the libraries it calls, each once.
	public let levels: [Level]
	/// The libraries of modules beneath that the library's own levels call, or those of the libraries of its module they call,
	/// in the order each library's levels first call them. A label out of reach at a place they pass up is said by their own files alone.
	public let librariesCalled: [Library]
	/// The other libraries of modules beneath whose levels, or whose places a level fills, `levels` names, in its order. What
	/// their levels withhold is said by their own files alone.
	public let librariesBeneath: [Library]

	/// A library of another module. Two modules a run reads may each declare a type of one name, where the module that calls
	/// one of them sees only that one, so a record says whose it means.
	public struct Library: Codable, Equatable, Sendable {
		public init(moduleName: String, type: TypeDescription) {
			self.moduleName = moduleName
			self.type = type
		}

		public let moduleName: String
		public let type: TypeDescription
	}

	/// A level: the type a builder is handed, or a type nested in one, with one member for each property that leads to a place.
	public struct Level: Codable, Sendable {
		public init(key: SeamSignature.ScopeEnum.Key, moduleName: String?, typeName: String, rootTypeName: String?, builderLabel: String, takesValuesPositionally: Bool, labelsWithheld: [String], members: [Member]) {
			self.key = key
			self.moduleName = moduleName
			self.typeName = typeName
			self.rootTypeName = rootTypeName
			self.builderLabel = builderLabel
			self.takesValuesPositionally = takesValuesPositionally
			self.labelsWithheld = labelsWithheld
			self.members = members
		}

		public let key: SeamSignature.ScopeEnum.Key
		/// The module that declares the type the level describes, where SafeDI was told its name.
		public let moduleName: String?
		public let typeName: String
		/// The name of the root level this one is nested in, or `nil` for a root level, which a builder is handed.
		public let rootTypeName: String?
		/// The label of the builder the level is handed to.
		public let builderLabel: String
		/// See `SeamSignature.ScopeEnum.takesValuesPositionally`.
		public let takesValuesPositionally: Bool
		/// The labels the type the level describes declares that a member neither hands on nor says the type binds later
		/// (`Values.labelsBoundLater`), sorted: values that are out of a place's reach, as one bound outside the `@Sendable`
		/// function that builds it. A fill that receives such a label beneath such a member is an error. The record doesn't say
		/// why: the run that reports the error works it out from the libraries' declarations.
		public let labelsWithheld: [String]
		/// The members, in the order the type the level describes declares their properties. The calls of one property that
		/// fill several builders of a library are in the order their first places are declared in.
		public let members: [Member]
	}

	/// A member of a level: a property that is a place, or that leads to one.
	public struct Member: Codable, Sendable {
		public init(name: String, property: Property, kind: Kind, values: SeamSignature.ScopeEnum.Values?, memberValuesTypeName: String?) {
			self.name = name
			self.property = property
			self.kind = kind
			self.values = values
			self.memberValuesTypeName = memberValuesTypeName
		}

		/// The member's name, spelled as Swift requires.
		public let name: String
		/// The property the member is for, as the type the level describes declares it.
		public let property: Property
		public let kind: Kind
		/// What the member hands to what fills or opens it, whatever its kind; `nil` where it hands nothing.
		public let values: SeamSignature.ScopeEnum.Values?
		/// See `SeamSignature.ScopeEnum.Case.memberValuesTypeName`.
		public let memberValuesTypeName: String?
	}

	/// What a member leads to. Each level is named by its key, never copied into the member.
	public enum Kind: Codable, Sendable {
		/// A place, which the caller fills or passes up; `nil` where the library's own tree fills it on every way there.
		case place(Place?)
		/// A property that builds the type `level` describes, of the type `levelType` as the library's extension spells it.
		case nested(level: SeamSignature.ScopeEnum.Key, levelType: TypeDescription, isIndirect: Bool)
		/// A call of another library, whose root level is `level`. A place of that library is a member of its own levels,
		/// which the record holds too, so a place passed up is found there: its level's key names the library.
		case inner(level: SeamSignature.ScopeEnum.Key, levelType: TypeDescription, isIndirect: Bool)
		/// A call of another library, whose builder for `innerLevel` the type's tree fills with the type `level` describes. The
		/// member holds that library's level, of the type `innerLevelType`, or none, where `innerLevelType` is `nil`.
		case fill(innerLevel: SeamSignature.ScopeEnum.Key, innerLevelType: TypeDescription?, level: SeamSignature.ScopeEnum.Key, levelType: TypeDescription, isIndirect: Bool)
	}

	/// A place of the library or mock whose level it is a member of: a property whose type no declaration that module sees
	/// fulfills. Whether its builder is `@Sendable` follows from the builder whose levels lead to it.
	public struct Place: Codable, Sendable {
		public init(ownerType: TypeDescription, property: Property, instantiatedType: TypeDescription, declarationLocation: Dependency.DeclarationLocation?, erasedToConcreteExistential: Bool, declaringModuleNames: [String], libraryModule: ModuleIdentity, tierAccess: AccessLevel, accessCause: TypeAccessProof.Cause?, labelsWithheld: [String], labelsReplaced: [String], wrappersHiddenByFields: [Property]) {
			self.ownerType = ownerType
			self.property = property
			self.instantiatedType = instantiatedType
			self.declarationLocation = declarationLocation
			self.erasedToConcreteExistential = erasedToConcreteExistential
			self.declaringModuleNames = declaringModuleNames
			self.libraryModule = libraryModule
			self.tierAccess = tierAccess
			self.accessCause = accessCause
			self.labelsWithheld = labelsWithheld
			self.labelsReplaced = labelsReplaced
			self.wrappersHiddenByFields = wrappersHiddenByFields
		}

		/// The type that declares the property.
		public let ownerType: TypeDescription
		public let property: Property
		/// The type a declaration has to fulfill to fill the place.
		public let instantiatedType: TypeDescription
		public let declarationLocation: Dependency.DeclarationLocation?
		/// Whether the place is spelled with `erasedToConcreteExistential: true`.
		public let erasedToConcreteExistential: Bool
		/// The modules whose declarations the place's type is looked up through.
		public let declaringModuleNames: [String]
		/// The module of the library or mock whose level holds the place (`Level.key`'s `seamType`).
		public let libraryModule: ModuleIdentity
		/// The widest tier that can take a builder for the place.
		public let tierAccess: AccessLevel
		/// How the narrowest type the place names is proven, or `nil` when every type it names is `public`.
		public let accessCause: TypeAccessProof.Cause?
		/// The labels that a type on a way to the place declares, where no level of that way describes the type, and that no
		/// member hands on, sorted: read as the labels a level withholds (`Level.labelsWithheld`).
		public let labelsWithheld: [String]
		/// The labels of which some way to the place hands a value that is not the one a receive reads there where one module
		/// holds the library and the fill, sorted. A fill that receives one is an error, whatever the place carries.
		public let labelsReplaced: [String]
		/// The `LazilyInstantiated` and `SendableLazilyInstantiated` declarations on some way to the place that a parameter of
		/// the library that opens it hides there, in the order of their labels: the place carries the parameter's value, so a
		/// fill that receives the declared wrapper is an error (`FillFinding.Kind.declarationHiddenByField`).
		public let wrappersHiddenByFields: [Property]
	}
}
