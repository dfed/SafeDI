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

/// What a module's file says of the builders one of its public mocks (`StoredPublicMockPlan`) takes: the builders, the
/// levels they open, and the members of each level, each member once, however many ways through the type's tree lead to it.
///
/// It holds no way to a place, and of a declaration that a level does not hand on its label alone, with the type of each such
/// label in one list for all places. A module that reads it to call the mock fills the places from it. A run that has to report
/// an error about a fill works out what the error names from the declarations in the same file.
///
/// A file holds the record only of a plan whose places read back from it as its run computed them
/// (`StoredPublicMockPlan.holdingRecordForFile()`): a module that calls any other mock computes the plan.
///
/// It carries diagnostic payload, where each value and place is declared, so it is not `Equatable`.
public struct LevelsRecord: Codable, Sendable {
	public init(builders: [SeamSignature.Builder], levels: [Level], declarationsNotHanded: [DeclarationNotHanded]) {
		self.builders = builders
		self.levels = levels
		self.declarationsNotHanded = declarationsNotHanded
	}

	/// The builders `mock()` takes, in the order its signature takes them.
	public let builders: [SeamSignature.Builder]
	/// Every level the builders reach: the type's own, then those of the libraries it calls, each once.
	public let levels: [Level]
	/// The declarations of the labels that some way to a place does not hand on, or replaces, in the order of their labels: what a
	/// type that receives such a label only if available would have been given. A place that is not handed a label is not handed
	/// any declaration of it listed here, except those its ways do not bind (`Place.NotHanded.bindsWhatItsWayDeclares`,
	/// `Place.NotHanded.indicesBound` and `Place.NotHanded.indicesNotBound`).
	public let declarationsNotHanded: [DeclarationNotHanded]
	/// A declaration that some way to a place does not hand on.
	public struct DeclarationNotHanded: Codable, Hashable, Sendable {
		public init(property: Property, declaringType: TypeDescription) {
			self.property = property
			self.declaringType = declaringType
		}

		public let property: Property
		public let declaringType: TypeDescription
	}

	/// A level: the type a builder is handed, or a type nested in one, with one member for each property that leads to a place.
	public struct Level: Codable, Sendable {
		public init(key: SeamSignature.ScopeEnum.Key, moduleName: String?, moduleNameOfSeamTypeAlias: String?, typeName: String, rootTypeName: String?, builderLabel: String, describesActor: Bool, takesValuesPositionally: Bool, labelsWithheld: [String], members: [Member]) {
			self.key = key
			self.moduleName = moduleName
			self.moduleNameOfSeamTypeAlias = moduleNameOfSeamTypeAlias
			self.typeName = typeName
			self.rootTypeName = rootTypeName
			self.builderLabel = builderLabel
			self.describesActor = describesActor
			self.takesValuesPositionally = takesValuesPositionally
			self.labelsWithheld = labelsWithheld
			self.members = members
		}

		public let key: SeamSignature.ScopeEnum.Key
		/// The module that declares the type the level describes, where SafeDI was told its name.
		public let moduleName: String?
		/// See `SeamSignature.ScopeEnum.moduleNameOfSeamTypeAlias`.
		public let moduleNameOfSeamTypeAlias: String?
		public let typeName: String
		/// The name of the root level this one is nested in, or `nil` for a root level, which a builder is handed.
		public let rootTypeName: String?
		/// The label of the builder the level is handed to.
		public let builderLabel: String
		/// See `SeamSignature.ScopeEnum.describesActor`.
		public let describesActor: Bool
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
		public init(name: String, property: Property, kind: Kind, values: SeamSignature.ScopeEnum.Values?, memberValuesTypeName: String?, fillsPlaceNeverAskedForBefore: Bool, isLevelSentToActor: Bool, labelsOfSharedLazyValues: [String]) {
			self.name = name
			self.property = property
			self.kind = kind
			self.values = values
			self.memberValuesTypeName = memberValuesTypeName
			self.fillsPlaceNeverAskedForBefore = fillsPlaceNeverAskedForBefore
			self.isLevelSentToActor = isLevelSentToActor
			self.labelsOfSharedLazyValues = labelsOfSharedLazyValues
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
		/// See `SeamSignature.ScopeEnum.Case.fillsPlaceNeverAskedForBefore`.
		public let fillsPlaceNeverAskedForBefore: Bool
		/// See `SeamSignature.ScopeEnum.Case.isLevelSentToActor`.
		public let isLevelSentToActor: Bool
		/// See `SeamSignature.ScopeEnum.Case.labelsOfSharedLazyValues`.
		public let labelsOfSharedLazyValues: [String]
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
		public init(ownerType: TypeDescription, property: Property, instantiatedType: TypeDescription, declarationLocation: Dependency.DeclarationLocation?, erasedToConcreteExistential: Bool, declaringModuleNames: [String], libraryModule: ModuleIdentity, tierAccess: AccessLevel, accessCause: TypeAccessProof.Cause?, notHandedByPlainBuilder: NotHanded, notHandedBySendableBuilder: NotHanded) {
			self.ownerType = ownerType
			self.property = property
			self.instantiatedType = instantiatedType
			self.declarationLocation = declarationLocation
			self.erasedToConcreteExistential = erasedToConcreteExistential
			self.declaringModuleNames = declaringModuleNames
			self.libraryModule = libraryModule
			self.tierAccess = tierAccess
			self.accessCause = accessCause
			self.notHandedByPlainBuilder = notHandedByPlainBuilder
			self.notHandedBySendableBuilder = notHandedBySendableBuilder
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
		/// What the ways of the mock's plain builder to the place do not hand on.
		public let notHandedByPlainBuilder: NotHanded
		/// What the ways of the mock's `@Sendable` builder to the place do not hand on. A value can be in reach of one builder's ways
		/// and not of the other's, as one bound outside the `@Sendable` function.
		public let notHandedBySendableBuilder: NotHanded

		/// What the ways of one builder to the place do not hand on, beyond what the levels on them say.
		public struct NotHanded: Codable, Sendable {
			public init(labelsWithheld: [String], labelsReplaced: [String], labelsBoundAbove: [String], wrappersHiddenByFields: [Property], boundFromCallersArgument: [Property], bindsWhatItsWayDeclares: Bool, typesOffItsWay: [TypeDescription], indicesBound: [Int], indicesNotBound: [Int], labelsNotOnWay: [String], indicesNotWithheld: [Int]) {
				self.labelsWithheld = labelsWithheld
				self.labelsReplaced = labelsReplaced
				self.labelsBoundAbove = labelsBoundAbove
				self.wrappersHiddenByFields = wrappersHiddenByFields
				self.boundFromCallersArgument = boundFromCallersArgument
				self.bindsWhatItsWayDeclares = bindsWhatItsWayDeclares
				self.typesOffItsWay = typesOffItsWay
				self.indicesBound = indicesBound
				self.indicesNotBound = indicesNotBound
				self.labelsNotOnWay = labelsNotOnWay
				self.indicesNotWithheld = indicesNotWithheld
			}

			/// The labels that a type on a way to the place declares, where no level of that way describes the type, and that no
			/// member hands on, sorted: read as the labels a level withholds (`Level.labelsWithheld`). Where a loop hands another value
			/// of a label (`labelsReplaced`) and a type farther up binds one too, the label can be in both lists.
			public let labelsWithheld: [String]
			/// The labels of which some way to the place hands a value that is not the one a receive reads there where one module
			/// holds the library and the fill, sorted. A fill that receives one is an error, whatever the place carries.
			public let labelsReplaced: [String]
			/// The labels under which the place carries the nearest value, while a type farther up its way binds another value of the
			/// same property, sorted. A fill that receives one reads what the place carries, and a loop through the fill hides both.
			public let labelsBoundAbove: [String]
			/// The `LazilyInstantiated` and `SendableLazilyInstantiated` declarations on some way to the place that a parameter of
			/// the library that opens it hides there, in the order of their labels: the place carries the parameter's value, so a
			/// fill that receives the declared wrapper is an error (`FillFinding.Kind.declarationHiddenByField`).
			public let wrappersHiddenByFields: [Property]
			/// The declarations among those withheld at the place that every way which withholds them binds from the argument the
			/// mock's caller passes (`SeamSignature.Hole.UncarriedDeclaration.isBoundFromCallersArgument`), in the order of their
			/// labels: a fill that receives one reads the caller's own declaration, and is no error where the caller has it.
			public let boundFromCallersArgument: [Property]

			/// Whether the shortest way to the place binds, of the labels it is not handed or that are bound above, what the types on it declare
			/// and the place does not carry. `indicesBound` and `indicesNotBound` are then empty: where many types of a library declare one label,
			/// listing at each place which of them it binds would grow with the square of the types.
			public let bindsWhatItsWayDeclares: Bool
			/// The types on other ways to the place whose declarations it binds too, where `bindsWhatItsWayDeclares`, sorted: a type
			/// is reached both from the one it's built by and from another that builds the same. As `labelsNotOnWay`, only a record
			/// that would not read back without them lists any.
			public let typesOffItsWay: [TypeDescription]
			/// The indices of those of `LevelsRecord.declarationsNotHanded` that a way to the place binds, though none binds each other
			/// declaration of their label, in order. A label is here or in `indicesNotBound`, whichever takes fewer: in a chain of
			/// libraries that each declare it, most places bind the one or two nearest.
			public let indicesBound: [Int]
			/// The indices of those of `LevelsRecord.declarationsNotHanded` that no way to the place binds, though one binds most
			/// declarations of their label, in order.
			public let indicesNotBound: [Int]
			/// The labels that a level on the way to the place hands on or withholds, and that no way to the place binds, sorted. A level
			/// of a loop says once what holds on some way round the loop, also of a value that the loop's last type declares, which a
			/// mock that enters the loop has not built before the first round is over. Only a record that would not read back without
			/// them lists any (`StoredPublicMockPlan.holdingRecordForFile()`).
			public let labelsNotOnWay: [String]
			/// The indices of those of `LevelsRecord.declarationsNotHanded` that the rest of the record says no way to the place hands
			/// on, and that none withholds, though one says something of their label, in order. As `labelsNotOnWay`, only a record that would not
			/// read back without them lists any.
			public let indicesNotWithheld: [Int]

			/// That of a place whose levels say all.
			static let none = Self(labelsWithheld: [], labelsReplaced: [], labelsBoundAbove: [], wrappersHiddenByFields: [], boundFromCallersArgument: [], bindsWhatItsWayDeclares: false, typesOffItsWay: [], indicesBound: [], indicesNotBound: [], labelsNotOnWay: [], indicesNotWithheld: [])
		}
	}
}
